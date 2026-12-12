# Northline Rally

Northline Rally is a 3D gravel time trial built in Godot 4.8. Race a Lancia Delta HF Integrale Evo 2 or the original Northline Coupé along High Pass, a 1.99 km alpine stage. Clear four checkpoints and cross the finish to set a time. The game saves your personal best locally.

![Lancia Delta racing through the High Pass stage](docs/screenshots/race.jpg)

## How to play

1. Install [Godot 4.8](https://godotengine.org/download/) and clone or download this repository.
2. In the Godot Project Manager, choose **Import** and select `project.godot` in the repository root.
3. Open the project, wait for the asset import to finish, and press **F5**.
4. Press **Enter** to start a run. Press **V** on the title screen to change cars.

The game includes its models and textures and runs offline after import. The in-game interface is in Russian.

### Run from a terminal

From the repository root, import the assets once and launch the game.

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

## Testing

After importing the assets, run the automated full-stage drive from the repository root. It checks vehicle selection, checkpoints, recovery, pause and restart, headlights, and record persistence.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd
```

To measure frame times during a run at 1920 × 1080, use the windowed test with VSync disabled.

```sh
godot --path . --resolution 1920x1080 --disable-vsync --script res://tests/smoke.gd -- --full-hd
```

Add `--capture=/path/to/existing/directory` at the end to save screenshots of the title screen, race, and results.

## Asset credits

- TARANTULA created the original Lancia Delta model and body texture under CC BY 4.0. Northline Rally adapts the model for steering, wheel animation, and working lights. [Vehicle credits](assets/vehicles/lancia_delta/ATTRIBUTION.md)
- High Pass uses assets from Poly Haven and Free Game 3D Assets, with mountain relief adapted from Copernicus DEM. [Environment credits](assets/stage/ATTRIBUTION.md)
- The title-screen illustration was created with ImageGen.
