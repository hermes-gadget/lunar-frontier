# Open issues and verification gaps

| ID | Observation | Next check |
|---|---|---|
| D01 | Xvfb OpenGL backend could not change VSync | Surface the effective mode and test on physical hardware |
| V01 | Native Windows execution unavailable here | Test the Windows export on Windows |
| V02 | No physical game controller attached | Run synthetic navigation tests and repeat on a physical gamepad |
| V03 | Local Vulkan is software rendered | Benchmark on target hardware |
| A01 | Near-ground banding and ridge grid corrected. Steep crater walls show stretched detail | Inspect steep walls from the cockpit |
| A02 | The Kestrel side number partly washes out at one sun angle. Front glass is faint against a bright slope | Review glass and coatings under motion |
| A03 | Fine drawer markings break up on small viewports | Keep task-critical instructions separate and legible |
| T01 | A Jolt job-pool wait warning occasionally appears under accelerated tests | Recheck with real-time and fixed-step controls |
