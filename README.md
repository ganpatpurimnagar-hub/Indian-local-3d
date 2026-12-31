# Indian Local 3D

A native 3D Android open-world prototype built with Godot 4.x.

## Current milestone: mainland blockout
- 20 km x 10 km connected world envelope (scaled to 200 x 100 Godot units).
- Seven broad regions: Metro City, Old City, Village, Desert, Industrial Zone, Mountain and Coastal.
- Third-person player movement and camera.
- Low-cost Compatibility renderer configuration.

## World region configuration milestone
- Extracted the seven region definitions into a reusable `WorldRegionConfig` Resource script.
- Each region now has a stable ID, display name, centre, dimensions and display colour.
- Region setup validates required fields and skips duplicate IDs before creating the existing blockout visuals.
- This is a configuration refactor only; it does not add terrain streaming or change the current blockout geometry.
- Godot editor/runtime validation has not yet been run for this branch.

## World chunk streaming foundation
- Added `scripts/world_chunk_manager.gd` and integrated it into the main world scene.
- The manager tracks the player, creates region-coloured surface chunks in a configurable nearby radius, and unloads chunks outside a larger radius.
- Chunk creation is de-duplicated by grid coordinate; edge chunks are clipped to the configured 200 x 100 prototype world bounds.
- The existing shared ground remains responsible for floor collision. This first streaming milestone streams region surface visuals only; buildings, traffic, NPCs and other world objects are not yet chunk-streamed.
- Godot parser, editor and Android runtime verification are still pending.
- Streamed chunk surfaces now use a deterministic low-amplitude noise field and subdivided meshes for subtle natural ground variation; per-vertex region colours let region boundaries appear within a chunk instead of assigning one colour to the whole tile.
- Terrain variation is visual-only in this milestone: the shared mainland collision floor remains flat, and roads/buildings/NPCs are not yet height-conformed or streamed.

## Open the project
1. Install Godot 4.x (the project is configured for Godot 4.3 compatibility).
2. Import this folder by selecting its `project.godot`.
3. Run the main scene.

## Controls
- WASD / arrow keys: move
- Space: jump
- Shift: sprint
- Mouse: rotate camera (click the game viewport first)

## Important status
This is an early playable blockout, not a finished open-world game. The regions are placeholder geometry. Vehicles, story missions, NPCs, traffic, interiors, streaming, save systems and Android APK export are not implemented yet. No Godot editor or Android device build test has been run as part of this commit.

## World coordinate convention
The planned world envelope is 20,000 m east-west by 10,000 m north-south. The prototype maps 100 m to one Godot unit to keep the blockout compact. Region geometry is illustrative and will be refined during production.


## Vehicle prototype milestone
- A placeholder drivable car is placed beside the Metro City spawn.
- Walk up to the car and press **F** on keyboard, or **ENTER** on mobile.
- Drive with **W/A/S/D**; press **F** again or **EXIT** on mobile to leave.
- Mobile buttons are created at runtime when the Android feature flag is active.

This is a basic arcade handling prototype. It is not realistic vehicle simulation and has not yet been run in Godot or tested on an Android device.

- A Metro Garage trigger supports basic vehicle repair and paint cycling.
- Enter the marked garage area with the car; on desktop press **1** to repair and **2** to cycle paint. Mobile displays garage action buttons.

## Metro City blockout milestone
- Added 16 simple Metro City building blocks with collision.
- Added four lightweight pedestrian characters following waypoint loops.
- These are prototype placeholder meshes and patrol paths, not final art or full pedestrian AI.

## Traffic prototype milestone
- Added six lightweight traffic cars following closed waypoint loops across the Metro corridors.
- Catmull-Rom route sampling smooths vehicle movement through bends.
- Two signalized junction controllers manage vehicle and pedestrian phases.
- Traffic cars calculate clear space between vehicle bodies, increase the required gap when closing quickly, and match the lead car's speed to reduce tailgating.
- Each traffic car has an Area3D proximity monitor; emergency braking is limited to an overlapping vehicle ahead in the same lane, avoiding mutual stops caused by crossing traffic. This is proximity-based detection, not rigid-body impact physics.
- Following look-ahead, minimum gap, closing-speed gap factor and same-lane tolerance are exported for in-engine tuning.
- Signal braking now measures distance forward along each car's route to the nearest junction point, avoiding radial-distance checks on unrelated parts of a loop.
- This remains prototype traffic AI; physical collision shapes, exact painted stop-line alignment and runtime tuning are still outstanding.


## Signalized intersection prototype
- Added a timed two-phase traffic controller at the main Metro crossroad.
- Traffic cars now pause when their travel direction has a red phase and resume on green.
- Added two north-south traffic cars to exercise the second signal phase.
- This remains a simple single-junction prototype; signal lamp visuals, stop-line placement and vehicle spacing need in-engine validation. No Godot runtime or Android build has been verified.


## Pedestrian crossing and signal visuals
- Added painted crosswalk stripes at the Metro intersection.
- Added painted stop bars before the four central Metro junction crosswalk approaches.
- Kept the dashed road centre markings clear of the central junction and zebra-crossing area.
- Added red/green signal lamp indicators tied to the timed traffic phases.
- Crosswalks are visual markings only; pedestrian crossing permissions and vehicle collision yielding are not implemented yet.
- The junction still needs in-engine visual and behaviour testing.


## Road safety and signal visual milestone
- Added basic lane centre dashes and zebra-crossing stripes around the Metro junction.
- Traffic signal heads now have red, amber clearance and green indicator lamps tied to the controller phase.
- Vehicle stop behaviour remains a simplified prototype; crossing safety, signal visibility and vehicle spacing need in-engine testing.


## Pedestrian crossing and traffic spacing milestone
- The Metro signal now includes dedicated pedestrian-walk phases with all vehicle directions held red.
- Two crossing pedestrians wait at the curb and cross only during the pedestrian phase.
- Traffic cars now use a 12 m same-lane look-ahead and progressively reduce speed as the following gap closes, rather than applying an immediate full stop.
- This is basic waypoint-based behaviour, not a full traffic simulation. Collision-aware path planning, safe stopping distances and signal timing still need Godot runtime testing.


## Junction braking and startup-order fix
- Traffic cars now decelerate progressively when approaching a red signal and accelerate back toward cruise speed when allowed.
- The traffic signal controller is created before signal-dependent crossing pedestrians, avoiding a missing-node lookup during world setup.
- Vehicle spacing remains a basic proximity check; it is not a full physics-based braking or intersection reservation system.


## Closed traffic routes and turning prototype
- Replaced two-point back-and-forth traffic paths with closed waypoint loops.
- One Metro car now follows a curved turning path through the central junction, using additional route control points to smooth the bend before returning along the corridor.
- Cars that receive permission to enter the junction are allowed to finish their turn before checking the next signal phase.
- Routes are still simplified waypoint paths; lane markings, turn radii, vehicle-to-vehicle collision physics and right-of-way need in-engine testing.


## Second signalized junction
- Added a second signal controller and visible signal heads at the north Metro corridor crossing.
- Assigned the two north-corridor traffic loops to that controller instead of incorrectly sharing the central Metro signal.
- Increased the red-light stopping radius so the car body is less likely to intrude into the junction while waiting.
- Both junctions currently share the same phase timing; independent phase offsets and runtime traffic testing remain future work.

## World chunk streaming hardening
- Chunk meshes are clipped to the configured mainland bounds, including partial edge chunks.
- Overlapping region definitions now resolve to the smallest containing region, so specific districts such as Old City take priority over larger surrounding regions.
- Region surface materials are cached and reused instead of allocating a new material for every chunk.
- The chunk manager exposes `refresh_now()`, `is_position_loaded(world_position)`, `get_loaded_chunk_count()` and `get_loaded_chunk_keys()` for future world systems and diagnostics.
- These chunks currently stream lightweight coloured surface tiles only. Buildings, NPCs, traffic, props and terrain detail are not streamed by this manager yet. Godot runtime and Android performance testing are still required.
