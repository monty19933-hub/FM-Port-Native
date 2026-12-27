class_name FMAutosave
extends CanvasLayer

## Checkpoints taken when a duel ends. fmcore already commits every action
## to the live profile; these are separate, verified copies to go back to.
## The live file is only ever replaced by an explicit restore.

signal restore_requested(entry: Dictionary)

const KEEP := 20
const SCHEMA := "fm.autosave.v1"
const EXTENSION := "fmprofile"

var last_error := ""
var _pending := ""
var _toast: PanelContainer
var _label: Label
var _fade: Tween


func _ready() -> void:
	layer = 60
	_toast = PanelContainer.new()
	_toast.name = "AutosaveNotice"
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("panel", FMUITheme.box(Color("#0a1220e8"), 9, Color("#26364d"), 1, 14, 8))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.offset_right = -18
	_toast.offset_bottom = -18
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_toast.add_child(_label)
	add_child(_toast)
	_toast.hide()


static func folder(profile: String) -> String:
	return profile.get_base_dir().path_join("autosaves").path_join(profile.get_file().get_basename())


## Copy the committed profile. Returns the checkpoint path, or "" with
## last_error set. Never throws away an older checkpoint until this one reads
## back byte for byte.
func checkpoint(profile: String, details: Dictionary) -> String:
	last_error = ""
	var bytes := FileAccess.get_file_as_bytes(profile)
	if bytes.is_empty():
		return _failed("The campaign save could not be read")
	var directory := folder(profile)
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		return _failed("The autosave folder could not be created")
	var stamp := Time.get_datetime_string_from_system(true).replace("-","").replace(":","").replace("T","-")
	# Names sort by age, including several made within the same second.
	var number := 1
	for name in DirAccess.get_files_at(directory):
		if name.begins_with(stamp+"-"):
			number = maxi(number,int(name.get_slice("-",2))+1)
	var path := directory.path_join("%s-%03d-r%06d.%s"%[stamp,number,int(details.get("revision",0)),EXTENSION])
	var temporary := path+".tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:
		return _failed("The autosave could not be written")
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(temporary)!=bytes or DirAccess.rename_absolute(temporary,path)!=OK:
		DirAccess.remove_absolute(temporary)
		return _failed("The autosave could not be verified")
	var record := details.duplicate()
	record.schema = SCHEMA
	record.saved_at = Time.get_datetime_string_from_system()
	record.sha256 = FileAccess.get_sha256(path)
	file = FileAccess.open(path.get_basename()+".json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(record,"  "))
		file.close()
	_prune(directory)
	return path


## Newest first. A file that no longer matches its record is left out.
func entries(profile: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var directory := folder(profile)
	for path in _files(directory):
		var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename()+".json")) if FileAccess.file_exists(path.get_basename()+".json") else null
		if not record is Dictionary or record.get("schema")!=SCHEMA or record.get("sha256")!=FileAccess.get_sha256(path):
			continue
		record.path = path
		found.append(record)
	found.reverse()
	return found


## Replace the live profile through a temporary file and a rename.
func restore(entry: Dictionary, profile: String) -> bool:
	last_error = ""
	var bytes := FileAccess.get_file_as_bytes(str(entry.path))
	if bytes.is_empty() or FileAccess.get_sha256(str(entry.path))!=entry.get("sha256"):
		_failed("This autosave is missing or damaged")
		return false
	var temporary := profile+".restore.tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:
		_failed("The campaign save could not be replaced")
		return false
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(temporary)!=bytes or DirAccess.rename_absolute(temporary,profile)!=OK:
		DirAccess.remove_absolute(temporary)
		_failed("The campaign save could not be replaced")
		return false
	return true


func hold_notice(message: String) -> void:
	_pending = message


## The checkpoint is on disk before the final blow is shown. Wait for the
## result page to say so, so the notice never gives the outcome away.
func flush_notice() -> void:
	if _pending.is_empty():
		return
	var message := _pending
	_pending = ""
	notify(message)


func notify(message: String, color := FMUITheme.MINT) -> void:
	_label.text = message
	_label.add_theme_color_override("font_color",color)
	_toast.reset_size()
	_toast.modulate.a = 1.0
	_toast.show()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(2.2)
	_fade.tween_property(_toast,"modulate:a",0.0,0.5)
	_fade.tween_callback(_toast.hide)


func open_list(profile: String) -> void:
	if has_node("AutosaveList"):
		return
	var dialog := AcceptDialog.new()
	dialog.name = "AutosaveList"
	dialog.title = "Autosaves"
	dialog.get_ok_button().text = "Close"
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(620,360)
	dialog.add_child(column)
	var saved := entries(profile)
	var intro := Label.new()
	intro.text = "One is made after every campaign duel. The newest %d are kept."%KEEP if saved.size() else "No autosaves yet. One is made after every campaign duel."
	intro.add_theme_color_override("font_color",FMUITheme.MUTED)
	column.add_child(intro)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for entry in saved:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s\n%s   ·   %d wins   ·   %d star chips"%[
			entry.get("label","Checkpoint"),str(entry.saved_at).replace("T","   "),int(entry.get("wins",0)),int(entry.get("star_chips",0))]
		button.custom_minimum_size.y = 54
		button.pressed.connect(func():
			dialog.hide()
			restore_requested.emit(entry))
		rows.add_child(button)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()
	if rows.get_child_count():
		(rows.get_child(0) as Button).grab_focus()


func _files(directory: String) -> PackedStringArray:
	var result := PackedStringArray()
	if not DirAccess.dir_exists_absolute(directory):
		return result
	for name in DirAccess.get_files_at(directory):
		if name.get_extension()==EXTENSION:
			result.append(directory.path_join(name))
	result.sort()
	return result


func _prune(directory: String) -> void:
	var files := _files(directory)
	for i in maxi(0,files.size()-KEEP):
		DirAccess.remove_absolute(files[i])
		if FileAccess.file_exists(files[i].get_basename()+".json"):
			DirAccess.remove_absolute(files[i].get_basename()+".json")


func _failed(message: String) -> String:
	last_error = message
	return ""
