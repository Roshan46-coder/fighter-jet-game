# Fleet Range

## Run locally

Requires Node.js 20 or newer.

```sh
npm install
npm run dev
```

## Sortie controls

- **Either Shift key**: press once while parked for takeoff power; hold in flight to increase throttle. **Z** or either **Ctrl** key decreases throttle.
- **S/W**: pitch; **A/D**: roll; **Q/E**: yaw; **O**: flight-control override
- **G**: landing gear; **Space**: cannon; **X** or **Enter**: missile; **F**: flares
- **C**: change camera; **M** or **Tab**: expand the tactical map; **1–4**: select a theater

Each sortie starts parked on the blue-lit home runway. Raise the gear after takeoff, defeat the enemy fighters and base defenses, then hold a low, slow pass near the marked enemy base until capture completes. Defending fighters patrol their base and attack intruders; they do not escape. You win by capturing the enemy base and lose if your aircraft is destroyed. Return to the home runway, lower the gear, align with the runway, and reduce throttle to roll to a stop. The aircraft is rearmed and refueled on landing; the next sortie can then be launched.

Two AI wingmen follow the player and automatically engage nearby hostile aircraft and ground defenses. Online player-to-player multiplayer is not implemented yet.

## Graphics

The renderer uses ACES filmic tone mapping, the aircraft uses PBR materials, and high-resolution PCF shadow maps provide directional shadows on the terrain and opaque scene meshes. The aircraft is still procedurally modeled; Blender imports need a Blender-exported `.glb` or `.gltf` asset.
