-- FiveM stand-ins so lexer/parser/executor/main can run outside a server.

FSS_TestCommands = {}
FSS_TestHandlers = {}
FSS_TestClientEvents = {}
FSS_TestDrops = {}
FSS_TestGameTimer = 100000
FSS_TestAces = {}
FSS_TestIdentifiers = {}
FSS_TestPlayers = { "1", "2" }
FSS_TestNames = { [1] = "Ada", [2] = "Bea" }
FSS_TestSaved = nil
FSS_TestBanFile = nil
FSS_TestFiles = {}
FSS_TestMeta = {}
FSS_TestResourceList = {}
FSS_TestState = {}
FSS_PASS = 0
FSS_FAIL = 0

function FSS_Check(name, cond)
    if cond then
        FSS_PASS = FSS_PASS + 1
        print("PASS " .. name)
    else
        FSS_FAIL = FSS_FAIL + 1
        print("FAIL " .. name)
    end
end

function GetCurrentResourceName()
    return "fivescript"
end

function GetGameTimer()
    return FSS_TestGameTimer
end

function GetPlayerName(src)
    return FSS_TestNames[tonumber(src)] or "Unknown"
end

function GetPlayerPing()
    return 42
end

function GetPlayers()
    return FSS_TestPlayers
end

function GetPlayerIdentifiers(src)
    return FSS_TestIdentifiers[tonumber(src)] or {}
end

function IsPlayerAceAllowed(src, ace)
    return FSS_TestAces[tostring(src) .. "|" .. ace] == true
end

function DropPlayer(src, reason)
    FSS_TestDrops[#FSS_TestDrops + 1] = { src = tostring(src), reason = reason }
end

function TriggerClientEvent(name, target, ...)
    FSS_TestClientEvents[#FSS_TestClientEvents + 1] = {
        name = name,
        target = target,
        args = { ... },
    }
end

function AddEventHandler(name, fn)
    local h = { name = name, fn = fn, removed = false }
    FSS_TestHandlers[#FSS_TestHandlers + 1] = h
    return h
end

function RemoveEventHandler(h)
    if type(h) == "table" then h.removed = true end
end

function TriggerEvent(name, ...)
    local args = { ... }
    for _, h in ipairs(FSS_TestHandlers) do
        if h.name == name and not h.removed then
            h.fn(table.unpack(args))
        end
    end
end

function RegisterCommand(name, fn, _)
    FSS_TestCommands[name] = fn
end

function CancelEvent() end

Citizen = {}

function Citizen.CreateThread(fn)
    local co = coroutine.create(fn)
    local ok, err = coroutine.resume(co)
    if not ok then error(err) end
end

function Citizen.Wait(ms)
    coroutine.yield(ms)
end

function Citizen.SetTimeout(_, fn)
    fn()
end

function Citizen.Await()
    return nil
end

function SaveResourceFile(_, _, data, _)
    FSS_TestSaved = data
end

function LoadResourceFile(resource, path)
    if resource == "fivescript" and path == "bans.json" then
        return FSS_TestBanFile
    end
    if FSS_TestFiles[resource] then
        return FSS_TestFiles[resource][path]
    end
    return nil
end

json = {}

function json.encode(tbl)
    local parts = {}
    for k, v in pairs(tbl) do
        parts[#parts + 1] = string.format("%q:%q", tostring(k), tostring(v))
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

function json.decode(_)
    return {}
end

function GetNumResourceMetadata(name, key)
    if key ~= "fivescript_files" then return 0 end
    local list = FSS_TestMeta[name]
    return list and #list or 0
end

function GetResourceMetadata(name, key, index)
    if key ~= "fivescript_files" then return nil end
    local list = FSS_TestMeta[name]
    return list and list[index + 1] or nil
end

function GetNumResources()
    return #FSS_TestResourceList
end

function GetResourceByFindIndex(i)
    return FSS_TestResourceList[i + 1]
end

function GetResourceState(name)
    if FSS_TestState[name] then return FSS_TestState[name] end
    return "started"
end

function FSS_Invoke(name, src, args)
    source = src
    local fn = FSS_TestCommands[name]
    if not fn then return false end
    fn(src, args or {}, "/" .. name)
    return true
end

function FSS_ClearClient()
    FSS_TestClientEvents = {}
end
