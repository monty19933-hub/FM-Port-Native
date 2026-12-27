class_name FMCardStudio
extends MarginContainer

signal play_requested(manifest_file: String, session_file: String, probe: String, operation: String, seed: int, deck: Array)
signal closed
signal campaign_requested(manifest: String, save: String, profile: String, seed: int, starter: String, resume: bool, drops: int)

const EX := Control.SIZE_EXPAND_FILL
const MINT := FMUITheme.MINT
const GOLD := FMUITheme.GOLD
const MUTED := FMUITheme.MUTED
const INK := FMUITheme.INK
const RED := FMUITheme.RED
const KEYS := ["left_card_id", "right_card_id", "result_card_id"]
var service := FMContentPackService.new()
var pack: Dictionary
var assets := {}
var textures := {}
var retail := {}
var specials := {}
var cache := ""
var bridge: FMNativeBridge
var ui: FMPrivateRetailAssets
var scratch := ""
var editing_fusions := false
var index := 0
var dirty := false
var namespace_edit: LineEdit
var version: LineEdit
var library: ItemList
var form: VBoxContainer
var preview: FMRetailCardView
var summary: Label
var status: Label
var tabs: Array[Button] = []
var add_button: Button
var test_button: Button
var identity: Label
var test_note: Label
var form_scroll: ScrollContainer
var opponents: Array = []
var pack_duel: Button
var pack_campaign: Button
var deck_ids: Array = []
var duel_directory := ""
var duel_seed := 19991209
var opponent_index := 0


func setup(native: FMNativeBridge, root: String, catalog: Dictionary, art: FMPrivateRetailAssets, sample: String) -> void:
	bridge = native
	ui = art
	connect_catalog(root, catalog)
	var base := OS.get_environment("FM_TEST_OUTPUT_DIR")
	if base.is_empty():
		base = ProjectSettings.globalize_path("user://workshop")
	scratch = base.path_join("preview-%d" % OS.get_process_id())
	duel_directory = base.path_join("duels")
	DirAccess.make_dir_recursive_absolute(duel_directory)
	DirAccess.make_dir_recursive_absolute(scratch)
	_build()
	if sample.is_empty() or not open_pack(sample):
		new_pack()
	else:
		if retail.has("retail:0001") and retail.has("retail:0002") and pack.fusions.is_empty():
			pack.fusions.append({"id": pack.id + ":first-fusion", "left_card_id": "retail:0001",
				"right_card_id": "retail:0002", "result_card_id": pack.cards[0].id})
			_refresh()
		_say("Example pack   /   Edit this monster or start a new pack. Save As creates an editable .fmpack file.")


func connect_catalog(root: String, catalog: Dictionary) -> void:
	retail.clear()
	specials.clear()
	opponents = catalog.get("opponents", [])
	cache = root if catalog.get("ok", false) else ""
	for card in catalog.get("cards", []):
		if card.kind == "monster":
			retail[card.id] = card
		elif card.get("playable",false):
			specials[card.id] = card


func _build() -> void:
	theme = FMUITheme.build()
	var border := FMUITheme.box(Color("#19273b"), 10, Color("#405870"), 1, 8, 8)
	border.expand_margin_top = 32
	theme.set_stylebox("embedded_border", "Window", border)
	theme.set_stylebox("panel", "AcceptDialog", FMUITheme.box(Color("#101a2a"), 10, Color("#2e405a"), 1, 18, 18))
	theme.set_stylebox("panel", "ItemList", FMUITheme.box(Color("#0b1321"), 8, FMUITheme.BORDER, 1, 10, 10))
	theme.set_color("font_color", "ItemList", INK)
	theme.set_stylebox("focus", "Button", FMUITheme.box(Color.TRANSPARENT, 9, MINT, 2, 0, 0))
	for side in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 28)
	var main := _column(self, 16)
	var top := _row(main)
	_label(top, "FM", 28, GOLD)
	_label(top, "Card Studio", 28, INK).size_flags_horizontal = EX
	_button(top, "New pack", func(): _discard_guard(new_pack))
	_button(top, "Open…", func(): _discard_guard(func(): _dialog(false, "*.fmpack", open_pack)))
	_button(top, "Save As…", func(): _dialog(true, "*.fmpack", save_pack), MINT)
	test_button = _button(top, "Playtest", _play, GOLD)
	pack_duel = _button(top, "Decks & rivals", _free_duel, MINT)
	pack_duel.tooltip_text = "Build a deck, add an opponent or start a Free Duel"
	pack_campaign = _button(top, "Campaign", _campaign_dialog, GOLD)
	_button(top, "Game  →", func(): closed.emit())
	var body := _row(main, 18)
	body.size_flags_vertical = EX
	var left := _panel(body, 315)
	_label(left, "PACK", 12, MINT)
	var details := _row(left)
	namespace_edit = _edit(details, "", "Namespace")
	namespace_edit.text_changed.connect(_namespace_changed)
	version = _edit(details, "", "Version")
	version.custom_minimum_size.x = 85
	version.size_flags_horizontal = Control.SIZE_FILL
	version.text_changed.connect(func(v: String): pack.version = v; _changed())
	left.add_child(HSeparator.new())
	var switch := _row(left)
	for slot in 2:
		var tab := _button(switch, "", _choose.bind(slot == 1, 0))
		tab.size_flags_horizontal = EX
		tabs.append(tab)
	library = ItemList.new()
	library.size_flags_vertical = EX
	library.auto_height = false
	library.add_theme_constant_override("v_separation", 12)
	library.add_theme_font_size_override("font_size", 15)
	for style in ["selected", "selected_focus"]:
		theme.set_stylebox(style, "ItemList", FMUITheme.box(Color("#214458"), 5, MINT, 1, 5, 6))
	library.item_selected.connect(func(i: int): _choose(editing_fusions, i))
	left.add_child(library)
	add_button = _button(left, "", _add, MINT)
	var center := _panel(body, 0)
	center.size_flags_horizontal = EX
	form_scroll = ScrollContainer.new()
	form_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form_scroll.size_flags_vertical = EX
	center.add_child(form_scroll)
	form = _column(form_scroll, 12)
	form.size_flags_horizontal = EX
	var right := _panel(body, 374)
	_label(right, "IN-GAME PREVIEW", 12, GOLD)
	preview = FMRetailCardView.new()
	var preview_scroll := ScrollContainer.new()
	preview_scroll.custom_minimum_size.y = 415
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preview.size_flags_horizontal = EX
	preview.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right.add_child(preview_scroll)
	preview_scroll.add_child(preview)
	identity = _label(right, "", 12, MUTED)
	identity.clip_text = true
	summary = _label(right, "", 15, INK)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(HSeparator.new())
	test_note = _label(right, "", 14, MUTED)
	test_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = _label(main, "", 14, MINT)
	status.clip_text = true


func _panel(parent: Control, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	if width == 0:
		panel.size_flags_horizontal = EX
	panel.add_theme_stylebox_override("panel", FMUITheme.box(Color("#101a2a"), 14, Color("#2e405a"), 1, 22, 22))
	parent.add_child(panel)
	return _column(panel, 14)


func _row(parent: Control, gap := 12) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _column(parent: Node, gap := 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _label(parent: Control, value: String, px := 13, color := MUTED) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, value: String, callback: Callable, color := INK) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 40
	button.add_theme_color_override("font_color", color)
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _edit(parent: Control, value: String, hint := "") -> LineEdit:
	var edit := LineEdit.new()
	edit.size_flags_horizontal = EX
	edit.placeholder_text = hint
	edit.text = value
	parent.add_child(edit)
	return edit


func _field(parent: Control, title: String) -> VBoxContainer:
	var box := _column(parent, 5)
	box.size_flags_horizontal = EX
	_label(box, title)
	return box


func _say(message: String, color := MINT) -> void:
	status.text = message
	status.tooltip_text = message
	status.add_theme_color_override("font_color", color)


func _confirm(message: String, callback: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = message
	dialog.confirmed.connect(callback)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()


func _discard_guard(callback: Callable) -> void:
	if dirty:
		_confirm("Discard unsaved changes to this pack?", callback)
	else:
		callback.call()


func _dialog(save: bool, pattern: String, callback: Callable) -> void:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray([pattern])
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if save:
		dialog.current_file = namespace_edit.text.validate_filename() + ".fmpack"
	dialog.file_selected.connect(callback)
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(_path: String): dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.75)


func _changed() -> void:
	dirty = true
	_say("Unsaved changes    /    Save As… to keep this pack.", GOLD)


func _namespace_changed(value: String) -> void:
	var old: String = pack.id + ":"
	pack.id = "mod:" + value
	for i in deck_ids.size():
		if deck_ids[i].begins_with(old):
			deck_ids[i] = pack.id + ":" + deck_ids[i].trim_prefix(old)
	for item in pack.cards + pack.fusions + pack.duelists:
		for i in item.get("deck", []).size():
			if item.deck[i].begins_with(old):
				item.deck[i] = pack.id + ":" + item.deck[i].trim_prefix(old)
		for key in ["id"] + KEYS:
			if item.has(key) and item[key].begins_with(old):
				item[key] = pack.id + ":" + item[key].trim_prefix(old)
	_changed()
	_refresh()


func new_pack() -> void:
	var monster := _monster("mod:my-cards:card-1")
	pack = service.build_manifest("my-cards", "", monster)
	assets = {}
	textures = {}
	_loaded("New pack    /    Give your pack a unique name, then edit the first monster.")


func _monster(id: String) -> Dictionary:
	return {"id": id, "name": "New monster", "kind": "monster", "level": 4,
		"attack": 1000, "defense": 1000, "attribute": "light", "monster_type": "dragon",
		"guardian_stars": ["sun", "moon"], "description": "", "artwork": null}


func _loaded(message: String) -> void:
	dirty = false
	deck_ids = []
	for card in pack.cards.slice(0, 40):
		deck_ids.append(card.id)
	namespace_edit.text = pack.id.trim_prefix("mod:")
	version.text = pack.version
	_choose(pack.cards.is_empty(), 0)
	_say(message)


func _entries() -> Array:
	return pack.fusions if editing_fusions else pack.cards


func _choose(fusions: bool, i: int) -> void:
	editing_fusions = fusions
	index = clampi(i, 0, maxi(0, _entries().size() - 1))
	_refresh()


func _refresh() -> void:
	tabs[0].text = "Cards  %d" % pack.cards.size()
	tabs[1].text = "Fusions  %d" % pack.fusions.size()
	for slot in 2:
		tabs[slot].add_theme_color_override("font_color", MINT if editing_fusions == (slot == 1) else MUTED)
	add_button.text = "+   New fusion" if editing_fusions else "+   New monster"
	library.clear()
	for item in _entries():
		library.add_item(_title(item))
	for child in form.get_children():
		form.remove_child(child)
		child.queue_free()
	form_scroll.scroll_vertical = 0
	test_button.disabled = _entries().is_empty() or cache.is_empty()
	pack_duel.disabled = opponents.is_empty()
	pack_campaign.disabled = opponents.is_empty()
	if _entries().is_empty():
		_label(form, "No fusions yet" if editing_fusions else "No cards yet", 24, INK)
		_button(form, add_button.text, _add, MINT)
		preview.hide()
		identity.text = ""
		summary.text = ""
		test_note.text = "Combine two monsters into one. Materials can come from this pack or your imported game." if editing_fusions else "Create a monster to preview it here."
		return
	library.select(index)
	library.ensure_current_is_visible()
	var row := _row(form)
	_label(row, "Fusion recipe" if editing_fusions else "Monster card", 23, INK).size_flags_horizontal = EX
	_button(row, "Remove", _remove, RED)
	if editing_fusions:
		_fusion_form(_entries()[index])
	else:
		_card_form(_entries()[index])
	_preview()


func _lookup(id: String) -> Dictionary:
	for card in pack.cards:
		if card.id == id:
			return card
	return retail.get(id, specials.get(id,{}))


func _title(item: Dictionary) -> String:
	return str(_lookup(item.result_card_id).get("name", item.result_card_id)) if editing_fusions else str(item.name)


func _preview() -> void:
	var item: Dictionary = _entries()[index]
	var card: Dictionary = _lookup(item.result_card_id) if editing_fusions else item
	preview.visible = not card.is_empty()
	identity.text = str(card.get("id", ""))
	identity.tooltip_text = identity.text
	if not card.is_empty():
		var display := card.duplicate(true)
		if display.has("monster_type"):
			display.retail_type = display.monster_type
		if display.has("guardian_stars"):
			display.guardian_primary = display.guardian_stars[0]
		display["_workshop_art"] = textures.get(card.get("artwork"))
		preview.configure(display, cache, FMRetailCardView.DisplayMode.FULL, -1, ui)
		summary.text = "%s   /   %s" % [str(display.guardian_primary).capitalize(), str(display.get("guardian_stars", ["", display.get("guardian_secondary", "")])[1]).capitalize()]
	else:
		summary.text = "Import game data to preview this result."
	test_note.text = "Playtest puts both materials in your opening hand. Select either one and choose Fuse." if editing_fusions else "Playtest starts a separate duel with this monster in your opening hand."
	if cache.is_empty():
		test_note.text = "Open Game → Imported Data to connect your disc for playtesting. You can still edit custom monsters here."


func _item_changed() -> void:
	_changed()
	library.set_item_text(index, _title(_entries()[index]))
	_preview()


func _add() -> void:
	var stem: String = pack.id + (":fusion-" if editing_fusions else ":card-")
	var number := _entries().size() + 1
	var used := {}
	for item in pack.cards + pack.fusions + pack.duelists:
		used[item.id] = true
	while used.has(stem + str(number)):
		number += 1
	var id := stem + str(number)
	if editing_fusions:
		var choices: Array = pack.cards + retail.values()
		if choices.is_empty():
			_say("Add a monster first.", RED)
			return
		pack.fusions.append({"id": id, "left_card_id": choices[0].id,
			"right_card_id": choices[mini(1, choices.size() - 1)].id, "result_card_id": choices[0].id})
	else:
		pack.cards.append(_monster(id))
		if deck_ids.size() < 40:
			deck_ids.append(id)
	_changed()
	_choose(editing_fusions, _entries().size() - 1)


func _remove() -> void:
	var item: Dictionary = _entries()[index]
	if not editing_fusions:
		for entry in pack.duelists:
			if item.id in entry.deck:
				_say("Remove this monster from %s before deleting it." % entry.name, RED)
				return
		for recipe in pack.fusions:
			if item.id in [recipe.left_card_id, recipe.right_card_id, recipe.result_card_id]:
				_say("Change or remove the fusion that uses this monster first.", RED)
				return
	_confirm("Remove %s from this pack?" % _title(item), func():
		deck_ids = deck_ids.filter(func(id: String): return id != item.id)
		_entries().remove_at(index)
		_prune_art()
		_changed()
		_choose(editing_fusions, index)
	)


func _string_field(parent: Control, title: String, record: Dictionary, key: String) -> void:
	var edit := _edit(_field(parent, title), str(record.get(key, "")))
	edit.text_changed.connect(func(value: String):
		record[key] = value
		_item_changed()
	)


func _card_form(card: Dictionary) -> void:
	_string_field(form, "Name", card, "name")
	var stats := _row(form)
	for key in ["attack", "defense", "level"]:
		var spin := SpinBox.new()
		spin.min_value = 1 if key == "level" else 0
		spin.max_value = 12 if key == "level" else 9999
		spin.value = card.get(key, 1)
		spin.update_on_text_changed = true
		spin.value_changed.connect(func(value: float):
			card[key] = int(value)
			_item_changed()
		)
		_field(stats, key.capitalize()).add_child(spin)
	var traits := _row(form)
	_string_field(traits, "Monster type", card, "monster_type")
	_string_field(traits, "Attribute", card, "attribute")
	var stars := _row(form)
	for slot in 2:
		var choice := OptionButton.new()
		for star in FMContentPackService.STARS:
			choice.add_item(star.capitalize())
		choice.select(FMContentPackService.STARS.find(card.guardian_stars[slot]))
		choice.item_selected.connect(func(i: int):
			card.guardian_stars[slot] = FMContentPackService.STARS[i]
			_item_changed()
		)
		_field(stars, "Guardian star %d" % (slot + 1)).add_child(choice)
	var desc := TextEdit.new()
	desc.text = card.get("description", "")
	desc.custom_minimum_size.y = 92
	desc.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	desc.text_changed.connect(func():
		card.description = desc.text
		_item_changed()
	)
	_field(form, "Description   /   Enter for a new card line").add_child(desc)
	var images := _row(form)
	_button(images, "Choose PNG…", func(): _dialog(false, "*.png", _import_png), MINT)
	var path: Variant = card.get("artwork")
	if path != null:
		_button(images, "Clear art", func():
			card.artwork = null
			_prune_art()
			_changed()
			_refresh()
		)
		for entry in pack.asset_licenses:
			if entry.path == path:
				var credits := _row(form)
				_string_field(credits, "Artwork credit", entry, "author")
				_string_field(credits, "License", entry, "license")
	else:
		_label(images, "Optional   /   up to 4096 × 4096")


func _fusion_form(recipe: Dictionary) -> void:
	var names := ["First material", "Second material", "Result"]
	for i in 3:
		var key: String = KEYS[i]
		var id: String = recipe[key]
		var card := _lookup(id)
		var box := _field(form, names[i])
		var button := _button(box, str(card.get("name", id)) + "   ›", _picker.bind(recipe, key), GOLD if i == 2 else INK)
		button.clip_text = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var stats := "%s     ·     %d / %d" % [id, card.get("attack", 0), card.get("defense", 0)]
		_label(box, stats, 13).clip_text = true
		if i == 1:
			form.add_child(HSeparator.new())
	var note := _label(form, "Choose a row to search the monster library by name or number. Either hand order works. Existing disc recipes are protected.", 14)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _picker(recipe: Dictionary, key: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Choose monster"
	dialog.get_ok_button().text = "Cancel"
	var box := _column(dialog)
	var search := _edit(box, "", "Search by name or ID")
	var list := ItemList.new()
	list.size_flags_vertical = EX
	box.custom_minimum_size = Vector2(550, 460)
	box.add_child(list)
	var choices: Array = pack.cards + retail.values()
	var filter := func(query: String):
		list.clear()
		for card in choices:
			var title := "%s    ·    %s    ·    %d / %d" % [card.name, card.id, card.attack, card.defense]
			if query.is_empty() or (card.name + " " + card.id).containsn(query.strip_edges()):
				var n := list.add_item(title)
				list.set_item_metadata(n, card.id)
				if card.id.begins_with("mod:"):
					list.set_item_custom_fg_color(n, MINT)
	filter.call("")
	search.text_changed.connect(filter)
	list.item_selected.connect(func(i: int):
		recipe[key] = list.get_item_metadata(i)
		dialog.hide()
		_changed()
		_refresh()
	)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()
	search.grab_focus()


func _prune_art() -> void:
	var keep := {}
	for card in pack.cards:
		keep[card.get("artwork")] = true
	pack.asset_licenses = pack.asset_licenses.filter(func(entry: Dictionary): return keep.has(entry.path))
	for path in assets.keys():
		if not keep.has(path):
			assets.erase(path)
			textures.erase(path)


func _png(bytes: PackedByteArray) -> Texture2D:
	if bytes.size() < 33 or bytes.size() > 16777216 or bytes.slice(0, 8).hex_encode() != "89504e470d0a1a0a":
		return null
	for offset in [16, 20]:
		var dimension := bytes.slice(offset, offset + 4).hex_encode().hex_to_int()
		if dimension < 1 or dimension > 4096:
			return null
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK:
		return null
	if maxi(image.get_width(), image.get_height()) > 1024:
		var factor := 1024.0 / maxi(image.get_width(), image.get_height())
		image.resize(maxi(1, roundi(image.get_width() * factor)), maxi(1, roundi(image.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


func _import_png(path: String) -> void:
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null or source.get_length() > 16777216:
		_say("Cannot read PNG or file exceeds 16 MiB.", RED)
		return
	var bytes := source.get_buffer(source.get_length())
	source.close()
	var texture := _png(bytes)
	if texture == null:
		_say("Choose a valid PNG up to 16 MiB and 4096 × 4096.", RED)
		return
	var digest := service._sha256_bytes(bytes)
	var ref := "art/" + digest + ".png"
	if not assets.has(ref):
		pack.asset_licenses.append({"path": ref, "license": "All rights reserved", "author": "", "sha256": digest})
	assets[ref] = bytes
	textures[ref] = texture
	pack.cards[index].artwork = ref
	_prune_art()
	_changed()
	_refresh()
	_say("Artwork added. Fill in its credit and license before saving.", GOLD)


func open_pack(path: String) -> bool:
	var data := service.validate_pack(path)
	if not data.ok:
		_say(data.errors[0], RED)
		return false
	var candidate: Dictionary = data.manifest
	for key in ["dependencies", "modes", "rulesets"]:
		if not candidate[key].is_empty():
			_say("Studio requires standalone packs without custom modes or rules.", RED)
			return false
	var loaded := {}
	for ref in data.assets:
		loaded[ref] = _png(data.assets[ref])
		if loaded[ref] == null:
			_say("Invalid or oversized PNG: " + ref, RED)
			return false
	if not _validate(candidate):
		return false
	pack = candidate
	assets = data.assets
	textures = loaded
	_loaded("Opened   /   " + path)
	return true


func _validate(candidate: Dictionary) -> bool:
	var errors := service.validate_manifest(candidate)
	if not errors.is_empty():
		_say(errors[0], RED)
		return false
	if cache.is_empty():
		for recipe in candidate.fusions:
			for key in KEYS:
				if recipe[key].begins_with("retail:"):
					_say("Connect your game data before using retail monsters in a recipe.", RED)
					return false
		return true
	var path := _write_manifest(candidate)
	if path.is_empty():
		return false
	var result := bridge.studio("validate", cache, path)
	if not result.ok:
		var errors_out: Array = result.get("errors", [])
		_say(str(errors_out[0].message) if errors_out.size() else str(result.get("error", {}).get("message", "Pack rejected.")), RED)
		return false
	return true


func _write_manifest(candidate: Dictionary) -> String:
	var path := scratch.path_join(candidate.content_hash + ".json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_string(service.manifest_text(candidate)):
		_say("Could not write the private test manifest.", RED)
		return ""
	file.close()
	return path


func _prepare() -> bool:
	if pack.cards.is_empty() and pack.fusions.is_empty() and pack.duelists.is_empty():
		_say("Add a monster, fusion, deck or rival first.", RED)
		return false
	pack.content_hash = service.compute_hash(pack)
	return _validate(pack)


func save_pack(path: String) -> bool:
	if not _prepare():
		return false
	if not path.to_lower().ends_with(".fmpack"):
		path += ".fmpack"
	if not cache.is_empty() and path.simplify_path().to_lower().begins_with(cache.simplify_path().to_lower() + "/"):
		_say("Save your pack outside the game cache.", RED)
		return false
	var result := service.export_pack(path, pack, pack.id, assets)
	if not result.ok:
		_say(result.errors[0], RED)
		return false
	dirty = false
	_say("Verified and saved   /   " + result.path)
	return true


func _play() -> void:
	if cache.is_empty() or _entries().is_empty() or not _prepare():
		return
	var manifest := scratch.path_join(pack.content_hash + ".json")
	play_requested.emit(manifest, scratch.path_join("duel.fmtest"), _entries()[index].id, "new", 0, [])


func _campaign_dialog() -> void:
	if not _prepare():
		return
	var manifest := scratch.path_join(pack.content_hash + ".json")
	var folder := duel_directory.get_base_dir().path_join("campaigns")
	var slot := folder.path_join(pack.content_hash)
	var session := slot + ".fmstory"
	var snapshot := slot + ".fmpack"
	var dialog := AcceptDialog.new()
	dialog.title = "Pack campaign   /   " + pack.id
	dialog.get_ok_button().text = "Back"
	var box := _column(dialog, 14)
	box.custom_minimum_size.x = 610
	_label(box, "A separate journey", 24, GOLD)
	var guests: Array = pack.duelists.filter(func(d): return d.ai_level > 0)
	_label(box, "%d custom monsters   ·   %d fusion recipes   ·   %d guest rivals" % [pack.cards.size(), pack.fusions.size(), guests.size()], 15, INK)
	if not guests.is_empty():
		_label(box, "Find rivals at Town Plaza, then Old Card Shop in Metropolis.")
	var row := _row(box)
	var profile := _edit(_field(row, "Duelist"), "DUELIST")
	profile.max_length = 24
	var seed_input := SpinBox.new()
	seed_input.max_value = 4294967295
	seed_input.value = duel_seed
	_field(row, "Seed").add_child(seed_input)
	var drops_input := SpinBox.new()
	drops_input.name = "PackCampaignDrops"
	drops_input.min_value = 1
	drops_input.max_value = 15
	drops_input.tooltip_text = "This cannot be changed later."
	_field(row, "Cards for each win").add_child(drops_input)
	var starter := OptionButton.new()
	starter.add_item("Auto   ·   First 40 custom monsters, then native pool")
	starter.set_item_metadata(0, "auto")
	for entry in pack.duelists:
		if entry.ai_level == 0:
			starter.add_item(entry.name)
			starter.set_item_metadata(starter.item_count - 1, entry.id)
	_field(box, "Starting deck").add_child(starter)
	var hint := _label(box, "Your original campaign is untouched. Changes to this pack use a new slot. Open the saved pack copy to resume an older journey.", 14)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := _row(box)
	var launch := func(resume: bool):
		if not resume and profile.text.strip_edges().is_empty():
			hint.text = "Enter a duelist name."
			return
		if not FileAccess.file_exists(snapshot):
			var result := service.export_pack(snapshot, pack, pack.id, assets)
			if not result.ok:
				hint.text = result.errors[0]
				return
		dialog.hide()
		campaign_requested.emit(manifest, session, profile.text.strip_edges(), int(seed_input.value), starter.get_selected_metadata(), resume, int(drops_input.value))
	if FileAccess.file_exists(session):
		_button(actions, "Continue campaign", launch.bind(true), MINT)
	_button(actions, "New campaign", func():
		if FileAccess.file_exists(session):
			_confirm("Replace only this pack’s campaign? Your original save stays separate.", launch.bind(false))
		else:
			launch.call(false)
	, GOLD)
	_button(actions, "Saved packs…", func():
		DirAccess.make_dir_recursive_absolute(folder)
		OS.shell_open(folder)
	)
	_label(box, "Slot   " + pack.content_hash.left(12) + "     ·     F2 returns to Studio")
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()


func _store_roster(title: String, level: int, replace_index := -1) -> int:
	if title.strip_edges().is_empty() or deck_ids.size() != 40 or level not in [0, 1, 2]:
		return -1
	var record := {"name":title.strip_edges(), "deck":deck_ids.duplicate(), "ai_level":level}
	if replace_index >= 0:
		record.id = pack.duelists[replace_index].id
		pack.duelists[replace_index] = record
	else:
		var used := {}
		for item in pack.cards + pack.fusions + pack.duelists:
			used[item.id] = true
		var number := 1
		var prefix: String = pack.id + ":roster-"
		while used.has(prefix + str(number)):
			number += 1
		record.id = prefix + str(number)
		replace_index = pack.duelists.size()
		pack.duelists.append(record)
	_changed()
	return replace_index


func _free_duel() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Decks, opponents & Free Duel   /   " + pack.id
	dialog.get_ok_button().text = "Back"
	var box := _column(dialog, 10)
	box.custom_minimum_size = Vector2(1000, 630)
	var records := _row(box)
	var roster := OptionButton.new()
	roster.fit_to_longest_item = false
	roster.custom_minimum_size.x = 255
	_field(records, "Load from pack").add_child(roster)
	var title := _edit(_field(records, "Name"), "", "New deck or rival")
	title.max_length = 32
	var kind := OptionButton.new()
	for label in ["Player deck", "Rival · Standard", "Rival · Fusions"]:
		kind.add_item(label)
	_field(records, "Use as").add_child(kind)
	var save_row := _row(box)
	var note := _label(save_row, "Town Plaza & Old Card Shop. Slot 1 is the prize.", 14, MINT)
	note.size_flags_horizontal = EX
	note.clip_text = true
	var settings := _row(box)
	var rivals := OptionButton.new()
	rivals.fit_to_longest_item = false
	_field(settings, "Free Duel opponent").add_child(rivals)
	var seed_input := SpinBox.new()
	seed_input.max_value = 4294967295
	seed_input.value = duel_seed
	_field(settings, "Shuffle seed").add_child(seed_input)
	var header := _row(box)
	var search := _edit(header, "", "Find by name or number   ·   double-click to add")
	var count := _label(header, "", 15, GOLD)
	count.size_flags_horizontal = EX
	var lists := _row(box)
	lists.size_flags_vertical = EX
	var available := ItemList.new()
	var chosen := ItemList.new()
	for list in [available, chosen]:
		list.size_flags_horizontal = EX
		list.add_theme_constant_override("v_separation", 6)
		lists.add_child(list)
	var choices: Array = pack.cards + retail.values() + specials.values()
	var filter := func(query: String):
		available.clear()
		for card in choices:
			var category: String = card.get("retail_type",card.kind)
			if (card.name + " " + card.id + " " + card.kind + " " + category).containsn(query.strip_edges()) or query.is_empty():
				var stats := "%d / %d" % [card.attack,card.defense] if card.kind=="monster" else category.capitalize()
				var pos := available.add_item("%s   ·   %s" % [card.name,stats])
				available.set_item_metadata(pos, card.id)
				if card.id.begins_with("mod:"):
					available.set_item_custom_fg_color(pos, MINT)
	filter.call("")
	search.text_changed.connect(filter)
	var refresh := func():
		chosen.clear()
		for id in deck_ids:
			var pos := chosen.add_item(_lookup(id).name)
			if id.begins_with("mod:"):
				chosen.set_item_custom_fg_color(pos, MINT)
		count.text = "Deck   %d / 40     ·     %d auto-filled" % [deck_ids.size(), 40 - deck_ids.size()]
	refresh.call()
	var add_card := func(i: int):
		if i >= 0 and deck_ids.size() < 40:
			deck_ids.append(available.get_item_metadata(i))
			refresh.call()
			chosen.select(deck_ids.size() - 1)
			chosen.ensure_current_is_visible()
	var remove_card := func(i: int):
		if i >= 0 and i < deck_ids.size():
			deck_ids.remove_at(i)
			refresh.call()
	available.item_activated.connect(add_card)
	chosen.item_activated.connect(remove_card)
	var actions := _row(box)
	_button(actions, "Add selected  →", func():
		if available.is_anything_selected():
			add_card.call(available.get_selected_items()[0])
	, MINT)
	_button(actions, "Remove selected", func():
		if chosen.is_anything_selected():
			remove_card.call(chosen.get_selected_items()[0])
	)
	_button(actions, "Clear deck", func(): deck_ids.clear(); refresh.call())
	_button(actions, "Fill to 40", func():
		var pool := deck_ids.duplicate() if not deck_ids.is_empty() else choices.map(func(c): return c.id)
		if not pool.is_empty():
			while deck_ids.size() < 40:
				deck_ids.append(pool[deck_ids.size() % pool.size()])
			refresh.call()
	)
	var resume := Button.new()
	resume.text = "Resume duel"
	resume.add_theme_color_override("font_color", MINT)
	actions.add_child(resume)
	var update_resume := func():
		resume.visible = FileAccess.file_exists(duel_directory.path_join(service.compute_hash(pack) + ".fmtest"))
	var populate := func(selected: int):
		update_resume.call()
		var prior := rivals.selected if rivals.selected >= 0 else opponent_index
		rivals.clear()
		roster.clear()
		roster.add_item("Working deck")
		for opponent in opponents:
			rivals.add_item(opponent.name)
			rivals.set_item_metadata(rivals.item_count-1, opponent.id)
		for d in pack.duelists:
			roster.add_item(("Deck   /   " if d.ai_level == 0 else "Rival   /   ") + d.name)
			if d.ai_level > 0:
				rivals.add_item("★  " + d.name)
				rivals.set_item_metadata(rivals.item_count-1, d.id)
		rivals.select(clampi(prior, 0, rivals.item_count-1))
		roster.select(selected)
	populate.call(0)
	roster.item_selected.connect(func(pos: int):
		if pos == 0:
			title.clear()
			return
		var record: Dictionary = pack.duelists[pos-1]
		title.text = record.name
		kind.select(int(record.ai_level))
		deck_ids = record.deck.duplicate()
		refresh.call()
	)
	var store := func(replace: bool):
		if replace and roster.selected <= 0:
			note.text = "Select a saved entry to update."
			return
		var saved := _store_roster(title.text, kind.selected, roster.selected-1 if replace else -1)
		if saved < 0:
			note.text = "Enter a name and choose 40 cards. Fill repeats your list."
			return
		populate.call(saved+1)
		note.text = "Added to pack. Use Save As… to keep changes on disk."
	_button(save_row, "+ Add to pack", store.bind(false), MINT)
	_button(save_row, "Update", store.bind(true))
	_button(save_row, "Delete", func():
		if roster.selected > 0:
			_confirm("Remove this entry from the pack?", func():
				pack.duelists.remove_at(roster.selected-1)
				populate.call(0)
				title.clear()
				_changed()
				note.text = "Removed. The working list is still available."
			)
	, RED)
	_label(box, "Fill repeats your selection. Free Duel fills empty slots from the native pool. Save As… writes all named entries.")
	var play := func(operation: String):
		if not _prepare():
			note.text = status.text
			return
		var manifest := scratch.path_join(pack.content_hash + ".json")
		var session := duel_directory.path_join(pack.content_hash + ".fmtest")
		opponent_index = rivals.selected
		duel_seed = int(seed_input.value)
		dialog.hide()
		play_requested.emit(manifest, session, rivals.get_selected_metadata(), operation, duel_seed, deck_ids.duplicate())
	resume.pressed.connect(play.bind("load"))
	_button(actions, "Start duel", func():
		update_resume.call()
		if resume.visible:
			_confirm("Replace this pack's Free Duel autosave?", play.bind("free"))
		else:
			play.call("free")
	, GOLD)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()
	search.grab_focus()


func decorate(card: Dictionary) -> Dictionary:
	var definition := _lookup(str(card.get("id", "")))
	var texture: Variant = textures.get(definition.get("artwork"))
	if texture == null:
		return card
	var display := card.duplicate()
	FMDuelRaster.print_art(texture)
	display["_workshop_art"] = texture
	return display
