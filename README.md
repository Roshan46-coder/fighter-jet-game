# Fleet Range (Godot 4.8)

Carrier-based fighter jet game built in Godot 4.8 inside [`godot/`](godot/).

## Run locally

Open `godot/project.godot` in Godot 4.8 and press **F5**, or run from a terminal:

```sh
D:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe --path D:\fleet-range\godot
```

## Graphics quality

Sea, sky, volumetric clouds, mist and haze are handled by `godot/atmosphere.gd`. Three quality tiers scale cloud march steps, cloud noise octaves, cloud light taps and water wave detail:

- **F1**: Low
- **F2**: Medium
- **F3**: High (default)

You can also launch with `--quality=low|medium|high` added to the run command. The selected tier is saved to `user://graphics.cfg` when changed in game.

Preview screenshots: [`godot/screenshots/deck.png`](godot/screenshots/deck.png), [`godot/screenshots/500m.png`](godot/screenshots/500m.png), [`godot/screenshots/above_clouds.png`](godot/screenshots/above_clouds.png).

## Gameplay

- Continuous **38 km corridor** split into **10 streaming sectors** (snowy mountain airfield, glacial pass, dam reservoir, mountain valley and highway pass, forest, military airbase and depots, citadel, coastal city harbor, open ocean naval fleet).
- Launch from the carrier by catapult or deck takeoff roll, fly the corridor, pass the 10 checkpoint gates, then land back on the carrier deck (arresting wire recovery).
- Top-left HUD shows speed, altitude, throttle, camera mode and state; the top-right carrier marker shows bearing and distance; the corridor minimap marks sectors, islands, route, checkpoints and the carrier.
- Aircraft carrier at the open-ocean fleet uses a carrier-relative approach glide path in landing mode.
- Energy-based flight model: climbing trades airspeed for height and diving recovers it, so a high-G loop bleeds speed over the top and earns it back on the way down.
- Nap-of-the-earth flying: skim low over snowy terrain and the jet wash tears up plumes of powder snow behind the aircraft, scaled by throttle, speed and altitude.
- World and structure collisions can crash the jet; press **R** to restart.
- Procedural engine, wind and afterburner audio, animated control surfaces, retractable landing gear and opening canopy.

## Controls

- **Space**: Catapult launch from carrier deck (while parked)
- **T**: Carrier deck takeoff roll
- **W / S**: Pitch nose down / up (joystick-style, **S** = nose up)
- **A / D**: Point roll left / right — snaps through a 90° quarter turn and stops dead at each one
- **Q / E**: Rudder yaw left / right (fine trim; normal turns are coordinated — bank with **A / D** and let lift carry the jet around the turn)
- **Shift / Z**: Throttle up / down
- **G**: Toggle landing gear
- **L**: Toggle carrier landing mode (glide path guide)
- **C**: Cycle camera (`CHASE` / `COCKPIT` / `ORBIT` / `FREE`)
- **1–9 / 0**: Fast jump to sector 1–10
- **R**: Restart flight
- **F1 / F2 / F3**: Graphics quality Low / Medium / High
- **F12**: Save screenshot (`godot/stage2-check.png`)

In **ORBIT** and **FREE** cameras: drag mouse to look around, mouse wheel to zoom, `W`/`S` and `Q`/`E` to move, `Shift` for boost. `FREE` camera freezes the aircraft while active.

## Asset credits

See [`godot/ASSET_SOURCES.md`](godot/ASSET_SOURCES.md).
