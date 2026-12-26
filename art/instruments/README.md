# Kestrel S6 rear optics and traction display

The original [cockpit](../rover/README.md) keeps its existing pressure shell, dashboard, switches and engraved units. At runtime [instruments.gd](../../scripts/vehicles/instruments.gd) fits two shallow overlays to the existing display anchors and seats a turned camera barrel on the cargo deck above the LIFT stencil. Nothing on the rover is re-exported.

## Pilot connection

```gdscript
const Instruments := preload("res://scripts/vehicles/instruments.gd")
var displays := Instruments.new()

func prepare() -> void:
    # KestrelPilot.setup has already made the art and attached the rover.
    add_child(displays)
    displays.setup(pilot.rover, quality)
    displays.bind_inset(aft_image)  # Optional TextureRect in the driving HUD.

func drive_view(dt: float, cockpit_visible: bool, look_back: bool) -> void:
    displays.sample(dt, cockpit_visible, pilot.throttle, look_back)
```

- Call `setup(rover, quality = 2)` after adding both nodes to the scene. It returns false if the two existing screen sockets or the Kestrel speed label are missing. Each scene owns one instrument node. Rebinding and exiting release the view, fittings and optional inset and restore the original unsigned readout. Headless hosts update the gear code without adding render nodes or running a proximity check.
- Pass `sample(delta, cockpit_active, drive_request, rear_held = false)` the current frame delta, cockpit visibility and normalized pilot demand. The same signed −1…1 axis handles triggers, stick or keys. Pass false for cockpit activity during chase, walking, maps, transitions and menus. A held rear action requests the camera separately without changing gear.
- Use `gear_code` for any parallel HUD indication and `signed_speed(rover.forward_mps)` for matching digits. P is parked, N is released at rest, D is forward and R is reverse. A moving chassis reports its measured longitudinal direction down to 0.05 m/s. Below that, a request outside ±0.06 selects the incipient direction. This avoids showing reverse while counter-throttle is still braking a forward roll.
- `bind_inset(texture_rect)` shares the physical screen's mirrored texture. This is useful at narrow FOV, on 4:3 displays and for a larger accessible preview. Provide a 2:1 rectangle. The binding handles visibility and ignores mouse input. Call `bind_inset(null)` to restore its previous state. No additional render pass or input handler is created.
- `rear_active` reports whether the monitor is in service. `clearance_m` is the most recent longitudinal clearance in metres. A negative value means no reading within range, including when the view is disabled. The panel shows dashes in that case.
- `set_detail(quality)` updates the existing view in place. Drive quality from the project’s detail setting, 0 through 3.

## Sight line

Coordinates are in metres relative to the Kestrel chassis. The nose points toward local −Z. Local +Y is up and +X is starboard. The barrel pickup is at (0, 1.165, 2.723). `near_camera()` and `far_camera()` return the two authored local transforms. The lens looks aft with 73° vertical FOV, tilting from 34° down to 14° down between 0.45 and 3.35 m/s. The manual view outside R also uses the higher angle. Port objects appear on the driver’s left. A short-range work light accompanies the live image.

The guide corners follow the front pair's measured Ackermann angles and the countersteering rear axle. Cyan, amber and red sections end at 5.5, 2.5 and 1.0 metres of wheel-centre travel on the tangent plane. The guides are a steering reference. Slopes, wheel slip and changes in suspension load can move the contact points.

The distance uses a separate straight sweep to avoid blind gaps between tyre tracks. The aft face is at Z +2.798, the limit of the tow clevis. A crossbar spans X ±1.78, Y 0.40…1.49 and Z +2.47…+2.798, then sweeps 8 m along the vehicle's +Z against the same physics layer as the rover. Initial overlaps produce zero. Obstacles outside that height band or layer are omitted. The indicator makes no prediction about braking and never applies the brakes.

## Render budget

| Detail | Feed | Maximum requested Hz | Far clip |
| --- | --- | --- | --- |
| Low | 288 × 144 | 10 | 51 m |
| Medium | 384 × 192 | 15 | 71 m |
| High | 512 × 256 | 24 | 105 m |
| Ultra | 704 × 352 | 30 | 135 m |

The feed is created on first use and updated with `SubViewport.UPDATE_ONCE`. Outside an active cockpit rear view it is explicitly disabled, and the sweep and work lamp switch off. The [viewport LOD threshold](https://docs.godotengine.org/en/4.8/classes/class_viewport.html#class-viewport-property-mesh-lod-threshold) scales with detail. The monitor shares the scene’s 3D world, has its own 2D canvas and omits the driver's compositor, bloom, SSAO, SSIL, SSR and positional shadow atlas.

Visual layer 19 carries the new fittings, with no collision changes. The aft camera excludes it and layer 20 for the gloves. Its local 2D overlay draws the guides and range in reverse so the same U flip corrects both the image and the lettering. The original K6 route schematic reappears automatically when the image goes dark.

## Verification

After the normal imports, run from the project root.

```sh
godot --headless -s tests/instruments/rig.gd
godot --rendering-method forward_plus -s tests/instruments/proof.gd -- --quality=2 --frames=/tmp/lf-art/instruments/high
godot --rendering-method forward_plus -s tests/instruments/proof.gd -- --quality=0 --frames=/tmp/lf-art/instruments/low --select=reverse,turn,dark
```

The eye study uses the production S6, DriverEye, two B01 units and a local calibration bay. A narrow post stands 2.23 m beyond the hitch. The port target is red, the starboard target is blue. A green blocker on the display layer must be absent from the monitor. The study checks the texture, mirrored pixel positions, projected guides, initial overlaps, switching, quality changes, original label restoration and both scene teardown orders.
