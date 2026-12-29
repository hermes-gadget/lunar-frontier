/* Optional verification for the generated file. Requires Node 20+ and no packages. */
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const Lines = require("./line.js");

const html = fs.readFileSync(process.argv[2] || path.join(
  __dirname, "../../dist/Lunar-Frontier-Process-Book.html"), "utf8");
const json = html.match(/<script type="application\/json" id="catalogue">([^<]+)<\/script>/);
assert(json, "Missing inline game catalogue");
assert(!/<(?:img|script)\b[^>]*src="(?!data:)|<link\b/i.test(html), "External asset");
assert(!/<(?:iframe|form[^>]*action=)/i.test(html), "External action");
assert(!/\{\{[a-z]+\}\}/.test(html), "Unexpanded template");
for (const name of ["line.js", "book.js"]) {
  assert(html.includes(fs.readFileSync(path.join(__dirname, name), "utf8")), "Stale " + name);
}
const pngs = [...html.matchAll(/data:image\/png;base64,([A-Za-z0-9+/=]{45})/g)].map(match => {
  const header = Buffer.from(match[1], "base64");
  return [header.readUInt32BE(16), header.readUInt32BE(20)];
});
assert.deepEqual(pngs, [[4096, 4096], [1024, 512], [1440, 1440]]);
const data = JSON.parse(json[1]);
const {byMethod, recipes, materials, items, orders, byOrder} = Lines.index(data);
const eq = (actual, expected) => assert(Math.abs(actual - expected) < 1e-8, actual + " vs " + expected);
assert.equal(byMethod.size, data.recipes.length);
assert.deepEqual(data.rates, [15, 30, 60, 120, 240]);
assert.equal(byMethod.size, 374);
assert.equal(materials.size, 257);
assert.equal(Lines.matches(recipes, "", "", "", "recovered").length, 45);
assert.deepEqual(Lines.matches(recipes, "", "", "", "expedition").map(r => r.discovery).sort(), ["Morrow Traverse", "Sable Survey"]);
assert.equal(Lines.matches(recipes, "morrow", "", "", "expedition")[0].id, "fluxed_nickel");
assert.equal(Lines.matches(recipes, "sable", "", "", "expedition")[0].id, "recovered_silica");
assert.equal(Lines.matches(recipes, "", "", "", "standard").length, recipes.length - 47);
assert.equal(items.filter(x => !x.sources.length).length, 13);
assert.equal(recipes.filter(r => Object.keys(r.out).length > 1).length, 27);
assert.equal(Object.keys(data.equipment).length, 12);
assert.equal(orders.length, 23);
assert.equal(byOrder.size, orders.length);
assert.equal(orders.filter(r => r.group === "Research").length, 8);
assert.equal(orders.filter(r => r.group === "Surface contract").length, 6);
for (const job of orders) {
  for (const [key, qty] of Object.entries(job.cargo)) {
    const item = materials.get(key);
    assert(item.demand.includes(job));
    assert(item.sources.some(recipe => !recipe.recovered && recipe.era <= job.era), job.name + " " + key);
    assert(Number.isInteger(qty) && qty > 0);
    assert(Lines.matches(orders, item.name).includes(job));
  }
}
assert.deepEqual(byOrder.get("flight").cargo, {tanker: 1, oxygen_liquid: 24, hydrogen_liquid: 24});
assert.deepEqual(byOrder.get("shipment_5").extract, {nickel: 8, zircon: 6});
assert.deepEqual(byOrder.get("shipment_5").cargo, {superalloy: 6, bit: 2});
assert.deepEqual(byOrder.get("surface_3").cargo, {suit_pack: 2, toolkit: 3});
assert.deepEqual(byOrder.get("surface_4").cargo, {air_loop: 1, seal_kit: 4});
const station = Lines.byHand(materials, byOrder.get("oxy_station").cargo);
assert.deepEqual(station.gather, [{id: "ore", units: 4}, {id: "basalt", units: 1}]);
assert.equal(station.seconds, 32);
assert.equal(station.steps.length, 5);
const landing = Lines.byHand(materials, byOrder.get("hearth").starter);
assert.deepEqual(landing.gather, [{id: "ore", units: 10}, {id: "basalt", units: 4}, {id: "silica", units: 2}]);
assert.deepEqual({...byOrder.get("hearth").starter, liner: 1, regulator: 1, cartridge: 1}, byOrder.get("hearth").cargo);
const home = Lines.byHand(materials, byOrder.get("hearth").cargo);
assert.deepEqual(home.gather, [{id: "ore", units: 15}, {id: "basalt", units: 8}, {id: "silica", units: 4}]);
assert.equal(home.seconds, 149);
assert.equal(home.steps.length, 9);
assert.equal(Lines.byHand(materials, byOrder.get("flight").cargo), null);
assert.equal(Lines.byHand(materials, data.equipment.press.cost).seconds, 27);
assert.equal(Lines.byHand(materials, data.equipment.press.cost, 2).seconds, 49);
assert.equal(Lines.byHand(materials, data.equipment.digger.cost).seconds, 28);
// Replay the checklist from an empty pack. Verify there is no borrowing
// from a later step and no unused batch in the finished inventory.
function replay(cost, count) {
  const plan = Lines.byHand(materials, cost, count);
  if (!plan) return 0;
  const pack = new Map(plan.gather.map(row => [row.id, row.units]));
  const consume = (needs, times) => {
    for (const [id, units] of Object.entries(needs)) {
      assert(pack.get(id) >= times * units, "Missing intermediate " + id);
      pack.set(id, pack.get(id) - times * units);
    }
  };
  for (const {recipe, id, runs} of plan.steps) {
    assert(recipe.manual && runs <= Lines.MAX_BATCHES && runs > 0);
    consume(recipe.feed, runs);
    pack.set(id, runs * recipe.out[id]);
  }
  consume(cost, count);
  for (const {id} of plan.gather) assert.equal(pack.get(id), 0);
  for (const {id, spare, recipe} of plan.steps) {
    assert.equal(pack.get(id), spare);
    assert(spare < recipe.out[id]);
  }
  return 1;
}
assert.equal(replay(byOrder.get("hearth").starter, 1), 1);
assert.equal(orders.reduce((n, job) => n + replay(job.cargo, 1), 0), 4);
for (const count of [1, 2, 3, 10, Lines.MAX_MACHINES]) {
  assert.equal(Object.values(data.equipment).reduce((n, m) => n + replay(m.cost, count), 0), 5);
}
const drawings = new Set();
for (const item of items) {
  assert(item.mass > 0);
  assert(item.tile >= 0 && item.tile < (item.rock ? 8 : 256));
  assert(Lines.matches(items, item.name).includes(item));
  drawings.add([item.rock, item.tile].join("/"));
}
assert.equal(drawings.size, items.length);
for (const machine of Object.values(data.equipment)) {
  assert(machine.tile >= 0 && machine.tile < 100);
  for (const [item, units] of Object.entries(machine.cost)) {
    assert(materials.has(item) && units > 0, machine.name);
  }
}
let settings = 0, rows = 0, connections = 0;
for (const r of recipes) {
  const choices = Lines.matches(recipes, r.name, r.maker, String(r.era), r.discovery ? "expedition" : r.recovered ? "recovered" : "standard");
  assert(choices.includes(r), r.id);
  assert(r.manual || data.equipment[r.machine].era <= r.era);
  assert.deepEqual(r.settings.map(row => row[0]), r.manual ? [100] : [100, 90, 75, 50, 25]);
  for (const [drive, cycle, kw] of r.settings) {
    ++settings;
    assert(cycle > 0 && (r.manual ? kw === 0 : kw > 0));
    eq(kw, r.settings[0][2] * (0.1 + 0.009 * drive));
    if (!r.manual) assert(Number.isInteger(cycle * 2));
    for (const [machines, orders] of [[1, 1], [3, 11], [12, 6], [48, 53], [999, 99999]]) {
      const line = Lines.calculate(data, r, machines, drive, orders);
      const count = r.manual ? 1 : machines;
      eq(line.count, count);
      eq(line.active, count * kw);
      eq(line.kwh, orders * kw * cycle / 3600);
      eq(line.duration, cycle * Math.floor((orders + count - 1) / count));
      eq(line.orders * count + line.extra, orders);
      for (const side of ["feed", "out"]) {
        assert.equal(line[side].length, Object.keys(r[side]).length);
        for (const row of line[side]) {
          ++rows;
          const item = materials.get(row.id);
          const qty = r[side][row.id];
          assert((side === "out" ? item.sources : item.uses).includes(r));
          eq(row.rate, qty * count / cycle * 60);
          eq(row.units, qty * orders);
          eq(row.kg, orders * qty * item.mass);
          if (r.manual) assert.equal(row.link, null);
          else {
            const {kind, tier, lanes, limit} = row.link;
            assert.equal(kind, item.fluid ? "Pipe" : "Belt");
            assert(tier > 0 && limit >= row.rate - 1e-8);
            assert(lanes === 1 || (lanes - 1) * data.rates.at(-1) < row.rate - 1e-8);
            if (tier > 1) assert(data.rates[tier - 2] * lanes < row.rate - 1e-8);
          }
          for (const source of item.sources) {
            ++connections;
            const match = Lines.supplier(line, row, source);
            const supply = source.out[row.id] * 60 / source.settings[0][1];
            eq(match.rate, supply * match.count);
            eq(match.balance, match.rate - row.rate);
            if (source.manual) assert.equal(match.count, 1);
            else {
              assert(match.balance >= -1e-8);
              assert(match.balance < supply - 1e-8);
            }
            eq(match.excess, match.runs * source.out[row.id] - row.units);
            assert(match.excess >= 0 && match.excess < source.out[row.id]);
          }
        }
      }
    }
  }
}
const press = Lines.calculate(data, byMethod.get("press"), 1, 100, 10);
eq(press.duration, 180);
eq(press.kwh, 0.1275);
eq(press.feed[0].kg, 160);
eq(press.out[0].kg, 80);
const mine = Lines.supplier(press, press.feed[0], byMethod.get("ore"));
eq(mine.count, 1);
eq(mine.balance, 0);
eq(mine.runs, 20);
const clipped = Lines.calculate(data, byMethod.get("tanker"), "NaN", -1, -1);
eq(clipped.count, 1);
eq(clipped.drive, 100);
eq(clipped.runs, 1);
const ceiling = Lines.calculate(data, byMethod.get("press"), 5000, 90, 1e9);
eq(ceiling.count, Lines.MAX_MACHINES);
eq(ceiling.runs, Lines.MAX_BATCHES);
assert(Lines.matches(recipes, "aluminum").length);
assert(Lines.matches(recipes, "sulfur").length);
assert(Lines.matches(items, "lox").some(item => item.id === "oxygen_liquid"));
assert.deepEqual(Lines.matches(recipes, "zzzNoSuchRecipe"), []);
console.log("Verified", recipes.length, "recipes,", items.length, "materials,", orders.length, "orders,", settings,
  "drive settings,", rows, "flow rows,", connections, "direct supplier comparisons.");
