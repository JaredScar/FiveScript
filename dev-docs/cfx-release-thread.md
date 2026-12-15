# cfx.re release thread (draft)

Post this in the FiveM releases section when you publish. The thread is not submitted from this repository.

---

**Title:** FiveScript — write FiveM scripts in plain English (.fss)

**Body:**

FiveScript is a small interpreter resource. You write `.fss` text files. The resource turns them into FiveM natives at runtime. There is no Lua to compile and no generated script to debug.

```
on player command "heal":
    set player health to 200
    notify player "You have been healed, " + player name + "!"
```

A user resource only needs `dependency 'fivescript'` and a `fivescript_files { }` list.

Included in 1.0.0:

- Commands, join / leave / death / respawn, timers, and custom events
- Vehicles, teleports, weapons, weather, time, chat, and notifications
- `if` / `else if` / `else`, variables, and loops
- Admin ace checks, command cooldown, kick, and ban
- Optional ESX / QBCore job and money hooks, and optional oxmysql storage
- Example packs, a syntax reference, and an offline web linter

Requirements: a current recommended FXServer artifact, Lua 5.4 (`lua54 'yes'` is set). `baseevents` is needed for death and respawn. oxmysql is needed only for database actions.

License: MIT.

Source: https://github.com/JaredScar/FiveScript

Install: copy `fivescript` into `resources`, add `ensure fivescript` above your script resources, and copy one folder from `examples/`.
