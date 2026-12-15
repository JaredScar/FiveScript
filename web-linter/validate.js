/**
 * FiveScript web validator — browser port of server lexer + parser.
 * Validates pasted .fss source and returns line-numbered diagnostics.
 * Keep in sync with fivescript/server/lexer.lua and parser.lua.
 */
(function (global) {
  "use strict";

  const KEYWORDS = new Set([
    "on", "player", "command", "resource", "start", "join", "death", "leave", "respawn",
    "repeat", "times", "each", "every", "seconds", "minutes",
    "fire", "custom", "event",
    "spawn", "vehicle", "delete", "nearest", "teleport", "to", "at", "position",
    "notify", "send", "chat", "set", "health", "armor", "freeze", "unfreeze",
    "name", "id", "ping", "money", "bank", "job",
    "give", "weapon", "remove", "all", "weapons",
    "weather", "time",
    "if", "else", "end",
    "add", "subtract", "from", "is", "not", "and", "or", "global",
    "wait",
    "store", "load", "database",
    "require", "permission",
    "kick", "ban",
    "true", "false",
    "in",
  ]);

  function trim(s) {
    return s.replace(/^\s+/, "").replace(/\s+$/, "");
  }

  function measureIndent(line) {
    let n = 0;
    for (let i = 0; i < line.length; i++) {
      const ch = line[i];
      if (ch === " ") n += 1;
      else if (ch === "\t") n += 4;
      else break;
    }
    return n;
  }

  function tokenizeLine(line, lineNum, diagnostics) {
    const tokens = [];
    let i = 0;
    const len = line.length;

    while (i < len) {
      const ch = line[i];

      if (ch === " " || ch === "\t") {
        i++;
        continue;
      }
      if (ch === "#") break;
      if (ch === "-" && line[i + 1] === "-") break;

      if (ch === '"') {
        let j = i + 1;
        let escaped = false;
        let closed = false;
        while (j < len) {
          const c = line[j];
          if (escaped) escaped = false;
          else if (c === "\\") escaped = true;
          else if (c === '"') {
            closed = true;
            break;
          }
          j++;
        }
        if (!closed) {
          diagnostics.push({
            line: lineNum,
            severity: "error",
            message: 'Unclosed string literal — missing closing "',
          });
          break;
        }
        tokens.push({ type: "STRING", value: line.slice(i + 1, j), line: lineNum });
        i = j + 1;
        continue;
      }

      if (ch === "{") {
        const close = line.indexOf("}", i + 1);
        if (close < 0) {
          diagnostics.push({
            line: lineNum,
            severity: "error",
            message: "Unclosed variable reference — missing }",
          });
          break;
        }
        tokens.push({ type: "VAR", value: trim(line.slice(i + 1, close)), line: lineNum });
        i = close + 1;
        continue;
      }

      if (ch === ":") {
        tokens.push({ type: "COLON", value: ":", line: lineNum });
        i++;
        continue;
      }
      if (ch === ",") {
        tokens.push({ type: "COMMA", value: ",", line: lineNum });
        i++;
        continue;
      }
      if (ch === "+") {
        tokens.push({ type: "PLUS", value: "+", line: lineNum });
        i++;
        continue;
      }

      if (/\d/.test(ch)) {
        let j = i + 1;
        while (j < len && (/\d/.test(line[j]) || line[j] === ".")) j++;
        tokens.push({ type: "NUMBER", value: parseFloat(line.slice(i, j)), line: lineNum });
        i = j;
        continue;
      }

      if (ch === "-" && /\d/.test(line[i + 1] || "")) {
        let j = i + 1;
        while (j < len && (/\d/.test(line[j]) || line[j] === ".")) j++;
        tokens.push({ type: "NUMBER", value: parseFloat(line.slice(i, j)), line: lineNum });
        i = j;
        continue;
      }

      if (ch === ">" || ch === "<") {
        if (line[i + 1] === "=") {
          tokens.push({ type: "CMP", value: ch + "=", line: lineNum });
          i += 2;
        } else {
          tokens.push({ type: "CMP", value: ch, line: lineNum });
          i++;
        }
        continue;
      }

      if (/[a-zA-Z_]/.test(ch)) {
        let j = i;
        while (j < len && /[\w]/.test(line[j])) j++;
        const word = line.slice(i, j).toLowerCase();
        tokens.push({
          type: KEYWORDS.has(word) ? "KEYWORD" : "WORD",
          value: word,
          line: lineNum,
        });
        i = j;
        continue;
      }

      i++;
    }
    return tokens;
  }

  function tokenize(source, diagnostics) {
    const lines = [];
    const rawLines = source.replace(/\r\n/g, "\n").split("\n");
    let lineNum = 0;

    for (const rawLine of rawLines) {
      lineNum++;
      const stripped = trim(rawLine);
      const isBlank =
        stripped === "" ||
        stripped[0] === "#" ||
        stripped.slice(0, 2) === "--";

      if (!isBlank) {
        const indent = measureIndent(rawLine);
        const tokens = tokenizeLine(stripped, lineNum, diagnostics);
        if (tokens.length > 0) {
          lines.push({ indent, tokens, lineNum });
        }
      }
    }
    return lines;
  }

  // ─── Parser (0-based token index) ───────────────────────────────────────

  function parsePrimary(tokens, idx) {
    const t = tokens[idx];
    if (!t) return [null, idx];

    if (t.type === "NUMBER") return [{ type: "number", value: t.value }, idx + 1];
    if (t.type === "STRING") return [{ type: "string", value: t.value }, idx + 1];
    if (t.type === "VAR") return [{ type: "var", name: t.value }, idx + 1];

    if (t.type === "KEYWORD") {
      if (t.value === "true") return [{ type: "bool", value: true }, idx + 1];
      if (t.value === "false") return [{ type: "bool", value: false }, idx + 1];
      if (t.value === "player") {
        const n = tokens[idx + 1];
        if (n && n.type === "KEYWORD") {
          const prop = n.value;
          if (["name", "id", "ping", "money", "bank"].includes(prop)) {
            return [{ type: "player_prop", prop }, idx + 2];
          }
        }
      }
    }
    return [null, idx];
  }

  function parseExpr(tokens, idx) {
    let [left, ni] = parsePrimary(tokens, idx);
    if (!left) return [null, idx];

    while (tokens[ni] && tokens[ni].type === "PLUS") {
      const [right, nj] = parsePrimary(tokens, ni + 1);
      if (!right) break;
      if (left.type === "concat") left.parts.push(right);
      else left = { type: "concat", parts: [left, right] };
      ni = nj;
    }
    return [left, ni];
  }

  function parseCondExpr(tokens, startIdx) {
    const condTokens = [];
    for (let j = startIdx; j < tokens.length; j++) {
      if (tokens[j].type !== "COLON") condTokens.push(tokens[j]);
    }
    if (condTokens.length === 0) return { type: "literal_true" };

    let [left, ni] = parseExpr(condTokens, 0);
    if (!left) return { type: "raw", tokens: condTokens };

    const t = condTokens[ni];
    if (!t) return { type: "unary", expr: left };

    if (t.type === "KEYWORD" && t.value === "is") {
      const nxt = condTokens[ni + 1];
      if (nxt && nxt.type === "KEYWORD" && nxt.value === "not") {
        const [right] = parseExpr(condTokens, ni + 2);
        return { type: "binary", op: "!=", left, right };
      }
      const [right] = parseExpr(condTokens, ni + 1);
      return { type: "binary", op: "==", left, right };
    }
    if (t.type === "CMP") {
      const [right] = parseExpr(condTokens, ni + 1);
      return { type: "binary", op: t.value, left, right };
    }
    return { type: "unary", expr: left };
  }

  function isKw(tokens, i, val) {
    return tokens[i] && tokens[i].value === val;
  }
  function isType(tokens, i, tp) {
    return tokens[i] && tokens[i].type === tp;
  }

  function parseAction(tokens, lineNum, filename, diagnostics) {
    if (tokens.length === 0) return null;

    if (isKw(tokens, 0, "spawn") && isKw(tokens, 1, "vehicle") && isType(tokens, 2, "STRING"))
      return { type: "action", action: "spawn_vehicle" };
    if (isKw(tokens, 0, "delete") && isKw(tokens, 1, "nearest") && isKw(tokens, 2, "vehicle"))
      return { type: "action", action: "delete_nearest_vehicle" };

    if (isKw(tokens, 0, "teleport") && isKw(tokens, 1, "player") && isKw(tokens, 2, "to")) {
      const nums = [];
      for (let i = 3; i < tokens.length; i++) {
        if (tokens[i].type === "NUMBER") nums.push(tokens[i].value);
      }
      if (nums.length >= 3) return { type: "action", action: "teleport_player" };
      return null;
    }

    if (isKw(tokens, 0, "notify") && isKw(tokens, 1, "player")) {
      const [expr] = parseExpr(tokens, 2);
      return { type: "action", action: "notify_player", message: expr };
    }
    if (isKw(tokens, 0, "send") && isKw(tokens, 1, "chat")) {
      const [expr] = parseExpr(tokens, 2);
      return { type: "action", action: "send_chat", message: expr };
    }

    if (
      isKw(tokens, 0, "set") &&
      isKw(tokens, 1, "player") &&
      isKw(tokens, 2, "health") &&
      isKw(tokens, 3, "to")
    ) {
      const [expr] = parseExpr(tokens, 4);
      return expr ? { type: "action", action: "set_health" } : null;
    }
    if (
      isKw(tokens, 0, "set") &&
      isKw(tokens, 1, "player") &&
      isKw(tokens, 2, "armor") &&
      isKw(tokens, 3, "to")
    ) {
      const [expr] = parseExpr(tokens, 4);
      return expr ? { type: "action", action: "set_armor" } : null;
    }
    if (
      isKw(tokens, 0, "set") &&
      isKw(tokens, 1, "player") &&
      isKw(tokens, 2, "job") &&
      isKw(tokens, 3, "to")
    ) {
      const [expr] = parseExpr(tokens, 4);
      return expr ? { type: "action", action: "set_job" } : null;
    }
    if (isKw(tokens, 0, "set") && isKw(tokens, 1, "weather") && isKw(tokens, 2, "to")) {
      const [expr] = parseExpr(tokens, 3);
      return expr ? { type: "action", action: "set_weather" } : null;
    }
    if (
      isKw(tokens, 0, "set") &&
      isKw(tokens, 1, "time") &&
      isKw(tokens, 2, "to") &&
      isType(tokens, 3, "NUMBER")
    ) {
      return { type: "action", action: "set_time" };
    }

    if (isKw(tokens, 0, "freeze") && isKw(tokens, 1, "player"))
      return { type: "action", action: "freeze_player" };
    if (isKw(tokens, 0, "unfreeze") && isKw(tokens, 1, "player"))
      return { type: "action", action: "freeze_player" };

    if (
      isKw(tokens, 0, "set") &&
      isKw(tokens, 1, "global") &&
      isType(tokens, 2, "VAR") &&
      isKw(tokens, 3, "to")
    ) {
      const [expr] = parseExpr(tokens, 4);
      return expr ? { type: "action", action: "set_global_var" } : null;
    }
    if (isKw(tokens, 0, "set") && isType(tokens, 1, "VAR") && isKw(tokens, 2, "to")) {
      const [expr] = parseExpr(tokens, 3);
      return expr ? { type: "action", action: "set_var" } : null;
    }

    if (isKw(tokens, 0, "add")) {
      const [expr, ni] = parseExpr(tokens, 1);
      if (expr && isKw(tokens, ni, "to") && isType(tokens, ni + 1, "VAR"))
        return { type: "action", action: "add_var" };
    }
    if (isKw(tokens, 0, "subtract")) {
      const [expr, ni] = parseExpr(tokens, 1);
      if (expr && isKw(tokens, ni, "from") && isType(tokens, ni + 1, "VAR"))
        return { type: "action", action: "sub_var" };
    }

    if (isKw(tokens, 0, "give") && isKw(tokens, 1, "weapon") && isType(tokens, 2, "STRING"))
      return { type: "action", action: "give_weapon" };
    if (isKw(tokens, 0, "remove") && isKw(tokens, 1, "all") && isKw(tokens, 2, "weapons"))
      return { type: "action", action: "remove_weapons" };

    if (
      isKw(tokens, 0, "fire") &&
      isKw(tokens, 1, "custom") &&
      isKw(tokens, 2, "event") &&
      isType(tokens, 3, "STRING")
    )
      return { type: "action", action: "fire_event" };

    if (isKw(tokens, 0, "wait") && isType(tokens, 1, "NUMBER"))
      return { type: "action", action: "wait" };

    if (
      isKw(tokens, 0, "store") &&
      isType(tokens, 1, "VAR") &&
      isKw(tokens, 2, "in") &&
      isKw(tokens, 3, "database")
    )
      return { type: "action", action: "db_store" };
    if (
      isKw(tokens, 0, "load") &&
      isType(tokens, 1, "VAR") &&
      isKw(tokens, 2, "from") &&
      isKw(tokens, 3, "database")
    )
      return { type: "action", action: "db_load" };

    if (
      isKw(tokens, 0, "require") &&
      isKw(tokens, 1, "permission") &&
      isType(tokens, 2, "STRING")
    )
      return { type: "action", action: "require_permission" };

    if (isKw(tokens, 0, "kick") && isKw(tokens, 1, "player"))
      return { type: "action", action: "kick_player" };
    if (isKw(tokens, 0, "ban") && isKw(tokens, 1, "player"))
      return { type: "action", action: "ban_player" };

    return null;
  }

  function parseTriggerHeader(tokens) {
    if (tokens.length < 2) return null;
    if (!isKw(tokens, 0, "on")) return null;

    if (isKw(tokens, 1, "resource") && isKw(tokens, 2, "start"))
      return { kind: "resource_start" };
    if (isKw(tokens, 1, "custom") && isKw(tokens, 2, "event") && isType(tokens, 3, "STRING"))
      return { kind: "custom_event", name: tokens[3].value };

    if (isKw(tokens, 1, "player")) {
      if (isKw(tokens, 2, "command") && isType(tokens, 3, "STRING"))
        return { kind: "command", name: tokens[3].value };
      if (isKw(tokens, 2, "join")) return { kind: "player_join" };
      if (isKw(tokens, 2, "leave")) return { kind: "player_leave" };
      if (isKw(tokens, 2, "death")) return { kind: "player_death" };
      if (isKw(tokens, 2, "respawn")) return { kind: "player_respawn" };
    }
    return null;
  }

  function parseEveryHeader(tokens) {
    if (!isKw(tokens, 0, "every")) return null;
    if (!isType(tokens, 1, "NUMBER")) return null;
    let unit = "seconds";
    if (tokens[2] && tokens[2].value === "minutes") unit = "minutes";
    return { kind: "timer", interval: tokens[1].value, unit };
  }

  function parseElseChain(lines, pos, ownerIndent, filename, diagnostics) {
    const L = lines[pos - 1];
    if (
      !L ||
      L.indent !== ownerIndent ||
      !L.tokens[0] ||
      L.tokens[0].value !== "else"
    ) {
      return [[], pos];
    }

    const elseLine = L;
    const t2 = elseLine.tokens[1];

    if (t2 && t2.value === "if") {
      parseCondExpr(elseLine.tokens, 2);
      pos++;
      let innerIndent = lines[pos - 1] && lines[pos - 1].indent;
      let ifBody = [];
      if (innerIndent != null && innerIndent > ownerIndent) {
        [ifBody, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
      }
      let chainElse;
      [chainElse, pos] = parseElseChain(lines, pos, ownerIndent, filename, diagnostics);
      return [
        [
          {
            type: "condition",
            body: ifBody,
            else_body: chainElse,
            line: elseLine.lineNum,
          },
        ],
        pos,
      ];
    }

    pos++;
    let innerIndent = lines[pos - 1] && lines[pos - 1].indent;
    let elseBody = [];
    if (innerIndent != null && innerIndent > ownerIndent) {
      [elseBody, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
    }
    return [elseBody, pos];
  }

  function parseBody(lines, pos, bodyIndent, filename, diagnostics) {
    const body = [];

    while (pos <= lines.length) {
      const line = lines[pos - 1];
      const tokens = line.tokens;
      const first = tokens[0];

      if (line.indent < bodyIndent) break;

      if (!first) {
        pos++;
        continue;
      }

      if (first.value === "if") {
        const ifIndent = line.indent;
        parseCondExpr(tokens, 1);
        pos++;

        let innerIndent = lines[pos - 1] && lines[pos - 1].indent;
        let ifBody = [];
        if (innerIndent != null && innerIndent > ifIndent) {
          [ifBody, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
        }

        let elseBody;
        [elseBody, pos] = parseElseChain(lines, pos, ifIndent, filename, diagnostics);

        if (
          lines[pos - 1] &&
          lines[pos - 1].indent === ifIndent &&
          lines[pos - 1].tokens[0] &&
          lines[pos - 1].tokens[0].value === "end"
        ) {
          pos++;
        }

        body.push({
          type: "condition",
          body: ifBody,
          else_body: elseBody,
          line: line.lineNum,
        });
        continue;
      }

      if (first.value === "else" || first.value === "end") break;

      if (first.value === "repeat") {
        const repeatIndent = line.indent;
        parseExpr(tokens, 1);
        pos++;

        let innerIndent = lines[pos - 1] && lines[pos - 1].indent;
        let loopBody = [];
        if (innerIndent != null && innerIndent > repeatIndent) {
          [loopBody, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
        }

        if (
          lines[pos - 1] &&
          lines[pos - 1].indent === repeatIndent &&
          lines[pos - 1].tokens[0] &&
          lines[pos - 1].tokens[0].value === "end"
        ) {
          pos++;
        }

        body.push({ type: "repeat", line: line.lineNum });
        continue;
      }

      if (
        first.value === "for" &&
        tokens[1] &&
        tokens[1].value === "each" &&
        tokens[2] &&
        tokens[2].value === "player"
      ) {
        const forIndent = line.indent;
        pos++;

        let innerIndent = lines[pos - 1] && lines[pos - 1].indent;
        let loopBody = [];
        if (innerIndent != null && innerIndent > forIndent) {
          [loopBody, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
        }

        if (
          lines[pos - 1] &&
          lines[pos - 1].indent === forIndent &&
          lines[pos - 1].tokens[0] &&
          lines[pos - 1].tokens[0].value === "end"
        ) {
          pos++;
        }

        body.push({ type: "foreach_player", line: line.lineNum });
        continue;
      }

      const action = parseAction(tokens, line.lineNum, filename, diagnostics);
      if (action) {
        body.push(action);
      } else {
        const parts = tokens.map((t) => String(t.value));
        diagnostics.push({
          line: line.lineNum,
          severity: "warning",
          message: `[${filename}] Unrecognised statement: ${parts.join(" ")}`,
        });
      }
      pos++;
    }

    return [body, pos];
  }

  function parseDocument(lines, filename, diagnostics) {
    const ast = [];
    let pos = 1;

    while (pos <= lines.length) {
      const line = lines[pos - 1];
      const tokens = line.tokens;
      const first = tokens[0];

      if (!first) {
        pos++;
        continue;
      }

      if (first.value === "on") {
        const trigger = parseTriggerHeader(tokens);
        if (!trigger) {
          const parts = tokens.map((t) => String(t.value));
          diagnostics.push({
            line: line.lineNum,
            severity: "warning",
            message: `[${filename}] Unrecognised trigger: ${parts.join(" ")}`,
          });
          pos++;
        } else {
          trigger.line = line.lineNum;
          pos++;
          const innerIndent = lines[pos - 1] && lines[pos - 1].indent;
          let bd = [];
          if (innerIndent != null && innerIndent > line.indent) {
            [bd, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
            trigger.body = bd;
          } else {
            trigger.body = [];
          }

          if (
            lines[pos - 1] &&
            lines[pos - 1].indent === line.indent &&
            lines[pos - 1].tokens[0] &&
            lines[pos - 1].tokens[0].value === "end"
          ) {
            pos++;
          }
          ast.push(trigger);
        }
        continue;
      }

      if (first.value === "every") {
        const trigger = parseEveryHeader(tokens);
        if (!trigger) {
          pos++;
        } else {
          trigger.line = line.lineNum;
          pos++;
          const innerIndent = lines[pos - 1] && lines[pos - 1].indent;
          let bd = [];
          if (innerIndent != null && innerIndent > line.indent) {
            [bd, pos] = parseBody(lines, pos, innerIndent, filename, diagnostics);
            trigger.body = bd;
          } else {
            trigger.body = [];
          }

          if (
            lines[pos - 1] &&
            lines[pos - 1].indent === line.indent &&
            lines[pos - 1].tokens[0] &&
            lines[pos - 1].tokens[0].value === "end"
          ) {
            pos++;
          }
          ast.push(trigger);
        }
        continue;
      }

      const parts = tokens.map((t) => String(t.value));
      diagnostics.push({
        line: line.lineNum,
        severity: "warning",
        message: `[${filename}] Expected trigger (on … or every …), got: ${parts.join(" ")}`,
      });
      pos++;
    }

    return ast;
  }

  /**
   * @param {string} source
   * @param {string} [filename]
   * @returns {{ ok: boolean, triggerCount: number, diagnostics: Array<{line:number, severity:string, message:string}> }}
   */
  function validate(source, filename) {
    const fname = filename || "paste.fss";
    const diagnostics = [];

    const lines = tokenize(source, diagnostics);
    const ast = parseDocument(lines, fname, diagnostics);

    const errors = diagnostics.filter((d) => d.severity === "error");
    const ok = errors.length === 0;

    diagnostics.sort((a, b) => a.line - b.line || a.message.localeCompare(b.message));

    return {
      ok,
      triggerCount: ast.length,
      diagnostics,
    };
  }

  global.FiveScriptValidate = { validate, tokenize, parseDocument };
})(typeof window !== "undefined" ? window : globalThis);
