# South Pole 2.0 verification report

**Game revision [5d49d39c8ce0](https://github.com/hermes-gadget/lunar-frontier/commit/5d49d39c8ce06a662e0b97caa38c4053af101872) · 27 December 2026**

[Start playing](FRONTIER.md) · [Scope](RELEASE_SCOPE.md) · [Gallery](GALLERY.md) · [Campaign evidence](CAMPAIGN_QA.md) · [Detailed ledger](QA.md) · [Defect history](DEFECTS.md)

The portable builds are local. The repository also includes tests, documentation and companion generators added after the game export. To reproduce this exact source revision use the commit above. **Close the old game and copy its [colonies directory](PACKAGING.md#protect-an-earlier-campaign) elsewhere first.** A normal 2.0 launch removes recognised version 1 slots and recovery copies.

## What the playthroughs established

| Run | Method | Reached | Limits |
|---|---|---|---|
| Landing Bench, 115810 | Scripted player inputs, Low OpenGL, 128 cold starts, same colony, 127 matched save handoffs | All nine campaign eras, departure and two surface jobs. 5,580 checks. The release reader also passed 4,980 archive checks. | Recorded on [a097b7a](https://github.com/hermes-gadget/lunar-frontier/commit/a097b7aac7861aef3ce0faf0758f20f9d22eb3e0). The route was known and shifts advanced time. |
| Frost Basin, 798855 | A separate agent played from a fresh landing, using the visible game and virtual gamepad inputs at 1280 × 720 Low, 110% interface and 120% captions | Era 07 at 04:05:43 on the pause counter. Both cryogenic objectives restored at 8/8, with 19 Sundials connected to a 41-station grid. | Builds 82cced8 → 5ee53e3 → 5244e06. Simulation paused between input sequences. The 75 kW hold, flight hardware shipment and final two eras were still outstanding. |
| Continued service | Headless player controls, two branches of the paid Landing Bench route on 6c18d1a with additional replay tests | Quick turn, Two towers and Triple watch. Six paid receipts, both pads and earned prints survived reload. [791 checks and times](CAMPAIGN_QA.md#continuing-a-paid-campaign-after-departure). | These are separate continuations of recorded saves. The two approaches cannot be added to the main route as extra campaign hours. |

**The 12–20 hour first-play target is unverified.** On the scripted route the in-game clock reached Mars at 15:57:40. The 128 replay processes took 3:33:16 in total, including loads and captures. The independent pilot used a different route and stopped short of the end. No human completion time was measured.

### Independent control trial

The pilot reached a pressurised Hearth at 00:02:39, deposited the first automated frame at 00:06:58, built Kestrel at 00:26:25 and entered Connected Settlements at 00:56:31. A 4.87 km Northglass trip took 1:00:36 of colony time. Era 07 began at 03:36:00. Movement and driving required decisions about visibility, ramp clearance, cargo, charging and the sunlight window. The pilot found the need to reverse on recovery jacks and to duck around low pipework difficult to recognise.

The new build was checked against two of the pilot's actual saves. The controller opened the programme, forecast and liquid objective. With nine connected arrays and zero sunlight, Plant 092 showed 0 kW now, 41.4 kW peak and 33.6 kW needed. With 19 arrays, peak output was 87.4 kW and the identified constraint was ridge shadow. This verifies the diagnostic. The required minute of real generation was still unearned in that save. Liquid production counted without requiring a separate reservoir.

### Why some earlier screenshots look different

The [flight log](../tools/flight_log/README.md) includes 672 original PNGs from the first scripted campaign. It uses recorded capture events to order frames within a chapter. Three return-drive chapters have a title frame only. The independent controller gallery includes 296 annotated images from the earlier versions, and three later frames from the same saves. The 20-still [gallery](GALLERY.md) and [First Breath](FOOTAGE.md) were recorded separately at their stated quality settings. None measures frame pacing on the target PC.

## Portable packages

| File | Bytes | SHA-256 |
|---|---:|---|
| Linux x86-64 ZIP | 805,712,259 | `45f386a662fdd43cbf1d1c56592d244ef46d6d33c7240a91b9d745eaf2e6d102` |
| Windows x86-64 ZIP | 812,838,952 | `ad21d201338117cc0cf85de564fa479d018392b9811d7a1967b441becf977f38` |
| Shared LunarFrontier.pck | 786,345,328 | `122ae3f7ddc57f11807a905971d77dc5815ae74748fd1c9c4396f6a509faea30` |

Each exported game passed a 1,090-resource audit. The two packages matched on all six shared files. Both ZIPs were extracted to a second location, verified against the outer and inner checksums and compared with the staged directories. The Linux launcher retained its executable bit. Windows checks covered PE32+, x86-64, imports and contents only. The Windows executable is unsigned.

An independently imported checkout rebuilt both desktop packages on 567af57, then exported the current game pack from 5d49d39. In both comparisons, 1,935 of 2,049 resources matched byte for byte. The remaining 114 compiled scenes matched outside their 1,742 generated node IDs after decompression. This is a [resource-level comparison](PACKAGING.md#check-a-cold-rebuild). Only the listed SHA-256 values identify these exact copies.

### Native Linux checks

The [native probe](PACKAGING.md#verify-a-native-linux-package) used XTest in a private Xvfb display and fresh data directories. The release executable ran in OpenGL compatibility at 960 × 540 on Low. It used dummy audio and controlled frame sampling.

* On a fresh Landing Bench campaign, seed 160836, it selected the district, descended, scanned, opened the chart, inventory, fabricator and construction pages, walked 8.78 m, saved and quit from the menu. A second process restored the same location, zero sites, zero links and zero crew.
* Starting from the paid `transfer_fuel` save, XTest selected Spaceport and authorised Flight 03. The unskipped sequence ran for 114.7 simulated seconds before the departure autosave. A new process restored free play, three paid flight records, all three crew, 71 sites and 92 links. The outer run of several commands ended with status 143 while this separate probe continued through a successful readback. The next probe ran separately. The fresh start and departure produced 16 and 29 captures respectively.
* From `transfer_order`, the probe inspected a mature colony before departure, opened its map, pack, fabricator and construction pages, then checked the quick save in a second process. Position, site and link IDs, cargo history and three crew matched at colony times 49,785.6 and 49,785.8 seconds. Its outer shell also ended with status 143. The independent child finished both menu exits and the save comparison. The virtual display produced an unsupported VSync warning on each launch.
* The full validation benchmark ran all five scenes using the extracted Linux executable. It verified 959 habitat, 1,260 factory, 1,440 construction, 3,240 crossing and 2,160 ignition samples, including raw logs and unchanged pre-existing profile data. The command session ended with status 143 after the benchmark wrote its success record. The separate archive check was run again to completion.
* On 567af57 the packaged benchmark runner also completed a rendered Vulkan Low smoke pass through all five scenes and wrote a PNG and CSV for each. All five captures were inspected. The final 5d49d39 Linux ZIP repeated the Vulkan Low test at 960 × 540. All five scenes completed with eight measured frames each, and all five captures were inspected. This shared Linux host uses software rendering.

## Release regressions

The verification workspace was reimported in Godot 4.8 stable. All 4,319 tracked files there matched the Git objects for the packaged revision. The [Frontier suite](../tools/check.sh) contains 133 groups. **All 133 passed.** Each group used a private profile and one headless process. Three groups could run in parallel. The runner stopped with status 143 after 90 recorded successes. All 43 remaining groups, including three interrupted ones, were started again. The result manifest was checked against the exact list in the script. No group was counted twice.

Three accelerated groups reported Jolt’s maximum-job warning. Repeating `contact`, `ankle_steps` and `jack_arc` without fixed-frame acceleration at a 120 fps cap produced 27, 44 and 56 passing checks respectively, with no warnings. This leaves a reason to monitor physics load during unrestricted play.

From an imported checkout, run `tools/check.sh --frontier` for the same group list. The packaging, archive comparison, flight-log and benchmark host checks add 19 Python tests. They all passed.

## Scale and hardware limits

The host reported Ubuntu 24.04.5, a Ryzen 7 5825U, 12 available logical CPUs and 19.5 GiB of RAM. The rendered scale study used llvmpipe. The following are short staged samples on 6c18d1a. The reported p95 is the simulation update **with grid work**, in milliseconds. It excludes rendering time.

| Machines | Headless p95, 24 grid samples | Low OpenGL p95, 12 grid samples |
|---:|---:|---:|
| 100 | 5.38 | 13.99 |
| 500 | 31.18 | 44.13 |
| 2,000 | 141.45 | 190.39 |

The staged settlements restored production, cargo, pressure, terrain and traffic. The largest case exceeded one 100 ms simulation interval on grid updates. Large-factory hitches are a real risk. The short samples and other work on this host limit comparisons. Collect real frame times, driver and GPU telemetry on Fedora before selecting an optimisation target.

## Companion checks

The [process book](../tools/line_book/README.md) rebuilt to the same 29,211,739 bytes. The arithmetic and content checks covered 363 methods, 244 items, 22 requests, 1,767 machine settings, 26,790 flow rows and 63,650 direct supplier comparisons. Each of 28 field-fabrication examples was checked from an empty pack. Chromium passed 150 interactions at each of 1280 × 720 and 390 × 844. These are browser viewports. The planner assumes steady supply and adequate cooling and never reads a player's inventory.

The flight log archive passed a readback comparison of all 808 entries. The viewer passed 23 navigation, ordering and bookmark checks at both 1360 px and 390 px wide. The Linux checkpoint helper uses a new temporary profile per invocation. Six tests with a dummy executable checked isolation, altered saves, symlink handling, capture order and archive validation.

The native probe also used the distributed helper's `prepare` function to copy Chapter 001 into a fresh profile. The Linux release reopened inside Hearth, saved, exited and continued from the profile in a second process. The original log checkpoint was unchanged. The new quick save retained one site, no links and no crew. This exercised the helper’s profile preparation with the test renderer and XTest launch options.

## Still open

1. Run the [native target benchmark](BENCHMARK.md) on the Fedora RTX 4060 Ti and repeat on Windows. Check 2,000-machine grid updates and sustained driving with the actual display and driver.
2. Complete the [Windows launch and restore sequence](PACKAGING.md#verify-on-windows), including an unsigned executable start, graphics rollback and hotplug. Verify gamepad response on physical hardware and listen to the radio and mix on speakers or headphones.
3. Measure an unaided complete campaign and verify the late freight, flight and crew pacing with a first-time player. Evaluate rover recovery and crowded industrial aisles on that route.
