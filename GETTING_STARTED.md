# Getting Started with FiveScript

No coding background required. Follow these steps and you will have your first script running in under 10 minutes.

---

## Step 1 — Install the FiveScript Interpreter

1. Download or copy the `fivescript/` folder from this repository.
2. Place it inside your server's `resources/` folder.

```
server/
  resources/
    fivescript/          ← put it here
      fxmanifest.lua
      server/
      client/
```

3. Open your `server.cfg` and add this line near the top, **before** any resource that uses FiveScript:

```
ensure fivescript
```

---

## Step 2 — Create Your Resource

Create a new folder inside `resources/`. Call it anything you like, e.g. `my_scripts`.

Inside it, create two things:

### `fxmanifest.lua`
This file tells FiveM (and FiveScript) what your resource is.

```lua
fx_version 'cerulean'
game 'gta5'

name        'My Scripts'
description 'My first FiveScript resource'
version     '1.0.0'

dependency 'fivescript'

fivescript_files {
    'scripts/my_first_script.fss',
}
```

### `scripts/my_first_script.fss`
Create the `scripts/` folder and add this file:

```
on resource start:
    send chat "FiveScript is working!"

on player command "hello":
    notify player "Hello, {player name}!"
```

Your folder should now look like this:
```
resources/
  my_scripts/
    fxmanifest.lua
    scripts/
      my_first_script.fss
```

---

## Step 3 — Add to `server.cfg`

Open `server.cfg` and add your resource **after** `ensure fivescript`:

```
ensure fivescript
ensure my_scripts
```

---

## Step 4 — Start the Server

Start (or restart) your FiveM server. In the console you should see:

```
[FiveScript] Interpreter v1.0.0 started.
[FiveScript] Loading from 'my_scripts' (1 file(s))…
[FiveScript]   /hello registered
[FiveScript]   Loaded my_scripts/scripts/my_first_script.fss (2 trigger(s))
[FiveScript] Initial scan complete.
```

Join the server. You should see `"FiveScript is working!"` in chat.  
Type `/hello` — you should see `"Hello, [YourName]!"` on screen.

---

## Step 5 — Write More Scripts

Add as many `.fss` files as you like and list them in `fivescript_files { }`.

### Common Patterns

**Welcome message when players connect:**
```
on player join:
    notify player "Welcome, {player name}! You are ID #{player id}."
    send chat "{player name} joined the server."
```

**Spawn a car:**
```
on player command "car":
    spawn vehicle "{arg1}" at player position
    notify player "Spawned {arg1}!"
```

**Heal command:**
```
on player command "heal":
    set player health to 200
    notify player "Healed!"
```

**Conditional logic:**
```
on player command "check":
    set {score} to 50

    if {score} is 50:
        notify player "Score is fifty!"
    else:
        notify player "Score is something else."
    end
```

**Kill counter:**
```
on player death:
    add 1 to {deaths}
    notify player "Deaths: {deaths}"
```

---

## Reloading Scripts

After editing a `.fss` file you can **restart just your resource** without restarting the whole server:

```
restart my_scripts
```

Or use the FiveScript reload command from the console:

```
fivescript:reload my_scripts
```

---

## Checking for Errors

Run this from the **server console** to re-parse every loaded script and report problems:

```
fivescript:validate
```

---

## Common Mistakes

| Problem | Fix |
|---------|-----|
| Commands not working | Make sure `dependency 'fivescript'` is in your `fxmanifest.lua` |
| Script silently does nothing | Check the server console for `[FiveScript]` warnings |
| "Could not read file" error | Check the file path in `fivescript_files { }` — it's relative to your resource folder |
| Vehicle doesn't spawn | The model name might be wrong; use the internal model name (e.g. `adder`, not `Bugatti`) |
| Notification doesn't show | Make sure the player is fully spawned before the trigger fires |

---

## Next Steps

- Read the full [SYNTAX.md](SYNTAX.md) reference for every supported keyword.
- Look at the example scripts in `example_resource/scripts/` for more ideas.
- Copy `example_resource/` as a starting point for your own resource.
- Check [PLAN.md](PLAN.md) to see what features are coming in future versions.
