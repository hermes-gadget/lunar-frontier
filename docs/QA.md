# Verification ledger

## Foundations

* Godot 4.8.stable.official.6b1d9928d and Blender 4.5.18 LTS are installed. Original empty scaffold started in X11 via isolated Xvfb at 1280×720 Compatibility and 1920×1080 Forward+ with Mesa llvmpipe. This confirms renderer startup only. The OpenGL driver rejected a VSync change.
* Verified official Godot 4.8 template archive against the published SHA-512 digest and extracted Linux and Windows x86-64 release and debug templates outside the repository.

## Acceptance matrix

Track cold starts, controls on both devices, EVA and loaded vehicles, construction and refunds, power failures, logistics jams, campaign reachability, interrupted saves, menu recovery and long runs. Inspect each feature using player inputs and then retest fixes. Record evidence and the build used. Keep accelerated scenario tests distinct from fresh-play evidence.

## Hardware pass still required

Use a Fedora RTX 4060 Ti computer and record CPU, driver, RAM, VRAM, resolution, build and operating system. Run the same fixed route three times at each preset. Include arrival, the airlock, vehicle traversal, a busy construction site, an advanced settlement and launch. Record CPU and GPU times, frame-time percentiles, memory and hitches. Validate a native Windows run and physical gamepad separately. Development-machine timings provide no target performance guarantee.

## Surface study

* The first arrival time left Landing Bench in terrain shadow. Adjusted the projected local azimuth to 107.5° and tested the revised district. All eight site centres have valid normals and accessible level pads. Earth and Sun are above the hatch horizon. Cold Cut is shaded.
* Captured 960 × 540 Forward+ ground, overhead, ice-basin and long-lens Earth views in Godot on software Vulkan. First visual pass reveals excessive fine noise, shadow banding on slopes and missing exposed bedrock. The fine surface needs another pass before art acceptance.
* Terrain-only native development export succeeded with Godot 4.8 templates for Linux and Windows x86-64. Checked all four relief strips were in the pack, launched the Linux executable headlessly, and inspected the Windows PE32+ header. No Windows execution or packaged gameplay claim.
* Independently inspected cabin framing, access ramps, rover silhouette and initial exterior habitat render. First rover required a mechanical wheel and bumper redesign. First rock models had regular rippling, replaced with irregular fracture fields. In-game asset review remains open.

### Landing vehicles

* Blender prototype → revised master → GLB → Godot 4.8. Corrected overly smooth wheel guards and solid road tyres, a crossbar obstructing the cockpit readout, a label buried by a side console, and a collision between the crane load and rear starboard gear. The Blender sweep covers 63 discrete poses. Run `tools/lf --headless -s tests/structures.gd` for 237 additional game-side crane samples, the hatch endpoints, correct staging, cargo visibility, instrument text and six wheel contact datums.
* Captured Forward+ 960 × 540 and 1280 × 720 game views of the hatch, landing gear, cockpit and vehicle. The first interior blew out the plated labels. Reduced local energy and specularity. An A/B sequence isolating shadows, ambient occlusion, microdetail and caster bias traced the lines across the landing bed to grazing self-shadow. Shifted the height field in the shadow pass while keeping vehicle and gear bias low. Rechecked the near terrain and wheel contact at High.
* Independent High review confirms the view through the hatch, driver instrumentation and revised geometry. Track the distant terrain pattern and reflected glare separately. These are staged in-engine views. Actual walking and driving acceptance is outstanding.
