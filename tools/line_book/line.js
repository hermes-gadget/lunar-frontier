/* One line at a time, with no dependency on a colony or on the DOM. */
"use strict";
const Lines = (() => {
  const MAX_MACHINES = 999;
  const MAX_BATCHES = 99999;
  const bounded = (value, max, missing) => {
    if (value === "" || value == null || !Number.isFinite(Number(value))) return missing;
    return Math.min(max, Math.max(1, Math.trunc(value)));
  };

  function transfer(rates, units, seconds, fluid) {
    // Use the unrounded rational rate for the tier boundary.
    const lanes = Math.ceil(units * 60 / (seconds * rates.at(-1)));
    const tier = 1 + rates.findIndex(limit => limit * lanes * seconds >= units * 60);
    return {kind: fluid ? "Pipe" : "Belt", tier, lanes, limit: lanes * rates[tier - 1]};
  }

  function calculate(data, recipe, machines, speed, batches) {
    const count = recipe.manual ? 1 : bounded(machines, MAX_MACHINES, 1);
    const runs = bounded(batches, MAX_BATCHES, 10);
    const [drive, cycle, kw] = recipe.settings.find(s => s[0] === Number(speed)) || recipe.settings[0];
    const row = ([id, qty]) => ({
      id, qty, rate: 60 * qty * count / cycle,
      units: qty * runs, kg: qty * runs * data.items[id].mass,
      link: recipe.manual ? null : transfer(data.rates, qty * count, cycle, data.items[id].fluid),
    });
    return {
      count, runs, drive, cycle, active: kw * count, duration: Math.ceil(runs / count) * cycle,
      kwh: kw * cycle * runs / 3600, orders: Math.floor(runs / count), extra: runs % count,
      feed: Object.entries(recipe.feed).map(row), out: Object.entries(recipe.out).map(row),
    };
  }

  function supplier(line, input, recipe) {
    const [drive, seconds, power] = recipe.settings.find(s => s[0] === 100);
    const produced = recipe.out[input.id];
    const wanted = input.qty * line.count * seconds;
    const available = produced * line.cycle;
    const count = recipe.manual ? 1 : Math.ceil(wanted / available);
    const runs = Math.ceil(input.units / produced);
    return {
      count, runs, drive, active: power * count,
      rate: produced * 60 * count / seconds,
      balance: (available * count - wanted) * 60 / (line.cycle * seconds),
      excess: runs * produced - input.units,
      fits: count <= MAX_MACHINES && runs <= MAX_BATCHES,
    };
  }

  // List dependencies first. Accumulate demand in reverse so that two parts
  // sharing a component also share its last (partially used) batch.
  function byHand(materials, cargo, count = 1) {
    const raw = new Set(["ore", "basalt", "silica"]);
    const visiting = new Set(), methods = new Map(), need = new Map();
    function include(id) {
      if (raw.has(id) || methods.has(id)) return true;
      if (visiting.has(id)) return false;
      const candidates = materials.get(id).sources.filter(r => r.manual && !r.recovered);
      if (candidates.length !== 1 || Object.keys(candidates[0].out).length !== 1) return false;
      const recipe = candidates[0];
      visiting.add(id);
      if (!Object.keys(recipe.feed).every(include)) return false;
      visiting.delete(id);
      methods.set(id, recipe);
      return true;
    }
    for (const [id, units] of Object.entries(cargo)) {
      if (!include(id)) return null;
      need.set(id, units * count);
    }
    const steps = [];
    let seconds = 0;
    for (const [id, recipe] of Array.from(methods).reverse()) {
      const runs = Math.ceil(need.get(id) / recipe.out[id]);
      const spare = recipe.out[id] * runs - need.get(id);
      for (const [input, qty] of Object.entries(recipe.feed)) {
        need.set(input, (need.get(input) || 0) + runs * qty);
      }
      steps.unshift({id, recipe, runs, spare});
      seconds += recipe.settings[0][1] * runs;
    }
    const gather = Array.from(raw, id => ({id, units: need.get(id)})).filter(row => row.units);
    return {gather, steps, seconds};
  }

  function clean(text) {
    return String(text).normalize("NFKD").toLowerCase().replaceAll("aluminum", "aluminium")
      .replaceAll("sulfur", "sulphur").replace(/[^a-z0-9]+/g, " ").trim();
  }

  function index(data) {
    const items = Object.entries(data.items).map(([id, item]) => ({id, ...item, sources: [], uses: [], demand: []}));
    const materials = new Map(items.map(item => [item.id, item]));
    const aliases = {oxygen: "o2", hydrogen: "h2", oxygen_liquid: "lox o2", hydrogen_liquid: "lh2 h2"};
    const byName = (a, b) => a.name.localeCompare(b.name, "en") || a.era - b.era;
    const recipes = data.recipes.slice().sort(byName);
    const byMethod = new Map();
    for (const material of items) {
      material.search = clean([material.name, material.id, aliases[material.id] || ""].join(" "));
    }
    for (const r of recipes) {
      const made = Object.keys(r.out).map(key => materials.get(key));
      const needs = Object.keys(r.feed).map(key => materials.get(key));
      made.forEach(item => item.sources.push(r));
      needs.forEach(item => item.uses.push(r));
      r.method = r.discovery ? "expedition" : r.recovered ? "recovered" : "standard";
      r.search = clean([r.name, r.maker, data.eras[r.era], r.method, r.discovery,
                        ...made.concat(needs).map(m => m.search)].join(" "));
      byMethod.set(r.id, r);
    }
    const byEra = (a, b) => Number(a.recovered) - Number(b.recovered) || a.era - b.era || byName(a, b);
    for (const material of items) {
      material.sources.sort(byEra);
      material.uses.sort(byEra);
    }
    const orders = data.orders;
    const byOrder = new Map();
    for (const request of orders) {
      byOrder.set(request.id, request);
      const words = [request.name, request.group, data.eras[request.era]];
      for (const part of Object.keys(request.cargo)) {
        const item = materials.get(part);
        item.demand.push(request);
        words.push(item.search);
      }
      for (const part of Object.keys(request.extract || {})) words.push(materials.get(part).search);
      request.search = clean(words.join(" "));
    }
    return {recipes, items: items.sort(byName), byMethod, materials, orders, byOrder};
  }

  function matches(rows, query, equipment = "", era = "", kind = "") {
    const words = clean(query).split(" ");
    return rows.filter(r => (!equipment || r.maker === equipment)
      && (era === "" || r.era === Number(era))
      && (!kind || r.method === kind)
      && words.every(w => r.search.includes(w)));
  }
  return {MAX_MACHINES, MAX_BATCHES, calculate, supplier, byHand, index, matches};
})();
if (typeof module !== "undefined") module.exports = Lines;
