--[[
    FiveScript Parser  (v2 — Phase 6/7 additions)
    Converts lexed line objects into an AST of trigger nodes.

    Trigger kinds
    ─────────────
    resource_start | command | player_join | player_leave
    player_death   | player_respawn
    timer          { interval, unit }          -- every N seconds/minutes
    custom_event   { name }                    -- on custom event "name"

    Statement node types
    ─────────────────────
    action    – see action names below
    condition – if/else if/else/end
    repeat    – { count }
    foreach_player

    Action names
    ────────────
    spawn_vehicle | delete_nearest_vehicle | teleport_player
    notify_player | send_chat | set_health   | set_armor
    freeze_player | give_weapon | remove_weapons
    set_var  | add_var  | sub_var  | set_global_var
    set_job  | set_weather | set_time
    fire_event | wait
    db_store | db_load
    require_permission
    kick_player | ban_player

    Expression node types
    ─────────────────────
    number | string | bool | var | player_prop | concat { parts }
]]

FiveScript_Parser = {}

-- ─── Expression parser ─────────────────────────────────────────────────────

-- Atomic expression (no leading '+' chain).
local function parsePrimary(tokens, i)
    local t = tokens[i]
    if not t then return nil, i end

    if t.type == "NUMBER" then
        return { type = "number", value = t.value }, i + 1

    elseif t.type == "STRING" then
        return { type = "string", value = t.value }, i + 1

    elseif t.type == "VAR" then
        return { type = "var", name = t.value }, i + 1

    elseif t.type == "KEYWORD" then
        if t.value == "true"  then return { type = "bool", value = true  }, i + 1 end
        if t.value == "false" then return { type = "bool", value = false }, i + 1 end
        if t.value == "player" then
            local n = tokens[i + 1]
            if n and n.type == "KEYWORD" then
                local prop = n.value
                if prop == "name" or prop == "id" or prop == "ping"
                    or prop == "money" or prop == "bank"
                then
                    return { type = "player_prop", prop = prop }, i + 2
                end
            end
        end
    end

    return nil, i
end

-- Left-associative `a + b + c` → concat node (Phase 5 string concatenation).
local function parseExpr(tokens, i)
    local left, ni = parsePrimary(tokens, i)
    if not left then return nil, i end

    while tokens[ni] and tokens[ni].type == "PLUS" do
        local right, nj = parsePrimary(tokens, ni + 1)
        if not right then break end
        if left.type == "concat" then
            table.insert(left.parts, right)
        else
            left = { type = "concat", parts = { left, right } }
        end
        ni = nj
    end

    return left, ni
end

-- ─── Condition expression parser ───────────────────────────────────────────

local function parseCondExpr(tokens, startI)
    local condTokens = {}
    for j = startI, #tokens do
        if tokens[j].type ~= "COLON" then
            condTokens[#condTokens + 1] = tokens[j]
        end
    end
    if #condTokens == 0 then return { type = "literal_true" } end

    local left, ni = parseExpr(condTokens, 1)
    if not left then return { type = "raw", tokens = condTokens } end

    local t = condTokens[ni]
    if not t then return { type = "unary", expr = left } end

    if t.type == "KEYWORD" and t.value == "is" then
        local nxt = condTokens[ni + 1]
        if nxt and nxt.type == "KEYWORD" and nxt.value == "not" then
            local right = (parseExpr(condTokens, ni + 2))
            return { type = "binary", op = "!=", left = left, right = right }
        else
            local right = (parseExpr(condTokens, ni + 1))
            return { type = "binary", op = "==", left = left, right = right }
        end
    elseif t.type == "CMP" then
        local right = (parseExpr(condTokens, ni + 1))
        return { type = "binary", op = t.value, left = left, right = right }
    end

    return { type = "unary", expr = left }
end

-- ─── Action parser ─────────────────────────────────────────────────────────

local function parseAction(tokens, lineNum, filename)
    if #tokens == 0 then return nil end

    local function isKw(i, val) return tokens[i] and tokens[i].value == val end
    local function isType(i, tp) return tokens[i] and tokens[i].type  == tp  end

    -- spawn vehicle "model" at player position
    if isKw(1,"spawn") and isKw(2,"vehicle") and isType(3,"STRING") then
        return { type="action", action="spawn_vehicle", model=tokens[3].value }
    end

    -- delete nearest vehicle
    if isKw(1,"delete") and isKw(2,"nearest") and isKw(3,"vehicle") then
        return { type="action", action="delete_nearest_vehicle" }
    end

    -- teleport player to X, Y, Z
    if isKw(1,"teleport") and isKw(2,"player") and isKw(3,"to") then
        local nums = {}
        for i = 4, #tokens do
            if tokens[i].type == "NUMBER" then nums[#nums+1] = tokens[i].value end
        end
        if #nums >= 3 then
            return { type="action", action="teleport_player", x=nums[1], y=nums[2], z=nums[3] }
        end
        return nil
    end

    -- notify player expr
    if isKw(1,"notify") and isKw(2,"player") then
        local expr = parseExpr(tokens, 3)
        return { type="action", action="notify_player",
                 message = expr or { type="string", value="" } }
    end

    -- send chat expr
    if isKw(1,"send") and isKw(2,"chat") then
        local expr = parseExpr(tokens, 3)
        return { type="action", action="send_chat",
                 message = expr or { type="string", value="" } }
    end

    -- set player health to expr
    if isKw(1,"set") and isKw(2,"player") and isKw(3,"health") and isKw(4,"to") then
        local expr = parseExpr(tokens, 5)
        return expr and { type="action", action="set_health", value=expr } or nil
    end

    -- set player armor to expr
    if isKw(1,"set") and isKw(2,"player") and isKw(3,"armor") and isKw(4,"to") then
        local expr = parseExpr(tokens, 5)
        return expr and { type="action", action="set_armor", value=expr } or nil
    end

    -- set player job to expr  (Phase 6 / ESX / QBCore)
    if isKw(1,"set") and isKw(2,"player") and isKw(3,"job") and isKw(4,"to") then
        local expr = parseExpr(tokens, 5)
        return expr and { type="action", action="set_job", job=expr } or nil
    end

    -- set weather to expr  (Phase 5)
    if isKw(1,"set") and isKw(2,"weather") and isKw(3,"to") then
        local expr = parseExpr(tokens, 4)
        return expr and { type="action", action="set_weather", weather=expr } or nil
    end

    -- set time to H  or  set time to H:M  (Phase 5)
    if isKw(1,"set") and isKw(2,"time") and isKw(3,"to") and isType(4,"NUMBER") then
        local hour   = tokens[4].value
        local minute = 0
        if tokens[5] and tokens[5].type == "COLON" and isType(6,"NUMBER") then
            minute = tokens[6].value
        end
        return { type="action", action="set_time", hour=hour, minute=minute }
    end

    -- freeze / unfreeze player
    if isKw(1,"freeze") and isKw(2,"player") then
        return { type="action", action="freeze_player", frozen=true }
    end
    if isKw(1,"unfreeze") and isKw(2,"player") then
        return { type="action", action="freeze_player", frozen=false }
    end

    -- set global {var} to expr  (Phase 7 global scoping)
    if isKw(1,"set") and isKw(2,"global") and isType(3,"VAR") and isKw(4,"to") then
        local expr = parseExpr(tokens, 5)
        return expr and { type="action", action="set_global_var",
                          name=tokens[3].value, value=expr } or nil
    end

    -- set {var} to expr
    if isKw(1,"set") and isType(2,"VAR") and isKw(3,"to") then
        local expr = parseExpr(tokens, 4)
        return expr and { type="action", action="set_var",
                          name=tokens[2].value, value=expr } or nil
    end

    -- add expr to {var}
    if isKw(1,"add") then
        local expr, ni = parseExpr(tokens, 2)
        if expr and isKw(ni,"to") and isType(ni+1,"VAR") then
            return { type="action", action="add_var",
                     name=tokens[ni+1].value, value=expr }
        end
    end

    -- subtract expr from {var}
    if isKw(1,"subtract") then
        local expr, ni = parseExpr(tokens, 2)
        if expr and isKw(ni,"from") and isType(ni+1,"VAR") then
            return { type="action", action="sub_var",
                     name=tokens[ni+1].value, value=expr }
        end
    end

    -- give weapon "name" to player
    if isKw(1,"give") and isKw(2,"weapon") and isType(3,"STRING") then
        return { type="action", action="give_weapon", weapon=tokens[3].value }
    end

    -- remove all weapons from player
    if isKw(1,"remove") and isKw(2,"all") and isKw(3,"weapons") then
        return { type="action", action="remove_weapons" }
    end

    -- fire custom event "name"  (Phase 6)
    if isKw(1,"fire") and isKw(2,"custom") and isKw(3,"event") and isType(4,"STRING") then
        return { type="action", action="fire_event", name=tokens[4].value }
    end

    -- wait N seconds / wait N minutes  (Phase 6)
    if isKw(1,"wait") and isType(2,"NUMBER") then
        local unit = "seconds"
        if tokens[3] and tokens[3].value == "minutes" then unit = "minutes" end
        return { type="action", action="wait",
                 duration={ type="number", value=tokens[2].value }, unit=unit }
    end

    -- store {var} in database  (Phase 6)
    if isKw(1,"store") and isType(2,"VAR") and isKw(3,"in") and isKw(4,"database") then
        return { type="action", action="db_store", db_key=tokens[2].value }
    end

    -- load {var} from database  (Phase 6)
    if isKw(1,"load") and isType(2,"VAR") and isKw(3,"from") and isKw(4,"database") then
        return { type="action", action="db_load", db_key=tokens[2].value }
    end

    -- require permission "ace"  (Phase 7)
    if isKw(1,"require") and isKw(2,"permission") and isType(3,"STRING") then
        return { type="action", action="require_permission", ace=tokens[3].value }
    end

    -- kick player [reason]
    if isKw(1,"kick") and isKw(2,"player") then
        local reason = parseExpr(tokens, 3)
        return { type="action", action="kick_player", reason=reason }
    end

    -- ban player [reason]
    if isKw(1,"ban") and isKw(2,"player") then
        local reason = parseExpr(tokens, 3)
        return { type="action", action="ban_player", reason=reason }
    end

    return nil
end

-- ─── Body / block parsers ───────────────────────────────────────────────────
-- Forward-declare so parseBody and parseElseChain can call each other.

local parseBody
local parseElseChain

-- parseElseChain: called after an if-body at `ownerIndent` has been parsed.
-- Handles optional else-if chains and final else block.
-- Returns (elseBodyTable, newPos).
parseElseChain = function(lines, pos, ownerIndent, filename)
    if not (lines[pos]
        and lines[pos].indent    == ownerIndent
        and lines[pos].tokens[1]
        and lines[pos].tokens[1].value == "else")
    then
        return {}, pos
    end

    local elseLine = lines[pos]
    local t2       = elseLine.tokens[2]

    -- ── else if condition: ────────────────────────────────────────────────
    if t2 and t2.value == "if" then
        local cond = parseCondExpr(elseLine.tokens, 3)  -- tokens after 'else if'
        pos        = pos + 1

        local innerIndent = lines[pos] and lines[pos].indent
        local ifBody      = {}
        if innerIndent and innerIndent > ownerIndent then
            ifBody, pos = parseBody(lines, pos, innerIndent, filename)
        end

        local chainElse, newPos = parseElseChain(lines, pos, ownerIndent, filename)

        return {{
            type      = "condition",
            condition = cond,
            body      = ifBody,
            else_body = chainElse,
            line      = elseLine.lineNum,
        }}, newPos
    end

    -- ── plain else: ───────────────────────────────────────────────────────
    pos = pos + 1
    local innerIndent = lines[pos] and lines[pos].indent
    local elseBody    = {}
    if innerIndent and innerIndent > ownerIndent then
        elseBody, pos = parseBody(lines, pos, innerIndent, filename)
    end
    return elseBody, pos
end

-- parseBody: parses a block of statements at bodyIndent or deeper.
-- Returns (bodyTable, nextPos).
parseBody = function(lines, pos, bodyIndent, filename)
    local body = {}

    while pos <= #lines do
        local line   = lines[pos]
        local tokens = line.tokens
        local first  = tokens[1]

        if line.indent < bodyIndent then
            break

        elseif not first then
            pos = pos + 1

        -- ── if condition: ─────────────────────────────────────────────────
        elseif first.value == "if" then
            local ifIndent = line.indent
            local condition = parseCondExpr(tokens, 2)
            pos = pos + 1

            local innerIndent = lines[pos] and lines[pos].indent
            local ifBody      = {}
            if innerIndent and innerIndent > ifIndent then
                ifBody, pos = parseBody(lines, pos, innerIndent, filename)
            end

            local elseBody, newPos = parseElseChain(lines, pos, ifIndent, filename)
            pos = newPos

            -- Optional 'end' at ifIndent
            if lines[pos]
                and lines[pos].indent    == ifIndent
                and lines[pos].tokens[1]
                and lines[pos].tokens[1].value == "end"
            then
                pos = pos + 1
            end

            body[#body+1] = {
                type      = "condition",
                condition = condition,
                body      = ifBody,
                else_body = elseBody,
                line      = line.lineNum,
            }

        -- 'else' / 'end' at this level closes the block
        elseif first.value == "else" or first.value == "end" then
            break

        -- ── repeat N times: ───────────────────────────────────────────────
        elseif first.value == "repeat" then
            local repeatIndent = line.indent
            local countExpr    = parseExpr(tokens, 2)
            pos = pos + 1

            local innerIndent = lines[pos] and lines[pos].indent
            local loopBody    = {}
            if innerIndent and innerIndent > repeatIndent then
                loopBody, pos = parseBody(lines, pos, innerIndent, filename)
            end

            -- Optional 'end'
            if lines[pos]
                and lines[pos].indent    == repeatIndent
                and lines[pos].tokens[1]
                and lines[pos].tokens[1].value == "end"
            then
                pos = pos + 1
            end

            body[#body+1] = {
                type  = "repeat",
                count = countExpr or { type="number", value=0 },
                body  = loopBody,
                line  = line.lineNum,
            }

        -- ── for each player: ───────────────────────────────────────────────
        elseif first.value == "for" and tokens[2] and tokens[2].value == "each"
            and tokens[3] and tokens[3].value == "player"
        then
            local forIndent = line.indent
            pos = pos + 1

            local innerIndent = lines[pos] and lines[pos].indent
            local loopBody    = {}
            if innerIndent and innerIndent > forIndent then
                loopBody, pos = parseBody(lines, pos, innerIndent, filename)
            end

            if lines[pos]
                and lines[pos].indent    == forIndent
                and lines[pos].tokens[1]
                and lines[pos].tokens[1].value == "end"
            then
                pos = pos + 1
            end

            body[#body+1] = { type="foreach_player", body=loopBody, line=line.lineNum }

        -- ── Regular action ────────────────────────────────────────────────
        else
            local action = parseAction(tokens, line.lineNum, filename)
            if action then
                action.line  = line.lineNum
                body[#body+1] = action
            else
                do
                    local parts = {}
                    for _, t in ipairs(tokens) do parts[#parts+1] = tostring(t.value) end
                    print(("[FiveScript] Warning [%s:%d]: Unrecognised statement: %s"):format(
                        filename or "?", line.lineNum, table.concat(parts, " ")))
                end
            end
            pos = pos + 1
        end
    end

    return body, pos
end

-- ─── Trigger header parser ─────────────────────────────────────────────────

local function parseTriggerHeader(tokens)
    if #tokens < 2 then return nil end

    local function isKw(i, val) return tokens[i] and tokens[i].value == val end
    local function isType(i, tp) return tokens[i] and tokens[i].type  == tp  end

    if not isKw(1, "on") then return nil end

    if isKw(2,"resource") and isKw(3,"start")    then return { kind="resource_start" } end
    if isKw(2,"custom")   and isKw(3,"event") and isType(4,"STRING") then
        return { kind="custom_event", name=tokens[4].value }
    end

    if isKw(2,"player") then
        if isKw(3,"command") and isType(4,"STRING") then
            return { kind="command", name=tokens[4].value }
        end
        if isKw(3,"join")    then return { kind="player_join"    } end
        if isKw(3,"leave")   then return { kind="player_leave"   } end
        if isKw(3,"death")   then return { kind="player_death"   } end
        if isKw(3,"respawn") then return { kind="player_respawn" } end
    end

    return nil
end

-- ─── every N seconds/minutes: trigger header parser ───────────────────────

local function parseEveryHeader(tokens)
    -- every N seconds:  /  every N minutes:
    local function isKw(i, val) return tokens[i] and tokens[i].value == val end
    local function isType(i, tp) return tokens[i] and tokens[i].type  == tp  end

    if not isKw(1,"every") then return nil end
    if not isType(2,"NUMBER") then return nil end

    local interval = tokens[2].value
    local unit     = "seconds"
    if tokens[3] and tokens[3].value == "minutes" then unit = "minutes" end

    return { kind="timer", interval=interval, unit=unit }
end

-- ─── Public entry point ────────────────────────────────────────────────────

function FiveScript_Parser.parse(lines, filename)
    local ast = {}
    local pos = 1

    while pos <= #lines do
        local line   = lines[pos]
        local tokens = line.tokens
        local first  = tokens[1]

        if not first then
            pos = pos + 1

        -- ── on ... triggers ───────────────────────────────────────────────
        elseif first.value == "on" then
            local trigger = parseTriggerHeader(tokens)
            if not trigger then
                do
                    local parts = {}
                    for _, t in ipairs(tokens) do parts[#parts+1] = tostring(t.value) end
                    print(("[FiveScript] Warning [%s:%d]: Unrecognised trigger: %s"):format(
                        filename or "?", line.lineNum, table.concat(parts, " ")))
                end
                pos = pos + 1
            else
                trigger.line = line.lineNum
                pos          = pos + 1

                local innerIndent = lines[pos] and lines[pos].indent
                if innerIndent and innerIndent > line.indent then
                    local bd
                    bd, pos      = parseBody(lines, pos, innerIndent, filename)
                    trigger.body = bd
                else
                    trigger.body = {}
                end

                if lines[pos]
                    and lines[pos].indent    == line.indent
                    and lines[pos].tokens[1]
                    and lines[pos].tokens[1].value == "end"
                then
                    pos = pos + 1
                end

                ast[#ast+1] = trigger
            end

        -- ── every N seconds/minutes: triggers ─────────────────────────────
        elseif first.value == "every" then
            local trigger = parseEveryHeader(tokens)
            if not trigger then
                pos = pos + 1
            else
                trigger.line = line.lineNum
                pos          = pos + 1

                local innerIndent = lines[pos] and lines[pos].indent
                if innerIndent and innerIndent > line.indent then
                    local bd
                    bd, pos      = parseBody(lines, pos, innerIndent, filename)
                    trigger.body = bd
                else
                    trigger.body = {}
                end

                if lines[pos]
                    and lines[pos].indent    == line.indent
                    and lines[pos].tokens[1]
                    and lines[pos].tokens[1].value == "end"
                then
                    pos = pos + 1
                end

                ast[#ast+1] = trigger
            end

        else
            do
                local parts = {}
                for _, t in ipairs(tokens) do parts[#parts+1] = tostring(t.value) end
                print(("[FiveScript] Warning [%s:%d]: Expected trigger (on .../every ...):, got: %s"):format(
                    filename or "?", line.lineNum, table.concat(parts, " ")))
            end
            pos = pos + 1
        end
    end

    return ast
end
