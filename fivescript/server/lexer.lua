--[[
    FiveScript Lexer
    Reads a .fss source string and produces an array of line objects.
    Each line object: { indent = N, tokens = { ... }, lineNum = N }

    Token types:
      KEYWORD  – recognised language keyword (lowercase)
      STRING   – double-quoted string literal (value without outer quotes)
      NUMBER   – numeric literal (value as Lua number)
      VAR      – {varname} reference (value = inner name, trimmed)
      CMP      – comparison operator: >, <, >=, <=
      PLUS     – '+' (string concatenation in expressions)
      COLON    – ':'
      COMMA    – ','
      WORD     – plain identifier that is not a keyword
]]

FiveScript_Lexer = {}

-- Every word that carries special meaning in the grammar.
local KEYWORDS_SET = {}
for _, kw in ipairs({
    -- core / triggers
    "on", "player", "command", "resource", "start", "join", "death", "leave", "respawn",
    -- loops / timer triggers (Phase 6)
    "repeat", "times", "each", "every", "seconds", "minutes",
    -- custom events (Phase 6)
    "fire", "custom", "event",
    -- vehicle / world
    "spawn", "vehicle", "delete", "nearest", "teleport", "to", "at", "position",
    -- player props
    "notify", "send", "chat", "set", "health", "armor", "freeze", "unfreeze",
    "name", "id", "ping", "money", "bank", "job",
    -- weapons
    "give", "weapon", "remove", "all", "weapons",
    -- world state
    "weather", "time",
    -- control flow
    "if", "else", "end",
    -- variables / operators
    "add", "subtract", "from", "is", "not", "and", "or", "global",
    -- wait (Phase 6)
    "wait",
    -- database (Phase 6)
    "store", "load", "database",
    -- permissions (Phase 7)
    "require", "permission",
    -- moderation
    "kick", "ban",
    -- literals
    "true", "false",
}) do
    KEYWORDS_SET[kw] = true
end

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function measureIndent(line)
    local n = 0
    for i = 1, #line do
        local ch = line:sub(i, i)
        if     ch == " "  then n = n + 1
        elseif ch == "\t" then n = n + 4
        else   break
        end
    end
    return n
end

-- Tokenise a single stripped (no leading whitespace) line.
local function tokenizeLine(line, lineNum)
    local tokens = {}
    local i = 1
    local len = #line

    while i <= len do
        local ch = line:sub(i, i)

        -- Whitespace
        if ch == " " or ch == "\t" then
            i = i + 1

        -- Comments: # or --
        elseif ch == "#" then
            break
        elseif ch == "-" and line:sub(i + 1, i + 1) == "-" then
            break

        -- String literal: "..."
        elseif ch == '"' then
            local j = i + 1
            local escaped = false
            while j <= len do
                local c = line:sub(j, j)
                if escaped then
                    escaped = false
                elseif c == "\\" then
                    escaped = true
                elseif c == '"' then
                    break
                end
                j = j + 1
            end
            tokens[#tokens + 1] = {
                type  = "STRING",
                value = line:sub(i + 1, j - 1),
                line  = lineNum,
            }
            i = j + 1

        -- Variable reference: {name}
        elseif ch == "{" then
            local j = line:find("}", i + 1, true)
            if not j then
                print(("[FiveScript] Lexer error at line %d: unclosed '{'"):format(lineNum))
                break
            end
            tokens[#tokens + 1] = {
                type  = "VAR",
                value = trim(line:sub(i + 1, j - 1)),
                line  = lineNum,
            }
            i = j + 1

        -- Colon
        elseif ch == ":" then
            tokens[#tokens + 1] = { type = "COLON", value = ":", line = lineNum }
            i = i + 1

        -- Comma
        elseif ch == "," then
            tokens[#tokens + 1] = { type = "COMMA", value = ",", line = lineNum }
            i = i + 1

        -- Plus (string concatenation: "Hello " + player name)
        elseif ch == "+" then
            tokens[#tokens + 1] = { type = "PLUS", value = "+", line = lineNum }
            i = i + 1

        -- Positive numeric literal
        elseif ch:match("%d") then
            local j = i + 1
            while j <= len and (line:sub(j, j):match("%d") or line:sub(j, j) == ".") do
                j = j + 1
            end
            tokens[#tokens + 1] = {
                type  = "NUMBER",
                value = tonumber(line:sub(i, j - 1)),
                line  = lineNum,
            }
            i = j

        -- Negative numeric literal (only when '-' is immediately followed by a digit)
        elseif ch == "-" and line:sub(i + 1, i + 1):match("%d") then
            local j = i + 1
            while j <= len and (line:sub(j, j):match("%d") or line:sub(j, j) == ".") do
                j = j + 1
            end
            tokens[#tokens + 1] = {
                type  = "NUMBER",
                value = tonumber(line:sub(i, j - 1)),
                line  = lineNum,
            }
            i = j

        -- Comparison operators: >=  <=  >  <
        elseif ch == ">" or ch == "<" then
            if line:sub(i + 1, i + 1) == "=" then
                tokens[#tokens + 1] = { type = "CMP", value = ch .. "=", line = lineNum }
                i = i + 2
            else
                tokens[#tokens + 1] = { type = "CMP", value = ch, line = lineNum }
                i = i + 1
            end

        -- Word: keyword or plain identifier
        elseif ch:match("%a") or ch == "_" then
            local j = i
            while j <= len and (line:sub(j, j):match("%w") or line:sub(j, j) == "_") do
                j = j + 1
            end
            local word = line:sub(i, j - 1):lower()
            tokens[#tokens + 1] = {
                type  = KEYWORDS_SET[word] and "KEYWORD" or "WORD",
                value = word,
                line  = lineNum,
            }
            i = j

        else
            i = i + 1
        end
    end

    return tokens
end

-- Public entry point.
-- Returns an array of line objects: { indent, tokens, lineNum }
function FiveScript_Lexer.tokenize(source, filename)
    local lines   = {}
    local lineNum = 0

    for rawLine in (source .. "\n"):gmatch("([^\n]*)\n") do
        lineNum = lineNum + 1

        local stripped = trim(rawLine)
        -- Skip blank lines and lines that are entirely comments.
        local isBlank = stripped == ""
            or stripped:sub(1, 1) == "#"
            or stripped:sub(1, 2) == "--"

        if not isBlank then
            local indent = measureIndent(rawLine)
            local tokens = tokenizeLine(stripped, lineNum)

            if #tokens > 0 then
                lines[#lines + 1] = {
                    indent  = indent,
                    tokens  = tokens,
                    lineNum = lineNum,
                }
            end
        end
    end

    return lines
end
