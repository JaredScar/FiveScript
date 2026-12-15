/* FiveScript language reference. Rendered by docs.js. */
const FSS_DOCS = {
  version: "1.0.0",
  groups: [
    {
      id: "docs",
      label: "Documentation",
      items: [
        {
          id: "home",
          title: "Home",
          kind: "Page",
          blocks: [
            { type: "p", text: "FiveScript is a scripting language for FiveM. You write .fss files in short English sentences. The fivescript resource reads them when a resource starts and calls the matching FiveM natives. There is no generated Lua file to edit." },
            { type: "p", text: "The syntax is close to English, in the same spirit as Skript. A script is still a program: indentation marks blocks, quotes mark text, and only the sentences listed in this reference are understood." },
            { type: "h2", text: "Quick look" },
            { type: "pre", text: "on player command \"heal\":\n    set player health to 200\n    notify player \"You have been healed, \" + player name + \"!\"\n\non player join:\n    notify player \"Welcome, {player name}!\"\n    send chat \"{player name} joined. (ID: {player id})\"" },
            { type: "h2", text: "What is in this reference" },
            { type: "ul", items: [
              "Events decide when a block runs.",
              "Effects are the sentences that do something.",
              "Expressions are the values you can read, such as player name or {score}.",
              "Conditions choose between branches.",
              "Sections are if, repeat, and for each player."
            ] },
            { type: "p", text: "Start with the tutorial if you have not installed the resource yet. Every syntax entry lists its patterns, the version it arrived in, and a copy-paste example." }
          ]
        },
        {
          id: "tutorial",
          title: "Tutorial",
          kind: "Page",
          blocks: [
            { type: "p", text: "This walks through a first command on a server that already runs FXServer. You do not need to know Lua." },
            { type: "h2", text: "1. Install the interpreter" },
            { type: "p", text: "Copy the fivescript folder into the server's resources directory. In server.cfg, add this before any resource that uses .fss files:" },
            { type: "pre", text: "ensure fivescript" },
            { type: "h2", text: "2. Create a resource" },
            { type: "p", text: "Make resources/my_scripts/fxmanifest.lua:" },
            { type: "pre", text: "fx_version 'cerulean'\ngame 'gta5'\n\ndependency 'fivescript'\n\nfivescript_files {\n    'scripts/hello.fss',\n}" },
            { type: "p", text: "Make resources/my_scripts/scripts/hello.fss. Indent the actions with four spaces:" },
            { type: "pre", text: "on resource start:\n    send chat \"Hello from FiveScript.\"\n\non player command \"hello\":\n    notify player \"Hello, \" + player name + \"!\"" },
            { type: "h2", text: "3. Start it" },
            { type: "p", text: "Add ensure my_scripts under ensure fivescript, then start or restart the server. The console should list the file and the registered /hello command." },
            { type: "p", text: "Join the server. You should see the chat line. Type /hello. A notification should include your name." },
            { type: "h2", text: "4. Change a script" },
            { type: "p", text: "Edit the .fss file, save it, then run restart my_scripts from the server console. You do not restart the whole server. fivescript:reload my_scripts does the same load again." },
            { type: "h2", text: "Where to go next" },
            { type: "ul", items: [
              "Player command explains {arg1} and {args}.",
              "If shows else if and comparisons.",
              "Require permission is how staff commands stay closed.",
              "The examples folder in the repository has ready-made resources."
            ] }
          ]
        },
        {
          id: "files",
          title: "Files and indentation",
          kind: "Page",
          blocks: [
            { type: "p", text: "Scripts use the .fss extension. The path you put in fivescript_files is relative to that resource, for example scripts/hello.fss." },
            { type: "p", text: "A trigger or section header ends with a colon. The lines inside it are indented further than the header. Four spaces is the usual indent. One tab counts as four spaces." },
            { type: "p", text: "A line that is only a comment, or a blank line, is skipped. Comments start with # or -- and run to the end of the line. A comment can also sit after code on the same line." },
            { type: "pre", text: "# welcome.fss\non player command \"ping\":\n    notify player \"Ping: \" + player ping  # milliseconds" },
            { type: "p", text: "Words used by the language, such as player, set, and if, are reserved. Do not use them as variable names. The full list is on the Text and names page under Types." },
            { type: "p", text: "When a line is not a known sentence, the server console prints a warning with the resource, the file, and the line number. It never points at a generated Lua file, because none is written. fivescript:validate re-reads every loaded file and reports the same class of problem. The web linter in the repository (web-linter/index.html) checks a paste locally." }
          ]
        }
      ]
    },
    {
      id: "events",
      label: "Events",
      items: [
        {
          id: "resource-start",
          title: "Resource Start",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on resource start:"],
          description: "Runs once, when FiveScript loads that .fss file. That happens at server start and again when the parent resource restarts.",
          notes: ["There is no player in context. Effects that need a player, such as notify or spawn vehicle, are skipped and a console line is printed. set, set global, fire custom event, wait, and the database effects are allowed."],
          examples: ["on resource start:\n    send chat \"Scripts loaded.\"\n    set global {server_kills} to 0"]
        },
        {
          id: "player-command",
          title: "Player Command",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on player command %text%:"],
          description: "Runs when a player types / followed by that name. The console can run it too; in that case there is no player, so player effects are skipped.",
          notes: [
            "Words after the command are {arg1}, {arg2}, and so on. {args} is all of them joined with spaces. {raw_command} is the full typed line.",
            "Each player can run the same command at most once a second. A faster repeat is ignored. The server console is not limited.",
            "Stopping the resource replaces its commands with empty ones so they no longer do anything."
          ],
          examples: ["on player command \"car\":\n    spawn vehicle \"{arg1}\" at player position\n    notify player \"Spawned {arg1}.\""]
        },
        {
          id: "player-join",
          title: "Player Join",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on player join:"],
          description: "Runs while a player is connecting, from the playerConnecting game event. {player_name} is the name passed by that event.",
          notes: ["The player is not in the world yet. Ped effects such as teleport, weapons, and sometimes notifications may do nothing until they have spawned. Prefer on player respawn for a kit, or wait a few seconds."],
          examples: ["on player join:\n    wait 3 seconds\n    notify player \"Welcome, {player name}!\""]
        },
        {
          id: "player-leave",
          title: "Player Leave",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on player leave:"],
          description: "Runs when a player drops. {reason} is the disconnect reason, or Unknown when the game does not send one.",
          notes: ["The player is already leaving, so effects aimed at their ped will not be seen. send chat still reaches other code paths that target that id; prefer a message that does not depend on the leaving client."],
          examples: ["on player leave:\n    send chat \"{player name} left. ({reason})\""]
        },
        {
          id: "player-death",
          title: "Player Death",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on player death:"],
          description: "Runs when baseevents reports that the player was killed. {killer_id} is the killer id from that event, when it sends one.",
          notes: ["The baseevents resource must be started. Without it, this event never runs."],
          examples: ["on player death:\n    add 1 to {deaths}\n    notify player \"Deaths: {deaths}\""]
        },
        {
          id: "player-respawn",
          title: "Player Respawn",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on player respawn:"],
          description: "Runs when baseevents reports that the player spawned.",
          notes: ["The baseevents resource must be started."],
          examples: ["on player respawn:\n    set player health to 200\n    set player armor to 50\n    notify player \"You respawned.\""]
        },
        {
          id: "custom-event",
          title: "Custom Event",
          kind: "Event",
          since: "1.0.0",
          patterns: ["on custom event %text%:"],
          description: "Runs when any loaded script fires that name with fire custom event. The name is shared by every FiveScript resource on the server.",
          notes: ["The event does not carry a player. Use for each player inside the body when you need to talk to people."],
          examples: ["on custom event \"announce\":\n    for each player:\n        notify player \"Server announcement.\"\n    end"]
        },
        {
          id: "every",
          title: "Every",
          kind: "Event",
          since: "1.0.0",
          patterns: ["every %number% seconds:", "every %number% minutes:"],
          description: "Runs the body on a loop until the resource that owns the file stops or restarts. The gap is at least half a second.",
          notes: ["There is no player unless you write for each player. A wait inside the body delays that run; the next loop still waits the full interval after the body returns."],
          examples: ["every 20 minutes:\n    for each player:\n        notify player \"Type /help for commands.\"\n    end"]
        }
      ]
    },
    {
      id: "effects",
      label: "Effects",
      items: [
        {
          id: "spawn-vehicle",
          title: "Spawn Vehicle",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["spawn vehicle %text% at player position"],
          description: "Creates that vehicle model on the player, warps them into the driver seat, and sets the plate to FSCRIPT. The model is the spawn name, such as adder, not the showroom name.",
          notes: ["Needs a player. An unknown model shows a notification and does not spawn anything."],
          examples: ["on player command \"car\":\n    spawn vehicle \"{arg1}\" at player position"]
        },
        {
          id: "delete-vehicle",
          title: "Delete Nearest Vehicle",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["delete nearest vehicle"],
          description: "Deletes the closest vehicle within 10 metres of the player.",
          notes: ["Needs a player. Does nothing when no vehicle is in range."],
          examples: ["on player command \"dv\":\n    delete nearest vehicle\n    notify player \"Nearest vehicle deleted.\""]
        },
        {
          id: "teleport",
          title: "Teleport",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["teleport player to %number%, %number%, %number%"],
          description: "Moves the player to those world coordinates. Commas are optional.",
          notes: ["The three numbers are written in the file. They cannot be variables. Needs a player."],
          examples: ["teleport player to -1044.0, -2745.0, 21.0"]
        },
        {
          id: "notify",
          title: "Notify",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["notify player %text%"],
          description: "Shows a feed ticker notification on that player's screen.",
          notes: ["Needs a player."],
          examples: ["notify player \"Hello, \" + player name + \"!\""]
        },
        {
          id: "send-chat",
          title: "Send Chat",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["send chat %text%"],
          description: "Adds a chat line for the player in context, tagged FiveScript. It uses the standard chat:addMessage event.",
          notes: ["Needs a player. It does not broadcast to the whole server by itself. Use for each player to send a line to everyone."],
          examples: ["for each player:\n    send chat \"The server will restart soon.\"\nend"]
        },
        {
          id: "set-health",
          title: "Set Health",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set player health to %number%"],
          description: "Sets the player's health. The game scale is 0 to 200. Values outside that range are clamped. 200 is the top of the normal range.",
          notes: ["Needs a player. The value can be a number, a variable, or player id style expression."],
          examples: ["set player health to 200"]
        },
        {
          id: "set-armor",
          title: "Set Armor",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set player armor to %number%"],
          description: "Sets the player's armour from 0 to 100. The keyword is armor, including in British servers.",
          notes: ["Needs a player."],
          examples: ["set player armor to 100"]
        },
        {
          id: "freeze",
          title: "Freeze",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["freeze player", "unfreeze player"],
          description: "freeze player locks the ped in place. unfreeze player releases it.",
          notes: ["Needs a player."],
          examples: ["on player command \"freeze\":\n    freeze player\n    notify player \"You are frozen. Use /unfreeze.\""]
        },
        {
          id: "give-weapon",
          title: "Give Weapon",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["give weapon %text% to player"],
          description: "Gives the player that weapon with 250 rounds and selects it. Use the internal name, such as WEAPON_PISTOL.",
          notes: ["Needs a player. The weapon name is a quoted string in the file, not an expression."],
          examples: ["give weapon \"WEAPON_PISTOL\" to player"]
        },
        {
          id: "remove-weapons",
          title: "Remove Weapons",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["remove all weapons from player"],
          description: "Removes every weapon from the player.",
          notes: ["Needs a player."],
          examples: ["remove all weapons from player"]
        },
        {
          id: "set-job",
          title: "Set Job",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set player job to %text%"],
          description: "Sets the player's job at grade 0. FiveScript tries ESX (es_extended) first, then QBCore (qb-core).",
          notes: ["Needs a player and one of those frameworks. If neither is started, the console says no compatible framework was found."],
          examples: ["set player job to \"police\""]
        },
        {
          id: "set-weather",
          title: "Set Weather",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set weather to %text%"],
          description: "Sets the weather type on the client of the player in context. Names are the game types, such as clear, rain, thunder, or xmas.",
          notes: ["This is per client. Loop with for each player when the whole server should change."],
          examples: ["for each player:\n    set weather to \"clear\"\nend"]
        },
        {
          id: "set-time",
          title: "Set Time",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set time to %number%", "set time to %number%:%number%"],
          description: "Overrides the clock on the client of the player in context. The hour is 0–23 and the minute is 0–59. If you omit the minute, it is 0.",
          notes: ["Both numbers are written in the file. They cannot be variables. This is per client, same as weather."],
          examples: ["set time to 12:00\nset time to 22:30"]
        },
        {
          id: "kick",
          title: "Kick",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["kick player", "kick player %text%"],
          description: "Drops the player in context. The default reason is Kicked. A reason you supply is shown to them.",
          notes: ["This does not take an id by itself. From a staff command, loop players and compare player id to {arg1}. Gate it with require permission."],
          examples: ["on player command \"kick\":\n    require permission \"group.admin\"\n    for each player:\n        if player id is {arg1}:\n            kick player \"Kicked by staff\"\n        end\n    end"]
        },
        {
          id: "ban",
          title: "Ban",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["ban player", "ban player %text%"],
          description: "Stores every identifier of the player in context, then drops them. On a later connect, a matching identifier is rejected with Banned: and the reason. The list is saved to bans.json inside the fivescript resource.",
          notes: ["Same targeting rules as kick. Delete bans.json while the server is stopped to clear a test ban. The default reason is Banned."],
          examples: ["on player command \"ban\":\n    require permission \"group.admin\"\n    for each player:\n        if player id is {arg1}:\n            ban player \"Banned by staff\"\n        end\n    end"]
        },
        {
          id: "set-variable",
          title: "Set Variable",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set {%variable%} to %object%"],
          description: "Stores a value on the current trigger run. The next time the trigger fires, the variable starts empty again, including for a different player.",
          notes: ["Reading a missing variable yields nothing. add and subtract treat a missing variable as 0, and they write a local variable, not a global one."],
          examples: ["set {score} to 0\nset {message} to \"Hello \" + player name"]
        },
        {
          id: "set-global",
          title: "Set Global Variable",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["set global {%variable%} to %object%"],
          description: "Stores a value that every trigger and every player can read, until the fivescript resource restarts. Locals with the same name are used first when you read {name}.",
          notes: ["Globals are server-wide. Do not put a secret or one player's private data in one without a careful name."],
          examples: ["on resource start:\n    set global {motd} to \"Welcome to the city.\"\n\non player join:\n    wait 3 seconds\n    notify player {motd}"]
        },
        {
          id: "add",
          title: "Add",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["add %number% to {%variable%}"],
          description: "Adds a number to a local variable. A missing variable counts as 0. This is the way to do arithmetic. The + sign joins text; it does not add numbers.",
          examples: ["add 1 to {kills}\nadd 50 to {score}"]
        },
        {
          id: "subtract",
          title: "Subtract",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["subtract %number% from {%variable%}"],
          description: "Subtracts a number from a local variable. A missing variable counts as 0.",
          examples: ["subtract 10 from {score}"]
        },
        {
          id: "fire-event",
          title: "Fire Custom Event",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["fire custom event %text%"],
          description: "Runs every on custom event block registered under that name, including blocks in other FiveScript resources.",
          notes: ["The name is a quoted string. The fired event has no player of its own."],
          examples: ["fire custom event \"announce\""]
        },
        {
          id: "wait",
          title: "Wait",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["wait %number% seconds", "wait %number% minutes"],
          description: "Pauses the rest of this trigger. Later lines run after the delay. Other players are not paused.",
          notes: ["If the resource stops during the wait, the rest of that run can still resume, because the wait is a game timer. Keep delayed bodies short."],
          examples: ["notify player \"3\"\nwait 1 seconds\nnotify player \"2\""]
        },
        {
          id: "store",
          title: "Store in Database",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["store {%variable%} in database"],
          description: "Writes the current value of that variable to the fivescript_data table through oxmysql. The key is the variable name. A second store of the same name replaces the row.",
          notes: ["oxmysql must be started, and the table from fivescript/sql/fivescript_data.sql must exist. Two resources that both store {kills} share one row. Put the resource name in the variable: {my_resource_kills}."],
          examples: ["store {my_resource_kills} in database"]
        },
        {
          id: "load",
          title: "Load from Database",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["load {%variable%} from database"],
          description: "Reads that key from fivescript_data and stores the text on the local variable. The trigger waits until the query returns.",
          notes: ["Same requirements as store. If oxmysql is missing, the console says so and the variable is left unchanged."],
          examples: ["load {my_resource_kills} from database\nnotify player \"Saved kills: {my_resource_kills}\""]
        },
        {
          id: "require-permission",
          title: "Require Permission",
          kind: "Effect",
          since: "1.0.0",
          patterns: ["require permission %text%"],
          description: "Stops the rest of this trigger when the player does not have that ace. The check is IsPlayerAceAllowed on the server. A denial is printed to the server console and is not shown to the player.",
          notes: ["Put it at the top of a staff command, before any effect you want to protect. The ace string must match server.cfg."],
          examples: ["on player command \"healall\":\n    require permission \"group.admin\"\n    for each player:\n        set player health to 200\n    end"]
        }
      ]
    },
    {
      id: "expressions",
      label: "Expressions",
      items: [
        {
          id: "text",
          title: "Text",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["\"%text%\""],
          description: "A quoted string. Inside the quotes, {name} is replaced when the line runs. That includes {player name}, {player id}, {player ping}, local variables, and globals.",
          notes: ["A name that is not set is left as {name} in the output. Use a backslash before a quote when you need a quote character inside the text."],
          examples: ["notify player \"Hello {player name}, id {player id}.\""]
        },
        {
          id: "number",
          title: "Number",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["%number%"],
          description: "A whole number or a decimal, including a leading minus, such as 200 or -1044.0.",
          examples: ["set {tries} to 3\nteleport player to 0.0, 0.0, 72.0"]
        },
        {
          id: "boolean",
          title: "Boolean",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["true", "false"],
          description: "The two literal truth values. A condition treats false, 0, and an empty text as failed. Anything else that is set counts as passed.",
          examples: ["set {open} to true\nif {open}:\n    notify player \"We are open.\"\nend"]
        },
        {
          id: "variable-expr",
          title: "Variable",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["{%variable%}"],
          description: "Reads a local variable from this trigger run. If the local is missing, the global with the same name is used.",
          examples: ["if {score} >= 10:\n    notify player \"Score is {score}.\"\nend"]
        },
        {
          id: "player-properties",
          title: "Player Properties",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["player name", "player id", "player ping", "player money", "player bank"],
          description: "player name is the display name. player id is the server id. player ping is the latency in milliseconds. player money and player bank read cash and bank from ESX, then from QBCore.",
          notes: ["They need a player. Money and bank are empty when neither framework is started. You can also write them inside text as {player name}, {player id}, and {player ping}."],
          examples: ["notify player \"ID \" + player id + \" ping \" + player ping"]
        },
        {
          id: "concat",
          title: "Concatenation",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["%object% + %object%"],
          description: "Joins values into one text, left to right. Each piece is turned into text. A missing piece becomes empty text.",
          notes: ["This does not add numbers. Use add and subtract for arithmetic."],
          examples: ["notify player \"Hello, \" + player name + \"!\""]
        },
        {
          id: "command-args",
          title: "Command Arguments",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["{arg1}", "{arg2}", "{args}", "{raw_command}"],
          description: "On a player command, {arg1} is the first word after the command name, {arg2} the second, and so on. {args} joins them with spaces. {raw_command} is the whole line the player typed.",
          notes: ["Arguments are text. player id is {arg1} still matches, because comparisons treat \"4\" and 4 as the same number when both sides are numeric."],
          examples: ["on player command \"car\":\n    spawn vehicle \"{arg1}\" at player position"]
        },
        {
          id: "loop-index",
          title: "Loop Index",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["{i}"],
          description: "Inside repeat, {i} is the current pass, starting at 1.",
          examples: ["repeat 3 times:\n    notify player \"Pass \" + {i}\nend"]
        },
        {
          id: "event-values",
          title: "Event Values",
          kind: "Expression",
          since: "1.0.0",
          patterns: ["{reason}", "{killer_id}", "{player_name}"],
          description: "{reason} is set by player leave. {killer_id} is set by player death. {player_name} is set by player join from the connecting name. They are ordinary local variables for that run.",
          examples: ["on player leave:\n    send chat \"{player name} left ({reason}).\""]
        }
      ]
    },
    {
      id: "conditions",
      label: "Conditions",
      items: [
        {
          id: "is",
          title: "Is",
          kind: "Condition",
          since: "1.0.0",
          patterns: ["%object% is %object%", "%object% is not %object%"],
          description: "Checks equality, or the lack of it. When both sides can be read as numbers, \"4\" is 4 passes. Otherwise the values must be the same text, number, or boolean.",
          examples: ["if {arg1} is \"admin\":\n    notify player \"Admin mode.\"\nend\n\nif player id is not 1:\n    notify player \"You are not id 1.\"\nend"]
        },
        {
          id: "compare",
          title: "Compare",
          kind: "Condition",
          since: "1.0.0",
          patterns: ["%number% > %number%", "%number% < %number%", "%number% >= %number%", "%number% <= %number%"],
          description: "Compares two values as numbers. A value that is not a number counts as 0.",
          examples: ["if {score} >= 90:\n    notify player \"Rank S.\"\nelse if {score} >= 75:\n    notify player \"Rank A.\"\nelse:\n    notify player \"Keep going.\"\nend"]
        },
        {
          id: "truthy",
          title: "Has a Value",
          kind: "Condition",
          since: "1.0.0",
          patterns: ["if %object%:"],
          description: "A condition with only a value passes when that value is set and is not false, 0, or empty text.",
          examples: ["if {nickname}:\n    notify player \"Hello, {nickname}.\"\nelse:\n    notify player \"Hello.\"\nend"]
        }
      ]
    },
    {
      id: "sections",
      label: "Sections",
      items: [
        {
          id: "if-section",
          title: "If",
          kind: "Section",
          since: "1.0.0",
          patterns: ["if %condition%:", "else if %condition%:", "else:", "end"],
          description: "Runs one indented branch. else if can be chained. else runs when every condition above it failed. end closes the block. end is optional when the next line is indented less than the block, but it makes the end of the branch obvious.",
          notes: ["else and else if line up with the if they belong to, not with the lines inside it."],
          examples: ["if {score} >= 90:\n    notify player \"S\"\nelse if {score} >= 75:\n    notify player \"A\"\nelse:\n    notify player \"C\"\nend"]
        },
        {
          id: "repeat",
          title: "Repeat",
          kind: "Section",
          since: "1.0.0",
          patterns: ["repeat %number% times:"],
          description: "Runs the indented body that many times. {i} is 1 on the first pass. The count is capped at 1,000 even if you write a larger number. A count below 1 runs nothing.",
          notes: ["A whole trigger also stops after 10,000 steps, so nested repeats cannot spin forever. end is optional, same as if."],
          examples: ["repeat 3 times:\n    notify player \"Message \" + {i}\nend"]
        },
        {
          id: "for-each-player",
          title: "For Each Player",
          kind: "Section",
          since: "1.0.0",
          patterns: ["for each player:"],
          description: "Runs the body once for every connected player. Inside the body, player name, notify, kick, and the other player effects use that player. Variables from the outer trigger are copied in and can be read. Changes to those copies are not written back.",
          examples: ["for each player:\n    notify player \"Hello, \" + player name\nend"]
        }
      ]
    },
    {
      id: "types",
      label: "Types",
      items: [
        {
          id: "type-text",
          title: "Text",
          kind: "Type",
          since: "1.0.0",
          patterns: ["\"...\"", "{variable}", "player name"],
          description: "Text is a string. Quotes, variables, player properties, and + all produce text when an effect asks for a message.",
          examples: ["set {label} to \"Officer \" + player name"]
        },
        {
          id: "type-number",
          title: "Number",
          kind: "Type",
          since: "1.0.0",
          patterns: ["1", "1.5", "-3"],
          description: "Numbers are used for health, armour, coordinates, waits, repeats, and comparisons. Command arguments arrive as text; is and is not still match them to numbers.",
          examples: ["set player health to 200"]
        },
        {
          id: "type-player",
          title: "Player",
          kind: "Type",
          since: "1.0.0",
          patterns: ["player"],
          description: "FiveScript does not pass a player value around. The player is whoever the current event or for each player pass is about. Effects say player to mean that person.",
          notes: ["Resource start, every, and custom event have no player until you enter for each player."],
          examples: ["notify player \"Your id is \" + player id"]
        },
        {
          id: "names",
          title: "Names",
          kind: "Type",
          since: "1.0.0",
          patterns: ["{varname}"],
          description: "A variable name sits between braces. These words are reserved and should not be used as names: on, player, command, resource, start, join, death, leave, respawn, spawn, vehicle, delete, nearest, teleport, to, at, position, notify, send, chat, set, health, armor, freeze, unfreeze, add, subtract, from, if, else, end, is, not, and, or, give, weapon, remove, all, weapons, name, id, ping, true, false, global, require, permission, kick, ban.",
          examples: ["set {warns} to 1"]
        }
      ]
    },
    {
      id: "examples",
      label: "Examples",
      items: [
        {
          id: "example-welcome",
          title: "Welcome",
          kind: "Example",
          since: "1.0.0",
          patterns: ["on player join:", "on player leave:"],
          description: "A small join and leave script. The wait gives the client time to show a notification.",
          examples: ["on player join:\n    wait 3 seconds\n    notify player \"Welcome, \" + player name + \"!\"\n\non player leave:\n    send chat player name + \" left (\" + {reason} + \").\""]
        },
        {
          id: "example-car",
          title: "Car Spawner",
          kind: "Example",
          since: "1.0.0",
          patterns: ["spawn vehicle %text% at player position", "delete nearest vehicle"],
          description: "Two commands: /car adder spawns that model, and /dv deletes the nearest vehicle.",
          examples: ["on player command \"car\":\n    spawn vehicle \"{arg1}\" at player position\n    notify player \"Spawned {arg1}.\"\n\non player command \"dv\":\n    delete nearest vehicle\n    notify player \"Deleted.\""]
        },
        {
          id: "example-staff",
          title: "Staff Command",
          kind: "Example",
          since: "1.0.0",
          patterns: ["require permission %text%", "for each player:"],
          description: "A heal that only an ace holder can run, then a kick by server id. Match the permission string to add_ace in server.cfg.",
          examples: ["on player command \"healall\":\n    require permission \"group.admin\"\n    for each player:\n        set player health to 200\n        notify player \"Staff healed you.\"\n    end\n\non player command \"kick\":\n    require permission \"group.admin\"\n    for each player:\n        if player id is {arg1}:\n            kick player \"Kicked by staff\"\n        end\n    end"]
        }
      ]
    }
  ]
};
