--[[
    FiveScript Executor
    Maps AST trigger nodes to FiveM native calls and registers event handlers.

    Runtime context (ctx) passed to every executeBody call:
      ctx.source  – integer server player ID (nil for console / resource_start)
      ctx.vars    – table of trigger-scoped variables
]]

FiveScript_Executor = {}

-- ─── Expression evaluator ──────────────────────────────────────────────────

local function evalExpr(expr, ctx)
    if not expr then return nil end

    if expr.type == "number" then
        return expr.value

    elseif expr.type == "bool" then
        return expr.value

    elseif expr.type == "literal_true" then
        return true

    elseif expr.type == "string" then
        -- Interpolate {player name}, {player id}, {player ping}, and {varname}.
        return (expr.value:gsub("{([^}]+)}", function(key)
            local k = key:lower()
            if k == "player name" then
                return (ctx.source and ctx.source ~= 0)
                    and (GetPlayerName(ctx.source) or "Unknown")
                    or  "Unknown"
            elseif k == "player id" then
                return ctx.source and tostring(ctx.source) or "?"
            elseif k == "player ping" then
                return (ctx.source and ctx.source ~= 0)
                    and tostring(GetPlayerPing(ctx.source))
                    or  "?"
            end
            local v = ctx.vars[key]
            return v ~= nil and tostring(v) or ("{" .. key .. "}")
        end))

    elseif expr.type == "var" then
        return ctx.vars[expr.name]

    elseif expr.type == "player_prop" then
        if not ctx.source or ctx.source == 0 then return nil end
        if expr.prop == "name"  then return GetPlayerName(ctx.source)  end
        if expr.prop == "id"    then return ctx.source                  end
        if expr.prop == "ping"  then return GetPlayerPing(ctx.source)   end
    end

    return nil
end

-- ─── Condition evaluator ───────────────────────────────────────────────────

local function evalCond(cond, ctx)
    if not cond then return true end

    if cond.type == "literal_true" then
        return true

    elseif cond.type == "unary" then
        local v = evalExpr(cond.expr, ctx)
        return v ~= nil and v ~= false and v ~= 0 and v ~= ""

    elseif cond.type == "binary" then
        local left  = evalExpr(cond.left,  ctx)
        local right = evalExpr(cond.right, ctx)
        local op    = cond.op
        if op == "==" then return left == right
        elseif op == "!=" then return left ~= right
        elseif op == ">"  then return (tonumber(left) or 0) >  (tonumber(right) or 0)
        elseif op == "<"  then return (tonumber(left) or 0) <  (tonumber(right) or 0)
        elseif op == ">=" then return (tonumber(left) or 0) >= (tonumber(right) or 0)
        elseif op == "<=" then return (tonumber(left) or 0) <= (tonumber(right) or 0)
        end

    elseif cond.type == "raw" then
        return true
    end

    return true
end

-- ─── Body executor ─────────────────────────────────────────────────────────

local function executeBody(body, ctx)
    for _, node in ipairs(body) do

        -- ── Condition node ──────────────────────────────────────────────
        if node.type == "condition" then
            if evalCond(node.condition, ctx) then
                executeBody(node.body,      ctx)
            else
                executeBody(node.else_body, ctx)
            end

        -- ── Action node ─────────────────────────────────────────────────
        elseif node.type == "action" then
            local act = node.action
            local src = ctx.source

            -- Variable operations (no client event needed)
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

            -- Player actions that need a real client target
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

                else
                    print(("[FiveScript] Unknown action '%s'"):format(act))
                end

            else
                -- Action requires a player but context has none (e.g. resource_start).
                if act ~= "set_var" and act ~= "add_var" and act ~= "sub_var" then
                    print(("[FiveScript] Action '%s' requires a player but no player is in context."):format(act))
                end
            end
        end
    end
end

-- ─── Handler registry ──────────────────────────────────────────────────────

-- Maps resourceName → list of RemoveEventHandler handles.
-- Commands are unregistered by restarting the resource (FiveM limitation).
local registeredHandlers = {}

local function unregisterHandlers(resourceName)
    local handles = registeredHandlers[resourceName]
    if not handles then return end
    for _, h in ipairs(handles) do
        RemoveEventHandler(h)
    end
    registeredHandlers[resourceName] = nil
end

local function trackHandler(resourceName, handle)
    if not registeredHandlers[resourceName] then
        registeredHandlers[resourceName] = {}
    end
    table.insert(registeredHandlers[resourceName], handle)
end

-- ─── Public API ────────────────────────────────────────────────────────────

-- Register all triggers from a parsed AST.
function FiveScript_Executor.register(ast, filename, resourceName)
    for _, trigger in ipairs(ast) do
        local body = trigger.body
        local kind = trigger.kind

        -- ── on resource start ───────────────────────────────────────────
        if kind == "resource_start" then
            local ctx = { vars = {}, source = nil }
            local ok, err = pcall(executeBody, body, ctx)
            if not ok then
                print(("[FiveScript] Runtime error in 'on resource start' [%s]: %s"):format(filename, err))
            end

        -- ── on player command "name" ────────────────────────────────────
        elseif kind == "command" then
            local cmdName = trigger.name
            RegisterCommand(cmdName, function(source, args, rawCommand)
                local ctx = { vars = {}, source = source }
                for i, v in ipairs(args) do ctx.vars["arg" .. i] = v end
                ctx.vars["args"]        = table.concat(args, " ")
                ctx.vars["raw_command"] = rawCommand
                local ok, err = pcall(executeBody, body, ctx)
                if not ok then
                    print(("[FiveScript] Runtime error in '/%s' [%s]: %s"):format(cmdName, filename, err))
                end
            end, false)
            print(("[FiveScript]   /%s registered"):format(cmdName))

        -- ── on player join ──────────────────────────────────────────────
        elseif kind == "player_join" then
            local h = AddEventHandler("playerConnecting", function(name, _, _)
                local src = source
                local ctx = { vars = {}, source = src }
                ctx.vars["player_name"] = name
                local ok, err = pcall(executeBody, body, ctx)
                if not ok then
                    print(("[FiveScript] Runtime error in 'on player join' [%s]: %s"):format(filename, err))
                end
            end)
            trackHandler(resourceName, h)

        -- ── on player leave ─────────────────────────────────────────────
        elseif kind == "player_leave" then
            local h = AddEventHandler("playerDropped", function(reason)
                local src = source
                local ctx = { vars = {}, source = src }
                ctx.vars["reason"] = reason or "Unknown"
                local ok, err = pcall(executeBody, body, ctx)
                if not ok then
                    print(("[FiveScript] Runtime error in 'on player leave' [%s]: %s"):format(filename, err))
                end
            end)
            trackHandler(resourceName, h)

        -- ── on player death ─────────────────────────────────────────────
        elseif kind == "player_death" then
            local h = AddEventHandler("baseevents:onPlayerKilled", function(killerId, _)
                local src = source
                local ctx = { vars = {}, source = src }
                ctx.vars["killer_id"] = killerId
                local ok, err = pcall(executeBody, body, ctx)
                if not ok then
                    print(("[FiveScript] Runtime error in 'on player death' [%s]: %s"):format(filename, err))
                end
            end)
            trackHandler(resourceName, h)

        -- ── on player respawn ───────────────────────────────────────────
        elseif kind == "player_respawn" then
            local h = AddEventHandler("baseevents:onPlayerSpawned", function(_)
                local src = source
                local ctx = { vars = {}, source = src }
                local ok, err = pcall(executeBody, body, ctx)
                if not ok then
                    print(("[FiveScript] Runtime error in 'on player respawn' [%s]: %s"):format(filename, err))
                end
            end)
            trackHandler(resourceName, h)

        else
            print(("[FiveScript] Unknown trigger kind '%s' in %s"):format(kind, filename))
        end
    end
end

-- Remove all event handlers registered for a resource.
function FiveScript_Executor.unregister(resourceName)
    unregisterHandlers(resourceName)
end
