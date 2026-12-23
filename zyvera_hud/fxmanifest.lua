fx_version 'cerulean'
game 'gta5'

author 'ZYVERA Development'
description 'ZYVERA Signature HUD'
version '1.1.0'

ui_page 'web/index.html'

shared_script 'config.lua'
client_scripts {
    'client.lua',
    'radar.lua',
    'minimap.lua',
    'hudcomponents.lua'
}
server_script 'server.lua'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
    'web/radar.css',
    'web/radar.js',
    'textures/radar_mask.png'
}

dependency 'qbx_core'

client_script 'zyv_disc4.js'
