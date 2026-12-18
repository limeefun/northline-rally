extends Node

signal playback_drained

const SAMPLE_RATE := 22050
const BEAT_HZ := 32.0
const DRAIN_TIMEOUT_USEC := 130_000
const LEFT_CUES := [
	preload("res://assets/codriver/left_1.wav"), preload("res://assets/codriver/left_2.wav"),
	preload("res://assets/codriver/left_3.wav"), preload("res://assets/codriver/left_4.wav"),
	preload("res://assets/codriver/left_5.wav"), preload("res://assets/codriver/left_6.wav"),
]
const RIGHT_CUES := [
	preload("res://assets/codriver/right_1.wav"), preload("res://assets/codriver/right_2.wav"),
	preload("res://assets/codriver/right_3.wav"), preload("res://assets/codriver/right_4.wav"),
	preload("res://assets/codriver/right_5.wav"), preload("res://assets/codriver/right_6.wav"),
]

var motor := AudioStreamPlayer.new()
var gravel := AudioStreamPlayer.new()
var signal_player := AudioStreamPlayer.new()
var codriver_player := AudioStreamPlayer.new()
var ready_sound: AudioStreamWAV
var go_sound: AudioStreamWAV
var muted := false:
	set(value):
		muted = value
		if muted:
			stop_note()
var _exit_started := false
var _exit_drained := false


func _ready() -> void:
	for player in [motor, gravel, signal_player, codriver_player]:
		# Stop before Godot pauses the player during its exit-tree notification.
		player.tree_exiting.connect(player.stop)
		add_child(player)
	codriver_player.volume_db = -3.0
	if DisplayServer.get_name() == "headless":
		return
	motor.stream = _make_motor()
	motor.volume_db = -80.0
	gravel.stream = _make_gravel()
	gravel.volume_db = -80.0
	signal_player.volume_db = -14.0
	ready_sound = _make_signal(526.0, 0.105)
	go_sound = _make_signal(788.0, 0.21)


func update_car(delta: float, speed: float, gear: int, load_amount: float, on_gravel: bool,
		running: bool) -> void:
	if _exit_started or motor.stream == null:
		return
	if running and not motor.playing and not muted:
		motor.play()
		gravel.play()
	var speed_ratio := clampf(speed / 145.0, 0.0, 1.0)
	var active_gear := maxi(1, gear)
	var band := clampf((speed - 27.0 * (active_gear - 1)) / 43.0, 0.0, 1.0)
	var blend := 1.0 - exp(-8.5 * delta)
	var target_pitch := 0.81 + 1.22 * band + 0.19 * load_amount
	motor.pitch_scale = lerpf(motor.pitch_scale, target_pitch, blend)
	var target_motor := -28.0 + 10.0 * load_amount + 5.0 * speed_ratio
	motor.volume_db = lerpf(motor.volume_db, target_motor if running and not muted else -80.0, blend)
	gravel.pitch_scale = lerpf(gravel.pitch_scale, 0.68 + 0.77 * speed_ratio, blend)
	var target_gravel := -44.0 + 21.0 * speed_ratio + (1.0 if on_gravel else 3.0)
	gravel.volume_db = lerpf(gravel.volume_db,
		target_gravel if running and not muted and speed >= 5.0 else -80.0, blend)
	if muted and signal_player.playing:
		signal_player.stop()
	if (not running or muted) and motor.playing and motor.volume_db < -68.0:
		motor.stop()
		gravel.stop()


func count(start: bool) -> void:
	if _exit_started or muted or ready_sound == null:
		return
	signal_player.stream = go_sound if start else ready_sound
	signal_player.play()


func speak_note(is_left: bool, level: int) -> bool:
	if _exit_started or muted or codriver_player.playing or level < 1 or level > 6:
		return false
	var cues := LEFT_CUES if is_left else RIGHT_CUES
	codriver_player.stream = cues[level - 1]
	if DisplayServer.get_name() != "headless":
		codriver_player.play()
	return true


func pause_note(paused: bool) -> void:
	codriver_player.stream_paused = paused


func stop_note() -> void:
	codriver_player.stop()
	codriver_player.stream_paused = false


func drain_before_exit() -> void:
	if _exit_drained:
		return
	if _exit_started:
		await playback_drained
		return
	_exit_started = true
	motor.stop()
	gravel.stop()
	signal_player.stop()
	stop_note()
	if DisplayServer.get_name() != "headless":
		var tree := get_tree()
		var stopped_at := Time.get_ticks_usec()
		while Time.get_ticks_usec() - stopped_at < DRAIN_TIMEOUT_USEC:
			await tree.process_frame
			var since_stop := float(Time.get_ticks_usec() - stopped_at) / 1_000_000.0
			if AudioServer.get_time_since_last_mix() < since_stop:
				break
		# The mixer finishes the fade, then the main loop releases the playback.
		await tree.process_frame
	_exit_drained = true
	playback_drained.emit()


func _make_motor() -> AudioStreamWAV:
	var sample_count := SAMPLE_RATE / 2.0
	var data := PackedByteArray()
	data.resize(int(sample_count) * 2)
	for i in int(sample_count):
		var time := float(i) / SAMPLE_RATE
		var phase := TAU * BEAT_HZ * time
		var firing := pow(0.5 + 0.5 * cos(phase), 5.0) - 0.246
		var hum := 0.18 * sin(phase * 0.5) + 0.22 * sin(phase)
		var buzz := 0.08 * sin(phase * 3.0) + 0.04 * sin(phase * 5.0)
		_write_sample(data, i, firing * 0.46 + hum + buzz)
	return _wave(data, true)


func _make_gravel() -> AudioStreamWAV:
	var random := RandomNumberGenerator.new()
	random.seed = 2761
	var sample_count := SAMPLE_RATE
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var low := 0.0
	var grain := 0.0
	for i in sample_count:
		var time := float(i) / SAMPLE_RATE
		var source := random.randf_range(-1.0, 1.0)
		low = lerpf(low, source, 0.092)
		grain = lerpf(grain, absf(source) * random.randf(), 0.13)
		var modulation := 0.75 + 0.25 * sin(time * TAU * 14.0)
		var envelope := minf(1.0, minf(time * 110.0, (1.0 - time) * 110.0))
		_write_sample(data, i, (low * (1.0 + grain) * modulation + 0.12 * source) * envelope)
	return _wave(data, true)


func _make_signal(frequency: float, duration: float) -> AudioStreamWAV:
	var sample_count := floori(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in sample_count:
		var time := float(i) / SAMPLE_RATE
		var envelope := minf(1.0, minf(time / 0.006, (duration - time) / 0.04))
		var phase := TAU * frequency * time
		_write_sample(data, i, (sin(phase) * 0.58 + sin(phase * 2.0) * 0.09) * envelope)
	return _wave(data, false)


func _write_sample(data: PackedByteArray, index: int, value: float) -> void:
	data.encode_s16(index * 2, roundi(clampf(value, -1.0, 1.0) * 32767.0))


func _wave(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = SAMPLE_RATE
	audio.data = data
	if loop:
		audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
		@warning_ignore("integer_division")
		audio.loop_end = data.size() / 2
	return audio
