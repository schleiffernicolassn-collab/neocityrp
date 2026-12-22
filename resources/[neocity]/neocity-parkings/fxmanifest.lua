fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'neocity-parkings'
author 'Neocity'
description 'Parkings Neocity avec rangement de vehicules : parking central, hopital, police. Bots voituriers dans neocity-bots.'
version '1.0.0'

shared_scripts { 'config.lua' }
client_scripts { 'client.lua' }
server_scripts { 'server.lua' }

ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js' }

dependency 'es_extended'
