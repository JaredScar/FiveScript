# FiveScript QA checklist

Automated coverage lives in `tests/` (`npm test` from that folder). It runs the real Lua lexer, parser, and executor, loads two fake resources through `server/main.lua`, and checks that stopping one leaves the other registered.

A live FXServer pass is still required before calling a build production-ready. Use a clean server with only `fivescript`, one example pack, and `baseevents`.

## Boot

- [ ] Server console shows `Interpreter v1.0.0 started.`
- [ ] Starting `examples/bare-minimum` prints a loaded-file line and `/hello registered`.
- [ ] `fivescript:validate` prints `OK` for each file and a zero-error summary.

## Two resources

- [ ] `ensure` `examples/vehicles-starter` and `examples/community-starter` together.
- [ ] `/car adder` and `/rules` both work.
- [ ] `restart vehicles-starter` (use the folder name you ensured). `/car` still works after restart, and `/rules` never stopped working.
- [ ] `stop community-starter`. `/rules` does nothing. `/car` still works.

## Player actions

- [ ] `/hello` shows a notification with the player's name.
- [ ] `/heal` and `/armor` change health and armour.
- [ ] A second `/heal` inside one second is ignored.
- [ ] `/hospital` moves the player.
- [ ] `/car adder` puts the player in the vehicle. `/dv` deletes a nearby vehicle.
- [ ] `/kick <id>` as an admin drops that player. `/ban <id>` drops them, and reconnecting with the same license is rejected.
- [ ] Delete `fivescript/bans.json` (server stopped) to clear a test ban.

## Script errors

- [ ] A bad line prints `[FiveScript] Warning [resource/file.fss:LINE]`.
- [ ] The message does not mention a generated `.lua` script.
