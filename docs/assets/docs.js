/* Renders the FiveScript reference into the Skript-style docs shell. */
(function () {
    var data = typeof FSS_DOCS === "undefined" ? null : FSS_DOCS;
    if (!data) {
        document.body.textContent = "The FiveScript reference failed to load.";
        return;
    }

    var page = document.body.dataset.page || "home";
    var kind = document.body.dataset.kind || "";
    var pageTitle = document.body.dataset.title || "FiveScript";
    var repo = "https://github.com/JaredScar/FiveScript";
    var loadedQuery = "";
    var urlMode = "replace";
    var searchBar = null;

    var KIND_FILE = {
        Event: "events.html",
        Condition: "conditions.html",
        Section: "sections.html",
        Effect: "effects.html",
        Expression: "expressions.html",
        Type: "classes.html",
        Example: "examples.html"
    };

    var DOC_LINKS = [
        ["events.html", "events", "Events"],
        ["conditions.html", "conditions", "Conditions"],
        ["sections.html", "sections", "Sections"],
        ["effects.html", "effects", "Effects"],
        ["expressions.html", "expressions", "Expressions"],
        ["classes.html", "classes", "Types"],
        ["examples.html", "examples", "Examples"]
    ];

    var LEAD_LINKS = [
        ["Events", "events.html"],
        ["Effects", "effects.html"],
        ["Expressions", "expressions.html"],
        ["Conditions", "conditions.html"],
        ["Sections", "sections.html"]
    ];

    var WORDS = {
        on: "sk-event",
        every: "sk-event",
        if: "sk-cond",
        else: "sk-cond",
        end: "sk-cond",
        repeat: "sk-loop",
        for: "sk-loop",
        times: "sk-loop",
        notify: "sk-eff",
        send: "sk-eff",
        set: "sk-eff",
        spawn: "sk-eff",
        delete: "sk-eff",
        teleport: "sk-eff",
        freeze: "sk-eff",
        unfreeze: "sk-eff",
        give: "sk-eff",
        remove: "sk-eff",
        kick: "sk-eff",
        ban: "sk-eff",
        add: "sk-eff",
        subtract: "sk-eff",
        fire: "sk-eff",
        wait: "sk-eff",
        store: "sk-eff",
        load: "sk-eff",
        require: "sk-eff",
        command: "sk-command",
        is: "sk-operators",
        not: "sk-operators",
        or: "sk-operators",
        greater: "sk-operators",
        less: "sk-operators",
        than: "sk-operators",
        equal: "sk-operators",
        true: "sk-true",
        false: "sk-false"
    };

    var TYPE_ALIAS = {
        class: "type",
        classes: "type",
        types: "type",
        effects: "effect",
        events: "event",
        conditions: "condition",
        sections: "section",
        expressions: "expression",
        examples: "example"
    };

    function allItems() {
        var list = [];
        data.groups.forEach(function (group) {
            group.items.forEach(function (item) {
                list.push(item);
            });
        });
        return list;
    }

    function findItem(id) {
        var items = allItems();
        for (var i = 0; i < items.length; i++) {
            if (items[i].id === id) return items[i];
        }
        return null;
    }

    function fileFor(item) {
        if (item.kind === "Page") return item.id === "home" ? "index.html" : "tutorials.html";
        return KIND_FILE[item.kind] || "docs.html";
    }

    function hosts(item) {
        if (page === "home") return item.id === "home";
        if (page === "tutorials") return item.kind === "Page" && item.id !== "home";
        if (page === "docs") return item.kind !== "Page";
        return item.kind === kind;
    }

    function entriesForPage() {
        return allItems().filter(function (item) {
            if (page === "tutorials") return item.kind === "Page" && item.id !== "home";
            if (page === "docs") return item.kind !== "Page";
            if (kind) return item.kind === kind;
            return false;
        });
    }

    var params = new URLSearchParams(location.search);
    var searchParam = params.get("search");
    var hashId = decodeURIComponent((location.hash || "").replace(/^#/, ""));

    if (searchParam && searchParam.charAt(0) === "#") {
        var linked = findItem(searchParam.slice(1));
        if (linked && !hosts(linked)) {
            location.replace(fileFor(linked) + "?search=" + encodeURIComponent(searchParam));
            return;
        }
    }

    if (!searchParam && hashId) {
        var hashed = findItem(hashId);
        if (hashed && !hosts(hashed)) {
            location.replace(fileFor(hashed) + "?search=" + encodeURIComponent("#" + hashId));
            return;
        }
    }

    if (page === "home" && searchParam) {
        location.replace("docs.html?search=" + encodeURIComponent(searchParam));
        return;
    }

    document.title = page === "home"
        ? "FiveScript Documentation - " + data.version
        : pageTitle + " - FiveScript";

    function esc(value) {
        return String(value)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;");
    }

    function attr(value) {
        return esc(String(value).replace(/\s+/g, " ").trim());
    }

    function highlightSlots(raw) {
        var out = "";
        var i = 0;
        while (i < raw.length) {
            if (raw.charAt(i) === "{") {
                var end = raw.indexOf("}", i + 1);
                var inside = end > i ? raw.slice(i + 1, end) : "";
                if (end > i && inside.length > 0 && inside.length < 40 && !/["'\n{}]/.test(inside)) {
                    out += '<span class="sk-var">' + esc(raw.slice(i, end + 1)) + "</span>";
                    i = end + 1;
                    continue;
                }
            }
            var next = raw.indexOf("{", i);
            if (next < 0) next = raw.length;
            out += esc(raw.slice(i, next));
            i = next;
        }
        return out;
    }

    function highlight(code) {
        var s = String(code);
        var i = 0;
        var out = "";
        while (i < s.length) {
            var c = s.charAt(i);
            var rest = s.charAt(i + 1);
            if (c === "#" || (c === "-" && rest === "-" && (i === 0 || s.charAt(i - 1) === "\n" || /\s/.test(s.charAt(i - 1))))) {
                var end = s.indexOf("\n", i);
                if (end < 0) end = s.length;
                out += '<span class="sk-comment">' + esc(s.slice(i, end)) + "</span>";
                i = end;
                continue;
            }
            if (c === '"' || c === "'") {
                var quote = c;
                var j = i + 1;
                while (j < s.length && s.charAt(j) !== quote) {
                    if (s.charAt(j) === "\\") j += 1;
                    j += 1;
                }
                if (j < s.length) j += 1;
                out += '<span class="sk-string">' + highlightSlots(s.slice(i, j)) + "</span>";
                i = j;
                continue;
            }
            if (c === "%") {
                var close = s.indexOf("%", i + 1);
                if (close > i + 1 && !/\s/.test(s.slice(i + 1, close))) {
                    out += '<span class="sk-arg-type">' + esc(s.slice(i, close + 1)) + "</span>";
                    i = close + 1;
                    continue;
                }
            }
            if (c === "{") {
                var brace = s.indexOf("}", i + 1);
                var inside = brace > i ? s.slice(i + 1, brace) : "";
                if (brace > i && inside.length > 0 && inside.length < 40 && !/["'\n{}]/.test(inside)) {
                    out += '<span class="sk-var">' + esc(s.slice(i, brace + 1)) + "</span>";
                    i = brace + 1;
                    continue;
                }
            }
            if ((c === "-" && /\d/.test(rest)) || /\d/.test(c)) {
                var num = s.slice(i).match(/^-?\d+(?:\.\d+)?/);
                if (num) {
                    out += '<span class="sk-number">' + esc(num[0]) + "</span>";
                    i += num[0].length;
                    continue;
                }
            }
            if (/[A-Za-z]/.test(c)) {
                var k = i + 1;
                while (k < s.length && /[A-Za-z]/.test(s.charAt(k))) k += 1;
                var word = s.slice(i, k);
                var cls = WORDS[word.toLowerCase()];
                out += cls ? '<span class="' + cls + '">' + esc(word) + "</span>" : esc(word);
                i = k;
                continue;
            }
            if ((c === ">" || c === "<" || c === "!") && rest === "=") {
                out += '<span class="sk-operators">' + esc(s.slice(i, i + 2)) + "</span>";
                i += 2;
                continue;
            }
            if (c === ">" || c === "<") {
                out += '<span class="sk-operators">' + esc(c) + "</span>";
                i += 1;
                continue;
            }
            out += esc(c);
            i += 1;
        }
        return out;
    }

    function corpus(item) {
        var bits = [item.title, item.id, "#" + item.id, item.kind, item.description || "", item.since || ""];
        (item.patterns || []).forEach(function (p) { bits.push(p); });
        (item.notes || []).forEach(function (n) { bits.push(n); });
        (item.examples || []).forEach(function (e) { bits.push(e); });
        (item.blocks || []).forEach(function (b) {
            if (b.text) bits.push(b.text);
            if (b.items) bits.push(b.items.join(" "));
        });
        return bits.join(" ");
    }

    function linkIcon() {
        return "&#128279;";
    }

    function searchIcon() {
        return '<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><circle cx="11" cy="11" r="6" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M20 20l-3.6-3.6"/></svg>';
    }

    function sunIcon() {
        return '<svg viewBox="0 0 24 24" width="26" height="26" aria-hidden="true"><circle cx="12" cy="12" r="4" fill="none" stroke="#ff9800" stroke-width="2"/><path stroke="#ff9800" stroke-width="2" stroke-linecap="round" d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M19.1 4.9l-1.4 1.4M6.3 17.7l-1.4 1.4"/></svg>';
    }

    function moonIcon() {
        return '<svg viewBox="0 0 24 24" width="26" height="26" aria-hidden="true"><path fill="none" stroke="#ff9800" stroke-width="2" d="M21 14.5A8.5 8.5 0 1 1 9.5 3 7 7 0 0 0 21 14.5z"/></svg>';
    }

    function navLink(href, id, label, extra) {
        var active = page === id ? "active-tab" : "";
        var current = page === id ? ' aria-current="page"' : "";
        var cls = [extra || "", active].join(" ").trim();
        return '<a class="' + cls + '" href="' + href + '"' + current + ">" + esc(label) + "</a>";
    }

    function buildNav() {
        var docsActive = page === "docs" || DOC_LINKS.some(function (link) { return link[1] === page; });
        var dropdown = DOC_LINKS.map(function (link) {
            return navLink(link[0], link[1], link[2]);
        }).join("");
        var homeCurrent = page === "home" ? ' aria-current="page"' : "";
        return ''
            + '<ul id="global-navigation">'
            + '<li class="nav-brand"><a href="index.html"' + homeCurrent + '><img src="assets/fivescript-logo.png" alt="FiveScript"></a></li>'
            + "<li>" + navLink("index.html", "home", "Home") + "</li>"
            + '<li class="menu-tab">'
            + '<a class="menu-tab-item' + (docsActive ? " active-tab" : "") + '" href="docs.html"' + (page === "docs" ? ' aria-current="page"' : "") + ">Docs</a>"
            + '<div class="menu-subtabs">' + dropdown + "</div>"
            + "</li>"
            + "<li>" + navLink("tutorials.html", "tutorials", "Tutorial") + "</li>"
            + '<li class="nav-github"><a href="' + repo + '" target="_blank" rel="noopener">GitHub</a></li>'
            + '<li class="nav-version"><a class="ver" href="' + repo + '/blob/main/CHANGELOG.md" target="_blank" rel="noopener">v' + esc(data.version) + "</a></li>"
            + "</ul>";
    }

    function card(item) {
        var patterns = (item.patterns || []).map(function (p) {
            return "<li>" + highlight(p) + "</li>";
        }).join("");
        var notes = "";
        if (item.notes && item.notes.length) {
            notes = '<tr class="item-details"><td class="item-table-label">Notes:</td><td class="notes-value"><ul>'
                + item.notes.map(function (n) { return "<li>" + esc(n) + "</li>"; }).join("")
                + "</ul></td></tr>";
        }
        var examples = "";
        if (item.examples && item.examples.length) {
            examples = '<div class="item-examples"><p>Examples</p><pre class="example-code">'
                + highlight(item.examples.join("\n\n"))
                + "</pre></div>";
        }
        return ''
            + '<article class="item-wrapper type-' + esc(item.kind) + ' doc-entry" id="' + esc(item.id) + '"'
            + ' data-type="' + attr(item.kind) + '"'
            + ' data-since="' + attr(item.since || "") + '"'
            + ' data-new="' + (item.isNew ? "true" : "false") + '"'
            + ' data-search="' + attr(corpus(item)) + '">'
            + '<div class="item-title"><p class="item-type">' + esc(item.kind) + "</p><h1>" + esc(item.title) + "</h1>"
            + '<button type="button" class="link-icon" data-copy="' + esc(item.id) + '" title="Copy link" aria-label="Copy link to ' + attr(item.title) + '">'
            + linkIcon()
            + "</button></div>"
            + '<div class="item-content"><table>'
            + '<tr class="item-details"><td class="item-table-label">Patterns:</td><td class="noleftpad"><ul class="patterns">' + patterns + "</ul></td></tr>"
            + '<tr class="item-details"><td class="item-table-label">Since:</td><td class="since-value">' + esc(item.since || "") + "</td></tr>"
            + notes
            + "</table>"
            + '<div class="item-description">' + esc(item.description || "") + "</div>"
            + examples
            + "</div></article>";
    }

    function prose(item) {
        var body = (item.blocks || []).map(function (block) {
            if (block.type === "h2") return "<h2>" + esc(block.text) + "</h2>";
            if (block.type === "p") return "<p>" + esc(block.text) + "</p>";
            if (block.type === "pre") return "<pre>" + highlight(block.text) + "</pre>";
            if (block.type === "ul") {
                return "<ul>" + block.items.map(function (line) { return "<li>" + esc(line) + "</li>"; }).join("") + "</ul>";
            }
            return "";
        }).join("");
        return ''
            + '<section class="prose-section doc-entry" id="' + esc(item.id) + '"'
            + ' data-type="Page" data-since="" data-new="false" data-search="' + attr(corpus(item)) + '">'
            + "<h1>" + esc(item.title) + "</h1>" + body + "</section>";
    }

    function linkLead(text) {
        for (var i = 0; i < LEAD_LINKS.length; i++) {
            var word = LEAD_LINKS[i][0];
            if (text.indexOf(word + " ") === 0) {
                return '<a href="' + LEAD_LINKS[i][1] + '">' + esc(word) + "</a>" + esc(text.slice(word.length));
            }
        }
        return esc(text);
    }

    function renderHome(item) {
        var html = '<div class="home-spacer"></div>';
        var grid = ''
            + '<div class="grid-container">'
            + '<div><p class="box-title">Version</p><p class="box"><a href="' + repo + '/blob/main/CHANGELOG.md" target="_blank" rel="noopener">FiveScript ' + esc(data.version) + "</a></p></div>"
            + '<div><p class="box-title">Tutorial</p><p class="box"><a href="tutorials.html">Install and run a first command</a></p></div>'
            + '<div><p class="box-title">Examples</p><p class="box"><a href="examples.html">Welcome, vehicles, and staff tools</a></p></div>'
            + "</div>";
        var gridPlaced = false;
        (item.blocks || []).forEach(function (block) {
            if (block.type === "p" && block.text.indexOf("FiveScript is ") === 0) {
                var rest = block.text.slice("FiveScript is ".length);
                rest = rest.charAt(0).toUpperCase() + rest.slice(1);
                html += '<p class="hero"><img class="hero-logo" src="assets/fivescript-logo.png" alt="FiveScript">' + esc(rest) + "</p>";
            } else if (block.type === "p" && block.text.indexOf("Start with the tutorial") === 0) {
                html += "<p>" + esc(block.text).replace("tutorial", '<a href="tutorials.html">tutorial</a>') + "</p>";
            } else if (block.type === "p") {
                html += "<p>" + esc(block.text) + "</p>";
            } else if (block.type === "h2") {
                html += '<p class="box-title">' + esc(block.text) + "</p>";
            } else if (block.type === "pre") {
                html += '<pre class="box code">' + highlight(block.text) + "</pre>";
                if (!gridPlaced) {
                    html += grid;
                    gridPlaced = true;
                }
            } else if (block.type === "ul") {
                html += '<div class="box"><ul class="home-list">'
                    + block.items.map(function (line) { return "<li>" + linkLead(line) + "</li>"; }).join("")
                    + "</ul></div>";
            }
        });
        if (!gridPlaced) html += grid;
        html += '<p class="box">Found something incorrect in this documentation? Report it on the <a href="' + repo + '/issues" target="_blank" rel="noopener">issue tracker</a>.</p>';
        html += '<p class="site-footer"><a href="' + repo + '">FiveScript</a> ' + esc(data.version)
            + ' · <a href="' + repo + '/blob/main/LICENSE">MIT License</a></p>';
        return html;
    }

    function sidebarHtml(items) {
        function link(item) {
            return '<a href="#' + esc(item.id) + '">' + esc(item.title) + "</a>";
        }
        if (page !== "docs") return items.map(link).join("");
        var html = "";
        data.groups.forEach(function (group) {
            var groupItems = items.filter(function (item) {
                return group.items.some(function (entry) { return entry.id === item.id; });
            });
            if (!groupItems.length) return;
            html += '<p class="nav-group">' + esc(group.label) + "</p>";
            html += groupItems.map(link).join("");
        });
        return html;
    }

    var placeholder = page === "docs" || page === "home"
        ? "Search the docs"
        : "Search " + pageTitle.toLowerCase();
    var searchTitle = "Available filters:\n\nVersion:  v:1.0.0  v:1.0+  v:1.0-\nType:     t:effect  t:event  t:condition  t:section  t:expression  t:type  t:example\nNew:      is:new\nId:       #notify\n\nPress / to focus. The link button copies this search.";

    var shell = '<div id="app">'
        + buildNav()
        + '<div id="docs-body"' + (page === "home" ? ' class="no-left-panel"' : "") + ">"
        + '<h1 id="nav-title"><span id="nav-title-text">' + esc(pageTitle) + '</span>'
        + '<button id="menu-toggle" type="button" aria-expanded="false" aria-controls="side-nav">Index</button></h1>'
        + '<div id="search-wrap"><input id="search-bar" type="text" placeholder="' + esc(placeholder) + '" title="' + esc(searchTitle) + '" autocomplete="off" autocapitalize="off" spellcheck="false" aria-label="' + esc(placeholder) + '">'
        + '<span id="search-count" aria-live="polite"></span>'
        + '<button id="search-icon" type="button" title="Copy the search link." aria-label="Copy the search link">' + searchIcon() + "</button></div>"
        + '<nav id="side-nav" aria-label="' + attr(pageTitle) + '"><div id="nav-contents"></div></nav>'
        + '<main id="content"></main>'
        + "</div></div>"
        + '<div id="nav-backdrop" hidden></div>'
        + '<button id="theme-switch" type="button" aria-label="Switch theme"></button>'
        + '<div id="notification-box" role="status"></div>';

    document.body.insertAdjacentHTML("afterbegin", shell);

    var content = document.getElementById("content");
    var navContents = document.getElementById("nav-contents");
    var entries = entriesForPage();

    if (page === "home") {
        var home = findItem("home");
        content.classList.add("home-content");
        content.innerHTML = home ? renderHome(home) : "<p>Home page is missing from the reference.</p>";
    } else {
        navContents.innerHTML = sidebarHtml(entries);
        var html = entries.map(function (item) {
            return item.kind === "Page" ? prose(item) : card(item);
        }).join("");
        content.innerHTML = '<div id="entries">' + html + '</div><p id="no-results" hidden>No elements matched that search.</p>';
        searchBar = document.getElementById("search-bar");
    }

    function versionParts(value) {
        var match = String(value).match(/(\d+)\.(\d+)(?:\.(\d+))?/);
        if (!match) return null;
        return [parseInt(match[1], 10), parseInt(match[2], 10), match[3] ? parseInt(match[3], 10) : 0];
    }

    function versionCompare(base, target) {
        for (var i = 0; i < 3; i++) {
            if (target[i] > base[i]) return 1;
            if (target[i] < base[i]) return -1;
        }
        return 0;
    }

    function typeMatches(filter, typeName) {
        var wanted = filter.toLowerCase();
        wanted = TYPE_ALIAS[wanted] || wanted;
        return wanted === String(typeName || "").toLowerCase();
    }

    function pull(re, text) {
        var match = text.match(re);
        if (!match) return { text: text, match: null };
        return { text: text.replace(match[0], " "), match: match };
    }

    function parseQuery(raw) {
        var text = String(raw || "");
        var version = pull(/v(?:ersion)?:(\d+\.\d+(?:\.\d+)?)([+-])?/i, text);
        text = version.text;
        var type = pull(/t(?:ype)?:([a-z]+)/i, text);
        text = type.text;
        var newer = pull(/is:(new)/i, text);
        text = newer.text;
        text = text.replace(/[^a-z0-9 #+_-]/gi, " ").replace(/\s+/g, " ").trim().toLowerCase();
        return {
            text: text,
            version: version.match ? version.match[1] : "",
            versionOp: version.match ? (version.match[2] || "") : "",
            type: type.match ? type.match[1] : "",
            isNew: !!(newer.match && newer.match[1])
        };
    }

    function entryMatches(el, query) {
        if (query.isNew && el.getAttribute("data-new") !== "true") return false;
        if (query.type && !typeMatches(query.type, el.getAttribute("data-type"))) return false;
        if (query.version) {
            var base = versionParts(query.version);
            var target = versionParts(el.getAttribute("data-since") || "");
            if (!base || !target) return false;
            var cmp = versionCompare(base, target);
            if (query.versionOp === "+" && cmp < 0) return false;
            if (query.versionOp === "-" && cmp >= 0) return false;
            if (!query.versionOp && cmp !== 0) return false;
        }
        if (!query.text) return true;
        var hay = (el.getAttribute("data-search") || "").toLowerCase();
        return hay.indexOf(query.text) !== -1;
    }

    function setActive(id) {
        var links = navContents.querySelectorAll("a");
        var active = null;
        for (var i = 0; i < links.length; i++) {
            var on = links[i].getAttribute("href") === "#" + id;
            links[i].classList.toggle("active-item", on);
            if (on) active = links[i];
        }
        if (!active || navContents.matches(":hover")) return;
        var top = active.offsetTop;
        if (top < navContents.scrollTop + 40 || top > navContents.scrollTop + navContents.clientHeight - 60) {
            navContents.scrollTop = Math.max(0, top - 80);
        }
    }

    function syncGroups() {
        var labels = navContents.querySelectorAll(".nav-group");
        for (var i = 0; i < labels.length; i++) {
            var any = false;
            var node = labels[i].nextElementSibling;
            while (node && !node.classList.contains("nav-group")) {
                if (node.tagName === "A" && node.style.display !== "none") any = true;
                node = node.nextElementSibling;
            }
            labels[i].style.display = any ? "" : "none";
        }
    }

    function applyFilter(raw, options) {
        options = options || {};
        if (!searchBar) return;
        var query = parseQuery(raw);
        var nodes = content.querySelectorAll(".doc-entry");
        var visible = [];
        for (var i = 0; i < nodes.length; i++) {
            var show = entryMatches(nodes[i], query);
            nodes[i].style.display = show ? "" : "none";
            if (show) visible.push(nodes[i]);
            var side = navContents.querySelector('a[href="#' + nodes[i].id + '"]');
            if (side) side.style.display = show ? "" : "none";
        }
        syncGroups();
        var filtering = !!(query.text || query.version || query.type || query.isNew);
        var wrap = document.getElementById("search-wrap");
        var count = document.getElementById("search-count");
        wrap.classList.toggle("has-count", filtering);
        if (filtering) {
            count.textContent = visible.length === 1 ? "1 result" : visible.length + " results";
        }
        var empty = document.getElementById("no-results");
        if (empty) empty.hidden = visible.length !== 0;
        if (visible.length) setActive(visible[0].id);
        if (options.scroll && visible.length === 1) {
            var examples = visible[0].querySelector(".item-examples");
            if (examples) examples.classList.add("open");
            visible[0].scrollIntoView({ block: "start" });
        }
    }

    function writeUrl(value, push) {
        var url = new URL(location.href);
        if (value) url.searchParams.set("search", value);
        else url.searchParams.delete("search");
        url.hash = "";
        var next = url.pathname + url.search;
        var current = location.pathname + location.search;
        if (next === current && !location.hash) return;
        if (push) history.pushState({ fssSearch: true }, "", next);
        else history.replaceState({ fssSearch: true }, "", next);
    }

    function searchLink() {
        var url = new URL(location.href);
        var value = searchBar ? searchBar.value.trim() : "";
        if (value) url.searchParams.set("search", value);
        else url.searchParams.delete("search");
        url.hash = "";
        return url.toString();
    }

    function elementLink(id) {
        var url = new URL(location.href);
        url.searchParams.set("search", "#" + id);
        url.hash = "";
        return url.toString();
    }

    var toastTimer = 0;
    function toast(message) {
        var box = document.getElementById("notification-box");
        box.textContent = message;
        box.classList.add("show");
        clearTimeout(toastTimer);
        toastTimer = setTimeout(function () { box.classList.remove("show"); }, 1600);
    }

    function copyText(text) {
        if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).then(function () {
                toast("Link copied.");
            }, function () {
                fallbackCopy(text);
            });
            return;
        }
        fallbackCopy(text);
    }

    function fallbackCopy(text) {
        var area = document.createElement("textarea");
        area.value = text;
        document.body.appendChild(area);
        area.select();
        try {
            document.execCommand("copy");
            toast("Link copied.");
        } catch (err) {
            toast("Copy the address bar to share this page.");
        }
        area.remove();
    }

    function setMenu(open) {
        var side = document.getElementById("side-nav");
        var backdrop = document.getElementById("nav-backdrop");
        var toggle = document.getElementById("menu-toggle");
        side.classList.toggle("open", open);
        backdrop.hidden = !open;
        toggle.setAttribute("aria-expanded", open ? "true" : "false");
        toggle.textContent = open ? "Close" : "Index";
    }

    document.getElementById("menu-toggle").addEventListener("click", function () {
        setMenu(!document.getElementById("side-nav").classList.contains("open"));
    });
    document.getElementById("nav-backdrop").addEventListener("click", function () {
        setMenu(false);
    });

    navContents.addEventListener("click", function (event) {
        var link = event.target.closest("a");
        if (!link) return;
        var id = (link.getAttribute("href") || "").slice(1);
        var el = document.getElementById(id);
        if (!el) return;
        event.preventDefault();
        el.scrollIntoView({ block: "start" });
        setActive(id);
        setMenu(false);
    });

    content.addEventListener("click", function (event) {
        var copy = event.target.closest("[data-copy]");
        if (copy) {
            copyText(elementLink(copy.getAttribute("data-copy")));
            return;
        }
        var label = event.target.closest(".item-examples p");
        if (!label) return;
        label.parentElement.classList.toggle("open");
    });

    if (searchBar) {
        document.getElementById("search-icon").addEventListener("click", function () {
            writeUrl(searchBar.value.trim(), false);
            copyText(searchLink());
        });
        searchBar.addEventListener("input", function () {
            var value = searchBar.value;
            applyFilter(value);
            if (value !== loadedQuery && urlMode === "replace") {
                writeUrl(value, true);
                urlMode = "pushed";
            } else {
                writeUrl(value, false);
            }
        });
        window.addEventListener("popstate", function () {
            var next = new URLSearchParams(location.search).get("search") || "";
            searchBar.value = next;
            loadedQuery = next;
            urlMode = "replace";
            applyFilter(next);
        });

        var start = searchParam || ((hashId && findItem(hashId) && hosts(findItem(hashId))) ? "#" + hashId : "");
        if (start) {
            searchBar.value = start;
            loadedQuery = start;
            applyFilter(start, { scroll: true });
        } else if (entries.length) {
            setActive(entries[0].id);
        }
    }

    var spyTick = false;
    content.addEventListener("scroll", function () {
        if (spyTick || page === "home") return;
        spyTick = true;
        requestAnimationFrame(function () {
            spyTick = false;
            var current = null;
            var nodes = content.querySelectorAll(".doc-entry");
            for (var i = 0; i < nodes.length; i++) {
                if (nodes[i].style.display === "none") continue;
                if (nodes[i].getBoundingClientRect().top < 190) current = nodes[i].id;
            }
            if (current) setActive(current);
        });
    });

    document.addEventListener("keydown", function (event) {
        var typing = document.activeElement && (document.activeElement.tagName === "INPUT" || document.activeElement.tagName === "TEXTAREA");
        if (event.key === "/" && searchBar && !typing && !event.metaKey && !event.ctrlKey && !event.altKey) {
            event.preventDefault();
            searchBar.focus();
            searchBar.select();
        }
        if (event.key === "Escape") {
            if (document.getElementById("side-nav").classList.contains("open")) {
                setMenu(false);
                return;
            }
            if (searchBar && document.activeElement === searchBar) {
                if (searchBar.value) {
                    searchBar.value = "";
                    searchBar.dispatchEvent(new Event("input"));
                } else {
                    searchBar.blur();
                }
            }
        }
    });

    function paintTheme(light) {
        if (light) document.documentElement.setAttribute("data-theme", "white");
        else document.documentElement.removeAttribute("data-theme");
        var button = document.getElementById("theme-switch");
        button.innerHTML = light ? moonIcon() : sunIcon();
        button.setAttribute("aria-label", light ? "Switch to dark theme" : "Switch to light theme");
    }

    var lightTheme = document.documentElement.getAttribute("data-theme") === "white";
    paintTheme(lightTheme);
    document.getElementById("theme-switch").addEventListener("click", function () {
        lightTheme = document.documentElement.getAttribute("data-theme") !== "white";
        try {
            localStorage.setItem("fss-docs-theme", lightTheme ? "white" : "dark");
        } catch (err) {
            /* Theme still changes for this visit when storage is blocked. */
        }
        paintTheme(lightTheme);
    });
})();
