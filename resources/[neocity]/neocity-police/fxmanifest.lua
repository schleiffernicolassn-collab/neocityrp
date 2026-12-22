fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'neocity-police'
author 'Neocity'
description 'Job police complet Neocity (ESX Legacy) : service, vestiaire, armurerie, garage, menu F6, menottes, escorte, fouille, amendes, appels /police, boss.'
version '1.0.0'

shared_scripts { 'config.lua' }
client_scripts { 'client.lua' }
server_scripts { 'server.lua' }

ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js' }

dependency 'es_extended'
