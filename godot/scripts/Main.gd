extends Control
## Root scene: title screen, main game layout (top bar, star map, news feed,
## right-hand tab panel) and the end screen. The whole UI is built in code.

const COL_TEXT := Color("d7e0f4")
const COL_DIM := Color("8493b8")
const COL_ACCENT := Color("ffb347")
const COL_ACCENT2 := Color("5ec8ff")
const COL_GOOD := Color("5eff9a")
const COL_BAD := Color("ff5e6c")
const COL_BG := Color("05070f")
const COL_PANEL := Color("0d1220")
const COL_PANEL2 := Color("131a2e")
const COL_BORDER := Color("263355")

var title_screen: Control
var game_ui: Control
var end_screen: Control

var lbl_day: Label
var lbl_company: Label
var lbl_cash: Label
var lbl_worth: Label
var lbl_fuel: Label
var lbl_rep: Label
var lbl_rival: Label
var speed_buttons: Array[Button] = []

var tab_buttons := {}
var tab_content: VBoxContainer
var news_box: VBoxContainer
var active_tab := "shipyard"

var end_title: Label
var end_text: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_build_title_screen()
	_build_game_ui()
	_build_end_screen()

	game_ui.visible = false
	end_screen.visible = false

	Game.state_changed.connect(_refresh)
	Game.news_posted.connect(_on_news)
	Game.game_ended.connect(_on_game_ended)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE and Game.running:
		Game.set_speed(1 if Game.speed_idx == 0 else 0)


# ================================================================ styling helpers

func _style(bg: Color, border := Color(0, 0, 0, 0), radius := 8, margin := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	if border.a > 0.0:
		sb.set_border_width_all(1)
		sb.border_color = border
	return sb


func _label(text: String, font_size := 13, color := COL_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _wrap_label(text: String, font_size := 13, color := COL_DIM) -> Label:
	var l := _label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _button(text: String, cb: Callable, primary := false, danger := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 13)
	if primary:
		b.add_theme_color_override("font_color", Color("1a1000"))
		b.add_theme_color_override("font_hover_color", Color("1a1000"))
		b.add_theme_color_override("font_pressed_color", Color("1a1000"))
		b.add_theme_stylebox_override("normal", _style(COL_ACCENT, Color(0, 0, 0, 0), 6, 6))
		b.add_theme_stylebox_override("hover", _style(Color("ffc670"), Color(0, 0, 0, 0), 6, 6))
		b.add_theme_stylebox_override("pressed", _style(Color("e09a30"), Color(0, 0, 0, 0), 6, 6))
	else:
		var fc := COL_BAD if danger else COL_TEXT
		b.add_theme_color_override("font_color", fc)
		b.add_theme_color_override("font_hover_color", COL_BAD if danger else COL_ACCENT)
		var border := COL_BAD if danger else COL_BORDER
		b.add_theme_stylebox_override("normal", _style(COL_PANEL2, border, 6, 6))
		b.add_theme_stylebox_override("hover", _style(COL_PANEL2, COL_BAD if danger else COL_ACCENT, 6, 6))
		b.add_theme_stylebox_override("pressed", _style(COL_BG, border, 6, 6))
	b.pressed.connect(cb)
	return b


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(COL_PANEL2, COL_BORDER, 10, 12))
	return p


func _stat_row(parent: Control, key: String, value: String, value_color := COL_TEXT) -> void:
	var h := HBoxContainer.new()
	var k := _label(key, 13, COL_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := _label(value, 13, value_color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(k)
	h.add_child(v)
	parent.add_child(h)


func _cond_bar(parent: Control, condition: float) -> void:
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = 100
	pb.value = condition
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 8)
	pb.add_theme_stylebox_override("background", _style(Color("1a2340"), Color(0, 0, 0, 0), 3, 0))
	var fill_color := COL_GOOD if condition > 60.0 else (COL_ACCENT if condition > 30.0 else COL_BAD)
	pb.add_theme_stylebox_override("fill", _style(fill_color, Color(0, 0, 0, 0), 3, 0))
	parent.add_child(pb)


# ================================================================ title screen

func _build_title_screen() -> void:
	title_screen = CenterContainer.new()
	title_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(title_screen)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	title_screen.add_child(v)

	var title := _label("SPACEFORGE TYCOON", 52, COL_ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := _wrap_label(
		"The year is 2347. Two rival magnates battle for control of the interplanetary passenger trade. " +
		"Buy spaceships, open routes between the worlds, undercut your rival - or sabotage them. " +
		"First tycoon to a net worth of %s wins the galaxy. Choose your tycoon:" % GameData.fmt(GameData.WIN_WORTH),
		15, COL_DIM)
	sub.custom_minimum_size = Vector2(680, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)

	for char_id in ["mashtor", "lordy"]:
		row.add_child(_char_card(char_id))


func _char_card(char_id: String) -> Control:
	var ch: Dictionary = GameData.CHARACTERS[char_id]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(COL_PANEL, COL_BORDER, 14, 22))
	card.custom_minimum_size = Vector2(320, 0)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var initials := _label(ch.initials, 46, Color(ch.color))
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(initials)

	var name_l := _label(ch.name, 22, Color(ch.color))
	v.add_child(name_l)
	v.add_child(_wrap_label(ch.desc, 13, COL_DIM))
	v.add_child(_wrap_label(ch.perk, 12, COL_GOOD))
	v.add_child(_button("Play as " + ch.name, _on_start.bind(char_id), true))
	return card


func _on_start(char_id: String) -> void:
	title_screen.visible = false
	game_ui.visible = true
	active_tab = "shipyard"
	for child in news_box.get_children():
		child.queue_free()
	Game.start_game(char_id)


# ================================================================ game UI

func _build_game_ui() -> void:
	game_ui = VBoxContainer.new()
	game_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_ui.add_theme_constant_override("separation", 0)
	add_child(game_ui)

	# ---- top bar
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _style(COL_PANEL, COL_BORDER, 0, 8))
	game_ui.add_child(top_panel)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top_panel.add_child(top)

	lbl_day = _label("DAY 1", 14, COL_TEXT)
	lbl_company = _label("", 14, COL_ACCENT2)
	lbl_cash = _label("", 15, COL_GOOD)
	lbl_worth = _label("", 13, COL_TEXT)
	lbl_fuel = _label("", 13, COL_DIM)
	lbl_rep = _label("", 13, COL_DIM)
	lbl_rival = _label("", 13, COL_DIM)
	for l in [lbl_day, lbl_company, lbl_cash, lbl_worth, lbl_fuel, lbl_rep, lbl_rival]:
		top.add_child(l)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var speed_labels := ["||", ">", ">>", ">>>"]
	for i in range(4):
		var b := _button(speed_labels[i], Game.set_speed.bind(i))
		speed_buttons.append(b)
		top.add_child(b)

	# ---- main split
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	game_ui.add_child(main)

	# left: map + news
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	main.add_child(left)

	var map := preload("res://scripts/StarMap.gd").new()
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(map)

	var hint := _label("Click two planets to open a route. Solid lines carry ships; your routes use your color.", 11, COL_DIM)
	left.add_child(hint)

	var news_scroll := ScrollContainer.new()
	news_scroll.custom_minimum_size = Vector2(0, 150)
	news_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(news_scroll)

	news_box = VBoxContainer.new()
	news_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	news_scroll.add_child(news_box)

	# right: tabs
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(470, 0)
	right.add_theme_stylebox_override("panel", _style(COL_PANEL, COL_BORDER, 0, 0))
	main.add_child(right)

	var right_v := VBoxContainer.new()
	right.add_child(right_v)

	var tab_row := HBoxContainer.new()
	right_v.add_child(tab_row)
	for t in ["fleet", "routes", "shipyard", "contracts", "bank", "rival"]:
		var b := _button(t.capitalize(), _show_tab.bind(t))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_buttons[t] = b
		tab_row.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(scroll)

	tab_content = VBoxContainer.new()
	tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_content.add_theme_constant_override("separation", 10)
	scroll.add_child(tab_content)


func _show_tab(t: String) -> void:
	active_tab = t
	_refresh()


func _on_news(text: String, kind: String) -> void:
	var color := COL_DIM
	if kind == "good":
		color = COL_GOOD
	elif kind == "bad":
		color = COL_BAD
	var l := _wrap_label(text, 12, color)
	news_box.add_child(l)
	news_box.move_child(l, 0)
	while news_box.get_child_count() > 80:
		news_box.get_child(news_box.get_child_count() - 1).queue_free()


func _on_game_ended(won: bool, text: String) -> void:
	end_title.text = "VICTORY!" if won else "DEFEAT"
	end_title.add_theme_color_override("font_color", COL_GOOD if won else COL_BAD)
	end_text.text = text
	end_screen.visible = true


# ================================================================ end screen

func _build_end_screen() -> void:
	end_screen = Control.new()
	end_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(end_screen)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.028, 0.06, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_screen.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_screen.add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	end_title = _label("", 44, COL_GOOD)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(end_title)

	end_text = _wrap_label("", 15, COL_DIM)
	end_text.custom_minimum_size = Vector2(520, 0)
	end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(end_text)

	v.add_child(_button("Play Again", _on_play_again, true))


func _on_play_again() -> void:
	Game.reset()
	end_screen.visible = false
	game_ui.visible = false
	title_screen.visible = true


# ================================================================ refresh

func _refresh() -> void:
	if Game.player.is_empty():
		return
	lbl_day.text = "DAY " + str(Game.day)
	lbl_company.text = Game.charof(Game.player).line
	lbl_cash.text = GameData.fmt(Game.player.cash)
	lbl_cash.add_theme_color_override("font_color", COL_GOOD if Game.player.cash >= 0 else COL_BAD)
	lbl_worth.text = "Worth " + GameData.fmt(Game.net_worth(Game.player))
	lbl_fuel.text = "Fuel %.1f cr/u" % Game.fuel_price
	lbl_rep.text = "Rep " + str(int(Game.player.rep))
	lbl_rival.text = "%s worth %s" % [Game.charof(Game.rival).name, GameData.fmt(Game.net_worth(Game.rival))]

	for i in range(4):
		speed_buttons[i].add_theme_color_override("font_color", COL_ACCENT if i == Game.speed_idx else COL_TEXT)
	for t in tab_buttons:
		tab_buttons[t].add_theme_color_override("font_color", COL_ACCENT if t == active_tab else COL_DIM)

	_rebuild_tab()


func _rebuild_tab() -> void:
	for c in tab_content.get_children():
		tab_content.remove_child(c)
		c.queue_free()
	match active_tab:
		"fleet": _build_fleet_tab()
		"routes": _build_routes_tab()
		"shipyard": _build_shipyard_tab()
		"contracts": _build_contracts_tab()
		"bank": _build_bank_tab()
		"rival": _build_rival_tab()


# ---------------------------------------------------------------- fleet

func _build_fleet_tab() -> void:
	var P: Dictionary = Game.player
	if P.ships.is_empty():
		tab_content.add_child(_wrap_label("No ships yet. Visit the Shipyard to buy your first spaceship."))
		return
	for s in P.ships:
		var card := _card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)

		v.add_child(_label("%s  (%s)" % [s.name, s.model.name], 15, COL_ACCENT2))

		var status := "Idle at spaceport"
		if not s.charter.is_empty():
			status = "On charter to %s - %d day(s) left" % [GameData.planet(s.charter.to).name, s.charter.days_left]
		else:
			var route := {}
			for r in P.routes:
				if r.id == s.route_id:
					route = r
					break
			if not route.is_empty():
				status = "Flying %s <-> %s" % [GameData.planet(route.a).name, GameData.planet(route.b).name]
		_stat_row(v, "Status", status)
		_stat_row(v, "Capacity", "%d pax - %.0f AU/day" % [s.model.pax, s.model.speed])
		_stat_row(v, "Condition", str(int(s.condition)) + "%")
		_cond_bar(v, s.condition)

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		v.add_child(actions)

		if s.charter.is_empty():
			var ob := OptionButton.new()
			ob.add_item("- idle -")
			ob.set_item_metadata(0, -1)
			var sel := 0
			var idx := 1
			for r in P.routes:
				ob.add_item("%s <-> %s" % [GameData.planet(r.a).name, GameData.planet(r.b).name])
				ob.set_item_metadata(idx, r.id)
				if r.id == s.route_id:
					sel = idx
				idx += 1
			ob.select(sel)
			var ship_id: int = s.id
			ob.item_selected.connect(func(item_idx: int):
				Game.assign_ship(ship_id, ob.get_item_metadata(item_idx))
			)
			actions.add_child(ob)

		var cost := Game.repair_cost(s)
		var repair := _button("Repair " + GameData.fmt(cost), Game.repair_ship.bind(s.id))
		repair.disabled = s.condition > 95.0 or cost > P.cash
		actions.add_child(repair)

		var sell := _button("Sell", Game.sell_ship.bind(s.id), false, true)
		sell.disabled = not s.charter.is_empty()
		actions.add_child(sell)

		tab_content.add_child(card)


# ---------------------------------------------------------------- routes

func _build_routes_tab() -> void:
	var P: Dictionary = Game.player
	tab_content.add_child(_wrap_label("Open new routes by clicking two planets on the map. Price below the base fare attracts more passengers."))
	if P.routes.is_empty():
		tab_content.add_child(_wrap_label("No routes yet."))
		return
	for r in P.routes:
		var card := _card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)

		var title := "%s <-> %s" % [GameData.planet(r.a).name, GameData.planet(r.b).name]
		var rival_route := Game.find_route(Game.rival, r.a, r.b)
		if not rival_route.is_empty() and not Game.route_ships(Game.rival, rival_route.id).is_empty():
			title += "   [contested]"
		v.add_child(_label(title, 15, COL_ACCENT2))

		_stat_row(v, "Distance", "%.1f AU - base fare %s" % [GameData.dist_au(r.a, r.b), GameData.fmt(GameData.base_fare(r.a, r.b))])
		_stat_row(v, "Ships assigned", str(Game.route_ships(P, r.id).size()))
		_stat_row(v, "Yesterday", "%d pax - %s" % [r.last_carried, GameData.fmt(r.last_revenue)])

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		v.add_child(actions)

		actions.add_child(_label("Ticket", 13, COL_DIM))
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = 10000
		spin.step = 1
		spin.value = r.price
		var route_id: int = r.id
		spin.value_changed.connect(func(val: float): Game.set_route_price(route_id, val))
		actions.add_child(spin)
		actions.add_child(_button("Close route", Game.close_route.bind(r.id), false, true))

		tab_content.add_child(card)


# ---------------------------------------------------------------- shipyard

func _build_shipyard_tab() -> void:
	tab_content.add_child(_wrap_label("Ceres Orbital Shipyard - \"Almost every ship has flown at least once.\""))
	for m in GameData.SHIP_MODELS:
		var card := _card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)

		v.add_child(_label(m.name, 15, COL_ACCENT2))
		v.add_child(_wrap_label(m.desc, 12, COL_DIM))
		_stat_row(v, "Capacity", "%d passengers" % m.pax)
		_stat_row(v, "Speed", "%.0f AU/day" % m.speed)
		_stat_row(v, "Fuel burn", "%.0f u/AU" % m.fuel_burn)
		_stat_row(v, "Daily upkeep", GameData.fmt(m.upkeep))

		var buy := _button("Buy - " + GameData.fmt(m.price), Game.buy_ship.bind(m.id), true)
		buy.disabled = Game.player.cash < m.price
		v.add_child(buy)

		tab_content.add_child(card)


# ---------------------------------------------------------------- contracts

func _build_contracts_tab() -> void:
	tab_content.add_child(_wrap_label("One-off charter jobs. Assign an idle ship large enough for the group; it flies out, then gets paid."))
	if Game.contracts.is_empty():
		tab_content.add_child(_wrap_label("No charters on the board right now. Check back soon."))
		return
	for c in Game.contracts:
		var card := _card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)

		v.add_child(_label("%d passengers to %s" % [c.pax, GameData.planet(c.to).name], 15, COL_ACCENT2))
		_stat_row(v, "From", GameData.planet(c.from).name)
		_stat_row(v, "Flight time", "%d day(s)" % c.days)
		_stat_row(v, "Reward", GameData.fmt(c.reward), COL_GOOD)
		_stat_row(v, "Offer expires", "%d day(s)" % c.expires)

		var eligible: Array = Game.player.ships.filter(
			func(s): return s.charter.is_empty() and s.model.pax >= c.pax and s.condition > 5.0)
		if eligible.is_empty():
			v.add_child(_wrap_label("No eligible idle ship (need >= %d pax capacity)." % c.pax, 12, COL_DIM))
		else:
			var actions := HBoxContainer.new()
			actions.add_theme_constant_override("separation", 6)
			v.add_child(actions)
			var ob := OptionButton.new()
			for i in range(eligible.size()):
				ob.add_item("%s (%d pax)" % [eligible[i].name, eligible[i].model.pax])
				ob.set_item_metadata(i, eligible[i].id)
			ob.select(0)
			actions.add_child(ob)
			var contract_id: int = c.id
			actions.add_child(_button("Accept", func():
				Game.accept_contract(contract_id, ob.get_item_metadata(ob.selected))
			, true))

		tab_content.add_child(card)


# ---------------------------------------------------------------- bank

func _build_bank_tab() -> void:
	var P: Dictionary = Game.player

	var card := _card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	v.add_child(_label("Bank of Ceres", 15, COL_ACCENT2))
	_stat_row(v, "Cash", GameData.fmt(P.cash))
	_stat_row(v, "Outstanding loan", GameData.fmt(P.loan))
	_stat_row(v, "Credit limit", GameData.fmt(GameData.MAX_LOAN))
	_stat_row(v, "Interest", "%.1f%% per day" % (GameData.LOAN_RATE * 100.0))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	v.add_child(actions)
	actions.add_child(_button("Borrow 100k", Game.take_loan.bind(100000.0)))
	actions.add_child(_button("Borrow 250k", Game.take_loan.bind(250000.0)))
	var repay := _button("Repay 100k", Game.repay_loan.bind(100000.0))
	repay.disabled = P.loan <= 0.0
	actions.add_child(repay)
	var repay_all := _button("Repay all", func(): Game.repay_loan(Game.player.loan))
	repay_all.disabled = P.loan <= 0.0
	actions.add_child(repay_all)
	tab_content.add_child(card)

	var books := _card()
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	books.add_child(bv)
	bv.add_child(_label("Yesterday's books", 15, COL_ACCENT2))
	_stat_row(bv, "Income", "+" + GameData.fmt(P.income_today), COL_GOOD)
	_stat_row(bv, "Expenses", "-" + GameData.fmt(P.expenses_today), COL_BAD)
	_stat_row(bv, "Net worth", GameData.fmt(Game.net_worth(P)))
	_stat_row(bv, "Goal", GameData.fmt(GameData.WIN_WORTH), COL_ACCENT)
	tab_content.add_child(books)


# ---------------------------------------------------------------- rival

func _build_rival_tab() -> void:
	var R: Dictionary = Game.rival
	var rc := Game.charof(R)

	var card := _card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	v.add_child(_label("%s - %s" % [rc.name, rc.line], 15, Color(rc.color)))
	_stat_row(v, "Estimated net worth", GameData.fmt(Game.net_worth(R)))
	_stat_row(v, "Fleet size", "%d ship(s)" % R.ships.size())
	_stat_row(v, "Routes", str(R.routes.size()))
	_stat_row(v, "Reputation", str(int(R.rep)))
	tab_content.add_child(card)

	for r in R.routes:
		if Game.route_ships(R, r.id).is_empty():
			continue
		var rcard := _card()
		var rv := VBoxContainer.new()
		rcard.add_child(rv)
		_stat_row(rv, "%s <-> %s" % [GameData.planet(r.a).name, GameData.planet(r.b).name],
			"ticket " + GameData.fmt(r.price))
		tab_content.add_child(rcard)

	var dirty := _card()
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dirty.add_child(dv)
	dv.add_child(_label("Dirty tricks", 15, COL_BAD))
	dv.add_child(_wrap_label("Hire a saboteur to damage a random rival ship. 55% success - but if caught, you pay an 80,000 cr fine and lose reputation.", 12, COL_DIM))
	var sab := _button("Sabotage - 30,000 cr", Game.sabotage, false, true)
	sab.disabled = Game.player.cash < 30000.0
	dv.add_child(sab)
	tab_content.add_child(dirty)
