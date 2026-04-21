fx_version 'cerulean'
game 'gta5'

name        'FiveScript Example Resource'
description 'Starter scripts using FiveScript — copy this folder to get going.'
version     '1.0.0'

-- FiveScript must be started before this resource.
dependency 'fivescript'

-- List every .fss file you want to run.
-- Paths are relative to this resource's folder.
fivescript_files {
    'scripts/welcome.fss',
    'scripts/car_spawner.fss',
    'scripts/admin_tools.fss',
    'scripts/teleport_hubs.fss',
    'scripts/rules_and_help.fss',
    'scripts/server_broadcasts.fss',
    'scripts/staff_utilities.fss',
    'scripts/weapon_loadouts.fss',
    'scripts/quality_of_life.fss',
    'scripts/phase6_demo.fss',
}
