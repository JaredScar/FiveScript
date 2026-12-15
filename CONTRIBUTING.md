# Contributing to FiveScript

## Adding an action keyword

An action is a sentence the parser recognises and the executor runs. Touch three places, in this order.

### 1. Lexer keyword

If the sentence uses a new word, add it to `KEYWORDS_SET` in `fivescript/server/lexer.lua`. Existing words such as `player` and `to` are already keywords.

Also add the word to the keyword list in `web-linter/validate.js` so the browser linter matches the server.

### 2. Parser

In `parseAction` inside `fivescript/server/parser.lua`, match the token pattern and return an action node:

```lua
if isKw(1, "heal") and isKw(2, "player") then
    return { type = "action", action = "heal_player" }
end
```

Use `parseExpr` when the sentence takes a value (`"message"`, `{var}`, `player name`, or a `+` chain). Put the line number on the node only if you build it yourself; `parseBody` sets `action.line`.

Mirror the same pattern in `web-linter/validate.js` so paste-and-check agrees with the server.

### 3. Executor

In `executeBody` in `fivescript/server/executor.lua`, handle `node.action`.

- Player natives go through `TriggerClientEvent("fivescript:...")`.
- Add the client handler in `fivescript/client/main.lua`.
- Server natives (`DropPlayer`, chat to one player, framework exports) stay on the server.
- If the action is safe with no player (a global variable, a custom event), do not require `ctx.source`.
- If it needs a player, follow the existing `kick_player` check and print a line that includes the `.fss` action name when `ctx.source` is missing.

Do not pass `.fss` text to `load`, `loadstring`, or `assert(load(...))`.

### 4. Tests and docs

- Add a lexer or parser assertion in `tests/unit.lua` for the new sentence.
- Add an executor assertion if the action has a runtime result (a client event, a drop, a global).
- Document the sentence in `SYNTAX.md`, in `docs/assets/reference.js` (so the documentation site picks it up), and, if it is easy to misuse, in `FAQ.md`.
- Add a VS Code snippet in `vscode-fivescript/snippets/fivescript.json`.

Run the tests from the repository root:

```
cd tests
npm install
npm test
```

## Adding a trigger

1. Teach `parseTriggerHeader` or `parseEveryHeader` the new first line.
2. Register it in `FiveScript_Executor.register`.
3. Keep the handler handle from `AddEventHandler` and pass it to `trackHandler(resourceName, handle)` so `unregister` removes it when that resource stops.
4. Run the body with `runBody`, which starts a thread so `wait` can yield.
5. Cover it in `tests/unit.lua`.

## Pull requests

- Keep `.fss` examples valid. `npm test` parses every `.fss` file in the repository.
- Error text should name the `.fss` file and line, not a generated Lua chunk.
- Do not commit `tests/node_modules/` or `bans.json`.
