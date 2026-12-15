# cfx.re release thread

Paste the title and the body below into the FiveM releases section. This file is only the draft. It is not submitted from the repository. The logo at the top of the body loads from GitHub, so it appears after `fivescript-logo.png` is on `main`.

---

**Title:** [Release] FiveScript — write FiveM scripts in plain English

**Body:**

![FiveScript](https://raw.githubusercontent.com/JaredScar/FiveScript/main/fivescript-logo.png)

FiveScript is an interpreter for FiveM. You write `.fss` files in short English sentences, and the resource calls the matching natives when the script runs. There is no Lua to write and no generated file to edit.

```
on player command "heal":
    set player health to 200
    notify player "You have been healed, {player name}!"

on player join:
    notify player "Welcome, {player name}."
```

A script resource is a normal resource with `dependency 'fivescript'` and a `fivescript_files { }` list. When that resource starts, FiveScript loads the files and registers the commands and events. Restart the resource after you edit a script. You do not need to restart the server.

## What 1.0.0 includes

- Commands, join, leave, death, respawn, timers, and custom events
- Vehicles, teleport, weapons, health, armor, freeze, weather, time, chat, and notifications
- `if` / `else if` / `else`, variables, string joining, and loops
- Ace permission checks, a command cooldown, kick, and ban
- Optional ESX and QBCore hooks for job and money
- Optional oxmysql storage
- Ready-to-copy example packs, a syntax reference, and an offline web linter

## Install

1. Copy the `fivescript` folder into `resources`.
2. In `server.cfg`, add `ensure fivescript` before any resource that uses it.
3. Copy one folder from `examples/` (start with `bare-minimum`) into `resources`, and `ensure` it after `fivescript`.
4. Start the server.

`example_resource` is a larger showcase if you want welcome messages, cars, teleports, and staff tools in one place.

## Requirements

- A current recommended FXServer artifact
- Lua 5.4 (`lua54 'yes'` is already set in the manifest)
- `baseevents`, if you use death or respawn
- oxmysql, only if you use `store` or `load`

ESX and QBCore are optional. Scripts that do not set a job or read money do not need them.

## Links

- Source and downloads: https://github.com/JaredScar/FiveScript
- Documentation: https://jaredscar.github.io/FiveScript/

License: MIT.
