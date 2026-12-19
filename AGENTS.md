# Repository Guidelines

## Project Structure

SiftDIK is a Windows card game prototype built with Godot 4.8 and GDScript. Open `project.godot` at the repository root.

- `table.tscn` is the entry scene. `ui/menus/table.gd` handles screen scaling, the gallery, and the full-screen illustration viewer.
- `ui/board/field.gd` handles input and rendering. Keep match rules in `core/match/`, damage in `core/combat/`, and strike timing in `animations/`.
- `cards/catalog.gd` defines cards. `ui/cards/card.gd` draws them. Shaders in `shaders/` handle availability and drop-zone effects.
- `art/` pairs full illustrations such as `lily.webp` with previews such as `lily_short.webp`. Use 3:4 fighter previews and square spell previews. Godot applies the circular mask.
- `tools/frames.py` generates frame textures in `art/frames/`. Keep the generated Godot cache in `.godot/` out of version control.

## Local Development

Run these commands from the project root in PowerShell. The Windows launchers expect the standard Godot 4.8 executable in the Downloads subfolder shown below. See [the roadmap](docs/ROADMAP.md) for planned work.

- `.\Editor.cmd` opens the editor.
- `.\Play.cmd` launches the full-screen demo. Press F11 to toggle windowed mode.
- `python tools/frames.py` regenerates the PNG frames. Install Pillow, NumPy, and SciPy first. This command overwrites the generated textures.

## Coding Style

Use tabs for GDScript and four spaces for Python. Use `snake_case` for functions, variables, and filenames, and `UPPER_SNAKE_CASE` for constants. Keep player-facing text in Russian and save source files as UTF-8. No formatter or linter is configured.

## Testing

Run a headless import and startup check, then inspect the console for errors.

```powershell
$godot = "$HOME\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
& $godot --headless --path . --quit-after 5
```

Run `./tools/test.ps1` after import. Add standalone Godot SceneTree tests as `tests/test_*.gd`. Print `PASS <name>` on success and exit with code 1 on failure. No coverage threshold is configured. Launch the game to check rendering and input. Press D for the demo or R for a fresh match. Verify drag cancellation, rightmost placement, blocked and unblocked attacks, and right-click inspection.

## Commits and Pull Requests

Follow the existing history. Use short imperative subjects such as `Align combat frames with drop targets`. Describe the change, link relevant issues, and list checks performed. Include screenshots or a short clip for visual changes.
