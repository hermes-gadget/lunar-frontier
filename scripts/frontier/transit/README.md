# Freight dispatch

In **Field desk → Freight**, pick a stop and choose **New service**. Both ends need electricity. Position a powered construction depot within 22 m for solid cargo. Use fluid reservoirs instead for a Switchback tank manifest. The on-site stores supply and receive cargo automatically. Keep stops at least 48 m apart. The origin also supplies the parts for vehicles and track.

1. **Tern exchange** — Record a Kestrel drive starting and finishing within 40 m of the exchanges. Either direction works. Terns return along the same route, recharge on the origin grid and wait for the next scheduled load. Recall the fleet before replacing the recording.
2. **Switchback station** — Place rail signals along the intended route. Choose cargo or passenger service. On the destination page, use the Signals tab to append waypoints in order, then return to Stops and pick a destination. Review the track and materials. The alignment supports short bridges, 14% maximum grades, and excavated bores. Leave the approach free of buildings. Tracks can cross one another. An opposing service or conflicting crossing waits for the occupied corridor to clear.
3. **Rail signal** — A block signal splits a line into occupancy sections. A path signal protects an onward section up to the next block signal. Red indicates an occupied reservation. Long routes without signals have automatic blocks. Add vehicles to a line to run a convoy.
4. **Passengers** — Select the service, then Board a Switchback at its platform. Disembark using the normal vehicle exit at the next stop. An empty passenger service waits at home until boarded. A freight train can carry a passenger too.
5. **Skipjack pad** — Power both pads and supply two reservoirs near the origin, one each of liquid hydrogen and liquid oxygen. Review shows the round-trip fuel requirement. Flights carry up to eight units or 96 kg, whichever comes first. The path checks the height of the landscape and follows a ballistic arc under lunar gravity.

Use **Schedule** to pause, change the headway or set a minimum shipment. **Recall** brings undelivered cargo home even when a receiver is full. Retirement refunds the paid vehicle and track construction materials at origin after all vehicles and passengers return.

## Integration and tests

The freight controller owns one dispatch node and forwards simulation, rendering, inspection, map and save calls. The authoritative clock advances in 0.2 s slices. Trade statistics are cumulative loaded consignments, tonnes and per-item delivered quantities. The command `tools/check.sh frontier/transit` exercises the real industrial storage API, movement, track blocks, passenger power loss, cargo conservation, full destinations, flight fuel, station visuals and ledger population.

The current interlock conservatively waits on whole intersecting routes. Terrain is checked at commissioning. If a route is later obstructed by new construction or excavation, recall and reroute the service manually. Vehicles follow timetables and survey profiles rather than simulating independent rigid bodies. The near-stop power and transfer model abstracts loading arms, reserve charging and storage access. The isolated test does not verify visual clearance on a player-authored alignment.

## Freight yards and rail signals

The first surveyed route sets the exchange's or station's lane bearing. A bend places its signal beside the actual smoothed centre line. Leave clearance around the survey point for this alignment. A red horizontal bar means an occupied section or an unpowered stop. A mint chevron means clear track or a powered stop. The bridge runs along the car roof while the manifest is secured. Tern extends a side tray for cargo and deploys the tether during a scheduled recharge. Stationary vehicles have boarding colliders. Vehicles in motion follow the route simulation and do not collide with the engineer.

Headless staging and daylight inspection use the same test scene. The second command needs a display and captures one image per station type with the Low profile.

```sh
tools/check.sh frontier/transit frontier/transit_view
tools/lf --resolution 1040x620 --fixed-fps 30 -s tests/frontier/transit_view.gd -- --frames=/tmp/lf-transit-frames
```
