# Flight readiness benchmark

Start with the Fedora RTX 4060 Ti. Record the CPU, RAM, VRAM variant, OS, graphics driver, display mode and refresh rate. Repeat separately on Windows x86-64. Keep the power plan, display, application version and driver unchanged within each comparison. Use the native launcher on the machine being measured. Leave the game in the foreground and close unrelated graphics workloads.

## Run from an extracted package

The built-in route needs no additional software. It reloads a private reference colony for every scenario. Existing settings, save slots and player inputs are excluded. The run exits automatically. Escape stops it early. A partial report remains marked incomplete.

Linux example for one High run

```sh
./LunarFrontier.x86_64 --windowed --resolution 1920x1080 -- --benchmark=high
```

Windows PowerShell example

```powershell
.\LunarFrontier.exe --windowed --resolution 1920x1080 -- --benchmark=high
```

Use `low`, `medium`, `high`, `ultra` or `cinematic` after the equals sign. Add `--benchmark-smoke` after the separator for a short load and output check. Add `--benchmark-captures` to save the final frame of each section. Add `--benchmark-only=crossing` to repeat a single section. In source builds substitute `tools/lf` for the Linux executable. For a release comparison use the packaged binary.

### Compare automatically

The included `run_benchmark.py` requires Python 3.10 or later and uses the standard library. The first command on each system is a short check. The second measures Low through Ultra. Run `--quality cinematic` separately to measure 125% scene scale, which requests 1.56 times the native pixel count on Forward+. At normal game speed allow about three minutes per preset plus load time.

```sh
python3 run_benchmark.py --quality low --smoke --captures
python3 run_benchmark.py --resolution 1920x1080
```

```powershell
py -3 run_benchmark.py --quality low --smoke --captures
py -3 run_benchmark.py --resolution 1920x1080
```

Use a window that fits the desktop. The 1920 × 1080 starting point is a proposed comparison size. Record the actual reported output size and repeat at the screen's native size with `--fullscreen`. Use `--quality high --scene factory` to isolate a case. On multiple-GPU systems select the NVIDIA device to **measure** with `--gpu 0` or `--gpu 1`. This does not control where the game renders. Verify the reported adapter. Use `--gpu -1` to skip device telemetry. Only use `--silent` for functional tests on a machine without audio. Keep normal sound enabled for target measurements.

### Optional renderer comparisons

This build keeps **Motion 2×** and **DLSS frame generation** disabled. Motion still needs integrated visor and timing checks. The driver path needs physical presentation, latency and camera shutdown checks even on a custom renderer. The runner reports an incomplete comparison for unavailable features. Stock Godot also lacks the NVIDIA Streamline renderer needed for DLSS and DLAA. Only compare runs that report the requested features as active.

Specify `--scene habitat`, `--scene factory`, `--scene construction` or `--scene crossing` for surface rays, Motion 2× or an NVIDIA mode. The flight camera suspends interpolation. The orbital feed switches away from surface rays and uses FSR 2 for a DLSS window. The runner rejects comparisons that would mix these paths. Baseline and FSR 2 alone can still run all five scenes.

Run a baseline first. Repeat with one solar mode (`sun1`, `sun4`, `sun12`, `bounce`, `mirror`, `returns`) and optionally one image mode (`fsr2`, `motion`, `dlss`, `dlaa`, `dlss-g`). Each return mode also enables four solar samples. FSR 2 uses 67% scale and DLSS requests Quality except for native DLAA. The executable accepts the same names as repeated `--benchmark-feature=name` arguments after `--`. These temporary overrides never save player preferences. An unavailable or rejected request ends the comparison as incomplete.

```sh
python3 run_benchmark.py --quality high --scene factory
python3 run_benchmark.py --quality high --scene factory --feature sun4
python3 run_benchmark.py --quality high --scene factory --feature returns --feature fsr2
```

Inspect `requested_features` and each scene's `game.rendering` in the JSON. The recorder verifies advancing ray dispatches or Motion 2× midpoints during sampling. Use an on-foot or driving scene for Motion 2×, which suspends during flight. Driver frame generation requires the compatible NVIDIA renderer and device. Viewport acceptance only confirms the request. The frame CSV measures engine intervals. Measure driver presents and input latency independently on the display hardware before reporting a DLSS-G or Reflex result.

The runner writes `comparison.csv`, `reports.json`, host samples and logs in the comparison folder printed at launch. Each game report is in a sibling folder with its preset, UTC start time and process ID. Find the benchmarks directory at

* Linux — `~/.local/share/godot/app_userdata/Lunar Frontier/benchmarks/` unless XDG_DATA_HOME is set
* Windows — `%APPDATA%\Godot\app_userdata\Lunar Frontier\benchmarks\`

## What runs

The South Pole route runs inside the 16 × 16 km campaign. It uses three isolated fixtures based on seed 115810, each with three specialists. The train and workshop start with 71 installations and 91 or 92 links respectively. The science wing and launch use the 2.2 refit with 72 installations and 94 links. Each measured section follows four seconds of warmup. Scene loading, end captures and file writes are excluded from the frame samples.

For the 2.2 refit the benchmark colony received parts for an ice station on Landing Bench, a power lead from Bank 043 and a water hose to Hearth 002. We stocked the rack with 12 kits and ran the normal simulation until it passed both power tests and the five-minute crew watch. The original two paid flight receipts and the third loaded tanker are preserved. A benchmark checks the executable and supplies no evidence of an unaided campaign.

In 3.0, ignition pairs that surface save with Cairn from a separate shipyard test. All five Halcyon sections are installed and the watch is on duty. The first two legacy receipts stay in the flight log and give Halcyon no fuel. The third launch uses the original paid manifest and current clearance rules.

| Key | Seconds measured | What to watch |
|---|---:|---|
| habitat | 16 | Look around the pressurised science wing. Check the furniture, interior light and suited transition. The room must stay breathable. |
| factory | 21 | Pan along the transfer workshop as the next shipment moves through production. At least one batch must produce goods. |
| construction | 24 | Install eight Sundial arrays with the player placement tool. This section alone has unlimited materials. Terrain and placement rules still apply. |
| crossing | 54 | Ride the loaded ore express for at least 900 m. Watch terrain streaming and the passenger view as the train crosses the valley. |
| ignition | 36 | Launch the third tanker. The sequence must reach engine ignition and continue into ascent over the active colony. |

A smoke run checks a short sample in all five scenes. It places one array, checks that the train moves and that the launch clock advances. It ends before normal production and ignition times. Inspect the **game** section of each result for the actual distance, flight time, parcel count, number of arrays, crew count and pressure state.

Compare files with the same **route** value. New reports identify this route as `south_pole_v2`. The original lander benchmark is available with `--benchmark-legacy` for regression work and has a different workload. Those reports carry `rook_v1`. Results from earlier builds without a route key use the original lander.

## Read the numbers

1. Check `complete`, `validation_only`, renderer, actual VSync and size first. A short run, forced stepping, headless operation or software Vulkan cannot qualify the hardware. The benchmark requests uncapped output with VSync off. Repeat a run interrupted by desktop activity or a display change.
2. `results.json` gives wall-clock intervals between frame starts, with per-frame rows in the scene CSVs. Average FPS equals 1,000 divided by mean frame time in milliseconds. Percentiles use nearest rank. The 1% low uses the mean of the slowest 1% of frames rounded up to a whole sample and is omitted below 100 frames. Check the raw time series around each hitch.
3. [Godot viewport timings](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-cpu) cover rendering on the main viewport. CPU rendering excludes scripts, physics and independent viewport work. GPU values can arrive late. Overlap makes adding the CPU and GPU columns misleading. Blank timers mean unavailable samples. Godot video allocations are engine estimates. Release builds may not track the engine heap.
4. The runner samples the game process at about 500 ms. Process cores measure CPU seconds per wall second. The machine percentage divides by the logical processor count. Resident memory comes from [Linux procfs](https://www.kernel.org/doc/html/latest/filesystems/proc.html) or the [Windows working set](https://learn.microsoft.com/en-us/windows/win32/api/psapi/ns-psapi-process_memory_counters). Windows CPU time uses [GetProcessTimes](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getprocesstimes). These samples include any software rendering performed by the process.
5. If installed, [nvidia-smi](https://docs.nvidia.com/deploy/nvidia-smi/index.html) samples GPU utilization and memory for the selected **whole device**. Other apps affect both. The runner leaves unavailable counters blank. A half-second poll can miss a short spike. Check the sample counts and use platform profiling tools to investigate spikes.
6. The recorder saves separate texture and buffer peaks plus counts of [pipeline compilations](https://docs.godotengine.org/en/4.8/classes/class_performance.html) after warmup. The comparison CSV shows draw-time compilations. A blank entry indicates that the metric is unavailable. Zero means the renderer reported no compilations of that kind during the sample. Peaks may come from different frames, so compare them separately.

## Acceptance session

Keep one cold run with the first shader work. Repeat each quality at least twice after warmup, compare the same scene keys and note the run-to-run range. Look at median, 95th and 99th percentiles, the slowest frame, resident memory trend and available VRAM headroom. Compare the external time series against the raw frames. Do a separate visual pass with captures. Inspect moving edges, rocks crossing tile boundaries, glass, highlights and temporal trails. Low uses a 75% internal scale and Medium 90%. High and Ultra render at 100%. Check individual settings if a large difference needs explanation.

Manually verify the title, first EVA, first deployment, field desk, resolution trial, controller, audio and save continuation on each OS. Drive a full supply leg and play a normal shift on a large colony. Record any divergence in GPU device, power state, game revision, driver or input method alongside the data. Set performance targets after inspecting the target PC and display. The development renderer supplies visual and functional checks only.
