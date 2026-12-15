fx_version 'cerulean'
game 'gta5'

name        'FiveScript'
description 'A Skript-like scripting language for FiveM. Write .fss files, not Lua.'
version     '1.0.0'
author      'FiveScript Contributors'
url         'https://github.com/JaredScar/FiveScript'

lua54 'yes'

server_scripts {
    'server/lexer.lua',
    'server/parser.lua',
    'server/executor.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
