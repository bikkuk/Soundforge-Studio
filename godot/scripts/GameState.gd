extends Node
## Autoloaded as "Game". Holds all game state and runs the daily simulation.
## Companies, ships, routes, charters and contracts are plain Dictionaries so
## the whole state stays easy to inspect, serialize and mutate.

signal news_posted(text: String, kind: String)   # kind: "", "good", "bad"
signal state_changed
signal game_started
signal game_ended(won: bool, text: String)

var running := false
var day := 1
var fuel_price := 3.0
var speed_idx := 1
var player: Dictionary = {}
var rival: Dictionary = {}
var contracts: Array = []

var _acc := 0.0
var _ship_uid := 1
var _route_uid := 1
var _contract_uid := 1
var _ship_name_idx := 0


func _process(delta: float) -> void:
	if not running or speed_idx <= 0:
		return
	var step: float = GameData.TICK_SECONDS[speed_idx]
	_acc += delta
	while _acc >= step:
		_acc -= step
		tick()
		if not running:
			_acc = 0.0
			break


# ---------------------------------------------------------------- lifecycle

func start_game(char_id: String) -> void:
	var rival_id := "lordy" if char_id == "mashtor" else "mashtor"
	day = 1
	fuel_price = 3.0
	speed_idx = 1
	_acc = 0.0
	_ship_uid = 1
	_route_uid = 1
	_contract_uid = 1
	_ship_name_idx = 0
	player = _new_company(char_id, false)
	rival = _new_company(rival_id, true)
	contracts = []
	running = true
	game_started.emit()
	post_news("Welcome, %s! %s is open for business with %s." % [
		charof(player).name, charof(player).line, GameData.fmt(GameData.START_CASH)], "")
	post_news(charof(rival).taunts[0], "bad")
	spawn_contract()
	spawn_contract()
	state_changed.emit()


func reset() -> void:
	running = false
	player = {}
	rival = {}
	contracts = []


func _new_company(char_id: String, is_ai: bool) -> Dictionary:
	return {
		"char_id": char_id,
		"is_ai": is_ai,
		"cash": GameData.START_CASH,
		"loan": 0.0,
		"rep": 50.0,
		"ships": [],
		"routes": [],
		"days_in_red": 0,
		"income_today": 0.0,
		"expenses_today": 0.0,
	}


# ---------------------------------------------------------------- helpers

func charof(co: Dictionary) -> Dictionary:
	return GameData.CHARACTERS[co.char_id]


func net_worth(co: Dictionary) -> float:
	var v: float = co.cash - co.loan
	for s in co.ships:
		v += s.model.price * 0.6 * (s.condition / 100.0)
	return v


func post_news(text: String, kind: String = "") -> void:
	news_posted.emit("Day %d - %s" % [day, text], kind)


func next_ship_name() -> String:
	var n: String = GameData.SHIP_NAMES[_ship_name_idx % GameData.SHIP_NAMES.size()]
	if _ship_name_idx >= GameData.SHIP_NAMES.size():
		n += " " + str(_ship_name_idx / GameData.SHIP_NAMES.size() + 1)
	_ship_name_idx += 1
	return n


func find_route(co: Dictionary, a: int, b: int) -> Dictionary:
	for r in co.routes:
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return r
	return {}


func route_ships(co: Dictionary, route_id: int) -> Array:
	return co.ships.filter(func(s): return s.route_id == route_id and s.charter.is_empty())


func route_capacity_per_day(co: Dictionary, route: Dictionary) -> float:
	var cap := 0.0
	for s in route_ships(co, route.id):
		if s.condition <= 0.0:
			continue
		var trips: float = s.model.speed / (2.0 * GameData.dist_au(route.a, route.b))
		cap += s.model.pax * trips
	return cap


# ---------------------------------------------------------------- daily tick

func tick() -> void:
	if not running:
		return
	day += 1

	fuel_price = clampf(fuel_price + (randf() - 0.5) * 0.4, 1.2, 6.0)

	_simulate_day(player, rival)
	_simulate_day(rival, player)
	_ai_turn(rival, player)

	for c in contracts:
		c.expires -= 1
	contracts = contracts.filter(func(c): return c.expires > 0)
	if randf() < 0.3 and contracts.size() < 4:
		spawn_contract()

	if randf() < 0.02:
		fuel_price = minf(6.0, fuel_price + 1.2)
		post_news("Solar flare disrupts refineries - fuel prices spike!", "bad")
	if randf() < 0.015:
		var bonus := 30000.0 + randf() * 40000.0
		player.cash += bonus
		post_news("The Galactic Tourism Board awards you a subsidy of %s!" % GameData.fmt(bonus), "good")

	var pw := net_worth(player)
	var rw := net_worth(rival)
	if pw >= GameData.WIN_WORTH:
		_end_game(true, "Your net worth reached %s. The spacelanes belong to %s!" % [GameData.fmt(pw), charof(player).name])
		return
	if rw >= GameData.WIN_WORTH:
		_end_game(false, "%s reached %s first. The galaxy toasts your rival." % [charof(rival).name, GameData.fmt(rw)])
		return
	if player.days_in_red >= 7:
		_end_game(false, "Your creditors seized the fleet. Bankruptcy!")
		return
	if rival.days_in_red >= 7:
		_end_game(true, "%s went bankrupt! The spacelanes are yours." % charof(rival).name)
		return

	state_changed.emit()


func _simulate_day(co: Dictionary, opp: Dictionary) -> void:
	co.income_today = 0.0
	co.expenses_today = 0.0
	var c := charof(co)

	for route in co.routes:
		var ships := route_ships(co, route.id)
		if ships.is_empty():
			continue
		var fare := GameData.base_fare(route.a, route.b)
		var eff_fare: float = fare * c.fare_bonus
		var price_factor: float = clampf(pow(eff_fare / route.price, 1.4), 0.15, 2.0)
		var demand: float = GameData.route_demand(route.a, route.b) * price_factor * (0.75 + co.rep / 200.0)

		var rival_route := find_route(opp, route.a, route.b)
		if not rival_route.is_empty() and not route_ships(opp, rival_route.id).is_empty():
			var my_cap := route_capacity_per_day(co, route)
			var their_cap := route_capacity_per_day(opp, rival_route)
			demand *= my_cap / maxf(1.0, my_cap + their_cap)

		var capacity := route_capacity_per_day(co, route)
		var carried := minf(capacity, demand)
		var revenue: float = carried * route.price
		route.last_carried = int(roundf(carried))
		route.last_revenue = revenue
		co.cash += revenue
		co.income_today += revenue

		for s in ships:
			if s.condition <= 0.0:
				continue
			var d := GameData.dist_au(route.a, route.b)
			var trips: float = s.model.speed / (2.0 * d)
			var fuel_cost: float = trips * 2.0 * d * s.model.fuel_burn * fuel_price
			co.cash -= fuel_cost
			co.expenses_today += fuel_cost
			s.condition -= 0.6 + randf() * 0.8
			if s.condition < 25.0 and randf() < 0.06:
				s.condition = maxf(0.0, s.condition - 25.0)
				if not co.is_ai:
					post_news("WARNING: %s suffered an engine failure! Condition critical." % s.name, "bad")
			s.condition = maxf(0.0, s.condition)

	for s in co.ships:
		co.cash -= s.model.upkeep
		co.expenses_today += s.model.upkeep
		if not s.charter.is_empty():
			s.charter.days_left -= 1
			if s.charter.days_left <= 0:
				co.cash += s.charter.reward
				co.income_today += s.charter.reward
				if not co.is_ai:
					post_news("%s completed the charter to %s. Earned %s!" % [
						s.name, GameData.planet(s.charter.to).name, GameData.fmt(s.charter.reward)], "good")
				s.charter = {}

	if co.loan > 0.0:
		var interest: float = co.loan * GameData.LOAN_RATE
		co.cash -= interest
		co.expenses_today += interest

	var avg_cond := 50.0
	if not co.ships.is_empty():
		avg_cond = 0.0
		for s in co.ships:
			avg_cond += s.condition
		avg_cond /= co.ships.size()
	co.rep = clampf(co.rep + (avg_cond - 50.0) * 0.01, 0.0, 100.0)

	co.days_in_red = co.days_in_red + 1 if co.cash < GameData.BANKRUPT_LIMIT else 0


# ---------------------------------------------------------------- rival AI

func _ai_turn(co: Dictionary, opp: Dictionary) -> void:
	# buy a ship when flush
	var affordable: Array = GameData.SHIP_MODELS.filter(func(m): return m.price * 1.25 < co.cash)
	if not affordable.is_empty() and co.ships.size() < 8 and randf() < 0.5:
		var m: Dictionary = affordable[affordable.size() - 1]
		co.cash -= m.price
		co.ships.append(_make_ship(m))
		post_news("%s just bought a %s!" % [charof(co).name, m.name], "bad")

	# assign idle ships to the best demand pair
	for s in co.ships:
		if s.route_id != -1 or not s.charter.is_empty() or s.condition <= 5.0:
			continue
		var best := {}
		var best_score := -1.0
		for a in range(GameData.PLANETS.size()):
			for b in range(a + 1, GameData.PLANETS.size()):
				var existing := find_route(co, a, b)
				var contested := find_route(opp, a, b)
				var denom := 40.0
				if not existing.is_empty():
					denom = route_capacity_per_day(co, existing) + 40.0
				var score := GameData.route_demand(a, b) / denom
				if not contested.is_empty():
					score *= 0.55
				if score > best_score:
					best_score = score
					best = { "a": a, "b": b, "existing": existing }
		if not best.is_empty():
			var route: Dictionary = best.existing
			if route.is_empty():
				route = _make_route(co, best.a, best.b, roundf(GameData.base_fare(best.a, best.b) * 1.05))
				post_news("%s opened a route: %s <-> %s." % [
					charof(co).name, GameData.planet(best.a).name, GameData.planet(best.b).name], "bad")
			s.route_id = route.id

	# repairs
	for s in co.ships:
		if s.condition < 40.0 and co.cash > 120000.0:
			co.cash -= (100.0 - s.condition) * 800.0 * charof(co).repair_discount
			s.condition = 100.0

	# loans
	if co.cash < 40000.0 and co.loan < GameData.MAX_LOAN:
		var amt := minf(200000.0, GameData.MAX_LOAN - co.loan)
		co.loan += amt
		co.cash += amt
	elif co.cash > 600000.0 and co.loan > 0.0:
		var amt := minf(co.loan, co.cash - 400000.0)
		co.loan -= amt
		co.cash -= amt

	# occasional sabotage against the player
	if randf() < 0.015 and co.cash > 150000.0 and not opp.ships.is_empty():
		var target: Dictionary = opp.ships[randi() % opp.ships.size()]
		co.cash -= 25000.0
		if randf() < 0.5:
			target.condition = maxf(5.0, target.condition - 35.0)
			post_news("Saboteurs damaged %s! You suspect %s..." % [target.name, charof(co).name], "bad")
		else:
			co.cash -= 60000.0
			co.rep -= 5.0
			post_news("%s's saboteur was caught tampering with %s and fined!" % [charof(co).name, target.name], "good")

	if randf() < 0.02:
		post_news(charof(co).taunts[randi() % charof(co).taunts.size()])


# ---------------------------------------------------------------- contracts

func spawn_contract() -> void:
	var a := randi() % GameData.PLANETS.size()
	var b := randi() % GameData.PLANETS.size()
	if b == a:
		b = (b + 1) % GameData.PLANETS.size()
	var pax := 20 + randi() % 120
	var d := GameData.dist_au(a, b)
	var reward := roundf((pax * GameData.base_fare(a, b) * 2.2 + d * 3000.0) / 1000.0) * 1000.0
	var days := maxi(2, int(ceilf(d / 6.0)) + 1)
	contracts.append({ "id": _contract_uid, "from": a, "to": b, "pax": pax, "reward": reward, "days": days, "expires": 4 })
	_contract_uid += 1


func accept_contract(contract_id: int, ship_id: int) -> void:
	var con := {}
	for c in contracts:
		if c.id == contract_id:
			con = c
			break
	var ship := _player_ship(ship_id)
	if con.is_empty() or ship.is_empty() or not ship.charter.is_empty():
		return
	if ship.model.pax < con.pax:
		post_news("That ship is too small for %d passengers." % con.pax, "bad")
		return
	ship.charter = { "to": con.to, "reward": con.reward, "days_left": con.days }
	ship.route_id = -1
	contracts = contracts.filter(func(c): return c.id != contract_id)
	post_news("%s departs on charter: %d passengers to %s (%d days, %s)." % [
		ship.name, con.pax, GameData.planet(con.to).name, con.days, GameData.fmt(con.reward)])
	state_changed.emit()


# ---------------------------------------------------------------- player actions

func _player_ship(ship_id: int) -> Dictionary:
	for s in player.ships:
		if s.id == ship_id:
			return s
	return {}


func _make_ship(model: Dictionary) -> Dictionary:
	var ship := { "id": _ship_uid, "model": model, "name": next_ship_name(), "condition": 100.0, "route_id": -1, "charter": {} }
	_ship_uid += 1
	return ship


func _make_route(co: Dictionary, a: int, b: int, price: float) -> Dictionary:
	var r := { "id": _route_uid, "a": a, "b": b, "price": price, "last_carried": 0, "last_revenue": 0.0 }
	_route_uid += 1
	co.routes.append(r)
	return r


func buy_ship(model_id: String) -> void:
	var m := {}
	for x in GameData.SHIP_MODELS:
		if x.id == model_id:
			m = x
			break
	if m.is_empty() or player.cash < m.price:
		post_news("Not enough credits for that ship.", "bad")
		return
	player.cash -= m.price
	var ship := _make_ship(m)
	player.ships.append(ship)
	post_news("You bought a %s and christened it %s." % [m.name, ship.name], "good")
	state_changed.emit()


func sell_ship(ship_id: int) -> void:
	var s := _player_ship(ship_id)
	if s.is_empty() or not s.charter.is_empty():
		return
	var value := roundf(s.model.price * 0.55 * (s.condition / 100.0))
	player.cash += value
	player.ships.erase(s)
	post_news("Sold %s for %s." % [s.name, GameData.fmt(value)])
	state_changed.emit()


func repair_cost(s: Dictionary) -> float:
	return roundf((100.0 - s.condition) * 800.0 * charof(player).repair_discount)


func repair_ship(ship_id: int) -> void:
	var s := _player_ship(ship_id)
	if s.is_empty():
		return
	var cost := repair_cost(s)
	if player.cash < cost:
		post_news("Can't afford the repair.", "bad")
		return
	player.cash -= cost
	s.condition = 100.0
	post_news("%s repaired for %s." % [s.name, GameData.fmt(cost)])
	state_changed.emit()


func assign_ship(ship_id: int, route_id: int) -> void:
	var s := _player_ship(ship_id)
	if s.is_empty() or not s.charter.is_empty():
		return
	s.route_id = route_id
	state_changed.emit()


func open_route(a: int, b: int) -> void:
	if not find_route(player, a, b).is_empty():
		post_news("You already operate that route.", "bad")
		return
	var r := _make_route(player, a, b, GameData.base_fare(a, b))
	post_news("New route opened: %s <-> %s (base fare %s). Assign a ship!" % [
		GameData.planet(a).name, GameData.planet(b).name, GameData.fmt(r.price)], "good")
	state_changed.emit()


func close_route(route_id: int) -> void:
	player.routes = player.routes.filter(func(r): return r.id != route_id)
	for s in player.ships:
		if s.route_id == route_id:
			s.route_id = -1
	state_changed.emit()


func set_route_price(route_id: int, price: float) -> void:
	for r in player.routes:
		if r.id == route_id:
			r.price = maxf(1.0, price)
			return


func take_loan(amt: float) -> void:
	amt = minf(amt, GameData.MAX_LOAN - player.loan)
	if amt <= 0.0:
		post_news("The bank refuses to extend more credit.", "bad")
		return
	player.loan += amt
	player.cash += amt
	post_news("Borrowed %s. The Bank of Ceres thanks you for your continued interest payments." % GameData.fmt(amt))
	state_changed.emit()


func repay_loan(amt: float) -> void:
	amt = minf(minf(amt, player.loan), player.cash)
	if amt <= 0.0:
		return
	player.loan -= amt
	player.cash -= amt
	post_news("Repaid %s of your loan." % GameData.fmt(amt))
	state_changed.emit()


func sabotage() -> void:
	var cost := 30000.0
	if player.cash < cost:
		post_news("Sabotage isn't cheap. You need 30,000 cr.", "bad")
		return
	if rival.ships.is_empty():
		post_news("The rival has no ships to sabotage.", "bad")
		return
	player.cash -= cost
	var target: Dictionary = rival.ships[randi() % rival.ships.size()]
	if randf() < 0.55:
		target.condition = maxf(5.0, target.condition - 40.0)
		post_news("Your saboteur crippled %s's %s! Nobody saw a thing." % [charof(rival).name, target.name], "good")
	else:
		player.cash -= 80000.0
		player.rep = maxf(0.0, player.rep - 8.0)
		post_news("Your saboteur was caught red-handed! Fined %s and your reputation suffers." % GameData.fmt(80000.0), "bad")
	state_changed.emit()


func set_speed(idx: int) -> void:
	speed_idx = clampi(idx, 0, 3)
	state_changed.emit()


func _end_game(won: bool, text: String) -> void:
	running = false
	game_ended.emit(won, text + "\n\nYou survived %d days." % day)
