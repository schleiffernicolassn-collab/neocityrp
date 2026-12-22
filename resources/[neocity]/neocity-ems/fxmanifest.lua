fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'neocity-ems'
author 'Neocity'
description 'Job EMS complet pour Neocity (ESX Legacy) : service, vestiaire, garage, pharmacie, appels, soins, réanimation, portage, facturation, boss, mort/respawn.'
version '2.0.2'

shared_scripts {
    'config.lua',
}

client_scripts {
    'client.lua',
}

server_scripts {
    'server.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependency 'es_extended'
