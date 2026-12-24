fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'neocity-pompiers'
author 'Neocity'
description 'Job pompier complet Neocity (ESX Legacy) : caserne (decor props, sans MLO), service, vestiaire par grade, equipement, garage par grade, menu F6 (extincteur, cones), appels /pompiers et /18, chef de caserne.'
version '1.0.0'

shared_scripts { 'config.lua' }
client_scripts { 'client.lua' }
server_scripts { 'server.lua' }

-- esx_addonaccount est OPTIONNEL (coffre du chef) : pas en dependance
-- dure, le script fonctionne sans, le coffre repond "indisponible".
dependencies {
    'es_extended',
    'esx_menu_default',
}
