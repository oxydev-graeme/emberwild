# Emberwild: notes for Claude

First person survival and exploration game, Godot 4.7 / GDScript. No editor-made scenes: everything is built in code.

- `src/autoload/db.gd` holds all content (items, recipes, buildings, creatures, lore). Add data there first.
- `src/autoload/game.gd` holds everything that is saved (`KEEP`). Change the format: bump `VERSION`.
- `src/world/world_gen.gd` is pure data from a seed, no nodes. Terrain height comes from one array used by the shaders, collision and `height()`.
- `src/world/world.gd` streams props (80 m chunks), landmarks, buildings, loot and the underground.
- `src/mesh/` builds every mesh in code; `tools/make_art.py` and `tools/make_audio.py` make every texture and sound. Edit the script, not the file.
- Copy is British English with no Oxford commas and no em dashes.

Commands
- `tools/check.sh` script errors. `tools/test.sh [seed]` headless playthrough in five parallel parts.
- `tools/shot.sh name "tp beacon 0;hour 22"` one screenshot, `tools/sheet.sh "cmds|args" ...` a contact sheet. Commands are in `main.gd` `cmd()` and also work in the in-game console (backtick key).
- `tools/shot.sh p "hour 10" --perf` frame rate, `--fly` frame pacing.
- `godot --headless --path . --export-release "Windows Desktop"` writes `build/Emberwild.exe`.
