# Emberwild: notes for Claude

First person survival and exploration game, Godot 4.7 / GDScript. No editor-made scenes: everything is built in code.

- `src/autoload/db.gd` holds all content (items, recipes, buildings, creatures, lore). Add data there first.
- `src/autoload/game.gd` holds everything that is saved (`KEEP`). Change the format: bump `VERSION`.
- `src/world/world_gen.gd` is pure data from a seed, no nodes. Terrain height comes from one array used by the shaders, collision and `height()`.
- `src/world/world.gd` streams props (80 m chunks), landmarks, buildings, loot and the underground.
- `src/mesh/` builds every mesh in code; `tools/make_art.py` and `tools/make_audio.py` make every texture and sound. Edit the script, not the file.
- Graphics sliders are the `GFX` table in `settings.gd` (range, Low/Medium/High values, tooltip). `Mats.quality()` sends them to the shaders, `Atmosphere.quality()` to the environment. `src/world/mirror.gd` is the planar reflection, `motion_blur.gd` the compositor effect, `grade.gd` the grading table.
- Any new camera needs `cull_mask &= ~Mirror.VIEW`, or the shaders think it is the mirror and flatten everything below the water line.
- Copy is British English with no Oxford commas and no em dashes.

Commands
- `tools/check.sh` script errors. `tools/test.sh [seed]` headless playthrough in five parallel parts.
- `tools/shot.sh name "tp beacon 0;hour 22"` one screenshot, `tools/sheet.sh "cmds|args" ...` a contact sheet. Commands are in `main.gd` `cmd()` and also work in the in-game console (backtick key).
- `tools/shot.sh p "hour 10" --perf` frame rate, `--fly` frame pacing, `--bench` the cost of each graphics slider. `--set=quality:2,vol:0` tries any option without saving it.
- `tools/export.sh` writes `build/Emberwild.exe`.
