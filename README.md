# HMT Karting

Race the orange **#42 Bambino** against seven rivals at Larkhall, study an AI driver's braking points or chase your best lap. HMT Karting is a single-player 3D kart racer built with Godot 4.8 and GDScript.

![All eight Bambinos entering the first corner at Larkhall, with #42 alongside the pack](art/previews/race-corner.png)

## Get on track

**[HMT Karting v0.4 Alpha](https://github.com/navet/Danachd-Karting/releases/tag/v0.4)** brings the Larkhall club career, shared garage and Quick Drive menu to Windows. The Mac download is still v0.3 and predates those changes.

| Download | How to play |
| --- | --- |
| [Windows · 64-bit · v0.4](https://github.com/navet/Danachd-Karting/releases/download/v0.4/HMT.Karting.exe) | Run **HMT.Karting.exe**. The game data is included. |
| [macOS · Apple silicon and Intel · v0.3](https://github.com/navet/Danachd-Karting/releases/download/v0.3/HMT.Karting.macOS.zip) | Unzip the download, move **HMT Karting.app** to Applications and open it. |

The Mac alpha uses an ad-hoc signature and has no Apple notarisation. macOS may block the first launch. See [Apple's guidance on opening downloaded apps](https://support.apple.com/en-gb/102445). Native Mac playtesting is still outstanding.

To play from source, open [project.godot](project.godot) in **Godot 4.8** with the Forward+ renderer and press **F5**.

Choose **Start Career** for your first Larkhall club meeting or **Quick Drive** for standalone driving. Your garage and budget are shared across both.

| [Main menu](art/previews/title.png) | [Career paddock](art/previews/career-paddock.png) |
| --- | --- |
| ![The five main menu choices with Start Career highlighted](art/previews/title.png) | ![Larkhall qualifying, final options and kart condition](art/previews/career-paddock.png) |

## Your first club meeting

1. Open **Start Career**. Set the final to 3, 5 or 8 laps and choose Rookie, Club or Expert. Try **Practice** before paying for the meeting. Choose **Pause → End practice** to return.
2. **Start qualifying** pays £140 for both sessions. Hold **W**, **↑** or **RT** as the lights fill. Your best valid lap from two flying laps decides your final grid position.
3. Choose **Back to paddock**. Check [who starts alongside you](art/previews/club-paddock-0.png), visit the [Garage](#kart-garage) or go straight to the final. **Continue Career** restores your next session after quitting. Leaving a session early restarts that session on return.
4. Finish the final without a penalty for a £60 sponsor bonus. Check the [results](art/previews/club-session-1.png) and team finances. **New meeting** keeps your kart, condition and budget. This build supports repeatable meetings. Championship points follow in 7F.

## Quick Drive

| From [Quick Drive](art/previews/quick-drive.png) | What to try |
| --- | --- |
| [Single Race](#single-race) | Start fifth in an eight-kart race. The default is five laps on Club difficulty. |
| [Race Weekend](#race-weekend) | Qualify, race two heats and start the final from your earned grid position. |
| [Practice](#practice) | Drive solo, follow the blue Bambino or watch the AI drive. |
| [Time Trial](#time-trial) | Choose a layout and class, set a personal best and chase the saved ghost. |

## Controls

| Action | Keyboard | Xbox |
| --- | --- | --- |
| Navigate / change a value | ↑ ↓ / ← → | D-pad |
| Select / back | Enter / Esc | A / B |
| Accelerate | W or ↑ | RT |
| Brake | S or ↓ | LT |
| Steer | A / D or ← / → | Left stick |
| Watch AI in practice or toggle the Time Trial ghost | G | X |
| Recover in a race (+2 s), delete the current qualifying lap or reset in practice and Time Trial | R | Y |
| [Pause](art/previews/pause.png) / resume | Esc | Menu |
| Open kart handling in practice or Time Trial | F3 | Menu → Kart handling |

## Single Race

On [Larkhall Track A](art/previews/paddock.png), seven AI drivers compete for space, defend corners and attempt passes. Everyone drives a Bambino. Choose **3, 5 or 8 laps** and **Rookie, Club or Expert** with left and right on the setup screen.

| Race setup | Starting grid |
| --- | --- |
| ![Five laps at Club difficulty with the orange #42](art/previews/race-setup.png) | ![Eight karts waiting for green with the player in P5](art/previews/race-grid.png) |

- **Start** from P5. The race clock starts on green. Your first crossing of the stripe starts the lap clock. The standings and map show [the field in motion](art/previews/race-pack.png).
- **Recover** with R or Y after contact. You return to your last checkpoint with brief protection from other karts and a two-second penalty. Missing a checkpoint or leaving the timing corridor also triggers recovery. **Pause → Restart** gives you a fresh grid.
- **Finish** by completing the selected laps. Totals include penalties. The finish stays open for four seconds after you cross, or longer if your penalty could change your place. Results appear sooner if everyone finishes. Karts still racing are ranked by distance.

| Across the line | Race results |
| --- | --- |
| ![The orange kart crossing the line in third place](art/previews/race-finish.png) | ![Results showing each driver's best lap, penalty and total time or current lap](art/previews/race-results.png) |

## Race Weekend

Select [Race Weekend](art/previews/weekend-setup.png) for a Larkhall meeting with eight Bambinos. Choose **3, 5 or 8 laps** for each heat and the final. The default is five laps on Club difficulty.

1. **Practice** is optional. Choose Solo, With AI or Watch AI, then choose **Pause → End practice** when you are ready.
2. **Qualifying** gives you a run-up and two flying laps in clear air. Your fastest valid lap sets the Heat 1 grid. A recovery during a timed lap deletes that attempt. With no valid time you start behind the timed drivers. If you finish early, the [live camera](art/previews/qualifying-live.png) follows the remaining qualifiers.
3. **Heat 1** sets the starting order for Heat 2. The same two-second recovery penalty applies as in Single Race.
4. **Heat 2** completes the final grid. Add your finishing positions from both heats. The lowest total starts first, with qualifying order breaking ties.
5. **The final** decides the weekend result.

| Two flying laps | Final grid |
| --- | --- |
| ![Qualifying lap two with live best times](art/previews/qualifying-drive.png) | ![Final starting order with both heats and combined points](art/previews/standings-2.png) |

Choose **Weekend standings** after a session to see the next grid. Reopen **Race Weekend** after quitting to resume. One meeting is saved in `user://settings_weekend.cfg`. Leaving mid-session takes you back to the start of that session. Starting a session in **New weekend** replaces the saved meeting.

## Practice

Open [Practice](art/previews/practice.png) from Quick Drive, the career paddock or Race Weekend before qualifying. All three options use a Bambino on Larkhall Track A. Practice is free, causes no wear and keeps session times separate from Time Trial records and ghosts.

- **[Solo](art/previews/practice-solo.png)** puts you on an empty track to work on setup or braking points.
- **With AI** starts the blue kart when you accelerate. You can follow or pass without kart contact.
- **Watch AI** starts immediately on the blue kart's camera. Watch the pedal bar turn red under braking and the white marker show steering input.

In either AI mode, press **G / Xbox X** to switch between driving and watching. **R / Xbox Y** resets to the selected mode. **Pause → End practice** returns to Quick Drive, your paddock or the weekend grid.

| Following the blue kart | Watching the AI brake |
| --- | --- |
| ![The player following the blue kart past the timing bridge](art/previews/ai-follow.png) | ![The AI camera showing pedal and steering inputs at a bend](art/previews/ai-braking.png) |

## Time Trial

Choose **Quick Drive → Time Trial → Start Time Trial** to drive. To change the combination, move down to **Layout** or **Class** and press left or right. Each combination has its own personal best and ghost. Single Race and Practice keep these records intact.

| Track log | Alternate layout and class |
| --- | --- |
| ![Track A with the Bambino selected and an empty personal best](art/previews/track-log.png) | ![Reverse layout with the Honda Cadet preview selected](art/previews/trial-options.png) |

**Track A** follows the 1.14 km Larkhall route. **Reverse** runs the same circuit in the opposite direction. The Bambino tops out at 56 km/h (about 35 mph). The **Honda Cadet preview** uses the Bambino model with quicker acceleration and a provisional 72 km/h limit. A dedicated model and measured tune are planned for milestone 10.

Cross the [chequered line](art/previews/start-line-crossing.png) in the racing direction to start a flying lap. Follow the course through the checkpoints in order. If you reverse through a gate or cut the course, cross the line forwards again to start a new attempt. The [timing panel](art/previews/time-trial.png) shows your current lap, last lap and personal best.

The aqua ghost replays your fastest recorded valid lap without collisions. Toggle it with **G / Xbox X**. The Track log shows **Ready** when the replay matches your best. If your personal best predates replays, the next valid lap supplies a ghost and your faster historical time stays on the board.

![The #42 chasing its recorded 1:18.184 lap beyond the timing bridge](art/previews/pb-ghost.png)

## Kart garage

Open **Garage** from the main menu or paddock. You start with **£1,000**, a Bambino and a sealed Blue Tag Comer C50. Highlight a component to change the 3D view. Left and right adjust tyre pressure and rear width. Setup changes save immediately. Purchases show the remaining balance before you confirm.

| Kart condition | [Engine comparison](art/previews/engines.png) |
| --- | --- |
| ![The Bambino in the workshop with engine, tyre and chassis condition](art/previews/kart-garage.png) | ![Blue Tag C50 and Green Tag C50G alongside a rear view of the kart](art/previews/engines.png) |

**Engines** records your best valid Larkhall Track A lap from completed competitive sessions for each tag. The Green Tag C50G costs £720. Both start with equal power and keep their own service condition. Fitting an owned engine is free. Servicing restores acceleration, fresh tyres restore grip and chassis repairs restore steering response.

**Budget & sponsors** shows the [last ten transactions](art/previews/budget.png). Earn the sponsor payment by finishing a Single Race or the weekend final without penalties. Family funds and podium bonuses also arrive at the finish.

| Event | Entry | Family | Sponsor | P1 / P2 / P3 |
| --- | ---: | ---: | ---: | ---: |
| Single Race | £35 | £20 | £15 | £12 / £8 / £4 |
| Club meeting or Race Weekend | £140 | £100 | £60 | £30 / £20 / £10 |

The weekend fee covers qualifying, both heats and the final. A pause-menu restart or resuming the same weekend keeps the entry. **Race again** buys a new entry. Below £140, choose **Budget & sponsors → Skip a round** for £150 in family funding.

The game saves wear and impact damage with each competitive result. Time Trial and Practice use your current Bambino without fees or extra wear. The Honda Cadet preview has its own free trial tune. Competitive driving uses the club setup with the garage adjustments. Your F3 tune returns for solo driving.

Your wallet, parts, career and standalone weekend share `user://settings_weekend.cfg`. Each meeting keeps its own grid and paid entry. An unfinished v0.3 meeting carries over to Quick Drive with its entry paid. Back up this file before switching back to v0.3, which only saves the standalone weekend.

## Garage → Driver profile

Set your race number from **1 to 99** and choose the helmet shell and stripe colours. Use **View rear** to check the number on the helmet. **Save profile** applies the changes across modes. **Cancel** discards the preview. Changing your identity keeps your lap records.

Select **Name** and type up to 16 characters, then press Enter. On Xbox, use D-pad up/down to cycle letters, left/right to move, X to delete and A to finish.

| Front view | Rear view |
| --- | --- |
| ![Previewing number 43 and a sky-blue helmet](art/previews/garage.png) | ![The new number on the back of the helmet](art/previews/garage-rear.png) |

## Settings and handling

**Settings → Engine volume** controls the two-stroke mix from Off to 100% and defaults to 70%. The kart you follow is loudest. Nearby engines fade with distance. The four synthesised loops cover idle, acceleration, full power and lift-off. The Honda Cadet preview currently shares this sound.

Open [Settings](art/previews/settings.png) from the title, Track log or pause menu. Switch between **MPH** and **KM/H**, adjust camera zoom from 75% to 150%, or change graphics quality, shadows, resolution, fullscreen and VSync. MPH is the default. Use a standalone game window to test display changes. Fullscreen uses the desktop display mode and scales 3D rendering to the chosen resolution.

| Controller calibration | Kart handling |
| --- | --- |
| ![Stick and trigger settings with live input bars](art/previews/controller.png) | ![Paused handling panel with six adjustable sliders](art/previews/handling.png) |

**Settings → Controller** shows the live steering, throttle and brake signals. Adjust stick sensitivity and the stick and trigger deadzones. Their defaults are 100%, 15% and 4% respectively.

**F3** or **Menu → Kart handling** pauses driving. Tune lift-off braking and brake strength separately. Adjust steering response, lateral grip recovery, cornering grip and oversteer, then choose **Save & drive**. Try the same braking point at the [banked hairpin](art/previews/hairpin.png) to compare changes.

## Development

| The #42 Bambino | Engine and chassis |
| --- | --- |
| ![Front view of the orange Bambino and driver](art/previews/kart.png) | ![Rear view of the exposed engine, axle and chassis](art/previews/engine.png) |

See the [roadmap and playtest checklist](ROADMAP.md) for milestone 7E. [AGENTS.md](AGENTS.md) covers the project structure, Blender asset pipeline and Godot CLI tests. Rebuild the engine loops with `python art/source/build_engine_audio.py` and reimport in Godot.

Game settings, driver details and handling overrides are stored in `user://settings.cfg`, `user://settings_driver.cfg` and `user://handling.cfg`. The original Track A Bambino record and replay share `user://larkhall_track_a_pb.cfg`. Other layout and class combinations use separate files.

<details>
<summary>Build the macOS and Windows packages</summary>

Install the export templates matching Godot 4.8. Run from the project root with Godot on your path, or substitute your Godot executable. The macOS preset produces a universal app in a ZIP that preserves executable permissions.

```powershell
New-Item -ItemType Directory -Force -Path build/macos, build/windows
godot --headless --path . --import
godot --headless --path . --export-release "macOS" "build/macos/HMT Karting.zip"
godot --headless --path . --export-release "Windows Desktop" "build/windows/HMT Karting.exe"
```

</details>

<details>
<summary>Refresh the screenshots with Godot 4.8</summary>

Run this in PowerShell from the project root after importing the project. Use a graphical Godot executable so the viewport renders. The scripts use isolated profiles and drive full laps for the race results and ghost.

```powershell
$godot = 'D:\Dev\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
$out = (Resolve-Path 'art/previews').Path
foreach ($script in 'capture', 'capture_menus', 'capture_practice', 'capture_race', 'capture_trial', 'capture_weekend') {
    & $godot --path . --fixed-fps 60 --script "res://art/source/$script.gd" -- $out
    if ($LASTEXITCODE -ne 0) { throw "Screenshot capture failed in $script" }
}
& $godot --path . --fixed-fps 60 --script res://art/source/capture_weekend.gd -- $out --career
```

</details>
