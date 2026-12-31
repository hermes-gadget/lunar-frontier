# Freight dispatch

In **Field desk → Freight**, pick a stop and choose **New service**. Both ends need electricity. Position a powered construction depot within 22 m for solid cargo. Use fluid reservoirs instead for a Switchback tank manifest. The on-site stores supply and receive cargo automatically. Keep stops at least 48 m apart. The origin also supplies the parts for vehicles and track.

1. **Tern exchange** — Record a Kestrel drive starting and finishing within 40 m of the exchanges. Either direction works. Terns return along the same route, recharge on the origin grid and wait for the next scheduled load. Recall the fleet before replacing the recording.
2. **Switchback station** — Place rail signals along the intended route. Choose cargo or passenger service. On the destination page, use the Signals & calls tab to append waypoints in order, then return to Stops and pick a destination. Review the track and materials. The alignment supports short bridges, 14% maximum grades, and excavated bores. Leave the approach free of buildings. Tracks can cross one another. An opposing service or conflicting crossing waits for the occupied corridor to clear.
3. **Rail signal** — A block signal splits a line into occupancy sections. A path signal protects an onward section up to the next block signal. Red indicates an occupied reservation. Long routes without signals have automatic blocks. Add vehicles to a line to run a convoy.
4. **Passengers** — Board a Switchback at either platform. If the train is at the other end, choose **Call train**. A train with a passenger waits at the next stop until you dismount or choose **Ride back**. A freight train can carry a passenger too.
5. **Skipjack pad** — Power both pads and keep a depot within 22 m of each. Supply two powered reservoirs within 22 m of the origin, one each of liquid hydrogen and liquid oxygen. Keep the sky above both pads clear of structures and cables. Flights carry up to eight parcels or 96 kg, whichever comes first.

Use **Schedule** to pause, change the headway or set a minimum shipment. **Recall** brings undelivered cargo home even when a receiver is full. Retirement refunds the paid vehicle and track construction materials at origin after all vehicles and passengers return.

For Terns and freight trains, set the outward and return minimums and wait limits independently. A powered vehicle starts its wait when the timetable permits loading. At the limit it can take a partial load. Without a limit the vehicle waits for the outward minimum, then skips a short return pickup to get home. **Dispatch priority** breaks ties for unbooked cargo and receiving space.

Choose **Receiving storage** or **Home storage** to reserve space at one depot or tank. Schedule edits apply to new pickups. Use **Redirect booked loads** to let vehicles already carrying cargo unload at any compatible powered store in the receiving yard. During a shelter order, deliveries can still arrive and vehicles can return empty. **Freight meter** counts unloaded goods for throughput and actual departures for load percentage.

## Through service

Append stations and signal posts in running order. Choose a passing track at a signal on an 81 m clear approach. The service builds the divergent track on commission and rejoins the protected alignment. A second physical station within 40 m can take a different service independently.

Each through platform has a dwell time and outbound and return unloading limits. A zero limit keeps it open for passengers. Press **Board** when the doors open. Disembark before departure. If there is no space or power, the remaining cargo stays on the train. A sealed container travels intact to the terminal.

## Flying urgent cargo

Commissioning shows the prep power, flight duration and available fuel against the amount needed for a full load. The actual fuel order depends on the measured payload and the arc. Each pair contains one 4 kg parcel of liquid oxygen and one 0.5 kg parcel of liquid hydrogen. The origin supplies the electricity and both liquids before takeoff. Lower **Schedule → Launch feed** if the local grid sheds loads during conditioning.

Step off the launch deck. The amber ring marks a pad reserved by a flight. Each flight reserves both pads through its return. A vertical climb and powered pitch-over lead into a coast at 1.62 m/s², followed by braking and vertical touchdown. An offline or full receiver gets eight seconds to recover after landing checks. The craft then returns with the shipment on its prepaid reserve. If the origin cannot unload it, restore power and free space in the local depot.

## Integration and tests

The freight controller owns one dispatch node and forwards simulation, rendering, inspection, map and save calls. The authoritative clock advances in 0.2 s slices. Trade statistics are cumulative loaded consignments, tonnes and per-item delivered quantities. The command `tools/check.sh frontier/transit` exercises the real industrial storage API, movement, track blocks, passenger power loss, cargo conservation, full destinations, flight fuel, station visuals and ledger population.

Rail reservations release behind the tail. Terns share grade crossings with trains. Hoppers recheck changed terrain, installations and route clearances before launch. Conflicting arcs queue, while flights separated in altitude can share a crossing. The dispatch simulation treats parked reserve vehicles as stored in sidings or service bays.

Run `tests/frontier/rail_blocks.gd` and `tests/frontier/hopper.gd` headlessly for junction, power, recovery and save accounting fixtures. The Low input replay `tests/frontier/hopper_run.gd` uses a disposable profile at 60 fixed physics frames per second. It stages two supplied sandbox pads, commissions a service through the field desk and reloads during coast. Set `LF_FRAMES` to an output directory for selected views.

## Freight yards and rail signals

The first surveyed route sets the exchange's or station's lane bearing. A bend places its signal beside the actual smoothed centre line. Leave clearance around the survey point for this alignment. A red horizontal bar means an occupied section or an unpowered stop. A mint chevron means clear track or a powered stop. The bridge runs along the car roof while the manifest is secured. Tern extends a side tray for cargo and deploys the tether during a scheduled recharge. Stationary vehicles have boarding colliders. Vehicles in motion follow the route simulation and do not collide with the engineer.

Headless staging and daylight inspection use the same test scene. The second command needs a display and captures one image per station type with the Low profile.

```sh
tools/check.sh frontier/transit frontier/transit_view frontier/freight_policy frontier/return_freight
tools/lf --resolution 1040x620 --fixed-fps 30 -s tests/frontier/transit_view.gd -- --frames=/tmp/lf-transit-frames
```
