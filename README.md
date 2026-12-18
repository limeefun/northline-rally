# Northline Rally

Race a Lancia Delta or Northline Coupé down High Pass, a 1.99 km alpine gravel time trial. Follow the pace notes, clear four checkpoints and beat your personal best.

![Northline Rally gameplay showing a gravel corner, pace notes and the stage results](docs/screenshots/gameplay.gif)

## How to play

Press **Enter** to start and **V** on the title screen to change cars. The interface is in Russian and the game saves your best time locally.

After you set a new personal best, the next run includes a translucent blue ghost of that drive, using the car you drove at the time. The timing panel compares your cumulative time to the record at each checkpoint and at the finish. A negative split means you are ahead. Records made before 0.2 keep their best time and acquire a ghost when you beat it. The Russian co-driver calls the direction and severity of upcoming corners; the **M** sound control also mutes the voice.

### Run from source

Install [Godot 4.8](https://godotengine.org/download/archive/4.8-stable/), clone or download this repository, and import `project.godot` in the Godot Project Manager. Wait for the asset import to finish and press **F5**. The project bundles its models and textures and runs offline after import.

From the repository root, you can also import and run it from a terminal.

```sh
godot --headless --editor --path . --import
godot --path .
```

On macOS, use `/Applications/Godot.app/Contents/MacOS/Godot` in place of `godot` if the executable is outside your shell's PATH.

## Controls

| Key | Action |
| --- | --- |
| Enter | Start, resume, or retry a run |
| V | Switch cars on the title screen |
| W / Up | Accelerate |
| S / Down | Brake, then reverse when held |
| A and D / Left and Right | Steer |
| Space | Handbrake |
| Backspace | Recover to the road with a three-second penalty |
| C | Switch between chase and bumper cameras |
| H | Toggle headlights |
| M | Toggle sound |
| R | Restart the run |
| Esc | Pause, resume, or return to the menu from the results screen |

## Screenshots

| Title screen | Stage results |
| --- | --- |
| ![Northline Rally title screen and vehicle selector](docs/screenshots/menu.jpg) | ![High Pass finish screen with the stage time](docs/screenshots/finish.jpg) |

## Roadmap

### Version 0.2

- [x] **Personal-best ghost.** Race against a replay of your fastest run and see how far ahead or behind you are at each checkpoint.
- [x] **Voiced co-driver cues.** Hear the upcoming turn direction and severity so you can keep your eyes on the road.

### Future ideas

- **Second rally stage.** Tight hairpins, elevation changes, and a climb from the forest to an open alpine pass.
- **Distinct car handling.** Give the Lancia Delta and Northline Coupé different traction on corner exit, braking stability, and handbrake response.
- **Gamepad support and graphics presets.** Add adjustable stick dead zones and quality settings for 1080p play.
- **Weather and night stages.** Add rain, fog, and night runs. Wet gravel changes braking distances and how the car slides.
- **Championship mode.** Link several stages with a combined time and repairs between runs.

## Under the hood

- [How High Pass generates pace notes](docs/pace-notes.md) follows one real turn from the road centerline to the HUD.
- [Stage generation](scripts/rally_stage.gd), [pace-note logic](scripts/rally.gd), and the [automated stage drive](tests/smoke.gd).
- The [ghost recorder](scripts/rally_ghost.gd) keeps the visual state and cumulative splits of the personal best.

## Testing

After importing the assets, run the automated full-stage drive from the repository root. It checks vehicle selection, checkpoints, recovery, pause and restart, headlights, and record persistence.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd
```

The 0.2 regression test covers the ghost across record attempts, recovery, pause, restart, vehicle changes, legacy records, corrupt replay data and co-driver cues.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/roadmap_02.gd
```

To measure frame times during a run at 1920 × 1080, use the windowed test with VSync disabled.

```sh
godot --path . --resolution 1920x1080 --disable-vsync --script res://tests/smoke.gd -- --full-hd
```

Add `--capture=/path/to/existing/directory` at the end to save screenshots of the title screen, race, and results.

## License

The original Northline Rally game code is licensed under the [MIT License](LICENSE). Asset credits and the terms for third-party assets are listed below.

## Asset credits

- TARANTULA created the original Lancia Delta model and body texture under CC BY 4.0. Northline Rally adapts the model for steering, wheel animation, and working lights. [Vehicle credits](assets/vehicles/lancia_delta/ATTRIBUTION.md)
- High Pass uses assets from Poly Haven and Free Game 3D Assets, with mountain relief adapted from Copernicus DEM. [Environment credits](assets/stage/ATTRIBUTION.md)
- The offline Russian co-driver recordings were generated using Piper and the `ru_RU-dmitri-medium` voice. [Voice credits](assets/codriver/ATTRIBUTION.md)
- The title-screen illustration was created with ImageGen.
