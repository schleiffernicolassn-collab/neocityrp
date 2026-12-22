fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'neocity-batiments'
author 'Neocity'
description 'Batiments Neocity : IPL vanilla, props de decor, blips et diagnostic (EMS, police, pompiers, mecano)'
version '1.0.0'

-- Aucune dependance obligatoire : ESX est utilise seulement s'il est demarre
-- (notifications), avec repli natif GTA sinon.
shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.lua'
