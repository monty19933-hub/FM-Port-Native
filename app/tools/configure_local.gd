extends SceneTree


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var store := AppSettingsStore.new()
	var values := store.defaults()
	var index := 0
	while index < arguments.size():
		var key := arguments[index]
		if not ["--cue", "--cache"].has(key) or index + 1 >= arguments.size():
			push_error("Usage: configure_local.gd --cue FILE --cache DIR")
			quit(64)
			return
		var value := arguments[index + 1]
		match key:
			"--cue": values["cue_path"] = value
			"--cache": values["cache_dir"] = value
		index += 2

	if not FileAccess.file_exists(str(values.get("cue_path", ""))):
		push_error("CUE does not exist")
		quit(2)
		return
	for directory_key in ["cache_dir"]:
		if not DirAccess.dir_exists_absolute(str(values.get(directory_key, ""))):
			push_error("Directory does not exist: %s" % directory_key)
			quit(2)
			return
	values["configured"] = true
	values["last_screen"] = "title"
	var error := store.save_to(AppSettingsStore.SETTINGS_PATH, values)
	if error != OK:
		push_error("Could not write local settings: %d" % error)
		quit(1)
		return
	print("FM_NATIVE_LOCAL_SETTINGS_OK · %s" % ProjectSettings.globalize_path(AppSettingsStore.SETTINGS_PATH))
	store.free()
	quit(0)
