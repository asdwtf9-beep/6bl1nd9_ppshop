fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name '6bl1nd9_ppshop'
author '6bl1nd9'
description 'PP Shop: vehicles, weapons, money and items for premium points (ESX, QBCore, Qbox)'
version '1.5.2'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/img/*',
    'html/fonts/*',
}

shared_scripts {
    'guard.lua',
    'config.lua',
    'locales/*.lua',
    'locale.lua',
}

client_scripts {
    'client/ui.lua',
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config_server.lua',
    'server/bridge.lua',
    'server/main.lua',
}

dependency 'oxmysql'
