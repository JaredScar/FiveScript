--[[
    FiveScript Client
    Handles client-side network events triggered by the server executor.
    All events are prefixed with 'fivescript:'.
]]

-- ─── Notification ──────────────────────────────────────────────────────────

RegisterNetEvent("fivescript:notify")
AddEventHandler("fivescript:notify", function(message)
    BeginTextCommandThefeedPost("STRING")
    AddTextComponentSubstringPlayerName(tostring(message))
    EndTextCommandThefeedPostTicker(false, false)
end)

-- ─── Health ────────────────────────────────────────────────────────────────

RegisterNetEvent("fivescript:setHealth")
AddEventHandler("fivescript:setHealth", function(health)
    local ped = PlayerPedId()
    -- FiveM uses 0–200 (100 = default full, 200 = overhealth / god-mode range).
    SetEntityHealth(ped, math.max(0, math.min(200, math.floor(health))))
end)

-- ─── Armour ────────────────────────────────────────────────────────────────

RegisterNetEvent("fivescript:setArmor")
AddEventHandler("fivescript:setArmor", function(armor)
    local ped = PlayerPedId()
    SetPedArmour(ped, math.max(0, math.min(100, math.floor(armor))))
end)

-- ─── Freeze / Unfreeze ─────────────────────────────────────────────────────

RegisterNetEvent("fivescript:freeze")
AddEventHandler("fivescript:freeze", function(frozen)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, frozen == true)
end)

-- ─── Spawn Vehicle ─────────────────────────────────────────────────────────

RegisterNetEvent("fivescript:spawnVehicle")
AddEventHandler("fivescript:spawnVehicle", function(model)
    local hash = GetHashKey(model)

    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        -- Notify the player so they know the model name was wrong.
        BeginTextCommandThefeedPost("STRING")
        AddTextComponentSubstringPlayerName("FiveScript: Unknown vehicle model '" .. tostring(model) .. "'")
        EndTextCommandThefeedPostTicker(false, false)
        return
    end

    RequestModel(hash)

    -- Wait up to 5 seconds for the model to stream in.
    local waited = 0
    while not HasModelLoaded(hash) and waited < 5000 do
        Citizen.Wait(100)
        waited = waited + 100
    end

    if not HasModelLoaded(hash) then
        print("[FiveScript] Vehicle model failed to load: " .. tostring(model))
        return
    end

    local ped     = PlayerPedId()
    local coords  = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)

    local vehicle = CreateVehicle(hash, coords.x, coords.y, coords.z, heading, true, false)
    SetVehicleNumberPlateText(vehicle, "FSCRIPT")
    SetEntityAsMissionEntity(vehicle, true, true)
    TaskWarpPedIntoVehicle(ped, vehicle, -1)
    SetModelAsNoLongerNeeded(hash)
end)

-- ─── Delete Nearest Vehicle ────────────────────────────────────────────────

RegisterNetEvent("fivescript:deleteNearestVehicle")
AddEventHandler("fivescript:deleteNearestVehicle", function()
    local coords  = GetEntityCoords(PlayerPedId())
    local vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 10.0, 0, 71)

    if DoesEntityExist(vehicle) and not IsEntityDead(vehicle) then
        SetEntityAsMissionEntity(vehicle, true, true)
        DeleteEntity(vehicle)
    end
end)

-- ─── Teleport ──────────────────────────────────────────────────────────────

RegisterNetEvent("fivescript:teleport")
AddEventHandler("fivescript:teleport", function(x, y, z)
    local ped = PlayerPedId()
    -- Load the collision at the destination before teleporting.
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoords(ped, x, y, z, false, false, false, false)
end)

-- ─── Give Weapon ───────────────────────────────────────────────────────────

RegisterNetEvent("fivescript:giveWeapon")
AddEventHandler("fivescript:giveWeapon", function(weapon)
    local ped  = PlayerPedId()
    local hash = GetHashKey(weapon)
    GiveWeaponToPed(ped, hash, 250, false, true)
end)

-- ─── Remove All Weapons ────────────────────────────────────────────────────

RegisterNetEvent("fivescript:removeWeapons")
AddEventHandler("fivescript:removeWeapons", function()
    RemoveAllPedWeapons(PlayerPedId(), true)
end)

-- ─── Set Weather (Phase 5) ─────────────────────────────────────────────────
-- Sets weather for this client only. Use in a 'for each player:' loop for
-- server-wide weather changes.

RegisterNetEvent("fivescript:setWeather")
AddEventHandler("fivescript:setWeather", function(weatherType)
    local wt = tostring(weatherType):upper()
    ClearOverrideWeather()
    ClearWeatherTypePersist()
    SetWeatherTypeNowPersist(wt)
    SetWeatherTypeNow(wt)
end)

-- ─── Set Time (Phase 5) ────────────────────────────────────────────────────
-- Sets the clock time for this client.

RegisterNetEvent("fivescript:setTime")
AddEventHandler("fivescript:setTime", function(hour, minute)
    NetworkOverrideClockTime(
        math.max(0, math.min(23, math.floor(hour   or 0))),
        math.max(0, math.min(59, math.floor(minute or 0))),
        0
    )
end)
