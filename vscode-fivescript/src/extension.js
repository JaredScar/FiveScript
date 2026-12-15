"use strict";
/**
 * FiveScript VS Code Extension
 * Provides: CompletionItemProvider + DiagnosticCollection for .fss files.
 * All diagnostics are inline (error squiggles in the editor).
 */

const vscode = require("vscode");

// ─── Trigger keyword completions ────────────────────────────────────────────

const TRIGGER_COMPLETIONS = [
    { label: "on resource start:", detail: "Trigger: fires when the resource starts" },
    { label: 'on player command ""', detail: "Trigger: fires when a player uses a command" },
    { label: "on player join:", detail: "Trigger: fires when a player connects" },
    { label: "on player leave:", detail: "Trigger: fires when a player disconnects" },
    { label: "on player death:", detail: "Trigger: fires when a player is killed" },
    { label: "on player respawn:", detail: "Trigger: fires when a player spawns" },
    { label: 'on custom event ""', detail: "Trigger: fires on a named custom event" },
    { label: "every  seconds:", detail: "Trigger: recurring timer in seconds" },
    { label: "every  minutes:", detail: "Trigger: recurring timer in minutes" },
];

const ACTION_COMPLETIONS = [
    { label: 'spawn vehicle "" at player position', detail: "Spawn a vehicle at player position" },
    { label: "delete nearest vehicle", detail: "Delete the nearest vehicle (10m)" },
    { label: "teleport player to 0.0, 0.0, 72.0", detail: "Teleport player to coordinates" },
    { label: 'notify player ""', detail: "Show on-screen notification" },
    { label: 'send chat ""', detail: "Send a chat message" },
    { label: "set player health to 200", detail: "Set player health (0–200)" },
    { label: "set player armor to 100", detail: "Set player armour (0–100)" },
    { label: "freeze player", detail: "Prevent player from moving" },
    { label: "unfreeze player", detail: "Allow player to move again" },
    { label: 'give weapon "WEAPON_PISTOL" to player', detail: "Give a weapon" },
    { label: "remove all weapons from player", detail: "Strip all weapons" },
    { label: "set {var} to 0", detail: "Set a trigger-local variable" },
    { label: "set global {var} to 0", detail: "Set a shared global variable" },
    { label: "add 1 to {var}", detail: "Increment a variable" },
    { label: "subtract 1 from {var}", detail: "Decrement a variable" },
    { label: "wait 3 seconds", detail: "Pause execution for N seconds" },
    { label: 'fire custom event ""', detail: "Fire a named custom event" },
    { label: 'require permission ""', detail: "Halt if player lacks ACE" },
    { label: 'kick player ""', detail: "Kick the player in context" },
    { label: 'ban player ""', detail: "Ban the player in context" },
    { label: "store {var} in database", detail: "Persist variable via oxmysql" },
    { label: "load {var} from database", detail: "Load variable from oxmysql" },
    { label: 'set weather to "clear"', detail: "Set weather type" },
    { label: "set time to 12:00", detail: "Set time of day" },
    { label: 'set player job to ""', detail: "Set job (ESX / QBCore)" },
    { label: "for each player:", detail: "Loop over all connected players" },
    { label: "repeat 5 times:", detail: "Loop N times" },
    { label: "if {var} is value:", detail: "Conditional block" },
    { label: "else:", detail: "Else branch" },
    { label: "else if {var} is value:", detail: "Else-if branch" },
    { label: "end", detail: "Close an if/repeat/for block" },
];

// ─── Diagnostic rules ───────────────────────────────────────────────────────

const TRIGGER_PATTERN  = /^(on\s+.+|every\s+\d+(\.\d+)?\s+(seconds|minutes))\s*:\s*$/i;
const STRING_BALANCED  = /^([^"]*"[^"]*")*[^"]*$/;
const UNCLOSED_STRING  = /"[^"]*$/;
const UNCLOSED_VAR     = /\{[^}]*$/;
const KNOWN_TOP_LEVEL  = /^(on|every|#|--|\s*$)/i;

/** Validate a .fss document and return an array of vscode.Diagnostic. */
function validateDocument(document) {
    const diagnostics = [];
    const text        = document.getText();
    const lines       = text.split(/\r?\n/);

    // Track indent-based block depth for basic mismatch detection.
    let blockStack = [];   // each entry: { keyword, line }

    for (let i = 0; i < lines.length; i++) {
        const raw     = lines[i];
        const trimmed = raw.trimStart();
        const indent  = raw.length - trimmed.length;
        const lineRange = new vscode.Range(i, 0, i, raw.length);

        // Skip blank lines and full-line comments.
        if (trimmed === "" || trimmed.startsWith("#") || trimmed.startsWith("--")) continue;

        // ── Unclosed string literal ─────────────────────────────────────────
        if (UNCLOSED_STRING.test(trimmed)) {
            diagnostics.push(new vscode.Diagnostic(
                lineRange,
                "Unclosed string literal — missing closing \"",
                vscode.DiagnosticSeverity.Error
            ));
        }

        // ── Unclosed variable reference ─────────────────────────────────────
        if (UNCLOSED_VAR.test(trimmed)) {
            diagnostics.push(new vscode.Diagnostic(
                lineRange,
                "Unclosed variable reference — missing closing }",
                vscode.DiagnosticSeverity.Error
            ));
        }

        // ── Trigger / block header missing colon ───────────────────────────
        const isTrigger = /^(on|every)\s/i.test(trimmed);
        if (isTrigger && !trimmed.endsWith(":")) {
            diagnostics.push(new vscode.Diagnostic(
                lineRange,
                "Trigger header should end with ':'",
                vscode.DiagnosticSeverity.Warning
            ));
        }

        // ── Block openers: track for unmatched end detection ───────────────
        if (/^(if|else\s+if|repeat|for\s+each\s+player)\b/.test(trimmed)) {
            blockStack.push({ keyword: trimmed.split(/\s/)[0], lineNum: i, indent });
        }
        if (/^else\b/.test(trimmed) && !(/^else\s+if\b/.test(trimmed))) {
            // plain else — check there's a matching if on the stack
            const matching = blockStack.slice().reverse().find(b => b.keyword === "if" && b.indent === indent);
            if (!matching) {
                diagnostics.push(new vscode.Diagnostic(
                    lineRange,
                    "'else' without a matching 'if' at the same indentation",
                    vscode.DiagnosticSeverity.Error
                ));
            }
        }
        if (/^end\b/.test(trimmed)) {
            const popped = blockStack.pop();
            if (!popped) {
                diagnostics.push(new vscode.Diagnostic(
                    lineRange,
                    "Unexpected 'end' — no open block to close",
                    vscode.DiagnosticSeverity.Warning
                ));
            }
        }

        // ── Top-level statements that aren't triggers ──────────────────────
        if (indent === 0 && !KNOWN_TOP_LEVEL.test(trimmed) && !/^end\b/.test(trimmed)) {
            diagnostics.push(new vscode.Diagnostic(
                lineRange,
                "Top-level statement must be a trigger ('on ...' or 'every ...')",
                vscode.DiagnosticSeverity.Warning
            ));
        }
    }

    return diagnostics;
}

// ─── Extension activation ───────────────────────────────────────────────────

function activate(context) {
    const diagCollection = vscode.languages.createDiagnosticCollection("fivescript");
    context.subscriptions.push(diagCollection);

    /** Run validation and publish diagnostics for a document. */
    function lint(document) {
        if (document.languageId !== "fivescript") return;
        diagCollection.set(document.uri, validateDocument(document));
    }

    // Lint on open and on every change.
    context.subscriptions.push(
        vscode.workspace.onDidOpenTextDocument(lint),
        vscode.workspace.onDidChangeTextDocument(e => lint(e.document)),
        vscode.workspace.onDidCloseTextDocument(doc => diagCollection.delete(doc.uri))
    );

    // Lint all currently open .fss files.
    vscode.workspace.textDocuments.forEach(lint);

    // ── Completion item provider ───────────────────────────────────────────
    const completionProvider = vscode.languages.registerCompletionItemProvider(
        { language: "fivescript" },
        {
            provideCompletionItems(document, position) {
                const lineText = document.lineAt(position).text.trimStart();
                const indent   = document.lineAt(position).text.length - lineText.length;

                const items = [];
                const pool  = indent === 0 ? TRIGGER_COMPLETIONS : ACTION_COMPLETIONS;

                for (const entry of pool) {
                    const item = new vscode.CompletionItem(
                        entry.label,
                        vscode.CompletionItemKind.Snippet
                    );
                    item.detail          = entry.detail;
                    item.insertText      = entry.label;
                    item.sortText        = "0" + entry.label;
                    item.documentation   = new vscode.MarkdownString("`" + entry.label + "`");
                    items.push(item);
                }

                return items;
            }
        },
        " ", "\n", "o", "e", "s", "n", "f", "w", "r", "i", "a", "d", "g", "t"
    );

    context.subscriptions.push(completionProvider);
    console.log("[FiveScript Extension] activated.");
}

function deactivate() {}

module.exports = { activate, deactivate };
