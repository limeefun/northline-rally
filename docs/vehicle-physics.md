# Vehicle physics

Northline Rally uses one `RigidBody3D` controller ([rally_car.gd](../scripts/rally_car.gd)) and one independent configuration per vehicle. Godot integrates the chassis at 60 Hz. Each wheel casts a suspension ray against the collision surface, calculates its spring and damper load, and applies longitudinal and lateral tire forces at its own contact patch. Wheel angular velocity and steering geometry drive the visible wheel pivots. The engine uses a torque curve, gear ratios, simplified clutch and shift timing, drivetrain distribution, and engine braking. Service braking has slip-limited ABS behavior, while the handbrake can lock the rear wheels. Ramps launch the car through terrain geometry and gravity.

## Lancia Delta HF Integrale Evo 2

The [Delta specification](../assets/vehicles/specs/lancia_delta.tres) uses 1,340 kg, a 2.479 m wheelbase, a 1.506/1.504 m front/rear track, 205/45 R16 tire dimensions, 47/53 front/rear torque distribution, five forward ratios and a 3.111 final drive. The torque curve is an approximation of the published 1993 engine data (308 Nm CEE at 2,500 rpm and 155 kW CEE at 5,750 rpm). Static mass distribution (approximately 63.7% front) follows an independently weighed Evo 2.

Sources:

- [Lancia 1993 factory technical supplement](https://berlinasportivo.com/Technical/lancia/hfintevo2/introduction.pdf)
- [Factory 1991 gearbox and differential data](https://www.avtoitalia.ru/katalog/Lancia%20delta/Vol%202/08%20-%20Evo%201%20Technical%20Data.pdf#page=31)
- [Factory 1991 front suspension data](https://www.avtoitalia.ru/katalog/Lancia%20delta/Vol%202/08%20-%20Evo%201%20Technical%20Data.pdf#page=45) and [rear suspension data](https://www.avtoitalia.ru/katalog/Lancia%20delta/Vol%202/08%20-%20Evo%201%20Technical%20Data.pdf#page=47). These give approximate spring rates of 19.9 and 21.3 kN/m for the preceding Evo 1 and serve as a starting point for the Evo 2.
- [Auto Motor und Sport Evo 2 test](https://www.auto-motor-und-sport.de/test/lancia-delta-integrale-evo-2/) for the measured axle weights and braking deceleration.

The inertia tensor, center-of-mass height, damper coefficients, tire grip, effective rolling resistance and detailed torque response are calibration estimates. The gravel setup represents a road-based Delta prepared for rally stages. The factory asphalt performance is a reference for verification. The fictional [Northline Coupé](../assets/vehicles/specs/northline_coupe.tres) has its own lighter chassis, six-speed gearbox and rear-wheel drive.

## Adding a car

1. Create a new `.tres` resource with the [vehicle specification script](../scripts/vehicles/vehicle_spec.gd) and fill in its mass, dimensions, suspension, tires, transmission, engine, braking and steering characteristics. Copy an existing resource as a starting point and change the values for the new car.
2. Assign a new integer `id`, a display name, and a model script extending [CarModel](../scripts/rally_car_model.gd). The model root represents the nominal road plane, with forward along negative Z. Provide four wheel pivots in front-left, front-right, rear-left, rear-right order, and two front steering pivots. The base model aligns them with the configured tracks, wheelbase and radius.
3. Add the resource to `SPECS` in the [vehicle catalog](../scripts/vehicles/vehicle_catalog.gd). Keep the existing IDs stable, because recorded ghosts refer to them.
4. Run the vehicle physics test and the stage drive tests. The vehicle menu and ghost renderer use the catalog. Each vehicle gets a fresh specification instance and wheel/transmission state when selected.

All lengths, loads and performance data in the specifications use SI units except the engine RPM and dimensionless ratios. Surface grip and rolling resistance are indexed in the order gravel, grass, water and asphalt.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/vehicle_physics.gd
godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/stages.gd
```
