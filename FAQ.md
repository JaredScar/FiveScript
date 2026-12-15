# FiveScript FAQ

## My command does nothing

Check the server console for a line like `[FiveScript]   /heal registered` when the resource starts.

- The resource `fxmanifest.lua` needs `dependency 'fivescript'` and a `fivescript_files { }` list.
- `ensure fivescript` must run **before** your resource in `server.cfg`.
- The file path in `fivescript_files` is relative to the resource folder, not the server root.
- After you edit a `.fss` file, run `restart your_resource` or `fivescript:reload your_resource` from the server console.
- Commands have a one-second cooldown per player. A second press inside that second is ignored.

## The console says "Unrecognised statement" or "Unrecognised trigger"

The warning includes the `.fss` file and line number. Common causes:

- The trigger line does not start with `on` or `every`.
- A command trigger is missing quotes: `on player command "heal":`
- Indentation is smaller than the trigger line, so the action is treated as a new trigger.
- A keyword is misspelled (`armour` is `armor` in `.fss`).

Paste the file into `web-linter/index.html` to see the same warnings without starting the server.

## "Action requires a player but no player is in context"

`on resource start` and `every ...` timers do not have a player. `notify player`, `spawn vehicle`, `kick player`, and similar actions need one.

Wrap them:

```
every 10 minutes:
    for each player:
        notify player "Still here."
    end
```

## A vehicle does not spawn

Use the spawn name, not the display name: `adder`, not `Adder`. The player sees a notification when the model name is unknown.

## `/kick` or `/ban` does not affect another player

`kick player` and `ban player` act on the player **in context**. From an admin command, loop players and compare ids. `{arg1}` arrives as text, and `is` still matches a numeric id:

```
on player command "kick":
    require permission "group.admin"
    for each player:
        if player id is {arg1}:
            kick player "Kicked by staff"
        end
    end
```

Usage: `/kick 12`

Bans are stored in `fivescript/bans.json` inside the FiveScript resource and are checked when that identifier connects again. Stopping FiveScript does not delete the file.

## "Permission denied" and the command stops

`require permission "group.admin"` calls `IsPlayerAceAllowed`. The player needs that ace, for example:

```
add_ace group.admin group.admin allow
add_principal identifier.license:YOUR_LICENSE group.admin
```

Use the same string in `.fss` and in `server.cfg`. A denied check stops the rest of that trigger and prints a console line. The player is not told the ace name.

## Weather or time only changes for one person

`set weather` and `set time` are sent to the player in context. To update everyone:

```
for each player:
    set weather to "clear"
    set time to 12:00
end
```

## `set player job` or `player money` does nothing

Those read ESX (`es_extended`) or QBCore (`qb-core`). If neither resource is started, the console says no compatible framework was found. Job grade is always `0`.

## Database actions fail

`store` and `load` need [oxmysql](https://github.com/overextended/oxmysql) started, and this table:

```sql
CREATE TABLE IF NOT EXISTS `fivescript_data` (
  `key` VARCHAR(191) NOT NULL,
  `value` LONGTEXT NULL,
  PRIMARY KEY (`key`)
);
```

The same script is in `fivescript/sql/fivescript_data.sql`. Keys are the variable name. Two resources that store `{kills}` share one row. Prefix the name: `{my_resource_kills}`.

## `on player death` never runs

Death and respawn listen to `baseevents:onPlayerKilled` and `baseevents:onPlayerSpawned`. The default `baseevents` resource has to be started.

## Timers keep running after I delete the script

Restart the resource that owns the `.fss` file, or stop it. FiveScript stops that resource's timer threads on `onResourceStop`. `fivescript:reload your_resource` loads the file again.

## How do I see parse errors for every script?

From the server console:

```
fivescript:validate
```

Warnings always name the `.fss` file and line. They do not refer to generated Lua, because FiveScript does not generate a Lua file.

## Can a `.fss` file run arbitrary Lua?

No. The interpreter never calls `load` or `loadstring` on script text. A script can only use the actions listed in [SYNTAX.md](SYNTAX.md).
