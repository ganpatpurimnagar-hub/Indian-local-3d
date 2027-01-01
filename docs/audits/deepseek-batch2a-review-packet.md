# DeepSeek Read-Only Audit Packet — Batch 2A

Repository: ganpatpurimnagar-hub/Indian-local-3d
Review base: staging/integration-v1 at 553ecccef350a9212dca4c452fdfe8e8aff4fb78
Feature branch under review: feat/batch2a-gameplay-polish
Scope: read-only audit. Do not edit or merge code. Report reproducible defects, affected functions, severity, and a suggested fix.

## 1. Save/load — scripts/save_manager.gd

Current staging implementation:
- Save path: user://save_data.json.
- save_game() reads current_scene/Player and StarterCar, asks vehicle.get_save_state(), stores version 1, player_position [x,y,z], vehicle dictionary, and MissionManager state as JSON.
- load_game() returns false when the file is absent or cannot be opened; JSON.parse_string() is checked for a Dictionary and version 1.
- It restores a 3-element player position array, applies vehicle state when a Dictionary and method are available, and applies mission state when a Dictionary is present.
- clear_save() removes the save path through DirAccess.remove_absolute(ProjectSettings.globalize_path(...)).

Audit questions / findings to verify:
1. Validate every coordinate is numeric and finite before constructing Vector3; currently array length is checked but element types/ranges are not.
2. Validate vehicle and mission dictionaries field-by-field before calling apply methods. A malformed nested field can still be coerced or partially accepted.
3. load_game() currently returns true after the top-level version check even if individual sections were skipped or invalid.
4. Corrupt/unsupported saves are not quarantined or removed; repeated launches will repeat the warning.
5. Save writes directly to the final path, not a temporary file followed by an atomic replacement. Consider interrupted-write recovery.
6. Check the return value from store_string() and consider a save schema version migration policy.
7. Save/load currently does not preserve whether the player was driving; inspect whether vehicle and player positions can become inconsistent after reload.

## 2. MissionManager — scripts/mission_manager.gd

Base staging flow before Batch 2A:
- mission_updated(title, objective, completed) signal.
- start_starter_mission() resets started/completed/objective_index/current_vehicle.
- notify_vehicle_entered() sets current_vehicle and advances objective 0 to 1.
- notify_vehicle_repaired() advances objective 1 to 2.
- notify_garage_reached() completed the mission as soon as the current vehicle reached the garage with objective_index >= 1.
- get_save_state()/apply_save_state() stored started, completed, and objective_index.

Issue identified:
- The old objective text implied vehicle servicing, but garage arrival completed the mission immediately. Repair could become optional or happen too late to count.

Batch 2A candidate:
- Adds garage_reached and vehicle_serviced flags.
- Garage arrival advances the objective; service completes the mission.
- Mission completion is guarded against duplicate notifications.
- Save state includes the new flags, with defaults for old version-1 mission dictionaries.
- Replay can reattach to the occupied StarterCar when replay is started while the player is still driving.

Please audit:
1. Repeated entry/exit and re-entry behavior.
2. Garage area overlap that may begin before the player enters the car.
3. Repeated garage notifications and duplicate completion sounds.
4. Replay while on foot, while driving, and while still inside the garage.
5. Save/restore combinations for garage_reached, vehicle_serviced, and completed.
6. Whether the mission can be completed without entering the correct vehicle or servicing it.

## 3. AudioManager — scripts/audio_manager.gd

Current staging implementation:
- Autoload AudioManager with master_volume and effects_volume defaults of 0.8.
- Master volume updates the Master AudioServer bus.
- Effects volume is applied to generated AudioStreamPlayer tones.
- play_ui_click() and play_mission_complete() generate short procedural tones.
- _play_tone() creates an AudioStreamPlayer and AudioStreamGenerator, pushes samples, awaits a timer, then frees the player.

Audit questions:
1. Confirm AudioStreamGeneratorPlayback is valid before pushing samples (the current code does check for null).
2. Check playback buffer capacity/underrun behavior on slower Android devices.
3. Check cleanup if the scene tree exits while the timer is awaiting.
4. Volume sliders are not persisted across app launches.
5. effects_volume is not a separate AudioServer bus; confirm this is intentional.
6. Check concurrent tone creation and pause/resume behavior.

## 4. HUD / Pause — scripts/game_ui.gd

Current staging implementation:
- CanvasLayer processes while paused.
- HUD displays speed, driving/on-foot state, and garage proximity.
- Mission signal updates objective text.
- Replay button appears after completion.
- Pause panel uses PROCESS_MODE_WHEN_PAUSED and has Resume, Restart, Quit to Menu, and volume sliders.
- Opening pause and quitting to menu attempt to save; Restart clears the save.

Audit questions:
1. Confirm pause panel cannot be duplicated and all controls remain clickable on touch devices.
2. Confirm pause/unpause state is restored if scene transition fails.
3. Confirm player/vehicle references are valid after scene reload.
4. Check whether save-on-pause can write incomplete vehicle/player state.
5. Check replay button visibility and mission signal ordering during load.
6. Verify UI scaling/overlap in portrait and landscape Android resolutions.

## 5. Batch 2A changes for review

- Metro Garage Run now requires entering the starter vehicle, reaching Metro Garage, and servicing the vehicle before completion.
- Mission state stores garage_reached and vehicle_serviced and prevents duplicate completion.
- HUD now shows contextual Enter/Exit/Garage prompts.
- Garage menu checks validity, avoids duplicate menu creation, and exposes repair/service and paint actions.
- Pause menu includes an optional QA Overlay toggle.
- QA overlay reports FPS, player world coordinates, and region name using current world region configuration.
- QA overlay remains off by default.

## 6. Required DeepSeek response format

Return findings only; do not implement changes:
- Critical / High / Medium / Low
- File and function
- Exact failure condition
- Why it is a bug
- Minimal suggested correction
- Whether a Godot 4.3 parser/runtime test is required

Do not claim runtime validation from static inspection. Friday will run GitHub Actions and handle all code changes.
