# Open issues and verification gaps

| ID | Observation | Next check |
|---|---|---|
| D01 | Xvfb OpenGL backend could not change VSync | Surface the effective mode and test on physical hardware |
| V01 | Native Windows execution unavailable here | Test the Windows export on Windows |
| V02 | No physical game controller attached | Synthetic settings and archive navigation checked. Repeat on a physical gamepad |
| V03 | Local Vulkan is software rendered | Benchmark on target hardware |
| A01 | Near-ground banding and ridge grid corrected. Steep crater walls show stretched detail | Inspect steep walls from the cockpit |
| A02 | The Kestrel side number partly washes out at one sun angle. Front glass is faint against a bright slope | Review glass and coatings under motion |
| A03 | Fine drawer markings break up on small viewports | Keep task-critical instructions separate and legible |
| T01 | A Jolt job-pool wait warning occasionally appears under accelerated tests | Recheck with real-time and fixed-step controls |
| A04 | Grazing ground shadows still show stripes in small Low views | Compare caster and receiver tuning at all four presets |
| R01 | A binding format diagnostic appears in verbose software Vulkan output at High | Isolate rendering passes and inspect on hardware |
| P01 | First Light currently ends at both unloaded crates | Connect the build catalogue, power and first deliveries |

### Resolved during the opening replay

* Changing display mode and reverting left a notification over the bottom settings row. Moved the feedback to its own region, cleared it on tab and dialog transitions and revisited the affected rows at 720p.
* Restoring a jump kept position but lost vertical momentum. Restored suit velocity after applying the seat state, then reran the same jump and mid-hoist test.
* Resolving the expedition script and its dependencies on a worker left references after quit. Worker requests now handle assets, with the script resolved on the main thread. Rechecked verbose exits.
