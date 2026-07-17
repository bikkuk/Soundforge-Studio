extends Control
## Animated galaxy map: twinkling stars, planets, route lines and moving ships.
## Click two planets to open a route.

var selected := -1
var _stars: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_gen_stars)
	_gen_stars()


func _gen_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in range(160):
		_stars.append({
			"x": rng.randf(), "y": rng.randf(),
			"r": rng.randf() * 1.4 + 0.3,
			"tw": rng.randf() * TAU,
		})


func _process(_delta: float) -> void:
	queue_redraw()


func _planet_pos(p: Dictionary) -> Vector2:
	return Vector2(p.x * size.x, p.y * size.y)


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	draw_rect(Rect2(Vector2.ZERO, size), Color("05070f"))

	for s in _stars:
		var a: float = 0.4 + 0.4 * sin(t * 1.5 + s.tw)
		draw_circle(Vector2(s.x * size.x, s.y * size.y), s.r, Color(0.8, 0.85, 1.0, a))

	if not Game.player.is_empty():
		_draw_company_routes(Game.rival, Color(Game.charof(Game.rival).color), t)
		_draw_company_routes(Game.player, Color(Game.charof(Game.player).color), t)

	var font := get_theme_default_font()
	for p in GameData.PLANETS:
		var c := _planet_pos(p)
		var col := Color(p.color)
		# soft glow
		draw_circle(c, p.r * 2.2, Color(col.r, col.g, col.b, 0.12))
		draw_circle(c, p.r * 1.5, Color(col.r, col.g, col.b, 0.2))
		draw_circle(c, p.r, col)
		if selected == p.id:
			var ring: float = p.r + 6.0 + sin(t * 5.0) * 2.0
			draw_arc(c, ring, 0.0, TAU, 40, Color("ffb347"), 2.0)
		draw_string(font, c + Vector2(-100, p.r + 16), p.name,
			HORIZONTAL_ALIGNMENT_CENTER, 200, 13, Color("d7e0f4"))
		draw_string(font, c + Vector2(-100, p.r + 30), "pop " + str(p.pop),
			HORIZONTAL_ALIGNMENT_CENTER, 200, 11, Color("8493b8"))


func _draw_company_routes(co: Dictionary, color: Color, t: float) -> void:
	for r in co.routes:
		var ships := Game.route_ships(co, r.id)
		if ships.is_empty() and co.is_ai:
			continue
		var a := _planet_pos(GameData.planet(r.a))
		var b := _planet_pos(GameData.planet(r.b))
		if ships.is_empty():
			draw_dashed_line(a, b, Color(color.r, color.g, color.b, 0.25), 1.5, 6.0)
		else:
			draw_line(a, b, Color(color.r, color.g, color.b, 0.55), 1.5)
		var i := 0
		for s in ships:
			if s.condition <= 0.0:
				continue
			var period: float = (2.0 * GameData.dist_au(r.a, r.b)) / s.model.speed * 4.0
			var ph := fposmod(t / period + i * 0.37 + s.id * 0.13, 1.0)
			var f: float = ph * 2.0 if ph < 0.5 else 2.0 - ph * 2.0
			draw_circle(a.lerp(b, f), 3.5, color)
			i += 1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not Game.running:
			return
		var mpos: Vector2 = event.position
		var hit := -1
		for p in GameData.PLANETS:
			if mpos.distance_to(_planet_pos(p)) < p.r + 12.0:
				hit = p.id
				break
		if hit == -1:
			selected = -1
		elif selected == -1:
			selected = hit
		elif selected == hit:
			selected = -1
		else:
			Game.open_route(selected, hit)
			selected = -1
		accept_event()
