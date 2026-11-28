extends Node

const SAMPLE_RATE := 22050
const HIRAJOSHI_FREQS: Array[float] = [293.66, 311.13, 392.00, 440.00, 466.16, 587.33, 622.25, 783.99]

var _sfx_streams: Dictionary = {}
var _koto_notes: Array[AudioStreamWAV] = []
var _wind_stream: AudioStreamWAV

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _wind_player: AudioStreamPlayer
var _koto_player: AudioStreamPlayer
var _koto_timer: float = 1.6
var _music_enabled: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_players()
	_synthesize_all_audio()
	_update_volumes()
	GameManager.settings_changed.connect(_update_volumes)


func _process(delta: float) -> void:
	if not _music_enabled:
		return
	_koto_timer -= delta
	if _koto_timer <= 0.0:
		_koto_timer = _rng.randf_range(2.2, 4.8)
		_play_random_koto_note()


func _setup_players() -> void:
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_players.append(p)

	_wind_player = AudioStreamPlayer.new()
	_wind_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_wind_player)

	_koto_player = AudioStreamPlayer.new()
	_koto_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_koto_player)


func start_ambient_music() -> void:
	if _music_enabled:
		return
	_music_enabled = true
	if _wind_stream and not _wind_player.playing:
		_wind_player.stream = _wind_stream
		_wind_player.play()
	_koto_timer = 1.1


func stop_ambient_music() -> void:
	_music_enabled = false
	if _wind_player.playing:
		_wind_player.stop()


func _update_volumes() -> void:
	var sfx_db: float = -80.0
	var mus_db: float = -80.0
	if not GameManager.muted:
		sfx_db = linear_to_db(maxf(GameManager.sfx_volume, 0.0001))
		mus_db = linear_to_db(maxf(GameManager.music_volume, 0.0001))

	for p in _sfx_players:
		p.volume_db = sfx_db
	if _wind_player:
		_wind_player.volume_db = mus_db - 12.0
	if _koto_player:
		_koto_player.volume_db = mus_db - 4.0


func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, gain_db: float = 0.0) -> void:
	if GameManager.muted or GameManager.sfx_volume <= 0.001:
		return
	if not _sfx_streams.has(sfx_name):
		return
	var player := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	player.stream = _sfx_streams[sfx_name]
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	player.volume_db = linear_to_db(maxf(GameManager.sfx_volume, 0.0001)) + gain_db
	player.play()


func _play_random_koto_note() -> void:
	if _koto_notes.is_empty() or GameManager.muted or GameManager.music_volume <= 0.001:
		return
	var idx: int = _rng.randi_range(0, _koto_notes.size() - 1)
	_koto_player.stream = _koto_notes[idx]
	_koto_player.pitch_scale = _rng.randf_range(0.995, 1.005)
	_koto_player.play()


func _synthesize_all_audio() -> void:
	_sfx_streams["slash_1"] = _synth_slash(0.18, 950.0, 2600.0)
	_sfx_streams["slash_2"] = _synth_slash(0.20, 780.0, 2200.0)
	_sfx_streams["slash_3"] = _synth_slash(0.26, 620.0, 3100.0)
	_sfx_streams["parry_clang"] = _synth_parry_clang()
	_sfx_streams["dash_whoosh"] = _synth_dash()
	_sfx_streams["taiko_boom"] = _synth_taiko()
	_sfx_streams["sheathe_click"] = _synth_sheathe_click()
	_sfx_streams["enemy_hit"] = _synth_enemy_hit()
	_sfx_streams["player_hurt"] = _synth_player_hurt()
	_sfx_streams["seal_pick"] = _synth_seal_pick()
	_sfx_streams["iaijutsu_burst"] = _synth_iaijutsu_burst()
	_sfx_streams["bamboo_cut"] = _synth_bamboo_cut()
	_sfx_streams["shockwave"] = _synth_shockwave()
	_sfx_streams["orb_pickup"] = _synth_orb_pickup()
	_sfx_streams["scroll_clear"] = _synth_scroll_clear()

	_wind_stream = _synth_wind_loop(4.0)
	for freq in HIRAJOSHI_FREQS:
		_koto_notes.append(_synth_koto_note(freq, 2.2))


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: float = clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32767.0))
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _synth_slash(duration: float, f_low: float, f_high: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var phase := 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(count)
		var env: float = sin(minf(u * 4.5, 1.0) * PI * 0.5) * pow(1.0 - u, 1.8)
		var white: float = _rng.randf_range(-1.0, 1.0)
		var cutoff: float = lerpf(f_high, f_low, u) / float(SAMPLE_RATE)
		lp += (white - lp) * clampf(cutoff * 4.5, 0.02, 0.85)
		var band: float = lp - hp_prev * 0.65
		hp_prev = lp
		phase += TAU * lerpf(1450.0, 420.0, u) / float(SAMPLE_RATE)
		var blade_whistle: float = sin(phase) * 0.16 * pow(1.0 - u, 2.2)
		buf[i] = (band * 1.35 + blade_whistle) * env * 0.75
	return _make_wav(buf)


func _synth_parry_clang() -> AudioStreamWAV:
	var duration := 0.72
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var freqs: Array[float] = [1180.0, 1790.0, 2670.0, 3540.0, 4820.0]
	var amps: Array[float] = [0.42, 0.34, 0.25, 0.18, 0.12]
	var decays: Array[float] = [4.5, 5.8, 7.5, 9.5, 13.0]
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var sum: float = 0.0
		for j in range(freqs.size()):
			var fm: float = sin(TAU * freqs[j] * t + sin(TAU * 185.0 * t) * 0.6 * exp(-t * 25.0))
			sum += fm * amps[j] * exp(-t * decays[j])
		var impact: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 55.0) * 0.5
		buf[i] = clampf((sum + impact) * 0.85, -1.0, 1.0)
	return _make_wav(buf)


func _synth_dash() -> AudioStreamWAV:
	var duration := 0.24
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var u: float = float(i) / float(count)
		var env: float = sin(u * PI) * (1.0 - u * 0.4)
		var white: float = _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * lerpf(0.28, 0.06, u)
		buf[i] = lp * env * 0.9
	return _make_wav(buf)


func _synth_taiko() -> AudioStreamWAV:
	var duration := 0.95
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = 54.0 + 96.0 * exp(-t * 16.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var skin: float = sin(phase) * exp(-t * 3.4)
		var thump: float = sin(TAU * 165.0 * t) * exp(-t * 18.0) * 0.35
		var crack: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.45
		buf[i] = tanh((skin * 0.95 + thump + crack) * 1.4) * 0.82
	return _make_wav(buf)


func _synth_sheathe_click() -> AudioStreamWAV:
	var duration := 0.16
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var click: float = (sin(TAU * 2400.0 * t) * 0.5 + sin(TAU * 4100.0 * t) * 0.45) * exp(-t * 42.0)
		var wood: float = sin(TAU * 420.0 * t) * exp(-t * 36.0) * 0.35
		var snap: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 80.0) * 0.4
		buf[i] = clampf((click + wood + snap) * 0.9, -1.0, 1.0)
	return _make_wav(buf)


func _synth_enemy_hit() -> AudioStreamWAV:
	var duration := 0.17
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = lerpf(320.0, 95.0, minf(t * 9.0, 1.0))
		phase += TAU * freq / float(SAMPLE_RATE)
		var body: float = sin(phase) * exp(-t * 19.0) * 0.65
		var tear: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 32.0) * 0.45
		buf[i] = clampf(body + tear, -1.0, 1.0) * 0.8
	return _make_wav(buf)


func _synth_player_hurt() -> AudioStreamWAV:
	var duration := 0.28
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var low: float = sin(TAU * lerpf(160.0, 58.0, t / duration) * t) * exp(-t * 10.0)
		var grit: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 24.0) * 0.4
		buf[i] = clampf((low + grit) * 0.85, -1.0, 1.0)
	return _make_wav(buf)


func _synth_seal_pick() -> AudioStreamWAV:
	var duration := 0.65
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var bell: float = sin(TAU * 587.33 * t) * 0.45 + sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 1174.66 * t) * 0.2
		buf[i] = bell * exp(-t * 4.2) * 0.65
	return _make_wav(buf)


func _synth_iaijutsu_burst() -> AudioStreamWAV:
	var duration := 0.85
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var bass: float = sin(TAU * (48.0 + 130.0 * exp(-t * 14.0)) * t) * exp(-t * 3.5)
		var ring: float = (sin(TAU * 1560.0 * t) + sin(TAU * 2340.0 * t) * 0.6) * exp(-t * 5.5) * 0.32
		var white: float = _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.25
		var slice: float = lp * exp(-t * 9.0) * 0.55
		buf[i] = tanh((bass + ring + slice) * 1.2) * 0.85
	return _make_wav(buf)


func _synth_bamboo_cut() -> AudioStreamWAV:
	var duration := 0.22
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var hollow: float = sin(TAU * 680.0 * t) * 0.5 + sin(TAU * 1020.0 * t) * 0.3
		var snap: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.45
		buf[i] = clampf((hollow * exp(-t * 22.0) + snap) * 0.8, -1.0, 1.0)
	return _make_wav(buf)


func _synth_shockwave() -> AudioStreamWAV:
	var duration := 0.48
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var rumble: float = sin(TAU * (75.0 - 35.0 * (t / duration)) * t) * exp(-t * 5.5)
		var gravel: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 11.0) * 0.35
		buf[i] = clampf((rumble * 0.8 + gravel) * 0.85, -1.0, 1.0)
	return _make_wav(buf)


func _synth_orb_pickup() -> AudioStreamWAV:
	var duration := 0.38
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var f1 := sin(TAU * 783.99 * t) * exp(-t * 9.0) * 0.45
		var f2 := sin(TAU * 1174.66 * maxf(t - 0.06, 0.0)) * (1.0 if t > 0.06 else 0.0) * exp(-maxf(t - 0.06, 0.0) * 8.0) * 0.45
		buf[i] = clampf(f1 + f2, -1.0, 1.0) * 0.72
	return _make_wav(buf)


func _synth_scroll_clear() -> AudioStreamWAV:
	var duration := 1.4
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var bell := (sin(TAU * 440.0 * t) * 0.45 + sin(TAU * 659.25 * t) * 0.30 + sin(TAU * 880.0 * t) * 0.25) * exp(-t * 2.4)
		var drum := sin(TAU * (56.0 + 75.0 * exp(-t * 14.0)) * t) * exp(-t * 3.8) * 0.55
		buf[i] = tanh((bell + drum) * 1.15) * 0.78
	return _make_wav(buf)


func _synth_wind_loop(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(count):
		var u: float = float(i) / float(count)
		var mod: float = 0.55 + 0.45 * sin(TAU * u * 2.0)
		var white: float = _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.032
		lp2 += (lp - lp2) * 0.045
		buf[i] = lp2 * mod * 0.75
	# Crossfade edges for seamless loop
	var fade := int(SAMPLE_RATE * 0.25)
	for i in range(fade):
		var w: float = float(i) / float(fade)
		var tail_idx: int = count - fade + i
		var blended: float = lerpf(buf[tail_idx], buf[i], w)
		buf[i] = blended
		buf[tail_idx] = blended
	return _make_wav(buf, true)


func _synth_koto_note(freq: float, duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var delay_len := maxi(int(round(float(SAMPLE_RATE) / freq)), 2)
	var ring := PackedFloat32Array()
	ring.resize(delay_len)
	for i in range(delay_len):
		ring[i] = _rng.randf_range(-0.85, 0.85)
	var idx := 0
	for i in range(count):
		var next_idx: int = (idx + 1) % delay_len
		var sample: float = 0.5 * (ring[idx] + ring[next_idx]) * 0.994
		ring[idx] = sample
		idx = next_idx
		var fade_out: float = 1.0
		if i > count - 1200:
			fade_out = float(count - i) / 1200.0
		buf[i] = sample * fade_out * 0.65
	return _make_wav(buf)
