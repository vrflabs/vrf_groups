fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'vrf_groups'
author 'VRF LABS'
description 'Standalone group/party system with mission lifecycle, NUI and framework auto-detection (qbx/qb/esx)'
version '1.0.0'
repository 'https://github.com/vrf-labs/vrf_groups'
license 'MIT'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

server_scripts {
    'server/bridge.lua',
    'server/main.lua',
    'server/manager.lua',
    'server/exports.lua'
}

client_scripts {
    'client/main.lua',
    'client/nui.lua'
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/styles.css',
    'web/main.js'
}

dependencies {
    'ox_lib',
}
