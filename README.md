# HMT Karting

A kart-racing time trial built in Godot 4.7.2. Drive the orange **#42 Bambino** around hand-built Larkhall Track A, beat your personal best, and tune the kart's handling to your liking.

![Timing gantry over the start straight](art/previews/start-line-crossing.png)

## Run it

- **Windows:** open [`build/windows/HMT Karting.exe`](<build/windows/HMT Karting.exe>).
- **Source:** open `project.godot` in Godot 4.7.2 (Forward+ renderer) and press **F5**.

## Controls

| Action | Keyboard | Xbox |
| --- | --- | --- |
| Accelerate | W or ↑ | RT |
| Brake | S or ↓ | LT |
| Steer | A / D or ← / → | Left stick |
| Show or hide ghost | G | X |
| Reset to grid | R | Y |
| Pause & tune handling | F3 | Menu |

## Time trial

Cross the chequered line in the racing direction to start a flying lap. The clock tracks the **current lap**, **last lap** and **personal best**. Checkpoints must be crossed in order — reversing, skipping a gate or cutting invalidates the lap, so cross the line forwards again to start a fresh attempt. A quicker valid lap is saved automatically per layout (`user://larkhall_track_a_pb.cfg`), and resetting to the grid keeps your completed times.

A translucent aqua kart replays your fastest recorded valid lap. It starts with your lap clock and has no collision. Press **G** or **Xbox X** to hide or show it. The Ghost row gives its lap time. If your existing PB predates replays, your next valid lap supplies the first ghost and your historical PB stays on the board.

![The orange Bambino chasing its saved ghost at Larkhall](art/previews/pb-ghost.png)

## Handling tuning

Press **F3** (Xbox **Menu**) to pause and open the tuning panel. Changes apply live and save to a player profile:

- Lift-off braking, brake strength and steering response
- Cornering grip and lateral grip recovery
- **Oversteer** — how readily the rear steps out (and spins) on a too-sharp turn at speed

## Screenshots

<table>
  <tr>
    <td><img src="art/previews/grid.png" alt="Start grid" width="440"></td>
    <td><img src="art/previews/hairpin.png" alt="Banked hairpin" width="440"></td>
  </tr>
  <tr>
    <td><img src="art/previews/paddock.png" alt="Paddock and pit lane" width="440"></td>
    <td><img src="art/previews/kart.png" alt="The #42 Bambino" width="440"></td>
  </tr>
  <tr>
    <td><img src="art/previews/engine.png" alt="Exposed engine" width="440"></td>
  </tr>
</table>

## Development

Project structure, the Blender art pipeline and validation commands are in [AGENTS.md](AGENTS.md). The current status and driver-test checklist are in [ROADMAP.md](ROADMAP.md).
