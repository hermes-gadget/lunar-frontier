"use strict";
(function () {
  const $ = (id) => document.getElementById(id);
  const data = JSON.parse($("catalogue").textContent);
  const {recipes, items, byMethod, materials, orders, byOrder} = Lines.index(data);
  const mobile = matchMedia("(max-width: 830px)");
  const icon = name => `<svg aria-hidden="true"><use href="#ic-${name}"/></svg>`;
  const h = value => String(value).replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
  const fmt = new Intl.NumberFormat("en", {maximumFractionDigits: 2});
  const precise = new Intl.NumberFormat("en", {maximumFractionDigits: 3});
  const f = n => n && Math.abs(n) < 0.01 ? "&lt;0.01" : fmt.format(n);
  const mass = n => n >= 10000 ? precise.format(n / 1000) + " t" : precise.format(n) + " kg";
  const units = (value, label) => `${fmt.format(value)} ${label}${value === 1 ? "" : label === "batch" ? "es" : "s"}`;
  const first = r => Object.keys(r.out || r.cargo)[0];
  const phase = r => `${String(r.era + 1).padStart(2, "0")} &nbsp; ${h(data.eras[r.era])}`;
  const label = r => r.discovery ? '<span class="recovered">Expedition</span>' : r.recovered ? '<span class="recovered">Recovered</span>' : "";
  const href = (id, line) => `#recipe/${id}` + (line ? `?n=${line.count}&d=${line.drive}&b=${line.runs}` : "");
  const sizeKey = (n) => n > 29 ? "long" : n > 20 ? "medium" : "";
  let indexType, chosen, line, selected, way, request;
  let visits = 0, cursor = 0;

  function time(s) {
    const minutes = Math.floor(s / 60);
    return [minutes >= 60 ? `${Math.floor(minutes / 60)} h` : "",
      minutes % 60 ? `${minutes % 60} min` : "", s % 60 ? `${s % 60} s` : ""].filter(Boolean).join(" ");
  }

  function tile(sheet, index, across, down) {
    const x = index % across / (across - 1) * 100;
    const y = Math.floor(index / across) / (down - 1) * 100;
    return `<span class="tile ${sheet}" aria-hidden="true" style="background-position:${x}% ${y}%"></span>`;
  }

  function part(key) {
    const item = data.items[key];
    return item.rock ? tile("rock", item.tile, 4, 2) : tile("part", item.tile, 16, 16);
  }

  const drawing = r => r.manual ? part(first(r)) : tile("plant", data.equipment[r.machine].tile, 10, 10);
  const marked = (id, type) => chosen?.id === id && type === chosen.type ? ' aria-current="page"' : "";
  const inRecipeMode = () => indexType === "recipe";
  const hasFilter = () => ["maker", "era", "kind", "search"].some(id => $(id).value);

  function rebuildList(keepSelection = false) {
    const methods = inRecipeMode();
    const requests = indexType === "order";
    const all = methods ? recipes : requests ? orders : items;
    const subset = Lines.matches(all, $("search").value, $("maker").value, $("era").value, $("kind").value);
    $("count").textContent = `${subset.length} of ${all.length} ${methods ? "recipes" : requests ? "orders" : "materials"}`;
    $("clear").hidden = !hasFilter();
    $("results").innerHTML = subset.map(r => {
      const note = methods ? h(r.maker) : requests ? h(r.group) : r.sources.length ? units(r.sources.length, "method") : "Field discovery";
      const glyph = methods && r.discovery ? '<span class="tag" title="Expedition method" aria-label="Expedition method">E</span>' :
        methods && r.recovered ? '<span class="tag" title="Recovered method" aria-label="Recovered method">R</span>' : "";
      return `<a href="#${indexType}/${r.id}"${marked(r.id, indexType)}>
        ${part(methods || requests ? first(r) : r.id)}
        <span><b>${h(r.name)}</b><small>${note}</small></span>${glyph}${icon("next")}</a>`;
    }).join("") || `<p class="empty">No match. Try a material name${methods ? " or remove a filter" : ""}.</p>`;
    $("results").scrollTop = 0;
    if (keepSelection) showPosition();
  }

  function showPosition() {
    const row = $("results").querySelector("[aria-current]");
    if (!row) return;
    const list = $("results");
    const y = row.getBoundingClientRect().top - list.getBoundingClientRect().top;
    if (y < 0 || y + row.offsetHeight > list.clientHeight) {
      const above = Math.max(0, Math.floor((list.clientHeight / row.offsetHeight - 1) / 2));
      list.scrollTop += y - above * row.offsetHeight;
    }
  }

  function index(type, preserve = false) {
    indexType = type;
    const methods = inRecipeMode();
    $("filters").hidden = !methods;
    $("search").placeholder = methods ? "Recipe, material or equipment" : type === "order" ? "Order, phase or cargo" : "Material name";
    $("show-recipes").setAttribute("aria-pressed", methods);
    $("show-items").setAttribute("aria-pressed", type === "item");
    $("show-orders").setAttribute("aria-pressed", type === "order");
    if (!preserve) $("finder").reset();
    rebuildList(true);
  }

  function drawer(open) {
    open = open && mobile.matches;
    document.body.classList.toggle("browsing", open);
    $("index").inert = mobile.matches && !open;
    $("bar").inert = open;
    $("sheet").inert = open;
    $("browse").setAttribute("aria-expanded", open);
    if (open) {
      showPosition();
      $("search").focus();
    }
  }

  function hero(title, key, sub, canOpen) {
    const item = data.items[key];
    const attributes = canOpen ? `href="#item/${key}" aria-label="View ${h(item.name)} in materials"` : "";
    const tag = canOpen ? "a" : "div";
    return `<div class="hero"><div class="intro">${sub}
      <h2 class="${sizeKey(title.length)}">${h(title)}</h2>
      <div id="metrics"></div></div>
      <${tag} class="figure" ${attributes}><span class="target"></span>${part(key)}
        <span class="caption">${canOpen ? h(item.name) + icon("open") : mass(item.mass) + " each"}</span>
      </${tag}></div>`;
  }

  function metric(iconName, value, name) {
    return `<div>${icon(iconName)}<div><strong>${value}</strong><span>${name}</span></div></div>`;
  }

  function stepper(name, title, value, limit) {
    return `<div class="counter"><label for="${name}">${title}</label><div>
      <button aria-label="Fewer ${name}" data-change="${name}" data-step="-1">−</button>
      <input id="${name}" type="number" inputmode="numeric" min="1" max="${limit}" step="1" value="${value}">
      <button aria-label="More ${name}" data-change="${name}" data-step="1">+</button>
      </div></div>`;
  }

  function controls(r) {
    const settings = r.manual ? `<p class="manual">${icon("tool")} One suit at base speed. No grid connection.</p>`
      : stepper("machines", "Machines", line.count, Lines.MAX_MACHINES) +
        `<fieldset><legend>Drive speed</legend><div>${r.settings.slice().reverse().map(([speed]) =>
          `<button data-speed="${speed}" aria-pressed="${speed === line.drive}">${speed}%</button>`).join("")}</div></fieldset>`;
    return `<section class="controls" aria-label="Line settings">${settings}${stepper("batches", "Order in batches", line.runs, Lines.MAX_BATCHES)}</section>`;
  }

  function tableRow(row, input) {
    const item = data.items[row.id];
    const link = row.link;
    const route = link ? `${link.lanes > 1 ? link.lanes + " × " : ""}${link.kind} T${link.tier}` : "Pack";
    const move = link ? `Nominal capacity of ${link.limit} units per minute` : "Use your pack";
    const dir = input ? "in" : "out";
    return `<tr class="${dir}${row.id === selected ? " active" : ""}">
      <th scope="row"><button data-linked="${row.id}" aria-pressed="${row.id === selected}">
        <span class="direction">${icon(dir)}<span>${input ? "IN" : "OUT"}</span></span>${part(row.id)}
        <b>${h(item.name)}</b></button></th>
      <td>${f(row.qty)}</td><td class="flow">${f(row.rate)}</td>
      <td title="${move}">${route}</td><td>${f(row.units)}<small>${mass(row.kg)}</small></td>
      <td>${icon("down")}</td></tr>`;
  }

  function renderFlow(r) {
    $("metrics").innerHTML = [
      metric("cycle", line.cycle + " s", "Cycle time"),
      metric("power", f(line.active) + " kW", "Active load"),
      metric("box", f(line.count * 60 / line.cycle), "Batches / min")
    ].join("");
    const rows = line.feed.map(row => tableRow(row, true)).join("") + line.out.map(row => tableRow(row, false)).join("");
    const text = r.discovery ? "Recover the " + h(r.discovery) + " instrument and analyse it at a powered laboratory." :
      !line.feed.length ? `Place the ${h(r.maker.toLowerCase())} on a matching seam.` :
      line.out.length > 1 ? "Clear both outputs. One full outlet can stall the whole line." :
      r.recovered ? "Study a scientific instrument to unlock this recovered method." : "";
    const assignments = (line.extra ? `${line.extra} × ${line.orders + 1} + ` : "") + `${line.count - line.extra} × ${line.orders}`;
    $("flow").innerHTML = `<div class="section-title"><h3>Material flow</h3>
      <span>${r.manual ? "Portable fabricator" : units(line.count, "machine")} &nbsp; / &nbsp; ${units(line.runs, "batch")}</span></div>
      <table class="flow-table"><thead><tr><th scope="col">Material</th><th scope="col">Batch</th>
        <th scope="col">Per min</th><th scope="col">Route</th><th scope="col">Order</th><th></th>
      </tr></thead><tbody>${rows}</tbody></table>
      <div class="totals"><span>${icon("time")}Order time <b>${time(line.duration)}</b></span>
        ${r.manual ? "" : `<span>Energy <b>${line.kwh < 1 ? f(line.kwh*1000) + " Wh" : precise.format(line.kwh) + " kWh"}</b></span>`}
        ${line.count > 1 ? `<span class="split">Machines × batches <b>${assignments}</b></span>` : ""}
      </div>${text ? `<p class="notice">${text}</p>` : ""}`;
    connections();
  }

  function setup(r) {
    const sub = `<div class="eyebrow">${h(r.maker)} ${label(r)}
      ${r.manual ? "" : `<button id="cost">${icon("tool")} Build cost</button>`}</div>`;
    $("page").innerHTML = hero(r.name, first(r), sub, true) + controls(r)
      + '<section id="flow" aria-live="polite"></section><section id="connections"></section>';
    if ($("cost")) $("cost").onclick = () => buildBill(r);
    selected = (line.feed[0] || line.out[0]).id;
    way = preferred(selected);
    refreshControls();
    renderFlow(r);
  }

  // The paper checklist lasts only for this browser tab. It has no save access.
  const ticks = new Set(), openLists = new Set();
  function handList(key, cargo, count = 1, caption = "Handcraft checklist") {
    const plan = Lines.byHand(materials, cargo, count);
    if (!plan?.steps.length) return "";
    const row = (id, qty, url) => {
      const code = key + "/" + id;
      const title = h(data.items[id].name);
      const checked = ticks.has(code) ? " checked" : "";
      return `<div class="task"><label><input type="checkbox" data-tick="${code}"${checked}>
        ${part(id)}<span>${title}</span><b>${qty}</b></label>
        <a href="${url}" aria-label="View ${title}">${icon("open")}</a></div>`;
    };
    const gather = plan.gather.map(s => row(s.id, "× " + s.units, "#item/" + s.id)).join("");
    const make = plan.steps.map(s => row(s.id, units(s.runs, "batch"),
      href(s.recipe.id, {count: 1, drive: 100, runs: s.runs}))).join("");
    const spare = plan.steps.filter(s => s.spare).map(s =>
      s.spare + " × " + h(data.items[s.id].name)).join(", ");
    return `<details class="hand" data-list="${key}"${openLists.has(key) ? " open" : ""}>
      <summary>${h(caption)}</summary>
      <div class="legend">Gather by hand</div>${gather}
      <div class="legend">Fabricate in order · ${time(plan.seconds)}</div>${make}
      ${spare ? `<p><b>Left over</b> &nbsp; ${spare}</p>` : ""}
      <p>Quantities assume no starting stock. Time covers fabrication only. Ticks clear when you reload.</p>
    </details>`;
  }

  function bill(r) {
    const machine = data.equipment[r.machine];
    let kg = 0;
    const rows = Object.entries(machine.cost).map(([id, each]) => {
      const item = data.items[id];
      const qty = each * line.count;
      const weight = qty * item.mass;
      kg += weight;
      return `<a href="#item/${id}?install=${r.machine}&n=${line.count}">${part(id)}<b>${h(item.name)}</b><span>× ${qty}</span><span>${mass(weight)}</span>${icon("open")}</a>`;
    }).join("");
    return `<div class="equipment">${drawing(r)}
      <div><div class="eyebrow">${phase(machine)}</div><h3>${h(machine.name)}</h3>
      <span>${units(line.count, "machine")} &nbsp; / &nbsp; ${mass(kg)} total</span></div></div>
      <div class="bill">${rows}</div>${handList(r.machine + "/" + line.count, machine.cost, line.count)}
      <p>These are the parts for the machines themselves. Allow extra materials for foundations, connections, power and the first batch.</p>`;
  }

  function buildBill(r) {
    $("dialog-title").textContent = "Build cost";
    $("contents").innerHTML = bill(r);
    $("notes").showModal();
  }


  function orderSheet(job) {
    const cargo = Object.entries(job.cargo);
    const unitsDue = cargo.reduce((total, [, n]) => total + n, 0);
    const weight = cargo.reduce((total, [key, n]) => total + n * data.items[key].mass, 0);
    const intro = `<div class="eyebrow">${h(job.group)}</div>`;
    const demand = cargo.map(([key, qty]) =>
      `<a href="#item/${key}?order=${job.id}">${part(key)}<b>${h(data.items[key].name)}</b>
      <span>× ${qty}</span><span>${mass(data.items[key].mass * qty)}</span>${icon("open")}</a>`).join("");
    const output = Object.entries(job.extract || {}).map(([id, qty]) =>
      `<a href="#item/${id}">${qty} × ${h(data.items[id].name)}</a>`).join(" &nbsp; + &nbsp; ");
    const minimum = output ? `<div class="minimum"><b>Extraction milestone</b><p>${output}</p>
      <p>These are lifetime machine outputs. The same units can go into your shipment. Check Programme before dismantling a mine.</p></div>` : "";
    $("page").innerHTML = hero(job.name, cargo[0][0], intro, false) +
      `<section class="order"><p>${h(job.brief)}</p>${minimum}${job.starter ?
        handList(job.id + "-starter", job.starter, 1, "Landing kit · craft the shell") +
        handList(job.id, job.cargo, 1, "From scratch · include the pressure kit") :
        handList(job.id, job.cargo)}
      <div class="section-title"><h3>Required cargo</h3><span>Full bill</span></div>
      <div class="bill">${demand}</div>
      <p>Select a material to size its batches. Check existing stock and partial deliveries in the game.</p></section>`;
    $("metrics").innerHTML = [
      metric("box", cargo.length, "Materials"),
      metric("in", unitsDue, "Units"),
      metric("out", mass(weight), "Total mass")
    ].join("");
  }

  function demandFor(item) {
    const connections = item.demand.map(job =>
      `<a href="#order/${job.id}" class="request">
       <span>${h(job.group)}</span><b>${h(job.name)}</b><span>× ${job.cargo[item.id]}</span>${icon("open")}</a>`).join("");
    const milestones = orders.filter(job => job.extract?.[item.id]).map(job =>
      `<a href="#order/${job.id}" class="request">
       <span>Extraction milestone</span><b>${h(job.name)}</b><span>${job.extract[item.id]} total</span>${icon("open")}</a>`).join("");
    return connections || milestones ? `<div class="requests"><h3>Needed for</h3>${connections}${milestones}</div>` : "";
  }

  function material(key) {
    const item = materials.get(key);
    const type = !item.sources.length ? "Field discovery" : item.fluid ? "Fluid" : "Solid cargo";
    $("page").innerHTML = hero(item.name, key, `<div class="eyebrow">${type}</div>`, false)
      + (request ? '' : demandFor(item)) + '<section id="connections"></section>' + (request ? demandFor(item) : '');
    $("metrics").innerHTML = [
      metric("box", mass(item.mass), "Unit mass"),
      metric("in", f(item.sources.length), "Sources"),
      metric("out", f(item.uses.length), "Uses in recipes")
    ].join("");
    selected = key;
    way = item.sources.length ? "sources" : "uses";
    connections();
  }

  const isSource = () => way === "sources";
  function preferred(key) {
    return line.feed.some(row => key === row.id) || !materials.get(key).uses.length ? "sources" : "uses";
  }

  function related(r, target) {
    const quantity = (isSource() ? r.out : r.feed)[selected];
    const [, cycle, power] = r.settings.find(s => s[0] === 100);
    const rate = quantity * 60 / cycle;
    let destination = href(r.id);
    let right = `<strong>${f(rate)} / min</strong><small>${f(power)} kW</small>`;
    let more = `${h(r.maker)} &nbsp; · &nbsp; ${h(data.eras[r.era])}`;

    if (request && isSource()) {
      const needed = request.cargo[selected];
      const runs = Math.ceil(needed / quantity);
      destination = href(r.id, {count: 1, drive: 100, runs});
      const remaining = runs * quantity - needed;
      right = `<span><strong>${units(runs, "batch")}</strong><small>${remaining ? remaining + " spare" : "Exact quantity"}</small></span>`;
      more += ` &nbsp; · &nbsp; ${f(rate)}&nbsp;/&nbsp;min`;
    } else if (target && isSource()) {
      const size = Lines.supplier(line, target, r);
      const count = r.manual ? "1 suit" : `${size.count} × ${h(r.maker)}`;
      const extra = size.excess ? ` &nbsp; · &nbsp; ${size.excess} spare` : "";
      const balance = size.balance === 0 ? "Exact feed" :
        `${f(Math.abs(size.balance))} / min ${size.balance > 0 ? "spare" : "short"}`;
      more = `${count} &nbsp; · &nbsp; ${f(size.active)} kW &nbsp; · &nbsp; ${h(data.eras[r.era])}`;
      const detail = size.fits ? `${units(size.runs, "batch")}${extra}` : "Open base recipe";
      right = `<strong>${f(size.rate)} / min</strong><small>${detail}</small>`;
      if (size.fits) destination = href(r.id, size);
      right = `<span class="balance${size.balance < 0 ? " short" : ""}">${balance}</span><span>${right}</span>`;
    }
    return `<a class="related" href="${destination}" data-method="${r.id}">${drawing(r)}
      <span class="method"><b>${h(r.name)} ${label(r)}</b><small>${more}</small></span>
      ${target && isSource() ? right : `<span>${right}</span>`}${icon("open")}</a>`;
  }

  function connections() {
    const item = materials.get(selected);
    const available = k => item[k].filter(r => !line || r.id !== chosen.id);
    let intro;
    if (!line && !item.sources.length && !item.uses.length) {
      $("connections").innerHTML = `<h3>Field discovery</h3><p>Look for this find during an expedition. Check Research → Finds at the field desk for its record. No manufacturing recipe makes or consumes this item.</p>`;
      return;
    }
    const target = line && [...line.feed, ...line.out].find(row => row.id === selected);
    const aimed = target && isSource();
    const choices = available(way);
    const tabLabel = k => {
      const skip = line && item[k].some(r => r.id === chosen.id);
      if (k === "sources") return skip ? "Other sources" : "Sources";
      return skip ? "Other uses" : "Used by";
    };
    const tabs = ["sources", "uses"].map(k =>
      `<button data-tab="${k}" aria-pressed="${k === way}">${tabLabel(k)} · ${available(k).length}</button>`).join("");
    let title = line ? `<a class="product-link" href="#item/${item.id}">${h(item.name)} ${icon("open")}</a>` : "Related recipes";
    if (!choices.length) {
      intro = isSource() ? `No ${line ? "other " : ""}method makes ${h(item.name.toLowerCase())}.` :
        `No ${line ? "other " : ""}recipe uses this item. Construction, research and deliveries may still need it.`;
    } else if (request && isSource()) {
      intro = `For ${h(request.name)}, choose one method to make ${request.cargo[item.id]} × ${h(item.name)}. Opens at 100% with the full batch count.`;
    } else if (aimed) {
      intro = `Each source is sized for ${f(target.rate)} / min and ${units(target.units, "unit")} per order. Open one to see its line at 100% drive.`;
    } else {
      const action = isSource() ? "produces" : "uses";
      intro = `Each rate shows how much one machine or suit ${action} at 100% drive.`;
    }
    const field = {
      mineral_fines: "Fit a sieve on a process with enough mineral waste and keep one output slot free.",
      log: "Recover field records from survey sites.",
      inclusion: "Explore the lunar surface and caves for refractory inclusions.",
      crystal: "Explore the lunar surface and caves for crystals.",
      instrument: "Recover scientific instruments while exploring. Study one to unlock a recovered method.",
      frost: "Scan for shallow ice and mount an oxygen station on the patch. The probe taps the ice directly.",
      ration: "Your landing pack has five emergency rations. Eat in breathable air to restore full health.",
      produce: "Supply a greenhouse with power and water. Pick a ripe crop for 35 health or save two for cooking.",
      meal: "Bring two fresh crops to a working galley. Eat the meal in breathable air to restore full health.",
      spent_kit: "Collect spent life-support kits from occupied homes and return them to a purifier.",
      warm_water: "Pipe water through a hot machine with a cooling jacket. Its return water carries heat to a radiator or a heat exchanger.",
      morrow_probe: "Follow the Morrow Traverse echo to Lacuna Gallery and recover the instrument.",
      sable_probe: "Follow the Sable Survey echo to Silver Lung and recover the instrument.",
      water: "A powered oxygen station melts one water unit every 30 seconds. Connect a hose to the inlet at Hearth."
    };
    if (isSource() && field[item.id]) intro = field[item.id] + (choices.length ? " " + intro : "");
    if (isSource() && ["ore", "silica", "basalt"].includes(item.id) && (!line || byMethod.get(chosen.id).manual)) {
      intro = "At First Breath, scan for loose samples and mine by hand. " + intro;
    }
    $("connections").innerHTML = `<div class="section-title"><h3>${title}</h3><div class="switch">${tabs}</div></div>
      <p>${intro}</p><div class="methods">${choices.map(r => related(r, target)).join("")}</div>`;
  }

  function refreshControls(typing = false) {
    for (const button of $("page").querySelectorAll("[data-speed]")) {
      button.setAttribute("aria-pressed", Number(button.dataset.speed) === line.drive);
    }
    if (!typing) {
      if ($("machines")) $("machines").value = line.count;
      $("batches").value = line.runs;
    }
    for (const button of $("page").querySelectorAll("[data-step]")) {
      const input = $(button.dataset.change);
      button.disabled = button.dataset.step === "-1" ? input.valueAsNumber <= Number(input.min) : input.valueAsNumber >= Number(input.max);
    }
  }

  function update(delta = {}, typing = false) {
    const r = byMethod.get(chosen.id);
    line = Lines.calculate(data, r, delta.count ?? $("machines")?.value ?? line.count,
      delta.drive ?? line.drive, delta.runs ?? $("batches").value);
    refreshControls(typing);
    renderFlow(r);
    if (!typing) history.replaceState({cursor}, "", href(r.id, line));
  }

  // A feeder may be outside the current search. A visit keeps the previous
  // index and position so an upstream calculation does not erase the work.
  const visitsByStep = [];
  const filterIds = ["search", "maker", "era", "kind"];
  function remember() {
    visitsByStep[cursor] = {
      indexType, filters: filterIds.map(id => $(id).value),
      position: $("results").scrollTop, top: $("sheet").scrollTop,
      selected, way, title: document.title.split(" · Process book")[0]
    };
  }

  function restore(entry) {
    if (!entry) return;
    filterIds.forEach((id, i) => { $(id).value = entry.filters[i]; });
    index(entry.indexType, true);
    $("results").scrollTop = entry.position;
    selected = entry.selected;
    way = entry.way;
    if (line) renderFlow(byMethod.get(chosen.id));
    else if (chosen.type === "item") connections();
    $("sheet").scrollTop = entry.top;
  }

  function route() {
    const [path, params] = location.hash.substring(1).split("?");
    let [type, id] = path.split("/");
    const onItem = type === "item" && materials.has(id);
    const onOrder = type === "order" && byOrder.has(id);
    if (!onItem && !onOrder && (type !== "recipe" || !byMethod.has(id))) {
      type = "recipe";
      id = "press";
    }
    const info = onItem ? materials : onOrder ? byOrder : byMethod;
    const record = info.get(id);
    chosen = {type, id};
    document.title = `${record.name} · Process book · Lunar Frontier`;
    $("prior").disabled = !cursor;
    $("next").disabled = cursor === visits;
    $("prior").title = visitsByStep[cursor - 1] ? "Back to " + visitsByStep[cursor - 1].title : "Back";
    $("next").title = visitsByStep[cursor + 1] ? "Forward to " + visitsByStep[cursor + 1].title : "Forward";
    $("trail").innerHTML = onItem ? "Material index" : record.era === data.eras.length - 1 ? "After departure" : `Phase ${phase(record)}`;
    const number = (onItem ? items : onOrder ? orders : recipes).indexOf(record) + 1;
    $("folio").textContent = `${onItem ? "MAT" : onOrder ? "REQ" : "PROC"}  /  ${String(number).padStart(3, "0")}`;

    const q = new URLSearchParams(params);
    const source = byOrder.get(q.get("order"));
    request = onItem && source?.cargo[id] ? source : null;
    const kit = data.equipment[q.get("install")];
    const count = Number(q.get("n"));
    if (onItem && Number.isInteger(count) && count > 0 && count <= Lines.MAX_MACHINES && kit?.cost?.[id]) {
      request = {name: count + " × " + kit.name, cargo: {[id]: count * kit.cost[id]}};
    }
    if (onItem || onOrder) {
      line = null;
      if (onItem) material(id);
      else orderSheet(record);
    } else {
      line = Lines.calculate(data, record, q.get("n"), q.get("d"), q.get("b"));
      setup(record);
    }
    if (indexType !== type) index(type);
    else {
      const previous = $("results").querySelector("[aria-current]");
      if (previous) previous.removeAttribute("aria-current");
      const row = $("results").querySelector(`[href="#${type}/${id}"]`);
      if (row) row.setAttribute("aria-current", "page");
      else index(type);
      showPosition();
    }
    $("sheet").scrollTop = 0;
  }

  function visit(hash) {
    if ($("notes").open) $("notes").close();
    drawer(false);
    if (hash !== location.hash) {
      remember();
      visits = ++cursor;
      visitsByStep.length = cursor;
      history.pushState({cursor}, "", hash);
    }
    route();
    $("sheet").focus({preventScroll: true});
  }

  function init() {
    const machines = [...new Set(recipes.map(r => r.maker))].sort();
    for (const maker of machines) $("maker").add(new Option(maker, maker));
    data.eras.forEach((name, i) => {
      if (recipes.some(r => r.era === i)) $("era").add(new Option(`${String(i + 1).padStart(2, "0")} · ${name}`, i));
    });

    $("show-recipes").onclick = () => index("recipe");
    $("show-items").onclick = () => index("item");
    $("show-orders").onclick = () => index("order");
    $("clear").onclick = () => { index(indexType); $("search").focus(); };
    $("finder").oninput = () => rebuildList();
    $("finder").onsubmit = e => {
      e.preventDefault();
      $("results").querySelector("a")?.click();
    };
    $("browse").onclick = () => drawer(true);
    $("return").onclick = $("scrim").onclick = () => { drawer(false); $("browse").focus(); };
    mobile.addEventListener("change", () => drawer(false));
    $("prior").onclick = () => { if (cursor > 0) history.back(); };
    $("next").onclick = () => { if (cursor < visits) history.forward(); };
    $("print").onclick = () => window.print();
    $("help").onclick = () => {
      $("dialog-title").textContent = "Using the book";
      $("contents").replaceChildren($("guide").content.cloneNode(true));
      $("tier-note").textContent = `Belts and pipes carry up to ${data.rates.join(", ")} units per minute from T1 to T${data.rates.length}. Route suggestions assume one dedicated path per material at a steady flow. Leave headroom for merges and peaks. Check uphill pressure in the game.`;
      $("notes").showModal();
    };
    $("close").onclick = () => $("notes").close();
    document.addEventListener("change", e => {
      const key = e.target.dataset.tick;
      if (key) e.target.checked ? ticks.add(key) : ticks.delete(key);
    });
    document.addEventListener("toggle", e => {
      const key = e.target.dataset.list;
      if (key) e.target.open ? openLists.add(key) : openLists.delete(key);
    }, true);

    document.addEventListener("click", e => {
      const link = e.target.closest('a[href^="#"]');
      if (!link || e.button || e.metaKey || e.ctrlKey || e.altKey || e.shiftKey) return;
      e.preventDefault();
      visit(link.getAttribute("href"));
    });
    $("page").addEventListener("click", e => {
      const row = e.target.closest("[data-linked],tr.in,tr.out");
      if (row) {
        const button = row.closest("tr").querySelector("[data-linked]");
        selected = button.dataset.linked;
        way = preferred(selected);
        for (const b of $("flow").querySelectorAll("[data-linked]")) {
          b.setAttribute("aria-pressed", b === button);
          b.closest("tr").classList.toggle("active", b === button);
        }
        connections();
        const pane = $("connections");
        if (mobile.matches || pane.getBoundingClientRect().top > innerHeight - 140) {
          pane.scrollIntoView({block: "nearest"});
        }
        return;
      }
      const b = e.target.closest("button");
      if (!b) return;
      if (b.dataset.speed) update({drive: Number(b.dataset.speed)});
      if (b.dataset.change) {
        const key = b.dataset.change === "machines" ? "count" : "runs";
        update({[key]: line[key] + Number(b.dataset.step)});
      }
      if (b.dataset.tab) {
        way = b.dataset.tab;
        connections();
        $("connections").querySelector(`[data-tab="${way}"]`).focus({preventScroll: true});
      }
    });
    $("page").oninput = e => {
      if (e.target.matches('input[type="number"]') && e.target.value && e.target.validity.valid) update({}, true);
    };
    $("page").onchange = e => { if (e.target.matches('input[type="number"]')) update(); };
    document.addEventListener("keydown", e => {
      if (e.metaKey || e.ctrlKey || e.altKey || $("notes").open) return;
      if (e.key === "/" && !e.target.matches("input,select")) {
        e.preventDefault();
        drawer(true);
        $("search").focus();
        $("search").select();
      } else if (e.key === "Escape" && document.body.classList.contains("browsing") && !$("search").value) {
        e.preventDefault();
        $("return").click();
      } else if (e.key === "Enter" && e.target.matches('input[type="number"]')) {
        e.preventDefault();
        update();
        e.target.select();
      } else if (e.key === "ArrowDown" && e.target === $("search")) {
        e.preventDefault();
        $("results").querySelector("a")?.focus();
      } else if (e.target.closest("#results") && ["ArrowUp", "ArrowDown", "Home", "End"].includes(e.key)) {
        e.preventDefault();
        const list = $("results");
        ({ArrowUp: e.target.previousElementSibling || $("search"), ArrowDown: e.target.nextElementSibling,
          Home: list.firstElementChild, End: list.lastElementChild}[e.key])?.focus();
      }
    });
    history.replaceState({cursor}, "", location.hash || "#recipe/press");
    window.addEventListener("popstate", e => {
      remember();
      const target = e.state?.cursor;
      if (Number.isInteger(target) && target >= 0 && target <= visits && visitsByStep[target]) cursor = target;
      else {
        cursor = visits = 0;
        visitsByStep.length = 0;
      }
      if ($("notes").open) $("notes").close();
      drawer(false);
      route();
      restore(visitsByStep[cursor]);
    });
    drawer(false);
    route();
  }
  init();
})();
