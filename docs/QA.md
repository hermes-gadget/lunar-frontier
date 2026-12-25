# Verification ledger

## Foundations

* Godot 4.8.stable.official.6b1d9928d and Blender 4.5.18 LTS are installed. Original empty scaffold started in X11 via isolated Xvfb at 1280×720 Compatibility and 1920×1080 Forward+ with Mesa llvmpipe. This confirms renderer startup only. The OpenGL driver rejected a VSync change.
* Verified official Godot 4.8 template archive against the published SHA-512 digest and extracted Linux and Windows x86-64 release and debug templates outside the repository.

## Acceptance matrix

Track cold starts, controls on both devices, EVA and loaded vehicles, construction and refunds, power failures, logistics jams, campaign reachability, interrupted saves, menu recovery and long runs. Inspect each feature using player inputs and then retest fixes. Record evidence and the build used. Keep accelerated scenario tests distinct from fresh-play evidence.

## Hardware pass still required

Use a Fedora RTX 4060 Ti computer and record CPU, driver, RAM, VRAM, resolution, build and operating system. Run the same fixed route three times at each preset. Include arrival, the airlock, vehicle traversal, a busy construction site, an advanced settlement and launch. Record CPU and GPU times, frame-time percentiles, memory and hitches. Validate a native Windows run and physical gamepad separately. Development-machine timings provide no target performance guarantee.
