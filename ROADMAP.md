# HMT Karting development roadmap

**Milestone 7E is ready for driver review in the source build.** Press F5 in Godot 4.8 and choose **Start Career**. Try a three-lap club meeting, then quit after qualifying and check **Continue Career**. Standalone modes are under **Quick Drive**.

## Play

Download [v0.3 Alpha for Mac or Windows](https://github.com/navet/Danachd-Karting/releases/tag/v0.3). The universal Mac ZIP is ad-hoc signed. First-launch, audio and controller checks on Apple silicon and Intel Macs remain open.

Open `project.godot` in Godot and press **F5**. Alternatively, run these lines from this folder in PowerShell. The first command imports a fresh checkout.

```powershell
$godot = 'D:\Dev\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path . --import
& $godot --path .
```

| Action | Keyboard | Xbox |
| --- | --- | --- |
| Accelerate | W or ↑ | RT |
| Brake | S or ↓ | LT |
| Steer | A/D or ←/→ | Left stick |
| Recover in a race (+2 s), delete the current qualifying lap or reset in practice and Time Trial | R | Y |
| Watch AI / return to kart in practice, toggle ghost in Time Trial | G | X |
| Pause or resume | Esc | Menu |
| Open handling settings in practice or Time Trial | F3 | Menu → Kart handling |

### Tune the kart

Open the panel before a corner to pause the drive. Use the mouse, arrow keys or Xbox D-pad to adjust the sliders. Choose **Save & drive**, or press F3 / Menu again, to resume with those settings. Your setup carries over to the next launch. **Restore defaults** restores the Bambino setup. The #42 tops out at 56 km/h (about 35 mph).

| Increase this setting | What you should feel |
| --- | --- |
| Lift-off braking | The kart loses more speed when you release the accelerator. |
| Brake strength | S, ↓ or LT stops the kart sooner. Partial LT progressively adds braking. The default is 17.5 m/s². |
| Steering response | The kart turns in and straightens sooner. |
| Lateral grip recovery | Sideways motion settles sooner after a correction. |
| Cornering grip | The kart can hold a tighter line at the same speed. |
| Oversteer | Abrupt steering past the grip limit makes the rear step out further. |

## 1. First drive — ready to play

- [x] Drive the orange #42 around a closed, full-scale greybox with a fixed-heading orthographic camera, speed readout and course map.
- [x] Implement acceleration, braking, speed-dependent steering, lateral grip and grass response with a shared setup resource.
- [x] Import and run the project with Godot 4.7.2. Pass the CLI checks, including a complete on-tarmac lap through gameplay input. Inspect the rendered 1280 × 720 start view.
- [ ] **Keyboard playtest.** Accelerate down the straight. Brake before a hairpin, then repeat with a later braking point. Try short steering taps and check how much correction the exit needs.
- [ ] **Xbox hardware playtest.** Compare half and full throttle, trail off LT into a hairpin, and try a small mid-corner steering correction.
- [x] Driver approved the revised Bambino handling and requested milestone 2.

| Feedback | Observation |
| --- | --- |
| Device and corner | |
| Braking distance and turn-in | First review requested stronger lift-off braking and quicker steering. Both defaults were increased and can be adjusted in-game. |
| Mid-corner grip and slide recovery | First review reported floaty steering. Follow-up drive approved 7.0 lift-off, 10.25 steering response, 16.0 lateral recovery and 25.0 cornering grip. These are the Bambino defaults. |
| Camera framing and look-ahead | |

The circuit is hand-plotted against the supplied overhead, using the Track A drawing for corner order and the championship’s 1,140 m figure for scale. Wall ends, kerb profiles, pit merges and building dimensions are estimates. [Track A drawing](https://racecollective.com/wp-content/uploads/listing-uploads/track-map/2019/12/Larkhall-circuit-plana-1024x714.jpg) · [Championship circuit guide](https://britishkartchampionships.org/events/honda-event-2-larkhall/)

## 2. Complete Larkhall

- [x] Carry the approved Bambino setup into the completed course and repeat the handling checks.
- [x] Place twelve raised red-and-white kerb sections, four blue runoff areas, tyre walls, a marked pit lane, paddock, buildings and access roads using overhead references.
- [x] Verify actual wheel contact on a kerb, driving onto runoff, a full-speed glancing wall impact and recovery, pit entry and exit, and three consecutive circuit laps. The Godot CLI suite also covers the driver's steering animation and the front wheels at both steering limits. The [start-line crossing](art/previews/start-line-crossing.png) also has checks for bridge visibility and support clearance.
- [x] Re-route the lower return tyre wall and clear the full racing and pit widths. The marked lower-right hairpin now has an estimated 3° inward bank, tapered on entry and exit.
- [x] Render and inspect the Larkhall art pass and the Blender-built #42 in Godot. Review the [start grid](art/previews/grid.png), [hairpin](art/previews/hairpin.png), [paddock](art/previews/paddock.png), [kart](art/previews/kart.png) and [exposed engine](art/previews/engine.png).
- [ ] **Driver review.** Skim the striped kerb exiting the first complex, then try the pit lane on the next lap. Record any wall ends or merges that need moving.

## 3. Timed laps

- [x] Start a flying lap on the first forward crossing. Show current lap, previous lap and personal best.
- [x] Require gates in order and reject shortcuts, reverse crossings and reset attempts.
- [x] Save the best valid time per layout. Beat a lap, restart, then verify the record survives. Cover invalid runs and persistence in isolated CLI tests.

The [timing HUD](art/previews/time-trial.png) shows minutes, seconds and milliseconds. Opening the handling panel pauses the clock. A reset abandons the current lap and keeps the last valid lap and best. After a missed checkpoint or a reverse crossing, cross the start line forwards to begin again.

Godot 4.7.2 passed 71 automated checks, including three consecutive timed laps. A separate graphical run recorded 2:32.758 and a new Godot process loaded the same best from an isolated test profile. Player records use `user://larkhall_track_a_pb.cfg`.

## 4. Prototype handoff

- [x] Imported without an existing Godot cache, passed the 180-frame scene smoke test and passed all 77 regression checks on Godot 4.7.2.
- [x] Exported the standalone Windows x64 game with its resources embedded and launched it graphically for 180 frames. The startup log was clear of errors.
- [x] Ran simulated keyboard and Xbox device events against the exact embedded game data. The keyboard lap was 2:38.358 and the Xbox lap was 2:33.322. R and Y each returned the kart to the grid and retained the result. A new process reloaded the 2:33.322 PB from the isolated test record.
- [x] Delivered the Windows executable and [launch instructions, controls and driver feedback sheet](README.md).
- [ ] **Keyboard driver check.** Record braking and turn-in observations in the feedback sheet.
- [ ] **Physical Xbox driver check.** Record the controller model, connection, trigger response and steering feel in the feedback sheet.

## Personal-best ghost

- [x] Record and replay the fastest valid driven lap across sessions, including steering and the banked corner. Toggle the ghost with G or Xbox X.
- [x] All 87 automated checks passed. A separate session loaded a 2:32.758 replay from an isolated record and rendered it beside the live kart. [Driving-camera preview](art/previews/pb-ghost.png)

## 5. Menus and profiles

### 5A — Driver review

- [x] Launch into the [Race day menu](art/previews/title.png) with the HMT bear, live #42 camera, Time Trial, Settings and Quit Game.
- [x] Open the [Larkhall Track log](art/previews/track-log.png) with the aerial view, course map, personal best and ghost status. Start a trial or go back with Esc or Xbox B.
- [x] Pause the kart, timer and ghost together. Resume, restart at the grid, adjust handling, edit settings or return to the title.
- [x] Save MPH or KM/H, window mode, 720p through 4K, graphics quality, shadows, camera zoom and VSync independently of driving and record files.
- [x] Refine the [Bambino driver](art/previews/kart.png) with a fitted suit, shaped helmet, padded gloves and animated elbows. Inspect the [rear view](art/previews/engine.png) and both steering locks in Godot.
- [x] Godot 4.8 passed the 180-frame launch check and 115 automated checks, including both hands at 49 steering positions, Track log navigation and ghost states. Keyboard and Xbox inputs were simulated. See the [settings screen](art/previews/settings.png) and [pause menu](art/previews/pause.png).
- [ ] **Driver check.** Try navigating with the D-pad and A/B. Drive at 100% and 125% zoom, pause mid-lap and resume. Switch units, close and relaunch to check your preferences. Record keyboard and physical Xbox observations separately.

### 5B — Driver profile

- [x] Preview a name, race number and helmet colours in the [garage](art/previews/garage.png) and [rear view](art/previews/garage-rear.png). Save or cancel without changing lap records.
- [ ] **Driver check.** Set a number and two colours, save, relaunch and check the kart, helmet, Track log and driving HUD.

### 5C — Trial selection and controller calibration

- [x] Select Larkhall Track A or reverse practice and Bambino or a [Honda Cadet preview](art/previews/trial-options.png). The preview shares the model and handling sliders, with provisional acceleration and a 72 km/h speed limit. Larkhall remains the only venue until milestone 8.
- [x] Remember the selection and keep all four PB and ghost files separate. The original Track A Bambino slot remains in place.
- [x] Adjust stick sensitivity, stick and trigger deadzones in [Controller](art/previews/controller.png). Test inputs on live meters or restore defaults.
- [x] Godot 4.8 passed the import, 180-frame launch and 148 automated checks. Simulated inputs completed a reverse Cadet lap and three forward Bambino laps. A fresh scene restored the selected record and ghost. Keyboard and Xbox hardware checks remain separate.
- [ ] **Driver check.** Compare the four combinations and switch back to your original Bambino ghost. Test the calibration bars and steering feel on a physical Xbox controller.

## 6. Race weekends

### 6A — One AI Bambino

- [x] [Follow a blue Bambino](art/previews/ai-follow.png) on Larkhall Track A. It drives a smoothed racing line using steering, throttle and brakes through the same physics as the player.
- [x] [Watch the AI](art/previews/ai-braking.png) with live speed, pedal input, steering and independent session timing. Pause and reset both karts together. Keep Time Trial saves separate.
- [x] Three consecutive measured laps took 1:18.392, 1:17.964 and 1:17.966 with no grass, wall contact or recovery resets. An off-line kart steers back from the verge. A blocked kart resets on the line after 2.5 seconds without progress and abandons its current lap.
- [x] Godot 4.8 imported the project, ran the 180-frame launch check and passed 168 automated checks. Keyboard and Xbox events were simulated. The checks include switching cameras, recovery and restoration of the previous Time Trial combination and records.
- [ ] **Driver review.** Follow through the first complex and the banked hairpin. Try watching the same braking points from the AI camera. Record whether the pace, turn-in and exit line feel natural. Practice has no kart contact or race classification.

### 6B — Eight-kart racing

- [x] Stage the player's Bambino and seven individually numbered, coloured opponents on the [staggered grid](art/previews/race-grid.png). AI drivers look ahead, brake for traffic, commit to passes and defend corner entries.
- [x] Resolve [kart contact](art/previews/race-pack.png) after the eight physics steps. Rejoin at the last valid gate with 1.5 seconds of protection, extended while another kart is too close. Blocked AI drivers recover after 2.5 seconds without progress.
- [ ] **Driver review.** Try a side-by-side start, follow into the first complex and pass on the straight. Check for crowding, contact strength and space to rejoin. Practice with AI remains non-contact.

### 6C — Single Race

- [x] Choose [3, 5 or 8 laps and Rookie, Club or Expert](art/previews/race-setup.png). Run the lights, position tower, race clock, lap times, map and [results](art/previews/race-results.png). Reset or miss a gate for a two-second penalty. Finishers rank by adjusted time, then remaining karts by distance.
- [x] Automated races with a test driver in the player seat finished P3 over three Club laps, P1 over five Rookie laps including a blocked-kart recovery, and P7 over eight Expert laps. These are simulation observations. Human difficulty still needs review.
- [x] Godot 4.8 passed import, the 180-frame launch check and 189/189 automated checks, including simulated keyboard and Xbox inputs. Reviewed the race setup, grid, pack, [finish](art/previews/race-finish.png) and results in Forward+.
- [ ] **Keyboard review.** Start a three-lap race, recover with R, finish and check the penalty on the results sheet. Try Race again, then return to Time Trial and confirm your original record.
- [ ] **Xbox hardware review.** Use the D-pad and A to change the length and difficulty. Hold RT on the lights, use LT and the stick in traffic, recover with Y, then use Menu to pause and restart.

### 6D — Race Weekend and two-stroke engines

- [x] Offer optional free practice and two timed flying laps. Set the first grid from the best valid lap and the second from Heat 1 results. Add the two finishing positions for the final grid and break ties by qualifying order. The final sets the overall result.
- [x] Save between sessions, restore the next grid and retain a completed meeting until a new one starts. The weekend uses its own record and leaves Time Trial saves alone.
- [x] Synthesise a two-stroke engine for the Bambino with separate idle, acceleration, power and lift-off sounds. Follow the active kart and attenuate rivals with distance. Save the engine volume preference.
- [x] Run an automated Club meeting with three laps per race and reload after every session. Three rivals finished the heats on 14 points each and lined up in qualifying order. Record and inspect a solo launch, braking, silence in the menu and a full-grid start.
- [ ] **Driver review.** Try free practice and end it via Pause. Check that a reset deletes one qualifying lap. Quit after Heat 1 and verify the grid on return. Compare your engine with the surrounding pack at the start and listen for changes through the banked hairpin. Record the input device and preferred volume.

### Next checks after review

- [ ] **6E** Review engine audio, tyre scrub, contact sounds and track ambience.

## 7. Owner-driver garage

- [x] **7A** Inspect the owned Bambino in a [3D workshop](art/previews/kart-garage.png). Selecting tyres, chassis and engine changes the viewing angle. Condition bars show service, tread and chassis condition.
- [x] **7B** [Compare sealed engines](art/previews/engines.png). Start both at equal output and record the best valid competitive Track A lap for each fitted engine. Keep separate service condition, three pressure choices and 1060, 1080 or 1100 mm rear width. Lock the competitive setup to club defaults plus garage choices.
- [x] **7C** Save one [GBP budget](art/previews/budget.png), equipment and weekend together. The [payment table](README.md#kart-garage) covers entries, family funding, the penalty-free sponsor target and podium bonuses. Validate purchases, rewards, failed writes and v0.3 migration.
- [x] **7D** Apply wear at classification from the first qualifying session. Keep practice and Time Trial free. Below £140, skipping one round earns £150. A skipped round counts in the budget history. Season standings arrive in milestone 9.

Godot 4.8 passed import, the 180-frame startup check and 238/238 automated checks, including a full three-lap Club race, simulated keyboard and Xbox navigation, weekend reloads and the low-budget practice path. Reviewed the garage, purchase confirmation, ledger, event entry and qualifying HUD in Forward+. Physical controller and driving feel checks remain open.

### Balance assumptions

The game uses a £1,000 starting budget. The £720 engine, £161 tyres and £140 meeting are rounded game estimates informed by [KartStore's C50 listing](https://www.kartstore.uk/shop.cfm?cat=1744), [Kart Parts UK's Bambino tyres](https://www.kartpartsuk.com/products/tyres/le-cont/le-cont-msa-bambino-tyres) and a [historical Larkhall entry listing](https://www.kartdirectory.co.uk/circuits/larkhall/). The in-game gearing of 10T front and 80T rear and the width limit draw on the [UK Kart Series Bambino regulations](https://d2ipamgw7obzgz.cloudfront.net/uploads/uploaded_files/c4bac562-463d-49b7-8112-b0c7600d9a43/COMER%20Bambino%20REGS%202023.pdf). These settings describe this game's club class.

Each classified lap uses two tyre condition points and one engine point. Chassis wear is 0.4 points per lap rounded up per session, plus three points per hard impact. A service costs £110. Chassis repairs cost £15 plus £2 per missing point. Wear rates, handling effects, servicing, rewards and single-race fees are provisional game values. Collect comparable laps before changing relative engine performance.

### Review in four steps

- [ ] **7A** Navigate the garage with keyboard and Xbox hardware. Inspect the rear axle, tyres and motor, then cancel a purchase and confirm the balance stays the same.
- [ ] **7B** Try two runs through the banked hairpin at the same braking point. Change only pressure or width. Record the device and how the turn-in and exit feel. Compare tagged laps with matching setup and condition.
- [ ] **7C** Finish a three-lap Single Race and compare the results receipt with the ledger after relaunch. Try a penalty-free finish and one recovery.
- [ ] **7D** Start a weekend with free practice, then qualify and quit. Resume without a second fee. Check wear between heats, repair the kart and verify the final payout. Report how often repairs and tyres feel necessary.

### 7E — Connected paddock

- [x] Share one [Practice menu](art/previews/practice.png) across Quick Drive, the paddock and Race Weekend. Start alone in Solo, accelerate to start With AI or follow the blue kart immediately in Watch AI. Session times stay separate from Time Trial. Godot 4.8 passed 270/270 checks after this change, including simulated keyboard and Xbox navigation, camera resets and returning to each menu.
- [x] Lead with Start Career or Continue Career on the [launch screen](art/previews/title.png). Group the four standalone modes under [Quick Drive](art/previews/quick-drive.png). Combine driver customisation and kart setup in Garage.
- [x] Run a repeatable Larkhall meeting from the [paddock](art/previews/career-paddock.png). Two flying laps set the grid for a 3, 5 or 8 lap final. Carry progress through practice, setup changes and relaunch. Keep the standalone weekend and its heats separate.
- [x] Godot 4.8 passed import, 180 frames of startup and 259/259 checks, including simulated keyboard and Xbox input. In Forward+, an automated driver qualified P1, reloaded the grid and won the three-lap Club final. The [paddock after the final](art/previews/club-paddock-1.png) showed £1,050 from £1,000 after the £140 fee and £190 payout.
- [ ] **Driver review.** Use keyboard or Xbox to practise, qualify, change setup and return to the [final grid](art/previews/club-paddock-0.png). Check that the next action feels obvious. Finish, inspect the [payout](art/previews/club-session-1.png) and return to the paddock. Try Quick Drive without losing your career.

### 7F–7H — Larkhall Club Championship

- [ ] **7F** Link three qualifying-and-final meetings with recurring rivals and saved standings. Award 25, 18, 15, 12, 10, 8, 6 and 4 points in final order. Break ties by wins, next-best finishes and most recent result. Completing the season earns progression regardless of position.
- [ ] **7G** Show race targets, compare results with nearby rivals, recommend maintenance and quote combined work. Make missed rounds cost championship points while retaining family support.
- [ ] **7H** Celebrate podiums and the title, record career achievements and present season stats. Refine transitions, ambience and menu sounds.

## 8. Crail, Fife

- [ ] **8A** Review the driveable 875 m main circuit against the [East of Scotland Kart Club layout](https://www.eskc.net/track-information).
- [ ] **8B** Review kerbs, barriers, paddock, pits and scenery.
- [ ] **8C** Validate racing lines, complete AI weekends, independent timing and ghost playback.

## 9. Scottish championship

- [ ] **9A** Race a six-round season alternating between Larkhall and Crail with championship points and standings.
- [ ] **9B** Carry competitors, sponsors, reputation, equipment, finances and awards across rounds and seasons.

## 10–13. Kart classes

Review each class separately with its own model, engine sound, power delivery, weight, handling, AI, equipment costs and records.

- [ ] **10** Honda Cadet GX200.
- [ ] **11** Rotax Micro MAX as a second Cadet pathway.
- [ ] **12** Rotax Junior MAX.
- [ ] **13** Rotax Senior MAX.

## 14–20. Future releases

- [ ] **14** Weather, wet tyres and changing grip.
- [ ] **15** Boyndie and Golspie.
- [ ] **16** Telemetry, sector comparisons and replays.
- [ ] **17** Custom liveries, helmets, suits and sponsors.
- [ ] **18** National championships and more British circuits.
- [ ] **19** Local split-screen racing.
- [ ] **20** Online multiplayer and leaderboards.

At each checkpoint, run the Godot CLI suite, inspect the game in Godot and pause for driver feedback before starting the next chunk. Export a Windows build only on request.
