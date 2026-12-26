# Harrier and Halcyon exhaust

Use one `scripts/vehicles/plume.gd` instance per ship. Its only job is to show the gas, local light spill and any loose grains kicked beyond the L01 apron. The flight director owns the clocks, throttle, camera, light, ship transforms and cut timing. The existing `flight_art.gd` command continues to expose Harrier’s exchanger strips and the inset hot metal of both vehicles.

## Integration

```gdscript
const Plume := preload("res://scripts/vehicles/plume.gd")
var lift_fx := Plume.new()
var cruise_fx := Plume.new()

func prepare() -> void:
    # Add the craft and pad to the world first and place the pad on its final grade.
    add_child(lift_fx)
    add_child(cruise_fx)
    lift_fx.setup(harrier, quality, launch_model, field.height)
    cruise_fx.setup(halcyon, quality)

func pose(seconds: float, age: float, thrust: float, valves: Vector4, cruise: float) -> void:
    # Move the vehicles first. Sample both layers with the same throttle.
    harrier.command(0., 1., 0., thrust)
    lift_fx.sample(seconds, thrust, valves, age)
    halcyon.command(0., 0., 0., cruise)
    cruise_fx.sample(seconds, cruise)
```

- `setup(vehicle, quality = 2, launch_model = null, ground_height = Callable()) -> bool` binds the current flight-art mesh sockets and returns false on a missing interface. The optional launch model supplies FlameGuide, VentNorth and VentSouth. Pass the L01 root, with normal scale, +Y up and any yaw. Ground height takes world X/Z and returns world Y in metres. Without a query the pad datum is taken as level ground. Without a pad the rig works in free flight.
- `sample(clock_s, throttle = 0, jets = Vector4.ZERO, ignition_age_s = -1)` evaluates one absolute pose. Hold those values while paused. A skip calls it once with the destination values. Use a negative ignition age to suppress debris, including an aborted countdown. Active packets follow their independent trajectories until impact. A stopped or absent main engine suppresses the luminous jet. The four individual side valves remain available when Guidance is installed.
- `set_detail(0…3)` changes the optical integration budget, geometry and count of visible grains. Each preset retains the first entries from the same seeded list. Hide or free the entire rig with ordinary Node3D methods. The effects have no independent process loop, shader time, global random sequence or particle history. Once the surface shot is complete, `setup(harrier, quality)` releases the pad and height query.

## Jet mapping

The first letter gives the ship’s side, the second gives the end. Front is local −Z. Each valve is a normalized 0–1 intensity for the named physical outward nozzle. The acceleration implied by a free jet is opposite its exhaust.

| Input | Outlet | Local exhaust | Centre X, Y, Z in m |
| --- | --- | --- | --- |
| jets.x | JetLF | −X | −3.410, 10.855, −2.167 |
| jets.y | JetLR | −X | −3.410, 10.855, +2.167 |
| jets.z | JetRF | +X | +3.410, 8.858, −2.167 |
| jets.w | JetRR | +X | +3.410, 8.858, +2.167 |
| Harrier main | BellExit | −Y | 0, 0.840, 0 |
| Halcyon port | EngineLeft | +Z | −5.155, 8.190, 42.000 |
| Halcyon centre | EngineTrim | +Z | 0, 8.190, 40.021 |
| Halcyon starboard | EngineRight | +Z | +5.155, 8.190, 42.000 |

## Director’s study frames

The following are independent inspection poses. Thrust and lift are illustrative, with rise measured above the deck. Use the campaign flight curve and actual ship positions for playback.

| Shot | Seconds after ignition | Rise | Throttle or command |
| --- | --- | --- | --- |
| ignite | 0.25 | 0.024 m | 0.56 |
| dust | 1.12 | 2.4 m | 0.91 |
| lift | 1.31 | 3.5 m | 0.94 |
| rise | 4.43 | 28.43 m | 1.0 |
| pulse | Free flight | Harrier root Y −19.1 m below Halcyon | Main off, jets (0, 0.49, 0.91, 0) |
| bells and depart | After separation | Halcyon at local origin | 0.96 |

Bring a valve up and back to zero over a short interval on the shot clock. For example, use 0.04 s to open, hold for 0.08 s and close over 0.05 s. Camera roll, acceleration and sound remain with the cinematic controller.

## Making and checking the effect

No baked flipbooks, imported flames or pre-recorded particle motion are needed. The Godot source constructs each volume and samples the optical path through it, clipped by the visible hardware. The existing Blender masters in `art/tanker` define the nozzle openings. `art/launchpad` defines the throat, splitter, opposed channels and pavement.

The low fans and spreading gas draw on [Apollo soil-erosion observations](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2010JE003745) and [NASA Glenn’s discussion of exhaust visibility in vacuum](https://www.grc.nasa.gov/WWW/K-12/DLN/descriptions/docs/moonhoax1.pdf#page=5). The intensity and grain population are artistic approximations. Treat this as a cinematic effect with no engineering or safety use.

Run after the normal GLB imports. The proof shares the flight-eye camera and Sun with `tests/orbit/proof.gd`. Use `--select=trench` for the split flow at grade or `--select=seek` to compare full frames across a pause and a scrub.

```sh
godot --headless -s tests/plume/rig.gd
godot --rendering-method forward_plus -s tests/plume/proof.gd -- --quality=2 --select=ignite,lift,dust,rise,pulse,bells,depart --frames=/tmp/lf-art/plume/high
godot --rendering-method forward_plus -s tests/plume/proof.gd -- --quality=0 --select=lift,pulse,depart --frames=/tmp/lf-art/plume/low
```
