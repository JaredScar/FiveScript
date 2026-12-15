<p align="center">
  <img src="fivescript-logo.png" alt="FiveScript" width="420">
</p>

# FiveScript

**A Skript-like scripting language for FiveM.**  
Write readable `.fss` files in plain English — no Lua required.

```fss
on player command "heal":
    set player health to 200
    notify player "You have been healed, {player name}!"

on player join:
    notify player "Welcome to the server!"
    send chat "{player name} joined. (ID: {player id})"
```

---

## How It Works

1. The `fivescript` resource runs on your server as a standard FiveM resource.
2. You create a *user resource* that lists `.fss` script files in its `fxmanifest.lua`.
3. When your user resource starts, FiveScript automatically loads, parses, and registers every `.fss` file.
4. FiveScript translates each action into the correct FiveM Lua native at runtime — no compilation step.

```
fivescript/           ← interpreter (install once)
example_resource/     ← full script showcase
examples/             ← smaller ready-to-copy packs (bare-minimum, community-starter, …)
```

---

## Quick Install

1. Copy the `fivescript/` folder into your server's `resources/` directory.
2. Add `ensure fivescript` to your `server.cfg` **before** any resource that uses it.
3. Copy `example_resource/` (or create your own) into `resources/`.
4. Add `ensure example_resource` to `server.cfg`.
5. Start / restart the server.

---

## Example resources

| Folder | Use case |
|--------|----------|
| **`example_resource/`** | Full demo: welcome, cars, admin, teleports, rules, broadcasts, staff tools, loadouts, Phase 6 samples. Trim `fivescript_files` in `fxmanifest.lua` to what you need. |
| **`examples/bare-minimum/`** | One file: resource start + join + `/hello` — start here when writing your own. |
| **`examples/community-starter/`** | Public server base: rules, help, map hubs, gentle timed tips, `/ping` `/id` `/die` `/maxhp`. |
| **`examples/vehicles-starter/`** | Freeroam-style: `/car`, `/dv`, one safe teleport. |
| **`examples/admin-toolkit/`** | Staff-only helpers (`require permission "group.admin"`): heal-all, announce, weather, time, weapon loadouts. |

Copy any folder into `resources/`, add `ensure <folder_name>` after `ensure fivescript`, restart.

---

## Creating Your Own Resource

**`resources/my_scripts/fxmanifest.lua`**
```lua
fx_version 'cerulean'
game 'gta5'

name 'My FiveScript Scripts'
dependency 'fivescript'

fivescript_files {
    'scripts/my_script.fss',
}
```

**`resources/my_scripts/scripts/my_script.fss`**
```fss
on resource start:
    send chat "My scripts are loaded!"

on player command "hello":
    notify player "Hello, {player name}!"
```

---

## Supported Syntax (MVP)

| Category | Examples |
|----------|---------|
| **Triggers** | `on resource start`, `on player command "x"`, `on player join/leave/death/respawn` |
| **Vehicles** | `spawn vehicle "adder" at player position`, `delete nearest vehicle` |
| **Player** | `notify player "msg"`, `send chat "msg"`, `teleport player to X, Y, Z` |
| **Stats** | `set player health to 200`, `set player armor to 100` |
| **Movement** | `freeze player`, `unfreeze player` |
| **Weapons** | `give weapon "WEAPON_PISTOL" to player`, `remove all weapons from player` |
| **Variables** | `set {x} to 5`, `add 1 to {x}`, `subtract 2 from {x}` |
| **Conditions** | `if {x} is 5: ... else: ... end` |
| **Readable values** | `player name`, `player id`, `player ping` |
| **Interpolation** | `"Hello {player name}, ID {player id}"` |

The language reference is a documentation site in the same shape as the Skript docs: a category menu, a sidebar of syntax names, search, and a card for each event, effect, expression, condition, section, and type.

- Browse it locally by opening [docs/index.html](docs/index.html). Search accepts `t:effect`, `v:1.0+`, and `#notify`. A shared link uses `?search=`.
- After GitHub Pages is enabled, it is published at `https://jaredscar.github.io/FiveScript/`.

See [SYNTAX.md](SYNTAX.md) for the same syntax in one Markdown file.  
See [GETTING_STARTED.md](GETTING_STARTED.md) for a step-by-step tutorial.  
See [FAQ.md](FAQ.md) for common console errors.  
See [CONTRIBUTING.md](CONTRIBUTING.md) to add a keyword.

---

## Documentation site

The site lives in `docs/`. GitHub Actions deploys that folder when a change on `main` touches it.

One-time setup in the GitHub repository:

1. Open **Settings → Pages**.
2. Set **Source** to **GitHub Actions**.

The next push to `main` that changes `docs/` publishes the site. You can also run the **Deploy documentation** workflow by hand.

## Tests

The Lua lexer, parser, and executor are tested without a FiveM server:

```
cd tests
npm install
npm test
```

## Server Commands

Run these from the server console:

| Command | Description |
|---------|-------------|
| `fivescript:validate` | Re-parse all loaded `.fss` files and report errors |
| `fivescript:reload [resource]` | Reload scripts for a specific resource (or all if omitted) |

---

## Project Structure

```
FiveScript/
├── fivescript/                  Core interpreter resource
│   ├── fxmanifest.lua
│   ├── server/
│   │   ├── lexer.lua            Tokeniser (.fss → line/token stream)
│   │   ├── parser.lua           Recursive-descent parser (tokens → AST)
│   │   ├── executor.lua         AST executor + FiveM native bridge
│   │   └── main.lua             Resource watcher & console commands
│   └── client/
│       └── main.lua             Client-side native handlers
├── example_resource/            Full showcase (many .fss files — trim in fxmanifest)
├── examples/                    Small copy-paste packs (bare-minimum, community-starter, …)
├── docs/                        Language reference site (GitHub Pages)
├── web-linter/                  Offline browser validator (index.html)
├── vscode-fivescript/           VS Code extension for .fss
├── SYNTAX.md                    Full syntax reference
├── GETTING_STARTED.md           Step-by-step tutorial
└── PLAN.md                      Development roadmap
```

---

## Roadmap

- **v1.0** — MVP: commands, vehicle, player stats, conditions, variables ✓
- **v2.0** — Loops, timers, more player events, comparison operators
- **v3.0** — Database hooks (oxmysql), framework hooks (ESX / QBCore), custom events
- **v4.0** — VS Code extension (syntax highlighting, autocomplete, error squiggles)

---

## License

[MIT](LICENSE) — free to use, modify, and distribute.
