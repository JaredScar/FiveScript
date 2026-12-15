# FiveScript Syntax Reference

A complete reference for the `.fss` scripting language.

---

## File Format

FiveScript files use the `.fss` extension. Indentation is **4 spaces** (or 1 tab = 4 spaces).
Comments start with `#` or `--` and run to the end of the line.

```
# This is a comment
-- This is also a comment
```

---

## Triggers

Triggers define *when* a block of actions runs. Every script starts with a trigger.

### `on resource start`
Runs once when the resource (or FiveScript itself) starts.

```
on resource start:
    send chat "Server scripts loaded!"
```

### `on player command "name"`
Runs when a player types `/<name>` in chat.

```
on player command "heal":
    set player health to 200
    notify player "You have been healed!"
```

Command arguments are available as `{arg1}`, `{arg2}`, ..., and `{args}` (all args joined).

```
on player command "car":
    spawn vehicle "{arg1}" at player position
```

### `on player join`
Runs when a player connects to the server.

```
on player join:
    notify player "Welcome, {player name}!"
```

### `on player leave`
Runs when a player disconnects. The disconnect reason is in `{reason}`.

```
on player leave:
    send chat "{player name} has left. Reason: {reason}"
```

### `on player death`
Runs when a player is killed.

```
on player death:
    notify player "You died. Respawning soon..."
```

### `on player respawn`
Runs when a player spawns/respawns.

```
on player respawn:
    set player health to 200
    set player armor to 100
```

---

## Actions

### Vehicle Actions

#### `spawn vehicle "model" at player position`
Spawns a vehicle at the player's current location and puts them in it.

```
spawn vehicle "adder" at player position
spawn vehicle "zentorno" at player position
```

#### `delete nearest vehicle`
Deletes the closest vehicle within 10 metres of the player.

```
delete nearest vehicle
```

---

### Player Actions

#### `notify player "message"`
Shows a notification on-screen to the player.

```
notify player "Hello, {player name}!"
notify player "Your ID is {player id}"
```

#### `send chat "message"`
Sends a chat message visible to the player.

```
send chat "Welcome to the server!"
send chat "Player {player name} joined."
```

#### `teleport player to X, Y, Z`
Teleports the player to the given world coordinates.

```
teleport player to 0.0, 0.0, 72.0
teleport player to -1044.0, -2745.0, 21.0
```

#### `set player health to [number]`
Sets the player's health. Range: `0`–`200` (200 = full health).

```
set player health to 200
set player health to 100
```

#### `set player armor to [number]`
Sets the player's armour. Range: `0`–`100`.

```
set player armor to 100
set player armor to 0
```

#### `freeze player`
Prevents the player from moving.

```
freeze player
```

#### `unfreeze player`
Allows the player to move again.

```
unfreeze player
```

#### `kick player` / `kick player "reason"`
Drops the player **in context** from the server. To kick someone else from an admin command, loop players and compare `player id` to `{arg1}` (see FAQ).

```
kick player "Kicked by staff"
```

#### `ban player` / `ban player "reason"`
Stores that player's identifiers in `fivescript/bans.json`, then drops them. A later connect with the same identifier is rejected.

```
ban player "Banned by staff"
```

---

### Weapon Actions

#### `give weapon "name" to player`
Gives the player a weapon with 250 ammo. Use the internal weapon name.

```
give weapon "WEAPON_PISTOL" to player
give weapon "WEAPON_RPG" to player
give weapon "WEAPON_ASSAULTRIFLE" to player
```

#### `remove all weapons from player`
Strips all weapons from the player.

```
remove all weapons from player
```

---

## Variables

Variables are declared and referenced with curly braces: `{varname}`.

#### `set {var} to value`
Assigns a value (number, string, or expression) to a variable.

```
set {kills} to 0
set {message} to "Hello"
set {name} to player name
```

#### `add X to {var}`
Adds a number to an existing variable.

```
add 1 to {kills}
add 50 to {score}
```

#### `subtract X from {var}`
Subtracts a number from an existing variable.

```
subtract 10 from {score}
```

Variables are **trigger-scoped** by default — they reset each time the trigger fires.

---

## Conditions

#### `if condition:`
Runs the indented block only when the condition is true.

```
if {score} is 100:
    notify player "You reached 100 points!"
```

#### `if ... else:`
Runs the `else` block when the condition is false.

```
if {score} is 0:
    notify player "You have no score yet."
else:
    notify player "Your score is not zero."
```

#### `end` (optional)
Explicitly closes a block. Optional when indentation makes the boundary clear.

```
if {kills} is 10:
    notify player "Ten kills!"
end
```

### Comparison Operators

| Syntax | Meaning |
|--------|---------|
| `{x} is 5` | equals |
| `{x} is not 5` | not equals |
| `{x} > 5` | greater than |
| `{x} < 5` | less than |
| `{x} >= 5` | greater than or equal |
| `{x} <= 5` | less than or equal |

---

## Readable Values

These can be used anywhere an expression is expected.

| Value | Description |
|-------|-------------|
| `player name` | The player's display name |
| `player id` | The player's server ID (number) |
| `player ping` | The player's network ping in ms |

They can also be embedded in strings with `{player name}`, `{player id}`, `{player ping}`.

---

## String Interpolation

Any string can contain `{varname}` or `{player name}` etc. to embed values:

```
notify player "Welcome {player name}, your ID is {player id}."
set {greeting} to "Hello"
send chat "{greeting}, {player name}!"
```

---

## Reserved Keywords

The following words have special meaning and cannot be used as variable names:

`on`, `player`, `command`, `resource`, `start`, `join`, `death`, `leave`, `respawn`,
`spawn`, `vehicle`, `delete`, `nearest`, `teleport`, `to`, `at`, `position`,
`notify`, `send`, `chat`, `set`, `health`, `armor`, `freeze`, `unfreeze`,
`add`, `subtract`, `from`, `if`, `else`, `end`, `is`, `not`, `and`, `or`,
`give`, `weapon`, `remove`, `all`, `weapons`, `name`, `id`, `ping`,
`true`, `false`, `global`, `require`, `permission`, `kick`, `ban`

---

## Complete Example Scripts

### Welcome Script
```
on resource start:
    send chat "=== Welcome to Our Server ==="

on player join:
    notify player "Welcome, {player name}! You are player #{player id}."
    send chat "{player name} joined the server."

on player leave:
    send chat "{player name} left. ({reason})"
```

### Car Spawner
```
on player command "car":
    spawn vehicle "{arg1}" at player position
    notify player "Spawned: {arg1}"

on player command "dv":
    delete nearest vehicle
    notify player "Deleted nearest vehicle."

on player command "tp":
    teleport player to 0.0, 0.0, 72.0
    notify player "Teleported to spawn."
```

### Heal & Armour Commands
```
on player command "heal":
    set player health to 200
    notify player "Health restored!"

on player command "armor":
    set player armor to 100
    notify player "Armour restored!"

on player command "god":
    set player health to 200
    set player armor to 100
    notify player "Full health and armour restored."
```

### Kill Count Tracker
```
on player command "resetkills":
    set {kills} to 0
    notify player "Kill count reset."

on player death:
    add 1 to {kills}
    notify player "You died. Total deaths: {kills}"
```

---

## Quick Reference Card

```
# Triggers
on resource start:
on player command "name":
on player join:
on player leave:
on player death:
on player respawn:

# Actions
spawn vehicle "model" at player position
delete nearest vehicle
teleport player to X, Y, Z
notify player "message"
send chat "message"
set player health to 200
set player armor to 100
freeze player
unfreeze player
give weapon "WEAPON_PISTOL" to player
remove all weapons from player
kick player "reason"
ban player "reason"

# Variables
set {var} to value
add X to {var}
subtract X from {var}

# Conditions
if {var} is value:
    ...
else:
    ...
end

# Readable values: player name, player id, player ping
# String interpolation: "Hello {player name}!"
# Command args: {arg1}, {arg2}, {args}
```
