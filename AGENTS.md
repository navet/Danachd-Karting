# HMT Karting

HMT Karting is a Godot 4.8 GDScript project. Press **F5** and choose **Start Career** for the Larkhall paddock or **Quick Drive → Time Trial** for solo laps. The current handoff and manual checks are in [ROADMAP.md](ROADMAP.md).

## Project structure

| Component | Owns |
| --- | --- |
| `kart/` | The fixed-step CharacterBody3D, editable club setup and visual steering adapter for the Blender-built Bambino. Physics consumes signed steering and separate throttle and brake strengths. |
| `track/` | The hand-authored Larkhall centreline, kerbs, tyre walls, pits and paved-surface queries. The feature builder uses the aerial coordinates of the centreline. Tyre walls and buildings use physics layer 1. Four wheel probes read raised kerbs on layer 2 and road and banked verge geometry on layer 4. World units are metres. |
| `camera/` | Fixed-heading orthographic follow camera, interpolation, speed look-ahead and reset snap. |
| `race/` | The main scene, race grids and lap timing. The career and standalone weekend share an owner profile and save together in `user://settings_weekend.cfg`. Each meeting tracks its own paid entry and progress. |
| `ui/` | Title, pause, settings, handling panel and driving HUD. Menu preferences use `user://settings.cfg`. |
| `tests/` | Godot CLI checks, including a reference lap through the live gameplay input path. |

## Artwork

The Blender Python sources in `art/source/` generate the GLBs in `art/models/`. Run `build_track.py` and `build_kart.py` with Blender's background Python entry point, then import with Godot. Godot samples the kart's `DriverSteer` animation from the steering angle. The Forward+ renderer supplies ambient occlusion and directional shadows. To refresh the screenshots, run the graphical Godot executable with `--path . --script art/source/capture.gd -- <absolute output directory>`.

## Handling changes

Use F3 or Xbox Menu → Kart handling for a paused trackside test. Saving writes the player's overrides to `user://handling.cfg`. The test runner uses a separate profile. Use the Inspector on `kart/club_setup.tres` to override handling parameters. Defaults and units are in `kart/kart_setup.gd`. Keep physical movement in the 60 Hz physics callback. Preserve analog trigger and stick strength. After a tuning change, try one consistent braking point and compare the entry and exit of the same hairpin. Record the input device and observation in the roadmap.

## Validation

Run from the project root in PowerShell. Import first on a fresh checkout to populate Godot's script class cache.

```powershell
$godot = 'D:\Dev\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path . --import
& $godot --headless --path . --fixed-fps 60 --quit-after 180
& $godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd
```

Check output for script or engine errors as well as exit status. The regression runner exits with 1 on failed checks. Keep test saves separate from player records by overriding the LapTiming node's record_path before the scene enters the tree. Record actual keyboard and Xbox hardware checks separately from automation.
