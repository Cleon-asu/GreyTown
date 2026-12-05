extends Node
## Music, east-coast ambience, rhythmic footsteps, close-range phone ring, and
## one-shot SFX. Leading silence is trimmed per clip so sounds hit right on the
## action, and soundtracks stay low so SFX read clearly.

signal muted_changed(muted: bool)

const SILENT_DB := -80.0
const MUSIC_DB := -18.0

## walk.mp3 holds one step at 0.15..0.75s followed by ~1.9s of silence; trigger
## alternating steps at a steady walking cadence instead of looping raw silence.
const WALK_DB := -13.0
const WALK_FROM := 0.16
const WALK_END := 0.80
const WALK_STEP_INTERVAL := 0.42

## water.mp3 has ~0.94s of leading silence and fades out after ~6.0s.
const WATER_MAX_DB := -11.0
const WATER_LOOP_START := 0.95
const WATER_LOOP_END := 6.0

## phone_ring.mp3 rings at 0.27..2.31s with ~1.4s of trailing silence.
const PHONE_RING_RADIUS := 3.0
const PHONE_RING_MIN_DB := -20.0
const PHONE_RING_MAX_DB := -5.0
const PHONE_RING_FROM := 0.25
const PHONE_RING_END := 2.35
const PHONE_RING_PAUSE := 1.8

## loading_object.mp3 rises steadily from 0.45..2.00s (~1.55s), matching DWELL_TIME (1.5s).
const LOADING_PATH := "res://audio/sfx/loading_object.mp3"
const LOADING_DB := -4.0
const LOADING_FROM := 0.45
const LOADING_END := 2.05

const SFX_POOL_SIZE := 8

const MUSIC_PATHS := {
	"dark": "res://audio/music/soundtrack_dark.mp3",
	"cloudy": "res://audio/music/soundtrack_cloudy.mp3",
	"intriguing": "res://audio/music/soundtrack_intriguing.mp3",
}

## Measured per-file loudness compensation and leading-silence trim (seconds).
const SFX_CONFIG := {
	"alert": {"path": "res://audio/sfx/alert.mp3", "db": -3.0, "from": 0.45},
	"big_alert": {"path": "res://audio/sfx/big_alert.mp3", "db": -2.0, "from": 0.58},
	"closed_door": {"path": "res://audio/sfx/closed_door.mp3", "db": -4.0, "from": 0.24},
	"door": {"path": "res://audio/sfx/door.mp3", "db": -3.0, "from": 0.38},
	"final_result": {"path": "res://audio/sfx/final_result.mp3", "db": -1.5, "from": 0.62},
	"grabbing": {"path": "res://audio/sfx/grabbing.mp3", "db": -3.0, "from": 0.35},
	"notification": {"path": "res://audio/sfx/notification.mp3", "db": -2.0, "from": 0.0},
	"paper": {"path": "res://audio/sfx/paper.mp3", "db": 10.0, "from": 0.38},
	"phone_post": {"path": "res://audio/sfx/phone_post.mp3", "db": -2.5, "from": 0.34},
	"talking": {"path": "res://audio/sfx/talking.wav", "db": -5.0, "from": 0.05},
	"transition": {"path": "res://audio/sfx/transition.mp3", "db": 0.0, "from": 0.28},
	"zoom_magnifier": {"path": "res://audio/sfx/zoom_magnifier.mp3", "db": -3.5, "from": 0.12},
}

const WALK_PATH := "res://audio/sfx/walk.mp3"
const WATER_PATH := "res://audio/sfx/water.mp3"
const PHONE_RING_PATH := "res://audio/sfx/phone_ring.mp3"

var muted := false

var _music_streams := {}
var _sfx_streams := {}
var _music_players: Array[AudioStreamPlayer] = []
var _music_index := 0
var _current_music := ""
var _music_tween: Tween

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0

var _walk_players: Array[AudioStreamPlayer] = []
var _walk_index := 0
var _walking := false
var _walk_timer := 0.0

var _water_player: AudioStreamPlayer
var _water_target := 0.0
var _water_level := 0.0

var _ring_player: AudioStreamPlayer
var _ring_active := false
var _ring_gain := 0.0
var _ring_current_gain := 0.0
var _ring_cooldown := 0.0

var _loading_player: AudioStreamPlayer
var _loading_active := false
var _loading_level := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for key in MUSIC_PATHS:
		_music_streams[key] = _load_stream(MUSIC_PATHS[key], true)
	for key in SFX_CONFIG:
		_sfx_streams[key] = _load_stream(SFX_CONFIG[key]["path"], false)

	for i in 2:
		var mp := AudioStreamPlayer.new()
		mp.volume_db = SILENT_DB
		add_child(mp)
		_music_players.append(mp)

	for i in SFX_POOL_SIZE:
		var sp := AudioStreamPlayer.new()
		add_child(sp)
		_sfx_pool.append(sp)

	var walk_stream := _load_stream(WALK_PATH, false)
	for i in 2:
		var wp := AudioStreamPlayer.new()
		wp.stream = walk_stream
		wp.volume_db = WALK_DB
		add_child(wp)
		_walk_players.append(wp)

	_water_player = AudioStreamPlayer.new()
	_water_player.stream = _load_stream(WATER_PATH, true)
	_water_player.volume_db = SILENT_DB
	add_child(_water_player)

	_ring_player = AudioStreamPlayer.new()
	_ring_player.stream = _load_stream(PHONE_RING_PATH, false)
	_ring_player.volume_db = SILENT_DB
	add_child(_ring_player)

	_loading_player = AudioStreamPlayer.new()
	_loading_player.stream = _load_stream(LOADING_PATH, false)
	_loading_player.volume_db = SILENT_DB
	add_child(_loading_player)


func _process(delta: float) -> void:
	_step_walk(delta)
	_step_water(delta)
	_step_ring(delta)
	_step_loading(delta)


# --- mute ---------------------------------------------------------------

func set_muted(on: bool) -> void:
	if muted == on:
		return
	muted = on
	AudioServer.set_bus_mute(0, muted)
	muted_changed.emit(muted)


func toggle_mute() -> void:
	set_muted(not muted)


# --- music --------------------------------------------------------------

## Maps story phases to soundtracks:
## 0 (title / calm walk): silent; 1-2: dark; 3-4: cloudy; 5 (finale): intriguing.
func set_music_for_phase(phase: int, fade_seconds := 2.0) -> void:
	match phase:
		0:
			stop_music(fade_seconds)
		1, 2:
			play_music("dark", fade_seconds)
		3, 4:
			play_music("cloudy", fade_seconds)
		_:
			play_music("intriguing", fade_seconds)


func play_music(track: String, fade_seconds := 2.0) -> void:
	if track == "":
		stop_music(fade_seconds)
		return
	if track == _current_music and _music_players[_music_index].playing:
		return
	var stream: AudioStream = _music_streams.get(track)
	if stream == null:
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	var old_player := _music_players[_music_index]
	_music_index = 1 - _music_index
	var new_player := _music_players[_music_index]
	_current_music = track

	new_player.stop()
	new_player.stream = stream
	var target_linear := db_to_linear(MUSIC_DB)
	if fade_seconds <= 0.0:
		old_player.stop()
		old_player.volume_db = SILENT_DB
		new_player.volume_db = MUSIC_DB
		new_player.play()
		return

	new_player.volume_db = SILENT_DB
	new_player.play()
	_music_tween = create_tween().set_parallel()
	_music_tween.tween_method(_set_player_linear.bind(new_player), 0.0, target_linear, fade_seconds)
	if old_player.playing:
		var old_linear := db_to_linear(old_player.volume_db)
		_music_tween.tween_method(_set_player_linear.bind(old_player), old_linear, 0.0, fade_seconds)
		_music_tween.chain().tween_callback(func():
			if old_player != _music_players[_music_index]:
				old_player.stop()
				old_player.volume_db = SILENT_DB)


func stop_music(fade_seconds := 0.8) -> void:
	_current_music = ""
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if fade_seconds <= 0.0:
		for p in _music_players:
			p.stop()
			p.volume_db = SILENT_DB
		return
	var any := false
	_music_tween = create_tween().set_parallel()
	for p in _music_players:
		if p.playing:
			any = true
			var start_lin := db_to_linear(p.volume_db)
			_music_tween.tween_method(_set_player_linear.bind(p), start_lin, 0.0, fade_seconds)
	if any:
		_music_tween.chain().tween_callback(func():
			if _current_music == "":
				for p in _music_players:
					p.stop()
					p.volume_db = SILENT_DB)
	else:
		_music_tween.kill()


# --- one-shot SFX -------------------------------------------------------

func play_sfx(sfx_name: String, volume_offset_db := 0.0, pitch_variance := 0.0, base_pitch := 1.0) -> void:
	var stream: AudioStream = _sfx_streams.get(sfx_name)
	if stream == null:
		return
	var cfg: Dictionary = SFX_CONFIG[sfx_name]
	var player := _next_sfx_player()
	player.stream = stream
	player.volume_db = float(cfg["db"]) + volume_offset_db
	player.pitch_scale = base_pitch + (randf_range(-pitch_variance, pitch_variance) if pitch_variance > 0.0 else 0.0)
	player.play(float(cfg.get("from", 0.0)))


# --- dynamic loops (footsteps, coast water, dropped phone ring) ---------

func set_walking(on: bool) -> void:
	if _walking == on:
		return
	_walking = on
	if on:
		# Brief onset so tiny tap adjustments don't fire a spurious step.
		_walk_timer = 0.06
	else:
		_walk_timer = 0.0


## amount in [0, 1]: 0 inland or indoors, ramping up near the east coast.
func set_water_level(amount: float) -> void:
	_water_target = clampf(amount, 0.0, 1.0)


## Rings the dropped phone only while active and the spy is really close.
func update_phone_ring(active: bool, distance: float) -> void:
	if not active:
		_ring_active = false
		_ring_gain = 0.0
		_ring_current_gain = 0.0
		_ring_cooldown = 0.0
		if _ring_player and _ring_player.playing:
			_ring_player.stop()
		return
	if distance > PHONE_RING_RADIUS:
		_ring_active = false
		_ring_gain = 0.0
		return
	_ring_active = true
	var k := clampf(1.0 - distance / PHONE_RING_RADIUS, 0.0, 1.0)
	var db := lerpf(PHONE_RING_MIN_DB, PHONE_RING_MAX_DB, sqrt(k))
	_ring_gain = db_to_linear(db)


## Plays the rising loading sound while holding the magnifier on a clue;
## fades out immediately if the lens moves off or the clue finishes loading.
func set_loading_object(active: bool, restart := false) -> void:
	if not active:
		_loading_active = false
		return
	if restart or not _loading_active:
		_loading_active = true
		_loading_level = 1.0
		if _loading_player and _loading_player.stream != null:
			_set_player_linear(db_to_linear(LOADING_DB), _loading_player)
			_loading_player.play(LOADING_FROM)


## Stops footsteps, water, phone ring, and object loading (title screen / restart).
func stop_all_loops() -> void:
	_walking = false
	_walk_timer = 0.0
	for wp in _walk_players:
		wp.stop()
	_water_target = 0.0
	_water_level = 0.0
	if _water_player:
		_water_player.stop()
		_water_player.volume_db = SILENT_DB
	update_phone_ring(false, INF)
	_loading_active = false
	_loading_level = 0.0
	if _loading_player:
		_loading_player.stop()
		_loading_player.volume_db = SILENT_DB


# --- internal -----------------------------------------------------------

func _step_walk(delta: float) -> void:
	for wp in _walk_players:
		if wp.playing and wp.get_playback_position() >= WALK_END:
			wp.stop()
	if not _walking:
		return
	_walk_timer -= delta
	if _walk_timer <= 0.0:
		var wp := _walk_players[_walk_index]
		_walk_index = 1 - _walk_index
		if wp.stream != null:
			wp.volume_db = WALK_DB + randf_range(-1.5, 1.0)
			wp.pitch_scale = randf_range(0.94, 1.06)
			wp.play(WALK_FROM)
		_walk_timer = WALK_STEP_INTERVAL


func _step_water(delta: float) -> void:
	if _water_player.stream == null:
		return
	_water_level = move_toward(_water_level, _water_target, delta * 0.9)
	if _water_level > 0.002:
		if not _water_player.playing:
			_water_player.play(WATER_LOOP_START)
		elif _water_player.get_playback_position() >= WATER_LOOP_END:
			_water_player.seek(WATER_LOOP_START)
		_set_player_linear(_water_level * db_to_linear(WATER_MAX_DB), _water_player)
	elif _water_player.playing:
		_water_player.stop()


func _step_ring(delta: float) -> void:
	if _ring_player.stream == null:
		return
	if _ring_player.playing and _ring_player.get_playback_position() >= PHONE_RING_END:
		_ring_player.stop()
	if _ring_active:
		if _ring_player.playing:
			_ring_current_gain = move_toward(_ring_current_gain, _ring_gain, delta * 3.0)
			_set_player_linear(_ring_current_gain, _ring_player)
		else:
			_ring_cooldown -= delta
			if _ring_cooldown <= 0.0:
				_ring_current_gain = _ring_gain
				_set_player_linear(_ring_current_gain, _ring_player)
				_ring_player.play(PHONE_RING_FROM)
				_ring_cooldown = PHONE_RING_PAUSE
	else:
		if _ring_player.playing:
			_ring_current_gain = move_toward(_ring_current_gain, 0.0, delta * 3.0)
			if _ring_current_gain <= 0.001:
				_ring_player.stop()
				_ring_current_gain = 0.0
			else:
				_set_player_linear(_ring_current_gain, _ring_player)
		_ring_cooldown = 0.0


func _step_loading(delta: float) -> void:
	if _loading_player.stream == null:
		return
	if _loading_active:
		if _loading_player.playing and _loading_player.get_playback_position() >= LOADING_END:
			_loading_player.stop()
	elif _loading_player.playing:
		_loading_level = move_toward(_loading_level, 0.0, delta * 9.0)
		if _loading_level <= 0.001:
			_loading_player.stop()
			_loading_level = 0.0
		else:
			_set_player_linear(_loading_level * db_to_linear(LOADING_DB), _loading_player)


func _next_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	var p := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	return p


## Bound as `_set_player_linear.bind(player)` in Tween.tween_method (value first).
func _set_player_linear(linear: float, p: AudioStreamPlayer) -> void:
	p.volume_db = SILENT_DB if linear <= 0.0001 else linear_to_db(linear)


func _load_stream(path: String, looping: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("Audio file not found: %s" % path)
		return null
	var res := load(path) as AudioStream
	if res == null:
		return null
	if looping:
		var copy := res.duplicate() as AudioStream
		if copy is AudioStreamMP3:
			(copy as AudioStreamMP3).loop = true
		elif copy is AudioStreamWAV:
			(copy as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		return copy
	return res
