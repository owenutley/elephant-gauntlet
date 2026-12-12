class_name ShopPanel
extends PanelContainer
## Shop & Loadout view styled with GameTheme.
## Supports two modes controlled by the top navbar:
##   * SHOP: Browse and buy Attacks & Dashes, Equipment, and Ship Defenses.
##   * LOADOUT: Edit/equip/unequip owned Primary Attacks, Dashes, and Wearable Gear.
## Both modes keep the live Elephant Preview, Equipped Loadout, and Current Stats visible.

signal closed

enum Mode { SHOP, LOADOUT }
enum Tab { ATTACKS, EQUIPMENT, DEFENSES }

var mode: Mode = Mode.SHOP
var _tab: Tab = Tab.ATTACKS
var _title_lbl: Label
var _preview: Control
var _loadout_lbl: Label
var _stats_lbl: Label
var _coins_lbl: Label
var _tab_row: HBoxContainer
var _tab_btns: Dictionary = {}
var _items_box: VBoxContainer


func _ready() -> void:
	custom_minimum_size = Vector2(980, 500)
	GameTheme.style_panel(self)
	_build_ui()
	Game.progression_changed.connect(refresh)
	refresh()


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	refresh()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# Top bar
	var top := HBoxContainer.new()
	root.add_child(top)

	_title_lbl = Label.new()
	_title_lbl.text = "SHOPPING"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameTheme.style_label(_title_lbl, 22, GameTheme.COLOR_GOLD)
	top.add_child(_title_lbl)

	_coins_lbl = Label.new()
	GameTheme.style_label(_coins_lbl, 19, GameTheme.COLOR_GOLD)
	top.add_child(_coins_lbl)

	# Main 2-column split
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)

	# LEFT COLUMN: Elephant Preview, Equipped Items & Stats
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(320, 0)
	GameTheme.style_panel(left_panel, true)
	cols.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	var prev_title := Label.new()
	prev_title.text = "EQUIPPED ELEPHANT"
	prev_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameTheme.style_label(prev_title, 16, GameTheme.COLOR_WATER)
	left_vbox.add_child(prev_title)

	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(280, 120)
	_preview.draw.connect(_draw_elephant_preview)
	left_vbox.add_child(_preview)

	_loadout_lbl = Label.new()
	_loadout_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameTheme.style_label(_loadout_lbl, 13, GameTheme.COLOR_TEXT)
	left_vbox.add_child(_loadout_lbl)

	var stats_hdr := Label.new()
	stats_hdr.text = "CURRENT STATS"
	GameTheme.style_label(stats_hdr, 15, GameTheme.COLOR_GOLD)
	left_vbox.add_child(stats_hdr)

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameTheme.style_label(_stats_lbl, 13, GameTheme.COLOR_TEXT_MUTED)
	left_vbox.add_child(_stats_lbl)

	# RIGHT COLUMN: Tabs + Items
	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 10)
	cols.add_child(right_vbox)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(_tab_row)

	for pair in [[Tab.ATTACKS, "Attacks & Dashes"], [Tab.EQUIPMENT, "Equipment"], [Tab.DEFENSES, "Ship Defenses"]]:
		var t: Tab = pair[0]
		var btn := Button.new()
		btn.text = pair[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(func():
			_tab = t
			refresh()
		)
		_tab_row.add_child(btn)
		_tab_btns[t] = btn

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_vbox.add_child(scroll)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_items_box)


func refresh() -> void:
	if not is_inside_tree():
		return
	_title_lbl.text = "SHOPPING" if mode == Mode.SHOP else "EDIT LOADOUT"
	_tab_row.visible = (mode == Mode.SHOP)
	_coins_lbl.text = "Coins: %d" % Game.currency

	for t in _tab_btns.keys():
		GameTheme.style_button(_tab_btns[t], t == _tab, 15)

	var atk_name := String(Game.get_primary_attack()["name"])
	var dash_name := String(Game.get_dash_ability()["name"])
	var head_id := String(Game.equipped_gear.get("head", ""))
	var body_id := String(Game.equipped_gear.get("body", ""))
	var trunk_id := String(Game.equipped_gear.get("trunk", ""))

	_loadout_lbl.text = "Primary: %s\nDash: %s\nHead: %s\nBody: %s\nTrunk: %s" % [
		atk_name,
		dash_name,
		String(ShopCatalog.EQUIPMENT[head_id]["name"]) if head_id != "" else "None",
		String(ShopCatalog.EQUIPMENT[body_id]["name"]) if body_id != "" else "None",
		String(ShopCatalog.EQUIPMENT[trunk_id]["name"]) if trunk_id != "" else "None",
	]

	_stats_lbl.text = "Elephant Lv.%d\nMax HP: %d\nAttack Damage: %d\nMove Speed: %d\nWater Regen: %.1f/s\nDash Cooldown: %.2fs\nOrder Bonus HP: +%d\nOrder Armor: %d%%  |  Thorns: %d\nWave Repair: +%d HP" % [
		Game.elephant_level,
		Game.get_elephant_max_hp(),
		Game.get_water_damage(),
		roundi(Game.get_elephant_speed()),
		Game.get_water_regen(),
		Game.get_dash_cooldown(),
		Game.get_order_bonus_hp(),
		roundi(Game.get_order_damage_reduction() * 100.0),
		Game.get_order_thorns(),
		Game.get_wave_repair(),
	]

	_preview.queue_redraw()
	_rebuild_items()


func _rebuild_items() -> void:
	for child in _items_box.get_children():
		child.queue_free()

	if mode == Mode.LOADOUT:
		_rebuild_loadout_items()
		return

	if _tab == Tab.ATTACKS:
		_add_section_header("Primary Attacks (Replaces Water Gun)")
		for id in ShopCatalog.PRIMARY_ORDER:
			_add_shop_item_row(id, ShopCatalog.PRIMARY_ATTACKS[id])
		_add_section_header("Dash Abilities (Replaces Invulnerable Dash)")
		for id in ShopCatalog.DASH_ORDER:
			_add_shop_item_row(id, ShopCatalog.DASH_ABILITIES[id])
	elif _tab == Tab.EQUIPMENT:
		_add_section_header("Wearable Elephant Gear")
		for id in ShopCatalog.EQUIPMENT_ORDER:
			var item: Dictionary = ShopCatalog.EQUIPMENT[id]
			_add_shop_item_row(id, item, "[%s] " % String(item["slot"]).capitalize())
	else:
		_add_section_header("Shipping Order Defenses")
		for id in ShopCatalog.DEFENSE_ORDER:
			_add_defense_row(id, ShopCatalog.DEFENSES[id])


func _rebuild_loadout_items() -> void:
	_add_section_header("Owned Primary Attacks")
	for id in ShopCatalog.PRIMARY_ORDER:
		if Game.is_owned(id):
			_add_loadout_row(id, ShopCatalog.PRIMARY_ATTACKS[id], false)

	_add_section_header("Owned Dash Abilities")
	for id in ShopCatalog.DASH_ORDER:
		if Game.is_owned(id):
			_add_loadout_row(id, ShopCatalog.DASH_ABILITIES[id], false)

	_add_section_header("Owned Wearable Gear")
	var any_gear := false
	for id in ShopCatalog.EQUIPMENT_ORDER:
		if Game.is_owned(id):
			any_gear = true
			var item: Dictionary = ShopCatalog.EQUIPMENT[id]
			_add_loadout_row(id, item, true, "[%s] " % String(item["slot"]).capitalize())
	if not any_gear:
		var empty_lbl := Label.new()
		empty_lbl.text = "No wearable gear owned yet. Visit Shopping to buy equipment!"
		GameTheme.style_label(empty_lbl, 14, GameTheme.COLOR_TEXT_MUTED)
		_items_box.add_child(empty_lbl)


func _add_section_header(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	GameTheme.style_label(lbl, 15, GameTheme.COLOR_WATER)
	_items_box.add_child(lbl)


func _add_loadout_row(id: String, data: Dictionary, allow_unequip: bool, prefix: String = "") -> void:
	var row_panel := PanelContainer.new()
	GameTheme.style_panel(row_panel, true)
	_items_box.add_child(row_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row_panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var equipped := Game.is_equipped(id)
	var name_lbl := Label.new()
	name_lbl.text = prefix + String(data["name"])
	GameTheme.style_label(name_lbl, 16, GameTheme.COLOR_GOLD if equipped else GameTheme.COLOR_TEXT)
	info.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(data["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameTheme.style_label(desc_lbl, 13, GameTheme.COLOR_TEXT_MUTED)
	info.add_child(desc_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(140, 40)
	if equipped:
		if allow_unequip:
			btn.text = "Unequip"
			GameTheme.style_button(btn, false, 14)
			var slot := String(data["slot"])
			btn.pressed.connect(func(): Game.unequip_gear(slot))
		else:
			btn.text = "Equipped"
			btn.disabled = true
			GameTheme.style_button(btn, false, 14)
	else:
		btn.text = "Equip"
		GameTheme.style_button(btn, true, 14)
		btn.pressed.connect(func(): Game.equip_item(id))
	row.add_child(btn)


func _add_shop_item_row(id: String, data: Dictionary, prefix: String = "") -> void:
	var row_panel := PanelContainer.new()
	GameTheme.style_panel(row_panel, true)
	_items_box.add_child(row_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row_panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = prefix + String(data["name"])
	GameTheme.style_label(name_lbl, 16, GameTheme.COLOR_GOLD if Game.is_equipped(id) else GameTheme.COLOR_TEXT)
	info.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(data["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameTheme.style_label(desc_lbl, 13, GameTheme.COLOR_TEXT_MUTED)
	info.add_child(desc_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(140, 40)
	var cost := int(data["cost"])
	if Game.is_equipped(id):
		btn.text = "Equipped"
		btn.disabled = true
		GameTheme.style_button(btn, false, 14)
	elif Game.is_owned(id):
		btn.text = "Equip"
		GameTheme.style_button(btn, true, 14)
		btn.pressed.connect(func(): Game.equip_item(id))
	else:
		btn.text = "Buy (%d)" % cost
		btn.disabled = Game.currency < cost
		GameTheme.style_button(btn, true, 14)
		btn.pressed.connect(func(): Game.buy_item(id))
	row.add_child(btn)


func _add_defense_row(id: String, data: Dictionary) -> void:
	var row_panel := PanelContainer.new()
	GameTheme.style_panel(row_panel, true)
	_items_box.add_child(row_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row_panel.add_child(row)

	var tier := Game.get_defense_tier(id)
	var max_tier := int(data["max_tier"])

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = "%s (Tier %d / %d)" % [String(data["name"]), tier, max_tier]
	GameTheme.style_label(name_lbl, 16, GameTheme.COLOR_GOLD if tier > 0 else GameTheme.COLOR_TEXT)
	info.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(data["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameTheme.style_label(desc_lbl, 13, GameTheme.COLOR_TEXT_MUTED)
	info.add_child(desc_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(140, 40)
	if tier >= max_tier:
		btn.text = "Maxed"
		btn.disabled = true
		GameTheme.style_button(btn, false, 14)
	else:
		var costs: Array = data["costs"]
		var cost := int(costs[tier])
		btn.text = "Upgrade (%d)" % cost
		btn.disabled = Game.currency < cost
		GameTheme.style_button(btn, true, 14)
		btn.pressed.connect(func(): Game.buy_defense(id))
	row.add_child(btn)


func _draw_elephant_preview() -> void:
	var c := _preview.size * 0.5
	var body_id := String(Game.equipped_gear.get("body", ""))
	var head_id := String(Game.equipped_gear.get("head", ""))
	var trunk_id := String(Game.equipped_gear.get("trunk", ""))

	# Ears & Body
	_preview.draw_circle(c + Vector2(-4, -22), 14.0, Color(0.46, 0.53, 0.65))
	_preview.draw_circle(c + Vector2(-4, 22), 14.0, Color(0.46, 0.53, 0.65))
	_preview.draw_circle(c, 28.0, Color(0.58, 0.66, 0.78))

	# Body gear
	if body_id != "" and ShopCatalog.EQUIPMENT.has(body_id):
		var b_col: Color = ShopCatalog.EQUIPMENT[body_id]["color"]
		_preview.draw_rect(Rect2(c + Vector2(-22, -16), Vector2(26, 32)), b_col)
		_preview.draw_rect(Rect2(c + Vector2(-22, -16), Vector2(26, 32)), GameTheme.COLOR_GOLD, false, 2.0)

	# Trunk
	_preview.draw_line(c + Vector2(16, 0), c + Vector2(48, 0), Color(0.58, 0.66, 0.78), 11.0, true)
	if trunk_id != "" and ShopCatalog.EQUIPMENT.has(trunk_id):
		var t_col: Color = ShopCatalog.EQUIPMENT[trunk_id]["color"]
		_preview.draw_circle(c + Vector2(46, 0), 7.5, t_col)
	_preview.draw_circle(c + Vector2(52, 0), 4.5, GameTheme.COLOR_WATER)

	# Head gear
	if head_id != "" and ShopCatalog.EQUIPMENT.has(head_id):
		var h_col: Color = ShopCatalog.EQUIPMENT[head_id]["color"]
		_preview.draw_circle(c + Vector2(4, 0), 15.0, h_col)
		_preview.draw_arc(c + Vector2(4, 0), 15.0, 0.0, TAU, 20, GameTheme.COLOR_GOLD, 2.0)
