# Driving the Kestrel S6

Board on the driver's left. If you see the [service panel](../captures/expedition/boarding/low-001_service.jpg), walk around the nose and face the [orange-edged steps](../captures/expedition/boarding/low-002_steps.jpg) between the wheels. Use the interaction shown on the visor to [take the seat](../captures/expedition/boarding/low-003_aboard.jpg). Deliver the first three locally pressed frames at Hearth to release the transport lock.

The rover uses a Jolt rigid body. Each wheel samples five points on its tread against layer 1. The contact at the highest effective elevation supplies a terrain normal and a lever arm about the loaded centre of mass. Precharged struts extend into hollows and build pressure against progressive bump stops. Motor torque, brake demand and lateral correction share each wheel's grip. Angular momentum, gravity and collisions move the chassis during jumps.

If a boulder catches the chassis, hold the drive control briefly. A warning identifies a rock ahead or behind and shows the key or trigger that will back you away. When the splitter is available you can also park, exit and choose **Dismantle** in Build. Aim at the boulder and hold the indicated control to split it.

When the chassis rests on a ledge with fewer than two wheels down, the visor switches from **Dismount** to **Use jacks**. Wait for the rover to settle, then press **E** or **X**. **Right rover** uses the same control after a rollover. Both actions keep the driver seated and preserve the payload. The jacks look for a clear patch of ground nearby. If the surface is too steep, use the recovery controls on the Shift clock tab.

## Integration

Preload `res://scripts/vehicles/kestrel.gd`, construct one body, call `make(quality)` and add it to the world. The body is on layer 4. The world and solid obstacles use layer 1. The resting origin is ground beneath the middle axle, forward is local −Z and ride height comes from the six struts. The physical terrain patch should follow the occupied vehicle.

| Call | Contract |
| --- | --- |
| `drive(throttle, steer, brake, parked)` | Call each physics tick. Positive throttle is forward, negative reverses. Positive steering turns right. The first two values span ±1. Brake spans 0 to 1. Park brakes to rest, then freezes. The next unparked command wakes it. |
| `set_load(kg)` | Payload from 0 to 1,600 kg. Moves mass towards the aft bed and changes inertia. Dry mass is 1,750 kg. |
| `set_lights(on)`, `set_hatch(amount)` | Headlamp switch and normalised port door opening. |
| `eye_transform()`, `exit_position()` | World-space driver marker and nominal dismount point. The player controller chooses the view pitch and verifies terrain and clear space. |
| `recover(at)` | Place on a caller-selected clear ground transform, discard inversion, reset motion, brake and park. Preserve a supplied gentle slope. Parked saves outside the streamed collision patch remain frozen. |

- `art` exposes the original KestrelArt rig. The chassis updates the speed display, steering, wheel travel, roll and arm angles. `speed_mps` is absolute planar speed. `forward_mps` is signed.
- `grounded_wheels` and the arrays `wheel_grounded`, `wheel_pressure` (newtons), `contact_points`, `contact_normals`, `wheel_slip` (0–1), `wheel_heights` and `wheel_yaw` drive feedback. Order is FL FR ML MR RL RR. Read world-space contact points only for grounded, loaded wheels. Ignore frozen vehicles when emitting dust.
- `assist_enabled` defaults to true. `assist_active` indicates intervention beyond the driver's own brake input. `assist_brake` is the requested fraction and `terrain_limit_mps` is the predicted approach speed. This switch controls terrain preview braking. The motor controller always tapers torque at cruise speed and reduces Ackermann steering angles at speed.

The terrain assist samples three longitudinal lines every 0.12 simulation seconds, up to 60 m ahead. Its braking envelope accounts for grade changes, bank transitions, downward gravitational work and actuator lag. It can slow an approach. The driver still chooses the line, and steep oblique crater rims can launch the vehicle.

## Loaded descents

Low range targets 3.2 m/s forward and 2.2 m/s in reverse. Releasing the trigger engages the retarder above the selected speed. It needs ground contact. The setting travels with the driver in saved games. Reverse braking uses the distance between the loaded centre of mass and the rear axle to bound the pitch moment. The controller also releases torque progressively when the rear pair carry over 84% of reference load. There is no extra downforce.

Bank warnings start at 14° of crossfall. On a bend, paired probes check the predicted wheel positions along an arc up to 2.4 seconds ahead. The driver sees the range along the arc. Above 13° of actual body roll the display switches to the measured angle. The preview does not steer.

## Regression checks

From the project root with the GLB imported, run the two tests separately.

```sh
tools/lf --headless --fixed-fps 60 --single-threaded-scene -s tests/vehicles/drive.gd
tools/lf --headless --fixed-fps 60 --single-threaded-scene -s tests/vehicles/polar.gd
```

These use the actual vehicle mesh, control API, Jolt physics and project gravity. The fixed clock advances simulation without waiting in real time. They measure simulated motion independently of rendering speed. The second test uses the streaming collision terrain without rocks, buildings or operators.

| Check | Observed on the development host |
| --- | --- |
| Flat-bed tests | 69 checks, including a barrier, a compound 11° grade with 7° bank, uphill restart, six wheel-authoring checks, unloaded save, and rollover recovery |
| Freefall | 1.620 m/s², no airborne thrust |
| Eight seconds of full torque | 11.22 m/s dry, 6.10 m/s with 1,300 kg |
| Cruise and reverse | 15.95 m/s and 5.16 m/s |
| Service stop | 30.06 m from 11.21 m/s dry |
| Same crest approach | 8.11 m/s unassisted, 2.20 m/s assisted |
| Four-second turn, 60 Hz vs 0.2× playback | Endpoint difference about 1.1 cm |
| Streaming polar terrain | Landing Bench to Cold Cut and back with 1,100 kg on the return |

An occasional Jolt job-pool wait warning appeared during accelerated multithreaded tests on the shared development machine. Check again on the target hardware. Camera comfort, actual input feel, world-object clearance, particle response and visual wheel contact need a graphical pass.

## Corridor finding

A direct chord to Cold Cut crosses a steep oblique rim near X −335, Z −405. The first unassisted test rolled there. Preview braking reduced flight but could still leave the body at an unsafe bank. A route through **X −368, Z −335** avoids that face. Query Y from the current terrain. The two-leg survey measures roughly 927 m, only 11 m longer than the chord.

The trial requested 12.5 m/s outbound and 10 m/s on return, with preview braking reaching about 5 m/s near the steepest transitions. It reached 11.0 and 9.16 m/s respectively. The dry crossing took 117.9 s and the loaded return 130.2 s in simulation. Both parked within 0.5 m of the goal and retained at least one wheel contact throughout. Allow four metres of lateral tracking error around this test line plus vehicle width. Freight routing should check actual obstacle clearance and choose slow approaches near crests.


## Watching the tailgate

The [instruments](../art/instruments/README.md) update the physical displays with speed, direction and gear. Reverse demand or a held rear view enables a single camera over the cargo bed. The visor and the passenger display share that texture. Switching views, parking and closing overlays release the controls. Taking a look with the mouse while pressing an analogue trigger preserves the trigger travel. The game also drops held inputs on focus or controller loss.


## Approaching depots

A depot pin can be inside a building. The map tests several approach bearings against the actual structures and rock population and seeks a stopping place within the 12 m tailgate radius. It tests centre grade, grade at each tyre line, lateral slope and the height of the ground between the two tracks. The camera can conceal a narrow crater under one side of the vehicle. On an uncharted shortcut the ridge assist will brake for irregular ground under the keel. It cannot choose a safe line for the driver.

The empty and loaded rover still use the same 1.62 m/s² gravity. Slowing down reduces launch speed, but it cannot guarantee that a strut will reach the bottom of a rut. Cut a new line around the rim or recover the vehicle if it becomes stranded.


## Connecting Kestrel to a station

Stop within 12 m of the power socket. On **Station** or **Power**, choose **Power from Kestrel** to run local equipment or **Charge Kestrel** to draw surplus power. The connected row becomes **Retract Kestrel lead** and shows the direction and actual flow in kW. Use the other row to reverse direction. If flow stays at zero, highlight the connected row to check for a full battery, lack of surplus, low demand or the 6 kWh driving reserve.

## Recovery jacks

If you roll, the dismount prompt changes to **Right rover**. Use E or X to settle Kestrel onto a clear patch of ground with the cargo still aboard. You can also reach the jacks from the shift clock in the field desk. Field recovery at the pause menu brings the engineer and the field pack back to Shearwater. The rover stays in the field.
