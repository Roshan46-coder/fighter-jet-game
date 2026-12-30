# Asset Sources

All assets in `assets/gltf-samples` are downloaded test/sample models from the Khronos glTF Sample Assets repository.

| Asset | Source | Licence |
|---|---|---|
| AntiqueCamera | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/AntiqueCamera | Each model folder contains `LICENSE.md` |
| BrainStem | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/BrainStem | Each model folder contains `LICENSE.md` |
| CarbonFibre | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarbonFibre | Each model folder contains `LICENSE.md` |
| CarConcept | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept | Each model folder contains `LICENSE.md` |
| CesiumMan | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CesiumMan | Each model folder contains `LICENSE.md` |
| CesiumMilkTruck | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CesiumMilkTruck | Each model folder contains `LICENSE.md` |
| ChronographWatch | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/ChronographWatch | Each model folder contains `LICENSE.md` |
| DamagedHelmet | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/DamagedHelmet | Each model folder contains `LICENSE.md` |
| EmissiveStrengthTest | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/EmissiveStrengthTest | Each model folder contains `LICENSE.md` |
| Lantern | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/Lantern | Each model folder contains `LICENSE.md` |
| ToyCar | https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/ToyCar | Each model folder contains `LICENSE.md` |

The playable twin-engine fighter, cockpit interior, carrier, environment, ocean, sky, HUD, minimap and audio are procedural assets created in this repository and use no third-party model licence.

## Playable Fighter Model

- Built procedurally in `jet_model.gd`: twin-engine, twin-tail carrier fighter with gray camouflage, underwing missiles, "704" tail markings, animated flaps/ailerons/tailplanes/rudders, hinged canopy, gear and engine nozzle glows, based on the project's reference art sheet.
- Cockpit interior built procedurally in `cockpit_model.gd` (glare shield, MFDs, HUD combiner glass, side consoles, stick, seat).

## Procedural World and UI

- `world_map.gd` + `sector_kit.gd` + `sectors/sector_01.gd`–`sector_10.gd`: terrain, water, structures, vegetation, checkpoints and effects for all 10 corridor sectors.
- `main.gd` and `minimap.gd`: gameplay, cameras, HUD, procedural audio loops, clouds and corridor minimap.
- `carrier.tscn` / `carrier.gd`: carrier flight deck, island, deck markings and wake.

## Earlier Prototype Fighter Model (no longer used)

- Model: [Jet](https://poly.pizza/m/6fyLMORhgGK)
- Author: jeremy
- Licence: [Creative Commons Attribution 3.0](https://creativecommons.org/licenses/by/3.0/)
- Local file: `assets/free-models/fighter-jet.glb` (retained but not loaded by the game)
- Attribution in documentation: “Jet” by jeremy, Poly Pizza, CC BY 3.0.
