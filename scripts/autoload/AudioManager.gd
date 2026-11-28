extends Node

const SAMPLE_RATE := 22050
const HIRAJOSHI_FREQS: Array[float] = [293.66, 311.13, 392.00, 440.00, 466.16, 587.33, 622.25, 783.99]
const SHAKUHACHI_FREQS: Array[float] = [293.66, 392.00, 440.00, 587.33, 622.25]

var _sfx_streams: Dictionary = {}
var _koto_notes: Array[AudioStreamWAV] = []
var _shakuhachi_notes: Array[AudioStreamWAV] = []
var _wind_stream: AudioStreamWAV
var _taiko_loop_stream: AudioStreamWAV

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _wind_player: AudioStreamPlayer
var _koto_player: AudioStreamPlayer
var _taiko_loop_player: AudioStreamPlayer
var _flute_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _koto_timer: float = 1.6
var _flute_timer: float = 3.2
var _intensity: int = 0
var _taiko_gain_linear: float = 0.0
var _music_enabled: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_players()
	_synthesize_all_audio()
	_update_volumes()
	GameManager.settings_changed.connect(_update_volumes)
	GameManager.combat_intensity_changed.connect(_on_intensity_changed)


func _process(delta: float) -> void:
	if not _music_enabled:
		return
	var target_taiko := 0.0 if _intensity == 0 else (0.42 if _intensity == 1 else 0.78)
	_taiko_gain_linear = move_toward(_taiko_gain_linear, target_taiko, delta * 0.45)
	_update_taiko_layer_volume()

	_koto_timer -= delta
	if _koto_timer <= 0.0:
		_koto_timer = _rng.randf_range(1.5, 3.2) if _intensity >= 1 else _rng.randf_range(2.4, 4.8)
		_play_random_koto_note()

	if _intensity >= 2:
		_flute_timer -= delta
		if _flute_timer <= 0.0:
			_flute_timer = _rng.randf_range(3.2, 5.8)
			_play_random_flute_note()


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

	_taiko_loop_player = AudioStreamPlayer.new()
	_taiko_loop_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_taiko_loop_player)

	_flute_player = AudioStreamPlayer.new()
	_flute_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_flute_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_voice_player)


func start_ambient_music() -> void:
	if _music_enabled:
		return
	_music_enabled = true
	if _wind_stream and not _wind_player.playing:
		_wind_player.stream = _wind_stream
		_wind_player.play()
	if _taiko_loop_stream and not _taiko_loop_player.playing:
		_taiko_loop_player.stream = _taiko_loop_stream
		_taiko_loop_player.play()
	_koto_timer = 1.1


func stop_ambient_music() -> void:
	_music_enabled = false
	if _wind_player.playing:
		_wind_player.stop()
	if _taiko_loop_player.playing:
		_taiko_loop_player.stop()


func _on_intensity_changed(level: int) -> void:
	_intensity = level


func _update_taiko_layer_volume() -> void:
	if not _taiko_loop_player:
		return
	if GameManager.muted or GameManager.music_volume <= 0.001 or _taiko_gain_linear <= 0.005:
		_taiko_loop_player.volume_db = -80.0
	else:
		_taiko_loop_player.volume_db = linear_to_db(GameManager.music_volume * _taiko_gain_linear) - 7.0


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
	if _flute_player:
		_flute_player.volume_db = mus_db - 6.0
	if _voice_player:
		_voice_player.volume_db = sfx_db
	_update_taiko_layer_volume()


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


func _play_random_flute_note() -> void:
	if _shakuhachi_notes.is_empty() or GameManager.muted or GameManager.music_volume <= 0.001:
		return
	var idx: int = _rng.randi_range(0, _shakuhachi_notes.size() - 1)
	_flute_player.stream = _shakuhachi_notes[idx]
	_flute_player.pitch_scale = _rng.randf_range(0.99, 1.01)
	_flute_player.play()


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
	_sfx_streams["step_wood"] = _synth_footstep(140.0, 0.08)
	_sfx_streams["step_stone"] = _synth_footstep(480.0, 0.06)
	_sfx_streams["step_leaves"] = _synth_footstep(1900.0, 0.09)
	_sfx_streams["execute_kill"] = _synth_execute_kill()

	_wind_stream = _synth_wind_loop(4.0)
	_taiko_loop_stream = _synth_taiko_groove_loop()
	for freq in HIRAJOSHI_FREQS:
		_koto_notes.append(_synth_koto_note(freq, 2.2))
	for freq in SHAKUHACHI_FREQS:
		_shakuhachi_notes.append(_synth_shakuhachi_note(freq, 2.1))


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


func play_haiku_voice(scroll_idx: int) -> void:
	if GameManager.muted or GameManager.sfx_volume <= 0.001 or not _voice_player:
		return
	var path := "res://assets/audio/haiku_%d.wav" % scroll_idx
	if ResourceLoader.exists(path):
		var st := load(path) as AudioStream
		if st:
			_voice_player.stream = st
			_voice_player.play()


func _synth_footstep(center_freq: float, dur: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var alpha := clampf(center_freq / float(SAMPLE_RATE) * 2.5, 0.04, 0.78)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 42.0)
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * alpha
		var thud := sin(TAU * minf(center_freq, 180.0) * t) * exp(-t * 50.0) * 0.45
		buf[i] = clampf((lp * 0.65 + thud) * env * 0.55, -1.0, 1.0)
	return _make_wav(buf)


func _synth_execute_kill() -> AudioStreamWAV:
	var dur := 0.55
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var bass := sin(TAU * (52.0 + 160.0 * exp(-t * 18.0)) * t) * exp(-t * 4.5)
		var steel := sin(TAU * 2240.0 * t) * exp(-t * 12.0) * 0.35
		var slash := _rng.randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.45
		buf[i] = tanh((bass + steel + slash) * 1.2) * 0.85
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


func _synth_taiko_groove_loop() -> AudioStreamWAV:
	var duration := 2.0
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var beats := [0.0, 0.375, 0.75, 1.0, 1.375, 1.625]
	var amps := [0.85, 0.45, 0.62, 0.80, 0.48, 0.55]
	for b_idx in range(beats.size()):
		var start_s := int(beats[b_idx] * float(SAMPLE_RATE))
		var hit_len := int(0.32 * float(SAMPLE_RATE))
		var amp: float = amps[b_idx]
		var phase := 0.0
		for j in range(hit_len):
			var pos := (start_s + j) % count
			var t := float(j) / float(SAMPLE_RATE)
			var freq := 52.0 + 72.0 * exp(-t * 18.0)
			phase += TAU * freq / float(SAMPLE_RATE)
			var skin := sin(phase) * exp(-t * 7.5) * amp
			buf[pos] = clampf(buf[pos] + skin * 0.65, -1.0, 1.0)
	return _make_wav(buf, true)


func _synth_shakuhachi_note(freq: float, duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		var env := sin(minf(u * 4.0, 1.0) * PI * 0.5) * pow(1.0 - u, 1.15)
		var vibrato := sin(TAU * 4.8 * t) * 0.008 * minf(t * 2.0, 1.0)
		phase += TAU * freq * (1.0 + vibrato) / float(SAMPLE_RATE)
		var tone := sin(phase) * 0.55 + sin(phase * 2.0) * 0.14
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.14
		buf[i] = clampf((tone + lp * 0.22) * env * 0.55, -1.0, 1.0)
	return _make_wav(buf)
