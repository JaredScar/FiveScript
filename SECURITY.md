# FiveScript Security Audit Checklist

This document covers the security model of FiveScript and the measures in place to protect servers from malicious or careless `.fss` scripts.

---

## 1 — No Arbitrary Code Execution (loadstring prevention)

**Status: ✅ Implemented by design**

FiveScript never evaluates user-provided content as Lua code. The execution pipeline is:

```
.fss source  →  Lexer (token stream)  →  Parser (typed AST)  →  Executor (native calls only)
```

The executor only calls a known, fixed set of FiveM natives. There is no `loadstring`, `load`, `dofile`, or `pcall` of user-supplied strings anywhere in the interpreter.

**Audit check**: Grep the codebase for `loadstring` and `load(` — neither should appear in any execution path that touches user `.fss` content.

---

## 2 — Rate Limiting on `/command` Triggers

**Status: ✅ Implemented**

Each `/command` trigger enforces a per-player cooldown (default: 1 second). Rapid repeated invocations are silently dropped.

- Configured via `CMD_COOLDOWN` constant in `executor.lua`.
- The cooldown table is keyed by `"cmdName:sourceId"` so different commands have independent limits.
- The server console (source = 0) is never rate-limited.

**To change the cooldown**: edit `CMD_COOLDOWN` in `fivescript/server/executor.lua`.

---

## 3 — Permission Gates (`require permission "ace"`)

**Status: ✅ Implemented**

Any body can gate itself with:

```
require permission "group.admin"
```

This calls `IsPlayerAceAllowed(source, ace)` server-side. If the check fails:
- A console warning is printed with the player's name and the required ace.
- Execution of the entire body is silently aborted.
- The player receives no notification (to avoid leaking permission names).

**Recommended pattern for sensitive commands:**
```
on player command "ban":
    require permission "group.admin"
    # ... rest of admin logic
```

---

## 4 — Trigger-Local vs Global Variable Scoping

**Status: ✅ Implemented**

Variables set with `set {var} to ...` are **trigger-local** — they are reset to nil at the start of every trigger invocation. No state leaks between different players' trigger executions.

Variables set with `set global {var} to ...` are **explicitly global** — shared across all triggers and all players. Use with care.

**Audit check**: Global variables hold server-wide state. Avoid storing sensitive per-player data in globals.

---

## 5 — Max Execution Steps Guard (infinite loop prevention)

**Status: ✅ Implemented**

Every trigger body invocation has a step counter (`ctx._steps`). After `MAX_STEPS` (default: 10,000) individual action steps, execution is halted with an error.

This prevents pathological scripts like:
```
repeat 999999 times:
    repeat 999999 times:
        notify player "spam"
```

**To change the limit**: edit `MAX_STEPS` in `fivescript/server/executor.lua`.

**Note**: The `wait N seconds` action counts as one step but yields the thread via `Citizen.Wait`, so a timed loop (`every 30 seconds:`) does not accumulate steps between invocations.

---

## 6 — Server-Side Action Guard

**Status: ✅ Implemented**

If a player-requiring action (e.g. `notify player`, `spawn vehicle`) fires in a context with no player (e.g. `on resource start:` body or a timer body that doesn't run `for each player:`), the executor prints a warning and skips the action rather than crashing.

Actions that are always safe without a player (`set_var`, `wait`, `fire_event`, `db_store`, `db_load`, `set_global_var`) are in the `GLOBAL_SAFE_ACTIONS` whitelist.

---

## 7 — Sandboxed Variable Names

**Status: ✅ Implemented**

Variable names passed to `set {var}` are plain strings used as Lua table keys. They never touch Lua's `_G` or any metatables. Injection via crafted variable names (e.g. `__index`) cannot escape the `ctx.vars` table.

---

## 8 — Repeat Loop Safety Cap

**Status: ✅ Implemented**

`repeat N times:` loops are capped at `MAX_REPEAT` (default: 1,000) iterations, regardless of the value of `N`. A script that says `repeat 999999 times:` will only execute 1,000 times.

---

## 9 — FiveM Native Restriction

**Status: ✅ Implemented by design**

The executor never exposes raw Lua APIs to `.fss` scripts. Every action maps to a specific, reviewed set of FiveM natives. There is no way for a `.fss` script to:
- Access the file system
- Make HTTP requests
- Execute arbitrary Lua
- Access other resources' globals
- Call unlisted FiveM natives

---

## 10 — Database Key Namespacing (Recommendation)

**Status: ⚠️ User responsibility**

The `store {var} in database` / `load {var} from database` actions use the raw variable name as the database key. This means two resources using the same variable name will share the same database row.

**Recommendation**: Use a resource-specific prefix:
```
set {my_resource:kills} to {kills}
store {my_resource:kills} in database
```

---

## Known Limitations / Not Yet Addressed

| Item | Status |
|------|--------|
| Per-player global variable isolation | Not implemented — globals are truly server-wide |
| IP-based rate limiting (bypassing server IDs) | Not implemented |
| Database injection via variable values | oxmysql uses parameterised queries; safe |
| Timer trigger DoS (too many `every 0.5 seconds:`) | Minimum interval enforced at 500ms |
| Cross-resource variable namespace collision | User responsibility (see §10) |

---

## Reporting Security Issues

Open a GitHub issue marked `[SECURITY]` or email the maintainer directly. Do not post exploit details publicly.
