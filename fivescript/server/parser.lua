--[[
    FiveScript Parser
    Converts an array of lexed line objects into an AST of trigger nodes.

    AST node types
    ──────────────
    Trigger  { kind, name?, body, line }
    Action   { type="action", action, ..., line }
    Cond     { type="condition", condition, body, else_body, line }

    Trigger kinds: resource_start | command | player_join | player_leave
                   player_death | player_respawn

    Action names: spawn_vehicle | delete_nearest_vehicle | teleport_player
                  notify_player | send_chat | set_health | set_armor
                  freeze_player | give_weapon | remove_weapons
                  set_var | add_var | sub_var

    Expression nodes
    ─────────────────
    { type = "number",      value }
    { type = "string",      value }        -- raw; interpolation at eval-time
    { type = "bool",        value }
    { type = "var",         name  }        -- {varname}
    { type = "player_prop", prop  }        -- player name / id / ping
]]

FiveScript_Parser = {}

-- ─── Expression parser ─────────────────────────────────────────────────────

-- Returns (exprNode, newIndex).  exprNode is nil when nothing matched.
local function parseExpr(tokens, i)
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
            if n and n.type == "KEYWORD"
                and (n.value == "name" or n.value == "id" or n.value == "ping")
            then
                return { type = "player_prop", prop = n.value }, i + 2
            end
        end
    end

    return nil, i
end

-- Parse a condition expression that appears after "if".
-- Strips any trailing COLON, then recognises:
--   left  is [not]  right
--   left  CMP       right
--   left  (bare truthy check)
local function parseCondExpr(tokens, startI)
    local condTokens = {}
    for j = startI, #tokens do
        if tokens[j].type ~= "COLON" then
            condTokens[#condTokens + 1] = tokens[j]
        end
    end

    if #condTokens == 0 then
        return { type = "literal_true" }
    end

    local left, ni = parseExpr(condTokens, 1)
    if not left then
        return { type = "raw", tokens = condTokens }
    end

    local t = condTokens[ni]
    if not t then
        return { type = "unary", expr = left }
    end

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

    local function isKw(i, val)
        return tokens[i] and tokens[i].value == val
    end
    local function isType(i, tp)
        return tokens[i] and tokens[i].type == tp
    end

    -- spawn vehicle "model" at player position
    if isKw(1, "spawn") and isKw(2, "vehicle") and isType(3, "STRING") then
        return { type = "action", action = "spawn_vehicle", model = tokens[3].value }
    end

    -- delete nearest vehicle
    if isKw(1, "delete") and isKw(2, "nearest") and isKw(3, "vehicle") then
        return { type = "action", action = "delete_nearest_vehicle" }
    end

    -- teleport player to X, Y, Z  (commas optional)
    if isKw(1, "teleport") and isKw(2, "player") and isKw(3, "to") then
        local nums = {}
        for i = 4, #tokens do
            if tokens[i].type == "NUMBER" then
                nums[#nums + 1] = tokens[i].value
            end
        end
        if #nums >= 3 then
            return { type = "action", action = "teleport_player",
                     x = nums[1], y = nums[2], z = nums[3] }
        end
        return nil
    end

    -- notify player expr
    if isKw(1, "notify") and isKw(2, "player") then
        local expr = parseExpr(tokens, 3)
        return { type = "action", action = "notify_player",
                 message = expr or { type = "string", value = "" } }
    end

    -- send chat expr
    if isKw(1, "send") and isKw(2, "chat") then
        local expr = parseExpr(tokens, 3)
        return { type = "action", action = "send_chat",
                 message = expr or { type = "string", value = "" } }
    end

    -- set player health to expr
    if isKw(1, "set") and isKw(2, "player") and isKw(3, "health") and isKw(4, "to") then
        local expr = parseExpr(tokens, 5)
        return expr and { type = "action", action = "set_health", value = expr } or nil
    end

    -- set player armor to expr
    if isKw(1, "set") and isKw(2, "player") and isKw(3, "armor") and isKw(4, "to") then
        local expr = parseExpr(tokens, 5)
        return expr and { type = "action", action = "set_armor", value = expr } or nil
    end

    -- freeze player
    if isKw(1, "freeze") and isKw(2, "player") then
        return { type = "action", action = "freeze_player", frozen = true }
    end

    -- unfreeze player
    if isKw(1, "unfreeze") and isKw(2, "player") then
        return { type = "action", action = "freeze_player", frozen = false }
    end

    -- set {var} to expr
    if isKw(1, "set") and isType(2, "VAR") and isKw(3, "to") then
        local expr = parseExpr(tokens, 4)
        return expr and { type = "action", action = "set_var",
                          name = tokens[2].value, value = expr } or nil
    end

    -- add expr to {var}
    if isKw(1, "add") then
        local expr, ni = parseExpr(tokens, 2)
        if expr and isKw(ni, "to") and isType(ni + 1, "VAR") then
            return { type = "action", action = "add_var",
                     name = tokens[ni + 1].value, value = expr }
        end
    end

    -- subtract expr from {var}
    if isKw(1, "subtract") then
        local expr, ni = parseExpr(tokens, 2)
        if expr and isKw(ni, "from") and isType(ni + 1, "VAR") then
            return { type = "action", action = "sub_var",
                     name = tokens[ni + 1].value, value = expr }
        end
    end

    -- give weapon "name" to player
    if isKw(1, "give") and isKw(2, "weapon") and isType(3, "STRING") then
        return { type = "action", action = "give_weapon", weapon = tokens[3].value }
    end

    -- remove all weapons from player
    if isKw(1, "remove") and isKw(2, "all") and isKw(3, "weapons") then
        return { type = "action", action = "remove_weapons" }
    end

    return nil
end

-- ─── Body parser ───────────────────────────────────────────────────────────

-- Parses a block of statements at `bodyIndent` or deeper.
-- Returns (bodyTable, nextPos).  Uses if/elseif chains (no goto) to avoid
-- the Lua restriction on jumping over local variable declarations.
local function parseBody(lines, pos, bodyIndent, filename)
    local body = {}

    while pos <= #lines do
        local line   = lines[pos]
        local tokens = line.tokens
        local first  = tokens[1]

        -- Any shallower line ends this block.
        if line.indent < bodyIndent then
            break

        elseif not first then
            pos = pos + 1

        -- ── if condition: ──────────────────────────────────────────────
        elseif first.value == "if" then
            local ifIndent = line.indent
            pos = pos + 1

            local condition   = parseCondExpr(tokens, 2)
            local innerIndent = lines[pos] and lines[pos].indent
            local ifBody      = {}

            if innerIndent and innerIndent > ifIndent then
                ifBody, pos = parseBody(lines, pos, innerIndent, filename)
            end

            -- Optional else branch at the same indent as 'if'.
            local elseBody = {}
            if lines[pos]
                and lines[pos].indent == ifIndent
                and lines[pos].tokens[1]
                and lines[pos].tokens[1].value == "else"
            then
                pos = pos + 1
                local elseInner = lines[pos] and lines[pos].indent
                if elseInner and elseInner > ifIndent then
                    elseBody, pos = parseBody(lines, pos, elseInner, filename)
                end
            end

            -- Optional 'end' at the same indent as 'if'.
            if lines[pos]
                and lines[pos].indent == ifIndent
                and lines[pos].tokens[1]
                and lines[pos].tokens[1].value == "end"
            then
                pos = pos + 1
            end

            body[#body + 1] = {
                type      = "condition",
                condition = condition,
                body      = ifBody,
                else_body = elseBody,
                line      = line.lineNum,
            }
            -- pos is already at the correct next line; loop back without incrementing.

        -- 'else' or 'end' at this level closes the block.
        elseif first.value == "else" or first.value == "end" then
            break

        -- ── Regular action ─────────────────────────────────────────────
        else
            local action = parseAction(tokens, line.lineNum, filename)
            if action then
                action.line      = line.lineNum
                body[#body + 1] = action
            else
                do
                    local parts = {}
                    for _, t in ipairs(tokens) do
                        parts[#parts + 1] = tostring(t.value)
                    end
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

    local function isKw(i, val)
        return tokens[i] and tokens[i].value == val
    end

    if not isKw(1, "on") then return nil end

    if isKw(2, "resource") and isKw(3, "start") then
        return { kind = "resource_start" }
    end

    if isKw(2, "player") then
        if isKw(3, "command") and tokens[4] and tokens[4].type == "STRING" then
            return { kind = "command", name = tokens[4].value }
        end
        if isKw(3, "join")    then return { kind = "player_join"    } end
        if isKw(3, "leave")   then return { kind = "player_leave"   } end
        if isKw(3, "death")   then return { kind = "player_death"   } end
        if isKw(3, "respawn") then return { kind = "player_respawn" } end
    end

    return nil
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

        elseif first.value == "on" then
            local trigger = parseTriggerHeader(tokens)

            if not trigger then
                do
                    local parts = {}
                    for _, t in ipairs(tokens) do parts[#parts + 1] = tostring(t.value) end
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

                -- Skip optional top-level 'end'.
                if lines[pos]
                    and lines[pos].indent    == line.indent
                    and lines[pos].tokens[1]
                    and lines[pos].tokens[1].value == "end"
                then
                    pos = pos + 1
                end

                ast[#ast + 1] = trigger
                -- pos is already correct; loop back.
            end

        else
            -- Unknown top-level token — warn and skip.
            do
                local parts = {}
                for _, t in ipairs(tokens) do parts[#parts + 1] = tostring(t.value) end
                print(("[FiveScript] Warning [%s:%d]: Expected trigger (on ...:), got: %s"):format(
                    filename or "?", line.lineNum, table.concat(parts, " ")))
            end
            pos = pos + 1
        end
    end

    return ast
end
