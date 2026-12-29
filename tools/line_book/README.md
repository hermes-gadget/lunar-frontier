# Offline process book

Open `Lunar-Frontier-Process-Book.html` in a current desktop or mobile browser. The file includes the catalogue, typeface and game drawings. It needs JavaScript and works without a server or connection. It never opens a save.

- **Recipes** searches by method, product, ingredient and equipment. Select a machine, phase or method type to narrow the list. The phase filter shows the first phase of each recipe.
- **Materials** shows direct sources, consuming recipes and associated shipments, research or surface contracts.
- **Orders** starts with the oxygen station and Hearth and includes six programme shipments, eight research projects, a paid Harrier flight and six repeating surface contracts. Select an ingredient, then a source, to size the batches for the full request. Check the game for stock and previous deliveries. Mine output goals count separately.

For a new settlement open **Orders**, choose **Oxygen station** or **Hearth H01**, then expand the matching checklist. Hearth shows the starter shell separately from the full cost of making a replacement pressure kit. Gather the listed samples and fabricate in order. The checklist shares intermediate batches across the whole order. Check off finished steps as you go. Your ticks last until you reload the page. This option also appears in **Build cost** when you can make the entire installation kit by hand.

Start with the sintering press. At 100% drive one press consumes two iron breccia every 18 seconds. One surface miner supplies exactly that much. Change the number of machines, adjust the drive and choose the breccia row. The source links size each candidate separately at full speed. Use Back to restore a previous search and line. Choose **Build cost** to see the parts for installing the machines. Select a part to see the batches needed.

Rates assume steady supply and cooling with no boosts. The active load runs every installed machine. Time and energy cover the requested batches only. A partial final round uses fewer machines. Each route suggestion sizes a dedicated belt or pipe from the unrounded flow. Allow for merges, pressure, startup and blocked co-products. See **How to read** inside the book for details.

## Build and check

From an imported checkout run the following on Linux with Python 3.10 or later and Godot 4.8.

```sh
python3 tools/line_book/build.py
python3 tools/line_book/build.py --check
```

The default destination is `dist/Lunar-Frontier-Process-Book.html`. Set `--out` to use another path. The generator reads Godot’s own catalogue, the same rounded machine cycles as the simulation and its active power at every drive setting. A stale Markdown process book stops generation. The check compares the entire file with a fresh export without replacing it.

For the optional arithmetic and catalogue audit use Node.js 20 or later. No packages are required.

```sh
node tools/line_book/check.js
```

An optional positional argument supplies a different HTML file. The audit checks the embedded artwork dimensions, item identities, order availability, starter example, power, whole-batch allocation, minimum carrier tiers and direct supplier counts.
