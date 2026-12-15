--[[
    FiveScript Main — Resource Watcher
    ────────────────────────────────────────────────────────────────────────────
    Discovers .fss files declared in other resources via:

        fivescript_files {
            'scripts/foo.fss',
            'scripts/bar.fss',
        }

    in their fxmanifest.lua, then lexes, parses, and registers them.

    Events handled:
      onResourceStart  – load scripts when any resource (re)starts
      onResourceStop   – unload handlers when a resource stops
]]

local MY_NAME         = GetCurrentResourceName()
local loadedResources = {}   -- set of resource names we've loaded .fss from

-- ─── Core load logic ───────────────────────────────────────────────────────

local function loadFssFile(resourceName, filePath)
    local source = LoadResourceFile(resourceName, filePath)
    if not source then
        print(("[FiveScript] Could not read '%s' from resource '%s'"):format(filePath, resourceName))
        return false
    end

    local filename = resourceName .. "/" .. filePath

    local ok, lines = pcall(FiveScript_Lexer.tokenize, source, filename)
    if not ok then
        print(("[FiveScript] Lexer error in %s:\n  %s"):format(filename, lines))
        return false
    end

    local ok2, ast = pcall(FiveScript_Parser.parse, lines, filename)
    if not ok2 then
        print(("[FiveScript] Parser error in %s:\n  %s"):format(filename, ast))
        return false
    end

    FiveScript_Executor.register(ast, filename, resourceName)
    print(("[FiveScript]   Loaded %s  (%d trigger(s))"):format(filename, #ast))
    return true
end

local function loadResource(resourceName)
    if resourceName == MY_NAME then return end

    local count = GetNumResourceMetadata(resourceName, "fivescript_files")
    if count == 0 then return end

    -- Unregister stale handlers before reloading (covers resource restarts).
    FiveScript_Executor.unregister(resourceName)

    print(("[FiveScript] Loading from '%s' (%d file(s))…"):format(resourceName, count))

    local loaded = false
    for i = 0, count - 1 do
        local filePath = GetResourceMetadata(resourceName, "fivescript_files", i)
        if filePath then
            if loadFssFile(resourceName, filePath) then
                loaded = true
            end
        end
    end

    if loaded then
        loadedResources[resourceName] = true
    end
end

-- ─── Resource lifecycle hooks ──────────────────────────────────────────────

AddEventHandler("onResourceStart", function(resourceName)
    if resourceName == MY_NAME then
        -- We just started; scan every currently-running resource.
        Citizen.SetTimeout(500, function()
            local n = GetNumResources()
            for i = 0, n - 1 do
                local name = GetResourceByFindIndex(i)
                if name and name ~= MY_NAME and GetResourceState(name) == "started" then
                    loadResource(name)
                end
            end
            print("[FiveScript] Initial scan complete.")
        end)
    else
        -- Another resource started or restarted — give it a moment to finish.
        Citizen.SetTimeout(500, function()
            loadResource(resourceName)
        end)
    end
end)

-- Reject identifiers stored by `ban player` before the player finishes connecting.
AddEventHandler("playerConnecting", function(_, _, deferrals)
    FiveScript_Executor.rejectIfBanned(source, deferrals)
end)

AddEventHandler("onResourceStop", function(resourceName)
    if loadedResources[resourceName] then
        FiveScript_Executor.unregister(resourceName)
        loadedResources[resourceName] = nil
        print(("[FiveScript] Unloaded handlers for '%s'"):format(resourceName))
    end
end)

-- ─── Validate command (server console only) ────────────────────────────────

RegisterCommand("fivescript:validate", function(source, _, _)
    if source ~= 0 then
        TriggerClientEvent("chat:addMessage", source, {
            args = { "^1[FiveScript]", "Validation must be run from the server console." },
        })
        return
    end

    print("[FiveScript] ── Validation run ──────────────────────────────")
    local total, errors = 0, 0

    for resourceName in pairs(loadedResources) do
        local count = GetNumResourceMetadata(resourceName, "fivescript_files")
        for i = 0, count - 1 do
            local filePath = GetResourceMetadata(resourceName, "fivescript_files", i)
            if filePath then
                total = total + 1
                local src = LoadResourceFile(resourceName, filePath)
                if not src then
                    print(("[FiveScript] MISSING  %s/%s"):format(resourceName, filePath))
                    errors = errors + 1
                else
                    local filename = resourceName .. "/" .. filePath
                    local ok,  lines = pcall(FiveScript_Lexer.tokenize, src, filename)
                    if not ok then
                        print(("[FiveScript] LEX ERROR %s: %s"):format(filename, lines))
                        errors = errors + 1
                    else
                        local ok2, ast = pcall(FiveScript_Parser.parse, lines, filename)
                        if not ok2 then
                            print(("[FiveScript] PARSE ERR %s: %s"):format(filename, ast))
                            errors = errors + 1
                        else
                            print(("[FiveScript] OK  %s  (%d trigger(s))"):format(filename, #ast))
                        end
                    end
                end
            end
        end
    end

    if errors == 0 then
        print(("[FiveScript] All %d file(s) validated OK."):format(total))
    else
        print(("[FiveScript] %d/%d file(s) have errors."):format(errors, total))
    end
end, true)

-- ─── Reload command (server console only) ──────────────────────────────────

RegisterCommand("fivescript:reload", function(source, args, _)
    if source ~= 0 then
        TriggerClientEvent("chat:addMessage", source, {
            args = { "^1[FiveScript]", "Reload must be run from the server console." },
        })
        return
    end

    local target = args[1]
    if target then
        print(("[FiveScript] Reloading '%s'…"):format(target))
        loadResource(target)
    else
        print("[FiveScript] Reloading all loaded resources…")
        for name in pairs(loadedResources) do
            loadResource(name)
        end
    end
end, true)

FiveScript_Executor.loadBans()
print("[FiveScript] Interpreter v1.0.0 started.")
