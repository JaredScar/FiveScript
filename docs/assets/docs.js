(function () {
  "use strict";

  const nav = document.getElementById("nav");
  const article = document.getElementById("article");
  const search = document.getElementById("search");
  const sidebar = document.getElementById("sidebar");
  const menu = document.getElementById("menu");

  const byId = new Map();
  FSS_DOCS.groups.forEach(function (group) {
    group.items.forEach(function (item) {
      item.group = group.id;
      byId.set(item.id, item);
    });
  });

  function escapeHtml(value) {
    return String(value)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;");
  }

  function buildNav() {
    nav.innerHTML = FSS_DOCS.groups.map(function (group) {
      const links = group.items.map(function (item) {
        return '<a href="#' + item.id + '" data-id="' + item.id + '">' + escapeHtml(item.title) + "</a>";
      }).join("");
      return '<div class="nav-group" data-group="' + group.id + '"><p class="nav-label">' +
        escapeHtml(group.label) + "</p>" + links + "</div>";
    }).join("");
  }

  function codeBlock(source) {
    return '<div class="example"><button class="copy" type="button">Copy</button><pre>' +
      escapeHtml(source) + "</pre></div>";
  }

  function renderPage(item) {
    const parts = ['<h1>' + escapeHtml(item.title) + "</h1>"];
    (item.blocks || []).forEach(function (block) {
      if (block.type === "h2") parts.push("<h2>" + escapeHtml(block.text) + "</h2>");
      else if (block.type === "p") parts.push("<p>" + escapeHtml(block.text) + "</p>");
      else if (block.type === "pre") parts.push(codeBlock(block.text));
      else if (block.type === "ul") {
        parts.push("<ul>" + block.items.map(function (line) {
          return "<li>" + escapeHtml(line) + "</li>";
        }).join("") + "</ul>");
      }
    });
    parts.push(footer());
    article.innerHTML = parts.join("");
  }

  function renderEntry(item) {
    const patterns = (item.patterns || []).map(function (pattern) {
      return "<li>" + escapeHtml(pattern) + "</li>";
    }).join("");
    const notes = (item.notes || []).map(function (note) {
      return "<p>" + escapeHtml(note) + "</p>";
    }).join("");
    const examples = (item.examples || []).map(codeBlock).join("");

    article.innerHTML = [
      "<h1>" + escapeHtml(item.title) + "</h1>",
      '<p class="kind">' + escapeHtml(item.kind) + "</p>",
      "<h2>Patterns</h2>",
      '<ul class="patterns">' + patterns + "</ul>",
      '<p class="since">Since ' + escapeHtml(item.since || FSS_DOCS.version) + "</p>",
      "<p>" + escapeHtml(item.description || "") + "</p>",
      notes ? '<div class="notes"><strong>Notes</strong>' + notes + "</div>" : "",
      examples ? "<h2>Examples</h2>" + examples : "",
      "<p>A <code>%text%</code> or <code>%number%</code> slot is a value of that kind. <code>%object%</code> is any value. Quoted weapon names and coordinates that the pattern writes as plain numbers are typed in the file, not read from a variable.</p>",
      footer()
    ].join("");
  }

  function footer() {
    return '<p class="footer">FiveScript ' + escapeHtml(FSS_DOCS.version) +
      '. Found a mistake? Open an issue on <a href="https://github.com/JaredScar/FiveScript/issues">GitHub</a>.</p>';
  }

  function show(id) {
    const item = byId.get(id) || byId.get("home");
    if (item.blocks) renderPage(item);
    else renderEntry(item);
    document.title = item.title + " — FiveScript";
    nav.querySelectorAll("a").forEach(function (link) {
      link.classList.toggle("active", link.getAttribute("data-id") === item.id);
    });
    const active = nav.querySelector("a.active");
    if (active) active.scrollIntoView({ block: "nearest" });
    sidebar.classList.remove("open");
    window.scrollTo(0, 0);
  }

  function currentId() {
    const raw = (location.hash || "#home").slice(1);
    return byId.has(raw) ? raw : "home";
  }

  buildNav();
  show(currentId());

  window.addEventListener("hashchange", function () {
    show(currentId());
  });

  search.addEventListener("input", function () {
    const query = search.value.trim().toLowerCase();
    nav.querySelectorAll(".nav-group").forEach(function (groupEl) {
      let visible = 0;
      groupEl.querySelectorAll("a").forEach(function (link) {
        const item = byId.get(link.getAttribute("data-id"));
        const haystack = [
          item.title,
          item.kind,
          item.description || "",
          (item.patterns || []).join(" "),
          (item.blocks || []).map(function (block) {
            return block.text || (block.items || []).join(" ");
          }).join(" ")
        ].join(" ").toLowerCase();
        const match = !query || haystack.indexOf(query) !== -1;
        link.classList.toggle("hidden", !match);
        if (match) visible += 1;
      });
      groupEl.classList.toggle("hidden", visible === 0);
    });
  });

  article.addEventListener("click", function (event) {
    const button = event.target.closest(".copy");
    if (!button) return;
    const pre = button.parentElement.querySelector("pre");
    navigator.clipboard.writeText(pre.textContent).then(function () {
      button.textContent = "Copied";
      setTimeout(function () { button.textContent = "Copy"; }, 1200);
    });
  });

  menu.addEventListener("click", function () {
    sidebar.classList.toggle("open");
  });

  document.addEventListener("keydown", function (event) {
    if (event.key === "/" && document.activeElement !== search) {
      event.preventDefault();
      search.focus();
    }
  });
})();
