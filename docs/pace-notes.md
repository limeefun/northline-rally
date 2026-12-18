# How Northline Rally generates pace notes from road geometry in Godot 4

At about 230 m along High Pass, the HUD displays `ЛЕВЫЙ 6 · 50 М` (*left 6, 50 m*). The game generated that cue from the road centerline when the stage loaded. The same scan produced nine notes for High Pass.

![Top-down map of the High Pass bend, with the car at around 230 m, the Left 6 marker at 282 m, and the entry and exit tangents at 272 and 312 m](screenshots/pace-note-map.png)

## Detect the bend

The stage can sample a position or tangent at a distance along the centerline. `tangent_at()` estimates a heading from points 2 m before and after the requested position. The note generator moves its cursor in 8 m steps and compares two headings, one 20 m before the cursor and one 20 m after it.

```gdscript
var before := stage.tangent_at(cursor - 20.0)
var after := stage.tangent_at(cursor + 20.0)
var turn := rad_to_deg(before.signed_angle_to(after, Vector3.UP))
```

In the project's coordinate system, a positive angle signals a left turn and a negative angle signals a right turn. A sample qualifies when the angle's magnitude reaches 15°. The scan groups consecutive qualifying samples with the same sign and keeps the strongest one. It closes the group when the angle drops below 15° or changes sign, then places a note 10 m before the strongest sample. [Note generation](../scripts/rally.gd) · [Centerline sampling](../scripts/rally_stage.gd#L84)

## Turn the bend into a HUD cue

For this bend, the strongest sample sits at **292 m**. The headings sampled at **272 m** and **312 m** yield **+19.0°**. The plus sign gives *left*. Angles from 15° to just under 26° give grade 6. Every additional 11° lowers the grade by one, with a minimum grade of 1.

The note lands at **282 m** after the 10 m offset. Around **230 m**, the car has roughly **52 m** to go to reach the marker. The HUD rounds the remaining distance to the nearest 10 m and shows **50 m**.

![Northline Rally on High Pass with a Left 6, 50 m pace note at the top of the gameplay HUD](screenshots/race.jpg)

During the run the game projects the car onto the route. The HUD shows the next note when its marker is within 150 m ahead and advances after the car passes the marker by more than 9 m. The cue stays visible near its marker even after the displayed distance rounds to zero. The voice channel uses the car's speed to aim for about three seconds before a turn and slightly more time before sharp turns and obstacles. Close groups of notes account for their recording lengths and a short pause between announcements. The English or Russian radio-style Ogg Vorbis recording matches the direction and grade. The co-driver language is independent of the HUD language, and playback respects the game's mute and pause controls. Recovery resets calls whose markers are again outside the call zone of the stopped car. [Note selection](../scripts/rally.gd) · [HUD rendering](../scripts/rally_hud.gd) · [Voice playback](../scripts/rally_sound.gd)

## Try it on High Pass

Run the game with Godot 4.8 and watch the HUD through the opening bends. The automated stage drive checks that the stage generates notes, then drives the full course through all checkpoints and verifies the saved record. [Run from source](../README.md#run-from-source) · [Smoke test](../tests/smoke.gd)
