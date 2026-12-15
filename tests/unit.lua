-- Lexer, parser, and executor tests. Loaded after mocks.lua and the interpreter.

local function parse(source, name)
    local lines = FiveScript_Lexer.tokenize(source, name or "test.fss")
    return lines, FiveScript_Parser.parse(lines, name or "test.fss")
end

local function findAction(body, action)
    for _, node in ipairs(body or {}) do
        if node.type == "action" and node.action == action then return node end
        if node.type == "condition" then
            local hit = findAction(node.body, action) or findAction(node.else_body, action)
            if hit then return hit end
        end
        if node.body and node.type ~= "condition" then
            local hit = findAction(node.body, action)
            if hit then return hit end
        end
    end
    return nil
end

-- ─── Lexer ──────────────────────────────────────────────────────────────────

do
    local src = "# comment\n\n-- also a comment\non player command \"hi\":\n    notify player \"Hello \" + player name\n"
    local lines = FiveScript_Lexer.tokenize(src, "lex.fss")
    FSS_Check("lexer skips comments and blank lines", #lines == 2)
    FSS_Check("lexer keeps source line numbers", lines[1].lineNum == 4 and lines[2].lineNum == 5)
    FSS_Check("lexer measures indent", lines[1].indent == 0 and lines[2].indent == 4)

    local types = {}
    for _, tok in ipairs(lines[2].tokens) do
        types[#types + 1] = tok.type
    end
    local joined = table.concat(types, ",")
    FSS_Check("lexer token kinds", joined == "KEYWORD,KEYWORD,STRING,PLUS,KEYWORD,KEYWORD", joined)

    local num = FiveScript_Lexer.tokenize("teleport player to -10.5, 2, 3", "n.fss")
    local saw = false
    for _, tok in ipairs(num[1].tokens) do
        if tok.type == "NUMBER" and tok.value == -10.5 then saw = true end
    end
    FSS_Check("lexer negative number", saw)

    local tabbed = FiveScript_Lexer.tokenize("on resource start:\n\tset {x} to 1\n", "t.fss")
    FSS_Check("lexer tab indent is 4", tabbed[2] and tabbed[2].indent == 4)

    local var = FiveScript_Lexer.tokenize("set {score} to 3", "v.fss")
    local varTok = nil
    for _, tok in ipairs(var[1].tokens) do
        if tok.type == "VAR" then varTok = tok end
    end
    FSS_Check("lexer variable token", varTok and varTok.value == "score")
end

-- ─── Parser ─────────────────────────────────────────────────────────────────

do
    local _, ast = parse([[
on player command "rank":
    if {score} >= 90:
        set {r} to "s"
    else if {score} >= 75:
        set {r} to "a"
    else:
        set {r} to "c"
    end

on player command "loop":
    repeat 3 times:
        notify player "x"
    end

every 2 minutes:
    for each player:
        notify player "tick"
    end
]], "parse.fss")

    FSS_Check("parser trigger count", #ast == 3, tostring(#ast))
    FSS_Check("parser command kind", ast[1].kind == "command" and ast[1].name == "rank")
    local cond = ast[1].body[1]
    FSS_Check("parser if node", cond and cond.type == "condition")
    FSS_Check("parser else if chain", cond and cond.else_body[1] and cond.else_body[1].type == "condition")
    FSS_Check("parser else body", cond and cond.else_body[1] and cond.else_body[1].else_body[1] and cond.else_body[1].else_body[1].action == "set_var")
    FSS_Check("parser repeat", ast[2].body[1] and ast[2].body[1].type == "repeat")
    FSS_Check("parser timer", ast[3].kind == "timer" and ast[3].unit == "minutes" and ast[3].interval == 2)
    FSS_Check("parser for each", ast[3].body[1] and ast[3].body[1].type == "foreach_player")

    local _, weather = parse('on player command "w":\n    set weather to "clear"\n    set time to 12:30\n    kick player "bye"\n    ban player "nope"\n', "w.fss")
    local body = weather[1].body
    FSS_Check("parser weather", body[1].action == "set_weather")
    FSS_Check("parser time", body[2].action == "set_time" and body[2].hour == 12 and body[2].minute == 30)
    FSS_Check("parser kick", body[3].action == "kick_player")
    FSS_Check("parser ban", body[4].action == "ban_player")

    local _, hello = parse('on player command "hi":\n    notify player "Hello " + player name + "!"\n', "h.fss")
    local msg = hello[1].body[1].message
    FSS_Check("parser concatenation", msg and msg.type == "concat" and #msg.parts == 3, msg and msg.type)
end

function FSS_CheckParse(name, source)
    local ok, lines = pcall(FiveScript_Lexer.tokenize, source, name)
    if not ok then
        FSS_Check("lex " .. name, false)
        print(tostring(lines))
        return
    end
    local ok2, ast = pcall(FiveScript_Parser.parse, lines, name)
    if not ok2 then
        FSS_Check("parse " .. name, false)
        print(tostring(ast))
        return
    end
    FSS_Check("parse " .. name, type(ast) == "table" and #ast >= 1, "triggers=" .. tostring(ast and #ast))
end

-- ─── Executor ───────────────────────────────────────────────────────────────

do
    local script = [[
on player command "hi":
    notify player "Hello " + player name

on player command "rank":
    set {score} to 80
    if {score} >= 90:
        set global {rank} to "s"
    else if {score} >= 75:
        set global {rank} to "a"
    else:
        set global {rank} to "c"
    end

on player command "match":
    if player id is {arg1}:
        set global {matched} to "yes"
    end

on player command "rep":
    repeat 3 times:
        set global {last_i} to {i}

on player command "secret":
    require permission "group.admin"
    set global {secret} to "yes"

on player command "boot":
    kick player "bye"

on player command "block":
    ban player "nope"

on player command "heal":
    set player health to 150

on custom event "alpha":
    set global {from} to "alpha"

on custom event "beta":
    set global {from} to "beta"

on player command "yields":
    notify player "before"
    wait 1 seconds
    notify player "after"
]]
    local _, ast = parse(script, "exec.fss")
    FiveScript_Executor.register(ast, "exec.fss", "unit_pack")

    FSS_ClearClient()
    FSS_TestNames[4] = "Ada"
    FSS_Invoke("hi", 4, {})
    local note = FSS_TestClientEvents[#FSS_TestClientEvents]
    FSS_Check("executor concat notify", note and note.name == "fivescript:notify" and note.args[1] == "Hello Ada", note and note.args[1])

    FiveScript_Globals.rank = nil
    FSS_Invoke("rank", 4, {})
    FSS_Check("executor else if", FiveScript_Globals.rank == "a", tostring(FiveScript_Globals.rank))

    FiveScript_Globals.matched = nil
    FSS_Invoke("match", 4, { "4" })
    FSS_Check("executor numeric is compares arg strings", FiveScript_Globals.matched == "yes")

    FiveScript_Globals.last_i = nil
    FSS_Invoke("rep", 4, {})
    FSS_Check("executor repeat index", FiveScript_Globals.last_i == 3, tostring(FiveScript_Globals.last_i))

    FiveScript_Globals.secret = nil
    FSS_TestAces["4|group.admin"] = nil
    FSS_TestGameTimer = 100000
    FSS_Invoke("secret", 4, {})
    FSS_Check("executor permission blocks", FiveScript_Globals.secret == nil)
    FSS_TestAces["4|group.admin"] = true
    FSS_TestGameTimer = 120000
    FSS_Invoke("secret", 4, {})
    FSS_Check("executor permission allows", FiveScript_Globals.secret == "yes")

    FSS_TestGameTimer = 50000
    FSS_ClearClient()
    FSS_Invoke("heal", 4, {})
    local first = #FSS_TestClientEvents
    FSS_Invoke("heal", 4, {})
    FSS_Check("executor command cooldown", #FSS_TestClientEvents == first)
    FSS_TestGameTimer = 52000
    FSS_Invoke("heal", 4, {})
    FSS_Check("executor command after cooldown", #FSS_TestClientEvents == first + 1)
    FSS_Check("executor health value", FSS_TestClientEvents[#FSS_TestClientEvents].args[1] == 150)

    FSS_TestDrops = {}
    FSS_Invoke("boot", 4, {})
    FSS_Check("executor kick", FSS_TestDrops[1] and FSS_TestDrops[1].reason == "bye" and FSS_TestDrops[1].src == "4")

    FSS_TestIdentifiers[4] = { "license:ada", "steam:1" }
    FSS_TestSaved = nil
    FSS_Invoke("block", 4, {})
    FSS_Check("executor ban stores identifiers", FiveScript_Bans["license:ada"] == "nope" and FiveScript_Bans["steam:1"] == "nope")
    FSS_Check("executor ban persists", type(FSS_TestSaved) == "string" and FSS_TestSaved:find("license:ada", 1, true) ~= nil)
    local rejected = false
    local deferrals = {
        defer = function() end,
        done = function(msg) rejected = msg end,
    }
    local banned = FiveScript_Executor.rejectIfBanned(4, deferrals)
    FSS_Check("executor ban rejects reconnect", banned and type(rejected) == "string")

    FSS_ClearClient()
    FSS_Invoke("yields", 4, {})
    FSS_Check("executor wait yields before the next action", #FSS_TestClientEvents == 1 and FSS_TestClientEvents[1].args[1] == "before")

    FiveScript_Globals.from = nil
    TriggerEvent("fivescript:custom:alpha")
    local afterAlpha = FiveScript_Globals.from
    FiveScript_Executor.unregister("unit_pack")
    TriggerEvent("fivescript:custom:alpha")
    FSS_Check("executor unregister removes handlers", afterAlpha == "alpha" and FiveScript_Globals.from == "alpha")
    local ran = FSS_Invoke("hi", 4, {})
    FSS_ClearClient()
    FSS_Invoke("hi", 4, {})
    FSS_Check("executor unregister disables that resource commands", ran and #FSS_TestClientEvents == 0)
end

do
    local _, astA = parse('on custom event "shared":\n    set global {a} to 1\non player command "onlya":\n    set global {who} to "a"\n', "a.fss")
    local _, astB = parse('on custom event "shared":\n    set global {b} to 1\non player command "onlyb":\n    set global {who} to "b"\n', "b.fss")
    FiveScript_Executor.register(astA, "a.fss", "res_a")
    FiveScript_Executor.register(astB, "b.fss", "res_b")

    FiveScript_Globals.a = nil
    FiveScript_Globals.b = nil
    TriggerEvent("fivescript:custom:shared")
    FSS_Check("two resources both receive a custom event", FiveScript_Globals.a == 1 and FiveScript_Globals.b == 1)

    FiveScript_Executor.unregister("res_a")
    FiveScript_Globals.a = 0
    FiveScript_Globals.b = 0
    FiveScript_Globals.who = "none"
    TriggerEvent("fivescript:custom:shared")
    FSS_Invoke("onlya", 1, {})
    FSS_Invoke("onlyb", 1, {})
    FSS_Check("stopping one resource leaves the other", FiveScript_Globals.a == 0 and FiveScript_Globals.b == 1 and FiveScript_Globals.who == "b",
        tostring(FiveScript_Globals.a) .. "/" .. tostring(FiveScript_Globals.b) .. "/" .. tostring(FiveScript_Globals.who))
end
