extends Node

signal settings_changed
signal stats_updated
signal seal_selected(seal_id: String)
signal iaijutsu_visual_changed(amount: float, invert_flash: float)
signal callout_requested(text: String, color: Color)
signal tutorial_hint_requested(text: String, duration: float)
signal boss_hp_changed(current_hp: float, max_hp: float, boss_name: String, phase: int)
signal boss_bar_visible(visible: bool)
signal combo_changed(count: int, rank_title: String, rank_kanji: String)
signal wave_updated(current_wave: int, total_waves: int, enemies_left: int)
signal dash_cooldown_changed(ready_ratio: float)
signal iaijutsu_timer_changed(remaining_ratio: float)
signal letterbox_requested(active: bool)
signal combat_intensity_changed(level: int)

const SAVE_PATH := "user://save.json"

const SCROLL_DATA: Array[Dictionary] = [
	{
		"id": "scroll_1",
		"roman": "I",
		"title": "Puente de los Cerezos",
		"haiku_1": "Pétalos rojos caen sobre el puente negro;",
		"haiku_2": "el acero recuerda su primer trazo.",
		"scene_path": "res://scenes/Arenas/Scroll1_Bridge.tscn"
	},
	{
		"id": "scroll_2",
		"roman": "II",
		"title": "Patio de los Torii",
		"haiku_1": "Bajo umbrales de tinta y sombra antigua,",
		"haiku_2": "los Yokai aguardan en silencio.",
		"scene_path": "res://scenes/Arenas/Scroll2_Torii.tscn"
	},
	{
		"id": "scroll_3",
		"roman": "III",
		"title": "Bambusal de la Niebla",
		"haiku_1": "Cañas partidas por el viento y la hoja;",
		"haiku_2": "la niebla blanca oculta la llama.",
		"scene_path": "res://scenes/Arenas/Scroll3_Bamboo.tscn"
	},
	{
		"id": "scroll_4",
		"roman": "IV",
		"title": "Santuario del Sello",
		"haiku_1": "Frente al sol carmesí del último lienzo,",
		"haiku_2": "solo un trazo decidirá el pergamino.",
		"scene_path": "res://scenes/Arenas/Scroll4_Sanctuary.tscn"
	}
]

const SEALS: Dictionary = {
	"crimson_edge": {
		"id": "crimson_edge",
		"name": "Filo Carmesí",
		"kanji": "紅",
		"description": "El 3er golpe de tu combo lanza una onda cortante de tinta roja a distancia."
	},
	"masters_reflection": {
		"id": "masters_reflection",
		"name": "Reflejo del Maestro",
		"kanji": "鏡",
		"description": "Un Parry perfecto restaura 15% de vida y libera una onda que daña a los enemigos cercanos."
	},
	"fluid_shadow": {
		"id": "fluid_shadow",
		"name": "Sombra Fluida",
		"kanji": "影",
		"description": "Reduce el enfriamiento del Dash y deja un clon de tinta que explota tras un instante."
	},
	"endless_ink": {
		"id": "endless_ink",
		"name": "Tinta Inagotable",
		"kanji": "墨",
		"description": "Tus ataques cargan la barra de Corte del Envaine (Iaijutsu) un 40% más rápido."
	}
}

# Run state
var is_in_run: bool = false
var current_scroll_index: int = 0
var active_seals: Array[String] = []
var run_time: float = 0.0
var perfect_parries: int = 0
var enemies_slain: int = 0
var combo_count: int = 0
var max_combo: int = 0
var combo_timer: float = 0.0
var player_hp: float = 100.0
var player_max_hp: float = 100.0
var player_ink: float = 0.0
var player_max_ink: float = 100.0

# Persistent settings & stats
var music_volume: float = 0.75
var sfx_volume: float = 0.85
var muted: bool = false
var camera_shake_enabled: bool = true
var high_quality: bool = true

var best_time: float = 0.0
var best_parries: int = 0
var best_combo: int = 0
var victories: int = 0

# Time-scale management
var _iaijutsu_active: bool = false
var _hitstop_serial: int = 0
var _combat_intensity: int = 0
var _boss_phase2: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()


func _process(delta: float) -> void:
	if is_in_run and not get_tree().paused:
		run_time += delta
		if combo_count > 0:
			combo_timer -= delta
			if combo_timer <= 0.0:
				reset_combo()


func reset_run() -> void:
	is_in_run = true
	current_scroll_index = 0
	active_seals.clear()
	run_time = 0.0
	perfect_parries = 0
	enemies_slain = 0
	combo_count = 0
	max_combo = 0
	combo_timer = 0.0
	player_max_hp = 100.0
	player_hp = player_max_hp
	player_ink = 25.0
	_boss_phase2 = false
	reset_time_scale()
	combo_changed.emit(0, "", "")
	set_combat_intensity(1)
	stats_updated.emit()


func end_run() -> void:
	is_in_run = false
	_boss_phase2 = false
	set_combat_intensity(0)
	reset_time_scale()


func has_seal(seal_id: String) -> bool:
	return seal_id in active_seals


func add_seal(seal_id: String) -> void:
	if seal_id not in active_seals and SEALS.has(seal_id):
		active_seals.append(seal_id)
		seal_selected.emit(seal_id)
		stats_updated.emit()


func get_available_seal_choices(count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for key in SEALS.keys():
		if not has_seal(key):
			pool.append(SEALS[key])
	if pool.is_empty():
		for key in SEALS.keys():
			pool.append(SEALS[key])
	pool.shuffle()
	var result: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		result.append(pool[i])
	return result


func update_player_vitals(hp: float, max_hp: float, ink: float) -> void:
	player_hp = clampf(hp, 0.0, max_hp)
	player_max_hp = max_hp
	player_ink = clampf(ink, 0.0, player_max_ink)
	stats_updated.emit()


func register_parry() -> void:
	perfect_parries += 1
	register_hit_combo()
	stats_updated.emit()


func register_hit_combo() -> void:
	combo_count += 1
	combo_timer = 3.6
	if combo_count > max_combo:
		max_combo = combo_count
	var rank := get_style_rank()
	combo_changed.emit(combo_count, rank["title"], rank["kanji"])
	if combo_count >= 12 or _boss_phase2:
		set_combat_intensity(2)
	elif is_in_run:
		set_combat_intensity(1)


func reset_combo() -> void:
	if combo_count != 0:
		combo_count = 0
		combo_timer = 0.0
		combo_changed.emit(0, "", "")
		if is_in_run and not _boss_phase2:
			set_combat_intensity(1)


func set_boss_phase2(active: bool) -> void:
	_boss_phase2 = active
	if active:
		set_combat_intensity(2)


func set_combat_intensity(level: int) -> void:
	var clamped := clampi(level, 0, 2)
	if clamped != _combat_intensity:
		_combat_intensity = clamped
		combat_intensity_changed.emit(_combat_intensity)


func get_style_rank() -> Dictionary:
	if combo_count >= 25:
		return {"title": "KAMI", "kanji": "神"}
	elif combo_count >= 16:
		return {"title": "ONI", "kanji": "鬼"}
	elif combo_count >= 10:
		return {"title": "CORTE", "kanji": "斬"}
	elif combo_count >= 5:
		return {"title": "FILO", "kanji": "刃"}
	return {"title": "RONIN", "kanji": "一"}


func register_kill() -> void:
	enemies_slain += 1
	stats_updated.emit()


func record_victory() -> void:
	victories += 1
	if best_time <= 0.0 or run_time < best_time:
		best_time = run_time
	if perfect_parries > best_parries:
		best_parries = perfect_parries
	if max_combo > best_combo:
		best_combo = max_combo
	save_data()


func trigger_hitstop(real_duration_sec: float) -> void:
	if _iaijutsu_active:
		return
	_hitstop_serial += 1
	var my_serial: int = _hitstop_serial
	Engine.time_scale = 0.05
	await get_tree().create_timer(real_duration_sec, true, false, true).timeout
	if not is_inside_tree():
		return
	if my_serial == _hitstop_serial and not _iaijutsu_active:
		Engine.time_scale = 1.0


func set_iaijutsu_slowmo(active: bool) -> void:
	_iaijutsu_active = active
	_hitstop_serial += 1
	if active:
		Engine.time_scale = 0.15
		iaijutsu_visual_changed.emit(1.0, 1.0)
		letterbox_requested.emit(true)
	else:
		Engine.time_scale = 1.0
		iaijutsu_visual_changed.emit(0.0, 0.0)
		iaijutsu_timer_changed.emit(0.0)
		letterbox_requested.emit(false)


func reset_time_scale() -> void:
	_iaijutsu_active = false
	_hitstop_serial += 1
	Engine.time_scale = 1.0
	iaijutsu_visual_changed.emit(0.0, 0.0)
	iaijutsu_timer_changed.emit(0.0)
	letterbox_requested.emit(false)


func save_data() -> void:
	var data: Dictionary = {
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
		"camera_shake_enabled": camera_shake_enabled,
		"high_quality": high_quality,
		"best_time": best_time,
		"best_parries": best_parries,
		"best_combo": best_combo,
		"victories": victories
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	music_volume = clampf(float(d.get("music_volume", 0.75)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx_volume", 0.85)), 0.0, 1.0)
	muted = bool(d.get("muted", false))
	camera_shake_enabled = bool(d.get("camera_shake_enabled", true))
	high_quality = bool(d.get("high_quality", true))
	best_time = float(d.get("best_time", 0.0))
	best_parries = int(d.get("best_parries", 0))
	best_combo = int(d.get("best_combo", 0))
	victories = int(d.get("victories", 0))


func apply_settings(new_music: float, new_sfx: float, new_muted: bool, new_shake: bool, new_high_q: bool) -> void:
	music_volume = clampf(new_music, 0.0, 1.0)
	sfx_volume = clampf(new_sfx, 0.0, 1.0)
	muted = new_muted
	camera_shake_enabled = new_shake
	high_quality = new_high_q
	save_data()
	settings_changed.emit()


static func format_time(seconds: float) -> String:
	var total_sec: int = int(seconds)
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	return "%02d:%02d" % [mins, secs]
