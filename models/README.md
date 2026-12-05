# 3D models

Put the exported `.glb` files here: `buildings/`, `characters/`, `props/`, `interiors/`. Until a model arrives the game uses grey-box shapes.

- **Format:** glTF binary (`.glb`) from Blender, one file per building, one per room, one per character. 1 unit = 1 meter, Y up.
- **Scale:** the spy is about 2 m tall. The grey-box sizes are on each building node in `world/island.tscn` (for example House No. 7 is 7 × 4.5 × 6 m plus the roof).
- **Origin:** the middle of the footprint at floor level.
- **Camera:** it looks from +X +Z. Split every building you can enter into three objects named `BackWalls`, `FrontWalls` (the +X and +Z walls, with door and windows) and `Roof`: the game fades `Roof` and `FrontWalls` when the spy goes in. Other buildings can be one object.
- **Colors:** paint in full color; the game turns things grey and brings colors back case by case. Name each material with its color group: `_blue`, `_yellow`, `_green`, `_red` or `_neutral` (for example `roof_red`, `sea_blue`, `wall_neutral`). See `art/README.md`.
- **Low poly:** it runs in a browser. Under about 5k triangles per building, about 100k for the whole island.
- **Rooms:** floor and the two back walls, furniture as separate objects. A clue object is named `spot_<clue id>` (for example `spot_receipt`).
- **Characters:** rigged, with idle and walk (people in the crowd also a panic loop).
- **Into the game:** drop the `.glb` here, then in `world/island.tscn` add it as a child named `Model` of its building node. The grey box hides itself; collision, paths and the door keep working.
