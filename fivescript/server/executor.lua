--[[
    FiveScript Executor  (v2 — Phase 6 / 7 additions)

    Runtime context (ctx) passed to every executeBody call:
      ctx.source  – integer server player ID (0 = console / timer, nil = resource_start)
      ctx.vars    – trigger-scoped variables (reset each invocation)
      ctx._steps  – running step counter (Phase 7 guard)

    Global state:
      FiveScript_Globals     – explicit global variables (set global {x} to ...)
      FiveScript_TimerFlags  – stop-flags for timer threads keyed by resourceName

    Phase 7 safety features woven throughout:
      • MAX_STEPS guard           – halts execution after 10,000 action steps
      • Rate-limiting             – 1-second per-player cooldown on /commands
      • require permission "ace"  – halts body if player lacks the ace
      • Global vs local scoping   – ctx.vars (local) vs FiveScript_Globals (global)
      • loadstring prevention     – executor never calls loadstring on user data
      • GLOBAL_ACTIONS set        – warns when player-only actions lack a player
]]

FiveScript_Executor  = {}
FiveScript_Globals   = {}     -- global variables shared across all triggers
FiveScript_TimerFlags = {}    -- [resourceName] = { { active=true }, ... }
FiveScript_Bans      = {}     -- [identifier] = reason string

local MAX_STEPS      = 10000  -- max action steps per trigger invocation
local MAX_REPEAT     = 1000   -- safety cap on repeat loops
local CMD_COOLDOWN   = 1000   -- ms between /command invocations per player

local commandCooldowns = {}   -- ["cmdName:sourceId"] = GetGameTimer() value

-- Abort sentinel: thrown by require_permission / permission guard.
local function abortSilently(reason)
    error({ _fss_abort = true, reason = reason or "abort" }, 0)
end

-- ─── Expression evaluator ──────────────────────────────────────────────────

local function evalExpr(expr, ctx)
    if not expr then return nil end

    if expr.type == "number" then
        return expr.value

    elseif expr.type == "bool" then
        return expr.value

    elseif expr.type == "literal_true" then
        return true

    elseif expr.type == "concat" then
        -- Phase 5: "Hello " + player name  (each part evaluated, then joined)
        local parts = {}
        for _, p in ipairs(expr.parts) do
            local v = evalExpr(p, ctx)
            parts[#parts + 1] = tostring(v ~= nil and v or "")
        end
        return table.concat(parts)

    elseif expr.type == "string" then
        -- Interpolate {player name}, {player id}, {player ping},
        -- {player money}, {player bank}, and any {varname}.
        return (expr.value:gsub("{([^}]+)}", function(key)
            local k = key:lower()
            if k == "player name" then
                return (ctx.source and ctx.source ~= 0)
                    and (GetPlayerName(ctx.source) or "Unknown") or "Unknown"
            elseif k == "player id" then
                return ctx.source and tostring(ctx.source) or "?"
            elseif k == "player ping" then
                return (ctx.source and ctx.source ~= 0)
                    and tostring(GetPlayerPing(ctx.source)) or "?"
            end
            -- local vars take priority over globals
            local v = ctx.vars[key]
            if v == nil then v = FiveScript_Globals[key] end
            return v ~= nil and tostring(v) or ("{" .. key .. "}")
        end))

    elseif expr.type == "var" then
        local v = ctx.vars[expr.name]
        if v == nil then v = FiveScript_Globals[expr.name] end
        return v

    elseif expr.type == "player_prop" then
        local src = ctx.source
        if not src or src == 0 then return nil end
        if expr.prop == "name" then return GetPlayerName(src)  end
        if expr.prop == "id"   then return src                 end
        if expr.prop == "ping" then return GetPlayerPing(src)  end

        -- Framework-dependent props (ESX / QBCore)
        if expr.prop == "money" then
            local result = nil
            pcall(function()
                local ESX = exports["es_extended"]:getSharedObject()
                local xp  = ESX.GetPlayerFromId(src)
                if xp then result = xp.getMoney() end
            end)
            if result == nil then pcall(function()
                local QBCore = exports["qb-core"]:GetCoreObject()
                local Player = QBCore.Functions.GetPlayer(src)
                if Player then result = Player.PlayerData.money.cash end
            end) end
            return result
        end
        if expr.prop == "bank" then
            local result = nil
            pcall(function()
                local ESX = exports["es_extended"]:getSharedObject()
                local xp  = ESX.GetPlayerFromId(src)
                if xp then result = xp.getAccount("bank").money end
            end)
            if result == nil then pcall(function()
                local QBCore = exports["qb-core"]:GetCoreObject()
                local Player = QBCore.Functions.GetPlayer(src)
                if Player then result = Player.PlayerData.money.bank end
            end) end
            return result
        end
    end

    return nil
end

-- ─── Condition evaluator ───────────────────────────────────────────────────

-- "5" is 5 should succeed when both sides are numeric (command args are strings).
local function sameValue(left, right)
    if left == right then return true end
    local ln, rn = tonumber(left), tonumber(right)
    if ln ~= nil and rn ~= nil then return ln == rn end
    return false
end

local function evalCond(cond, ctx)
    if not cond then return true end
    if cond.type == "literal_true" then return true end

    if cond.type == "unary" then
        local v = evalExpr(cond.expr, ctx)
        return v ~= nil and v ~= false and v ~= 0 and v ~= ""

    elseif cond.type == "binary" then
        local left  = evalExpr(cond.left,  ctx)
        local right = evalExpr(cond.right, ctx)
        local op    = cond.op
        if op == "==" then return sameValue(left, right)
        elseif op == "!=" then return not sameValue(left, right)
        elseif op == ">"  then return (tonumber(left) or 0) >  (tonumber(right) or 0)
        elseif op == "<"  then return (tonumber(left) or 0) <  (tonumber(right) or 0)
        elseif op == ">=" then return (tonumber(left) or 0) >= (tonumber(right) or 0)
        elseif op == "<=" then return (tonumber(left) or 0) <= (tonumber(right) or 0)
        end
    end

    return true
end

-- ─── Actions that are safe without a player in context ────────────────────

local GLOBAL_SAFE_ACTIONS = {
    set_var=true, add_var=true, sub_var=true, set_global_var=true,
    fire_event=true, wait=true, db_store=true, db_load=true,
}

-- ─── Body executor ─────────────────────────────────────────────────────────

local function executeBody(body, ctx)
    for _, node in ipairs(body) do

        -- Phase 7: step guard prevents infinite loops
        ctx._steps = (ctx._steps or 0) + 1
        if ctx._steps > MAX_STEPS then
            error(("[FiveScript] Execution halted: exceeded %d steps (possible infinite loop)"):format(MAX_STEPS))
        end

        -- ── Condition node ──────────────────────────────────────────────────
        if node.type == "condition" then
            if evalCond(node.condition, ctx) then
                executeBody(node.body,      ctx)
            else
                executeBody(node.else_body, ctx)
            end

        -- ── repeat N times: ────────────────────────────────────────────────
        elseif node.type == "repeat" then
            local count = math.max(0, math.min(MAX_REPEAT,
                math.floor(tonumber(evalExpr(node.count, ctx)) or 0)))
            for i = 1, count do
                ctx.vars["i"] = i
                executeBody(node.body, ctx)
            end

        -- ── for each player: ───────────────────────────────────────────────
        elseif node.type == "foreach_player" then
            for _, pid in ipairs(GetPlayers()) do
                local innerCtx = {
                    source = tonumber(pid),
                    vars   = {},
                    _steps = ctx._steps,
                }
                for k, v in pairs(ctx.vars) do innerCtx.vars[k] = v end
                executeBody(node.body, innerCtx)
                ctx._steps = innerCtx._steps
            end

        -- ── Action node ─────────────────────────────────────────────────────
        elseif node.type == "action" then
            local act = node.action
            local src = ctx.source

            -- ── Variable operations (no client event needed) ────────────────
            if act == "set_var" then
                ctx.vars[node.name] = evalExpr(node.value, ctx)

            elseif act == "add_var" then
                ctx.vars[node.name] =
                    (tonumber(ctx.vars[node.name]) or 0)
                    + (tonumber(evalExpr(node.value, ctx)) or 0)

            elseif act == "sub_var" then
                ctx.vars[node.name] =
                    (tonumber(ctx.vars[node.name]) or 0)
                    - (tonumber(evalExpr(node.value, ctx)) or 0)

            -- ── Global variable (Phase 7) ────────────────────────────────────
            elseif act == "set_global_var" then
                FiveScript_Globals[node.name] = evalExpr(node.value, ctx)

            -- ── Custom event (Phase 6) ───────────────────────────────────────
            elseif act == "fire_event" then
                TriggerEvent("fivescript:custom:" .. node.name)

            -- ── Wait / yield (Phase 6) ───────────────────────────────────────
            elseif act == "wait" then
                local amount = tonumber(evalExpr(node.duration, ctx)) or 0
                local ms     = node.unit == "minutes" and (amount * 60000) or (amount * 1000)
                Citizen.Wait(math.max(0, math.floor(ms)))

            -- ── Database (Phase 6, requires oxmysql) ────────────────────────
            elseif act == "db_store" then
                local key = node.db_key
                local val = tostring(evalExpr({ type="var", name=key }, ctx) or "")
                pcall(function()
                    exports.oxmysql:execute(
                        "INSERT INTO fivescript_data (`key`,`value`) VALUES(?,?) " ..
                        "ON DUPLICATE KEY UPDATE `value`=?",
                        { key, val, val }
                    )
                end)

            elseif act == "db_load" then
                local key = node.db_key
                local p   = promise.new()
                local ok  = pcall(function()
                    exports.oxmysql:scalar(
                        "SELECT `value` FROM fivescript_data WHERE `key`=? LIMIT 1",
                        { key },
                        function(result) p:resolve(result) end
                    )
                end)
                if ok then
                    ctx.vars[key] = Citizen.Await(p)
                else
                    print("[FiveScript] db_load: oxmysql not available or table does not exist.")
                end

            -- ── Permission guard (Phase 7) ───────────────────────────────────
            elseif act == "kick_player" or act == "ban_player" then
                if not src or src == 0 then
                    print(("[FiveScript] Action '%s' requires a player but no player is in context."):format(act))
                else
                    local reason = act == "ban_player" and "Banned" or "Kicked"
                    if node.reason then
                        reason = tostring(evalExpr(node.reason, ctx) or reason)
                    end
                    if act == "ban_player" then
                        local ids = {}
                        if GetPlayerIdentifiers then
                            ids = GetPlayerIdentifiers(src) or {}
                        end
                        for _, id in ipairs(ids) do
                            FiveScript_Bans[id] = reason
                        end
                        FiveScript_Executor.saveBans()
                        print(("[FiveScript] Banned player %s (%s identifier(s)): %s")
                            :format(tostring(src), tostring(#ids), reason))
                    else
                        print(("[FiveScript] Kicked player %s: %s"):format(tostring(src), reason))
                    end
                    if DropPlayer then
                        DropPlayer(tostring(src), reason)
                    end
                end

            elseif act == "require_permission" then
                if not src or src == 0 then
                    abortSilently("no_player_for_permission")
                end
                if not IsPlayerAceAllowed(tostring(src), node.ace) then
                    print(("[FiveScript] Permission denied: player %s (id %s) needs ace '%s'")
                        :format(GetPlayerName(src) or "?", tostring(src), node.ace))
                    abortSilently("permission_denied")
                end

            -- ── Player-scoped actions ────────────────────────────────────────
            elseif src and src ~= 0 then

                if act == "notify_player" then
                    TriggerClientEvent("fivescript:notify", src,
                        tostring(evalExpr(node.message, ctx) or ""))

                elseif act == "send_chat" then
                    TriggerClientEvent("chat:addMessage", src, {
                        color     = { 255, 120, 120 },
                        multiline = true,
                        args      = { "FiveScript", tostring(evalExpr(node.message, ctx) or "") },
                    })

                elseif act == "set_health" then
                    TriggerClientEvent("fivescript:setHealth", src,
                        tonumber(evalExpr(node.value, ctx)) or 200)

                elseif act == "set_armor" then
                    TriggerClientEvent("fivescript:setArmor", src,
                        tonumber(evalExpr(node.value, ctx)) or 0)

                elseif act == "freeze_player" then
                    TriggerClientEvent("fivescript:freeze", src, node.frozen)

                elseif act == "spawn_vehicle" then
                    TriggerClientEvent("fivescript:spawnVehicle", src, node.model)

                elseif act == "delete_nearest_vehicle" then
                    TriggerClientEvent("fivescript:deleteNearestVehicle", src)

                elseif act == "teleport_player" then
                    TriggerClientEvent("fivescript:teleport", src, node.x, node.y, node.z)

                elseif act == "give_weapon" then
                    TriggerClientEvent("fivescript:giveWeapon", src, node.weapon)

                elseif act == "remove_weapons" then
                    TriggerClientEvent("fivescript:removeWeapons", src)

                elseif act == "set_weather" then
                    TriggerClientEvent("fivescript:setWeather", src,
                        tostring(evalExpr(node.weather, ctx) or "clear"))

                elseif act == "set_time" then
                    TriggerClientEvent("fivescript:setTime", src,
                        math.floor(node.hour or 0), math.floor(node.minute or 0))

                -- ── Framework: set player job ──────────────────────────────
                elseif act == "set_job" then
                    local job  = tostring(evalExpr(node.job, ctx) or "")
                    local done = false
                    if not done then pcall(function()
                        local ESX = exports["es_extended"]:getSharedObject()
                        local xp  = ESX.GetPlayerFromId(src)
                        if xp then xp.setJob(job, 0); done = true end
                    end) end
                    if not done then pcall(function()
                        local QBCore = exports["qb-core"]:GetCoreObject()
                        local Player = QBCore.Functions.GetPlayer(src)
                        if Player then Player.Functions.SetJob(job, 0); done = true end
                    end) end
                    if not done then
                        print("[FiveScript] set player job: no compatible framework (ESX/QBCore) found.")
                    end

                else
                    print(("[FiveScript] Unknown action '%s'"):format(act))
                end

            else
                -- Phase 7: server-side action guard
                if not GLOBAL_SAFE_ACTIONS[act] then
                    print(("[FiveScript] Action '%s' requires a player but no player is in context.")
                        :format(act))
                end
            end
        end
    end
end

-- ─── Handler registry ──────────────────────────────────────────────────────

local registeredHandlers = {}
local commandOwners      = {}   -- [commandName] = resourceName that last registered it

local function unregisterHandlers(resourceName)
    local handles = registeredHandlers[resourceName]
    if not handles then return end
    for _, h in ipairs(handles) do RemoveEventHandler(h) end
    registeredHandlers[resourceName] = nil
end

local function trackHandler(resourceName, handle)
    if not registeredHandlers[resourceName] then registeredHandlers[resourceName] = {} end
    table.insert(registeredHandlers[resourceName], handle)
end

-- Wrap body execution in a Citizen thread (required for Citizen.Wait inside bodies).
local function runBody(body, ctx, label)
    Citizen.CreateThread(function()
        local ok, err = pcall(executeBody, body, ctx)
        if not ok then
            if type(err) == "table" and err._fss_abort then
                -- Silently absorbed (permission denied, etc.)
            else
                print(("[FiveScript] Runtime error in %s: %s"):format(label or "?", tostring(err)))
            end
        end
    end)
end

-- Phase 7: rate-limit helper
local function checkRateLimit(cmdName, src)
    if src == 0 then return true end  -- console always allowed
    local key = cmdName .. ":" .. tostring(src)
    local now = GetGameTimer()
    if commandCooldowns[key] and (now - commandCooldowns[key]) < CMD_COOLDOWN then
        return false
    end
    commandCooldowns[key] = now
    return true
end

-- ─── Public API ────────────────────────────────────────────────────────────

function FiveScript_Executor.register(ast, filename, resourceName)
    for _, trigger in ipairs(ast) do
        local body = trigger.body
        local kind = trigger.kind

        -- ── on resource start ────────────────────────────────────────────
        if kind == "resource_start" then
            runBody(body, { vars={}, source=nil, _steps=0 },
                    "on resource start [" .. filename .. "]")

        -- ── on player command "name" ─────────────────────────────────────
        elseif kind == "command" then
            local cmdName = trigger.name
            RegisterCommand(cmdName, function(source, args, rawCommand)
                -- Phase 7: rate limiting
                if not checkRateLimit(cmdName, source) then return end

                local ctx = { vars={}, source=source, _steps=0 }
                for i, v in ipairs(args) do ctx.vars["arg"..i] = v end
                ctx.vars["args"]        = table.concat(args, " ")
                ctx.vars["raw_command"] = rawCommand
                runBody(body, ctx, ("/%s [%s]"):format(cmdName, filename))
            end, false)
            commandOwners[cmdName] = resourceName
            print(("[FiveScript]   /%s registered"):format(cmdName))

        -- ── on player join ───────────────────────────────────────────────
        elseif kind == "player_join" then
            local h = AddEventHandler("playerConnecting", function(name, _, _)
                local src = source
                local ctx = { vars={}, source=src, _steps=0 }
                ctx.vars["player_name"] = name
                runBody(body, ctx, "on player join [" .. filename .. "]")
            end)
            trackHandler(resourceName, h)

        -- ── on player leave ──────────────────────────────────────────────
        elseif kind == "player_leave" then
            local h = AddEventHandler("playerDropped", function(reason)
                local src = source
                local ctx = { vars={}, source=src, _steps=0 }
                ctx.vars["reason"] = reason or "Unknown"
                runBody(body, ctx, "on player leave [" .. filename .. "]")
            end)
            trackHandler(resourceName, h)

        -- ── on player death ──────────────────────────────────────────────
        elseif kind == "player_death" then
            local h = AddEventHandler("baseevents:onPlayerKilled", function(killerId, _)
                local src = source
                local ctx = { vars={}, source=src, _steps=0 }
                ctx.vars["killer_id"] = killerId
                runBody(body, ctx, "on player death [" .. filename .. "]")
            end)
            trackHandler(resourceName, h)

        -- ── on player respawn ────────────────────────────────────────────
        elseif kind == "player_respawn" then
            local h = AddEventHandler("baseevents:onPlayerSpawned", function(_)
                local src = source
                local ctx = { vars={}, source=src, _steps=0 }
                runBody(body, ctx, "on player respawn [" .. filename .. "]")
            end)
            trackHandler(resourceName, h)

        -- ── on custom event "name" (Phase 6) ─────────────────────────────
        elseif kind == "custom_event" then
            local evName = trigger.name
            local h = AddEventHandler("fivescript:custom:" .. evName, function()
                local ctx = { vars={}, source=0, _steps=0 }
                runBody(body, ctx, ('on custom event "%s" [%s]'):format(evName, filename))
            end)
            trackHandler(resourceName, h)
            print(("[FiveScript]   custom event '%s' registered"):format(evName))

        -- ── every N seconds/minutes (Phase 6) ────────────────────────────
        elseif kind == "timer" then
            local intervalMs = (trigger.unit == "minutes")
                and (trigger.interval * 60000)
                or  (trigger.interval * 1000)
            intervalMs = math.max(500, math.floor(intervalMs))

            -- Stop-flag so the timer can be killed when the resource restarts.
            local flag = { active = true }
            if not FiveScript_TimerFlags[resourceName] then
                FiveScript_TimerFlags[resourceName] = {}
            end
            table.insert(FiveScript_TimerFlags[resourceName], flag)

            local label = ("every %s %s [%s]"):format(
                tostring(trigger.interval), trigger.unit, filename)

            Citizen.CreateThread(function()
                while flag.active do
                    Citizen.Wait(intervalMs)
                    if not flag.active then break end
                    local ctx = { vars={}, source=0, _steps=0 }
                    -- Timer bodies run inline (not in a sub-thread) so Citizen.Wait works.
                    local ok, err = pcall(executeBody, body, ctx)
                    if not ok then
                        if not (type(err) == "table" and err._fss_abort) then
                            print(("[FiveScript] Runtime error in %s: %s"):format(label, tostring(err)))
                        end
                    end
                end
            end)
            print(("[FiveScript]   timer every %s %s registered"):format(
                tostring(trigger.interval), trigger.unit))

        else
            print(("[FiveScript] Unknown trigger kind '%s' in %s"):format(kind, filename))
        end
    end
end

local function saveBans()
    if not SaveResourceFile or not json or not json.encode or not GetCurrentResourceName then
        return
    end
    local ok, encoded = pcall(json.encode, FiveScript_Bans)
    if ok and encoded then
        SaveResourceFile(GetCurrentResourceName(), "bans.json", encoded, -1)
    end
end

function FiveScript_Executor.saveBans()
    saveBans()
end

function FiveScript_Executor.loadBans()
    if not LoadResourceFile or not json or not json.decode or not GetCurrentResourceName then
        return
    end
    local raw = LoadResourceFile(GetCurrentResourceName(), "bans.json")
    if not raw or raw == "" then return end
    local ok, data = pcall(json.decode, raw)
    if ok and type(data) == "table" then
        FiveScript_Bans = data
    end
end

-- Returns true when the connecting player is banned. Rejects them via deferrals.
function FiveScript_Executor.rejectIfBanned(src, deferrals)
    if not src or src == 0 or not GetPlayerIdentifiers then return false end
    local ids = GetPlayerIdentifiers(src) or {}
    for _, id in ipairs(ids) do
        local reason = FiveScript_Bans[id]
        if reason then
            local msg = "Banned: " .. tostring(reason)
            if deferrals and deferrals.defer and deferrals.done then
                deferrals.defer()
                deferrals.done(msg)
            end
            if CancelEvent then CancelEvent() end
            print(("[FiveScript] Rejected banned player %s (%s)"):format(tostring(src), tostring(id)))
            return true
        end
    end
    return false
end

-- Deregister all handlers and stop all timer threads for a resource.
function FiveScript_Executor.unregister(resourceName)
    unregisterHandlers(resourceName)

    local flags = FiveScript_TimerFlags[resourceName]
    if flags then
        for _, flag in ipairs(flags) do flag.active = false end
        FiveScript_TimerFlags[resourceName] = nil
    end

    -- FiveM has no UnregisterCommand. Replace this resource's commands with no-ops
    -- so a stopped resource cannot keep running, without touching another resource's command.
    local owned = {}
    for cmd, owner in pairs(commandOwners) do
        if owner == resourceName then
            owned[#owned + 1] = cmd
        end
    end
    for _, cmd in ipairs(owned) do
        RegisterCommand(cmd, function() end, false)
        commandOwners[cmd] = nil
    end
end
