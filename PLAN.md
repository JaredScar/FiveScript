# FiveScript Implementation Plan

A Skript-like scripting language for FiveM. Users write `.fss` files in plain English; the FiveScript interpreter resource translates them into FiveM Lua natives at runtime.

---

## Phase 1 — Language Design

Define the `.fss` syntax before writing any code.

- [x] Write the full `.fss` grammar specification (triggers, actions, conditions, variables)
- [x] Define all supported trigger keywords (`on player command`, `on player join`, `on player death`, `on resource start`, etc.)
- [x] Define all MVP action keywords (`spawn vehicle`, `notify player`, `teleport player`, `send chat`, `freeze player`, `delete entity`, etc.)
- [x] Define condition syntax (`if`, `else`, `else if`, `end`)
- [x] Define variable syntax (`set {var} to ...`, `add X to {var}`, `subtract X from {var}`)
- [x] Decide client vs. server scope rules (which actions run where)
- [x] Document reserved keywords and naming rules
- [x] Write 5–10 example `.fss` scripts covering common use cases
- [x] Create a syntax reference sheet (Markdown cheat sheet for users)

---

## Phase 2 — Interpreter Resource (Core)

Build the `fivescript` resource that runs on the server and powers everything.

### 2a — Lexer
- [x] Set up the `fivescript` resource folder with `fxmanifest.lua`
- [x] Write the Lua lexer that reads `.fss` files line by line
- [x] Tokenize keywords, strings, numbers, identifiers, and indentation
- [x] Handle comments (`#` or `--` lines)
- [x] Write unit tests for the lexer with sample `.fss` input — *`tests/unit.lua`, run with `npm test` in `tests/`*

### 2b — Parser
- [x] Write a recursive descent parser that consumes the token stream
- [x] Build AST node types: `TriggerNode`, `ActionNode`, `ConditionNode`, `VariableNode`
- [x] Handle indentation-based block scoping
- [x] Produce useful parse errors with line numbers pointing to the `.fss` file
- [x] Write unit tests for the parser — *`tests/unit.lua`*

### 2c — Emitter / Executor
- [x] Map each action keyword to the correct FiveM native call(s)
- [x] Handle client-side natives (spawning vehicles, ped control, notifications)
- [x] Handle server-side natives (player stats, kick/ban, chat messages) — *`kick player` / `ban player` use `DropPlayer`; bans persist in `bans.json`*
- [x] Implement the client↔server bridge using `TriggerServerEvent` / `TriggerClientEvent`
- [x] Implement variable scoping and resolution at runtime
- [x] Implement condition evaluation (`if`/`else` branching)
- [x] Write unit tests for emitter output — *executor tests assert client events, kicks, bans, and cooldown*

### 2d — Resource Watcher
- [x] On startup, scan all running resources for declared `.fss` files
- [x] Dynamically load and register event handlers from each `.fss` file
- [x] Re-parse `.fss` files automatically when their parent resource restarts
- [x] Log clear startup messages (loaded scripts, registered triggers)

---

## Phase 3 — User Resource Integration

Make it easy for non-developers to create and use FiveScript resources.

- [x] Define the `fxmanifest.lua` format for user resources (minimal, `dependency 'fivescript'`)
- [x] Add `fivescript_files { }` metadata key support to the interpreter
- [x] Write a template starter resource users can copy
- [x] Write a step-by-step "Getting Started" guide (no coding background assumed)
- [x] Test loading multiple user resources simultaneously — *`tests/integration.lua`*
- [x] Test restarting individual user resources without affecting others — *unregister tests in `tests/unit.lua` and `tests/integration.lua`*

---

## Phase 4 — MVP Feature Set

Implement just enough to be genuinely useful.

- [x] `on player command "[name]"` trigger
- [x] `spawn vehicle "[model]" at player position`
- [x] `delete nearest vehicle`
- [x] `teleport player to [coords]`
- [x] `notify player "[message]"`
- [x] `send chat "[message]"`
- [x] `set player health to [number]`
- [x] `set player armor to [number]`
- [x] `freeze player` / `unfreeze player`
- [x] Basic `{variables}` (string and number)
- [x] `if` / `else` / `end` conditions
- [x] `on resource start` trigger
- [ ] End-to-end test: a complete working `.fss` script on a real FiveM server

---

## Phase 5 — Version 2 Features

Expand coverage after MVP is stable.

- [x] `on player join` trigger
- [x] `on player leave` trigger
- [x] `on player death` trigger
- [x] `on player respawn` trigger
- [x] `give weapon "[weapon]" to player`
- [x] `remove all weapons from player`
- [x] `set weather to "[type]"`
- [x] `set time to [hour]:[minute]`
- [x] `player name`, `player id`, `player ping` as readable values
- [x] `else if` condition chains
- [x] String concatenation (`"Hello " + player name`) — *`+` chains left-to-right; each part is stringified*
- [x] Number comparison operators (`>`, `<`, `>=`, `<=`, `is`, `is not`)

---

## Phase 6 — Version 3 Features

Power-user features for more complex scripts.

- [x] `repeat [n] times:` loop — *capped at 1 000 iterations; `{i}` exposes loop index*
- [x] `for each player:` loop — *iterates `GetPlayers()`, sets `ctx.source` per player*
- [x] `every [n] seconds/minutes:` timer trigger — *Citizen thread with stop-flag cleanup*
- [x] `on custom event "[name]"` trigger — *listens on `fivescript:custom:<name>`*
- [x] `fire custom event "[name]"` action — *fires `TriggerEvent("fivescript:custom:<name>")`*
- [x] Cross-resource custom events — *same `fivescript:custom:` namespace, works across resources*
- [x] `wait [n] seconds` inside triggers — *`Citizen.Wait`; bodies always run in a thread*
- [x] `set player job to "[job]"` (ESX/QBCore compatibility hooks)
- [x] `player money`, `player bank` readable values (framework hooks)
- [x] Basic database read/write via `oxmysql` (`store {var} in database`, `load {var} from database`)

---

## Phase 7 — Safety & Permissions

Prevent misuse and protect servers.

- [x] Server-side action guard (error if server-only action is called from client scope)
- [x] Rate limiting on `on player command` triggers (configurable cooldown — `CMD_COOLDOWN` in executor.lua)
- [x] `require permission "[ace]"` gate for sensitive actions
- [x] Scoped variables (trigger-local by default, explicit `global` keyword for shared state)
- [x] Max execution time guard (`MAX_STEPS = 10 000` step counter; `MAX_REPEAT = 1 000` loop cap)
- [x] Sandboxed `loadstring` prevention (no arbitrary Lua injection via `.fss`)
- [x] Write a security audit checklist — *see `SECURITY.md`*

---

## Phase 8 — Developer Tooling

Make the writing experience better.

- [x] VS Code extension: `.fss` syntax highlighting (TextMate grammar) — *`vscode-fivescript/syntaxes/`*
- [x] VS Code extension: keyword autocomplete for triggers and actions — *CompletionItemProvider + snippets*
- [x] VS Code extension: inline error squiggles from parse errors — *DiagnosticCollection in `src/extension.js`*
- [x] Web-based `.fss` linter / validator (paste and check) — *`web-linter/index.html` + `validate.js` (offline browser port of lexer/parser)*
- [x] Error messages always reference `.fss` line numbers, never generated Lua
- [x] `fivescript:validate` server command to re-parse all loaded scripts and report errors

---

## Phase 9 — Documentation & Community

Make it accessible to the target audience.

- [x] Full syntax reference (every keyword, argument, example)
- [x] Getting Started guide (install FiveScript → write first `.fss` → test in server)
- [x] 10+ copy-paste example scripts (car spawner, welcome message, admin tools, etc.) — *SYNTAX.md + `example_resource/scripts/`*
- [x] FAQ: common errors and how to fix them — *`FAQ.md`*
- [x] Contribution guide for adding new action keywords — *`CONTRIBUTING.md`*
- [x] GitHub repository with issue templates — *`.github/ISSUE_TEMPLATE/`*
- [ ] cfx.re forum release thread — *draft is `dev-docs/cfx-release-thread.md`; posting needs a cfx.re account*

---

## Phase 10 — Release

Ship it.

- [ ] Final end-to-end QA pass on a clean FiveM server — *checklist is `dev-docs/QA.md`; automated suite covers the interpreter, not a live FXServer*
- [x] Version the interpreter as `1.0.0`
- [ ] Publish to GitHub with MIT license — *`LICENSE` is in the repo; `origin` is `JaredScar/FiveScript`. Not pushed in this change*
- [ ] Submit to cfx.re community resources — *use `dev-docs/cfx-release-thread.md`*
- [x] Write a changelog format for future updates — *`CHANGELOG.md`*

---

_Total phases: 10 | Start with Phase 1 and Phase 2a before writing any executor code._
