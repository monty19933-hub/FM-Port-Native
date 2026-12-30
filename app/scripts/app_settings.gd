class_name AppSettingsStore
extends Node

signal settings_changed(values: Dictionary)

const SETTINGS_PATH := "user://fm_port_settings.json"

var data: Dictionary = {}


func _ready() -> void:
	data = load_from(settings_path())


func settings_path() -> String:
	var override_path := OS.get_environment("FM_SETTINGS_FILE")
	return override_path if not override_path.is_empty() else SETTINGS_PATH


func defaults() -> Dictionary:
	var cache_path := _default_cache_path()
	return {
		"schema_version": 2,
		"configured": false,
		"muted": false,
		"graphics_profile": "original",
		"music_profile": "original",
		"cue_path": "",
		"cache_dir": cache_path,
		"last_screen": "title",
		"selected_duelist": "retail:duelist:01",
		"duel_seed": 24051996,
		"campaign_seed": 19991209,
		"player_name": "DUELIST",
		"campaign_beaten": false,
		"workshop_author": "FM Port Workshop",
		"workshop_pack_id": "fmport.studio"
	}


func _default_cache_path() -> String:
	var explicit := OS.get_environment("FM_IMPORT_CACHE")
	if not explicit.is_empty():
		return explicit
	var home_dir := OS.get_environment("HOME")
	match OS.get_name():
		"macOS":
			return home_dir.path_join("Library/Application Support/FM Port/retail-cache-v1")
		"Windows":
			var local_data := OS.get_environment("LOCALAPPDATA")
			if local_data.is_empty():
				local_data = OS.get_environment("APPDATA")
			return local_data.path_join("FM Port/retail-cache-v1")
		_:
			var xdg_data := OS.get_environment("XDG_DATA_HOME")
			if xdg_data.is_empty():
				xdg_data = home_dir.path_join(".local/share")
			return xdg_data.path_join("fm-port/retail-cache-v1")


func load_from(path: String) -> Dictionary:
	var values := defaults()
	if not FileAccess.file_exists(path):
		return values
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return values
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return values
	for key: Variant in parsed:
		if values.has(key):
			values[key] = parsed[key]
	return values


func save(values: Dictionary = {}) -> Error:
	for key: Variant in values:
		if data.has(key):
			data[key] = values[key]
	# The game and Card Studio share this file and may be open together.
	# Whoever saves last must not lock the Studio again.
	if not data.get("campaign_beaten",false):
		data["campaign_beaten"] = load_from(settings_path()).get("campaign_beaten",false)==true
	var error := save_to(settings_path(), data)
	if error == OK:
		settings_changed.emit(data.duplicate(true))
	return error


func save_to(path: String, values: Dictionary) -> Error:
	var parent := path.get_base_dir()
	if not parent.is_empty() and not DirAccess.dir_exists_absolute(parent):
		var mkdir_error := DirAccess.make_dir_recursive_absolute(parent)
		if mkdir_error != OK:
			return mkdir_error
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(values, "  ", false))
	return OK
