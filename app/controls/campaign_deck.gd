extends AcceptDialog

## Work on an in-memory draft. Only Save asks the bridge to commit.
var deck: Array
var trunk: Array
var lookup: Callable
var commit: Callable
var root_path: String
var assets: FMPrivateRetailAssets
var selected := [0,0]
var lists: Array[ItemList] = []
var hint: Label
var face: FMRetailCardView
var swap: Button


func configure(state: Dictionary, cache: String, art: FMPrivateRetailAssets, card_for: Callable, save: Callable) -> void:
	name = "CampaignDeck"
	theme = FMUITheme.build()
	var border := FMUITheme.box(Color("#19273b"),10,FMUITheme.BORDER,1,8,8)
	border.expand_margin_top = 32
	theme.set_stylebox("embedded_border","Window",border)
	theme.set_stylebox("panel","AcceptDialog",FMUITheme.box(Color("#101a2a"),10,FMUITheme.BORDER,1,18,18))
	theme.set_stylebox("panel","ItemList",FMUITheme.box(Color("#0b1321"),8,FMUITheme.BORDER,1,10,10))
	theme.set_color("font_color","ItemList",FMUITheme.INK)
	theme.set_stylebox("selected","ItemList",FMUITheme.box(Color("#224258"),5,FMUITheme.MINT,1,5,5))
	theme.set_stylebox("selected_focus","ItemList",FMUITheme.box(Color("#224258"),5,FMUITheme.MINT,1,5,5))
	title = "Card Shop    /    Build Deck"
	get_ok_button().text = "Back"
	lookup = card_for
	commit = save
	root_path = cache
	assets = art
	deck = state.equipped_deck.duplicate()
	trunk = state.inventory.duplicate() if state.has("inventory") else state.starting_deck + state.rewards + state.get("purchases",[])
	for id in deck:
		trunk.erase(id)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(1100,560)
	box.add_theme_constant_override("separation",14)
	add_child(box)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",15)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	for side in 2:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(column)
		var heading := Label.new()
		heading.text = "DECK   ·   40" if side==0 else "TRUNK   ·   %d" % trunk.size()
		heading.add_theme_color_override("font_color",FMUITheme.GOLD)
		column.add_child(heading)
		var list := ItemList.new()
		list.auto_height = false
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("v_separation",8)
		list.add_theme_font_size_override("font_size",15)
		list.item_selected.connect(_inspect.bind(side))
		column.add_child(list)
		lists.append(list)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 330
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	face = FMRetailCardView.new()
	face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(face)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	hint = Label.new()
	hint.custom_minimum_size.x = 540
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(hint)
	swap = Button.new()
	swap.text = "Swap selected"
	swap.pressed.connect(_swap)
	actions.add_child(swap)
	var apply := Button.new()
	apply.text = "Save deck"
	apply.pressed.connect(_save)
	actions.add_child(apply)
	visibility_changed.connect(func():
		if not visible:
			queue_free()
	)
	_refresh()
	size = Vector2i(1140,660)


func _refresh() -> void:
	for side in 2:
		var list := lists[side]
		list.clear()
		var cards: Array = deck if side==0 else trunk
		for id in cards:
			var card: Dictionary = lookup.call(id)
			var pos := list.add_item("%s   ·   %d / %d" % [card.name,card.attack,card.defense])
			if id.begins_with("mod:"):
				list.set_item_custom_fg_color(pos,FMUITheme.MINT)
		if not cards.is_empty():
			list.select(selected[side])
			list.ensure_current_is_visible()
	_inspect(selected[0],0)
	hint.text = "Win duels to collect cards for your trunk." if trunk.is_empty() else "Select a card on each side to swap. Save to use this deck in your next duel."


func _inspect(index: int, side: int) -> void:
	selected[side] = index
	face.configure(lookup.call((deck if side==0 else trunk)[index]),root_path,FMRetailCardView.DisplayMode.FULL,-1,assets)
	var card: Dictionary = {} if trunk.is_empty() else lookup.call(trunk[selected[1]])
	swap.disabled = trunk.is_empty() or not card.get("playable",FMDuelRaster.type_index(card)<20)
	if side==1:
		hint.text = "This card is not supported yet." if swap.disabled else "Swap this card with the selected deck slot."


func _swap() -> void:
	if swap.disabled:
		return
	var former: String = deck[selected[0]]
	deck[selected[0]] = trunk[selected[1]]
	trunk[selected[1]] = former
	_refresh()


func _save() -> void:
	var message: String = commit.call(deck)
	if message.is_empty():
		hide()
	else:
		hint.text = message
