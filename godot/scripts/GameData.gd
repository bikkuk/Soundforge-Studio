class_name GameData
## Static game data and pure helper functions for Spaceforge Tycoon.

const START_CASH := 500000.0
const WIN_WORTH := 5000000.0
const MAX_LOAN := 600000.0
const LOAN_RATE := 0.001            # daily interest on loans
const BANKRUPT_LIMIT := -50000.0
const TICK_SECONDS := [0.0, 2.2, 1.1, 0.45]  # seconds per game day at each speed

const CHARACTERS := {
	"mashtor": {
		"id": "mashtor",
		"name": "Mashtor N",
		"line": "Mashtor Nebula Lines",
		"color": "ff8c42",
		"initials": "MN",
		"repair_discount": 0.75,
		"fare_bonus": 1.0,
		"desc": "A brilliant, oil-stained engineer who clawed up from the scrapyards of Mars. Nobody keeps a fleet flying on fumes and duct tape like Mashtor.",
		"perk": "Perk: repairs & maintenance cost 25% less",
		"taunts": [
			"Mashtor N grins: 'I've fixed toasters scarier than your fleet.'",
			"Mashtor N: 'Duct tape and dreams beat old money every time.'",
			"Mashtor N wipes oil off a wrench and smiles at you meaningfully.",
		],
	},
	"lordy": {
		"id": "lordy",
		"name": "Lord Y",
		"line": "Y Celestial Voyages",
		"color": "a06bff",
		"initials": "LY",
		"repair_discount": 1.0,
		"fare_bonus": 1.15,
		"desc": "A mysterious aristocrat of old Lunar money. His name opens doors - and his lawyers close them behind him. Passengers pay a premium to fly in style.",
		"perk": "Perk: passengers accept 15% higher ticket prices",
		"taunts": [
			"Lord Y sniffs: 'How quaint. A competitor.'",
			"Lord Y: 'My lawyers send their regards.'",
			"Lord Y raises a glass of Europan champagne in your direction.",
		],
	},
}

const PLANETS := [
	{ "id": 0, "name": "Terra Nova",     "x": 0.15, "y": 0.55, "pop": 10, "color": "4fa3ff", "r": 16.0 },
	{ "id": 1, "name": "Luna Port",      "x": 0.24, "y": 0.38, "pop": 6,  "color": "c9ccd4", "r": 9.0 },
	{ "id": 2, "name": "Mars Prime",     "x": 0.42, "y": 0.62, "pop": 8,  "color": "ff6b4a", "r": 12.0 },
	{ "id": 3, "name": "Ceres Yard",     "x": 0.52, "y": 0.30, "pop": 4,  "color": "a8956b", "r": 8.0 },
	{ "id": 4, "name": "Europa Station", "x": 0.66, "y": 0.70, "pop": 5,  "color": "8fd4d9", "r": 10.0 },
	{ "id": 5, "name": "Titan Hub",      "x": 0.78, "y": 0.42, "pop": 7,  "color": "e8b34b", "r": 12.0 },
	{ "id": 6, "name": "Vega Outpost",   "x": 0.90, "y": 0.66, "pop": 3,  "color": "7dff9e", "r": 8.0 },
	{ "id": 7, "name": "Nyx Anchorage",  "x": 0.88, "y": 0.18, "pop": 5,  "color": "b07dff", "r": 9.0 },
]

const SHIP_MODELS := [
	{ "id": "comet",     "name": "Comet Runner",   "pax": 40,  "speed": 10.0, "fuel_burn": 6.0,  "price": 180000.0,  "upkeep": 1500.0, "desc": "Cheap, cheerful, slightly flammable." },
	{ "id": "ferry",     "name": "Star Ferry",     "pax": 80,  "speed": 8.0,  "fuel_burn": 10.0, "price": 340000.0,  "upkeep": 2600.0, "desc": "The workhorse of the inner worlds." },
	{ "id": "clipper",   "name": "Void Clipper",   "pax": 60,  "speed": 16.0, "fuel_burn": 12.0, "price": 520000.0,  "upkeep": 3400.0, "desc": "Fast. Very fast. Ask about the warranty." },
	{ "id": "cruiser",   "name": "Nebula Cruiser", "pax": 140, "speed": 9.0,  "fuel_burn": 16.0, "price": 780000.0,  "upkeep": 5200.0, "desc": "Luxury liner with a real swimming pool." },
	{ "id": "leviathan", "name": "Leviathan X",    "pax": 240, "speed": 11.0, "fuel_burn": 24.0, "price": 1400000.0, "upkeep": 9000.0, "desc": "A small city with engines." },
]

const SHIP_NAMES := [
	"Stardust", "Iron Comet", "Rustbucket II", "Aurora", "Black Swan", "Pale Horizon",
	"Gilded Falcon", "Nova Whisper", "Old Reliable", "Second Mortgage", "Wanderer",
	"Empress of Nyx", "Bold Venture", "Last Chance", "Solar Sailor", "Moonshadow",
]


static func planet(id: int) -> Dictionary:
	return PLANETS[id]


static func dist_au(a: int, b: int) -> float:
	var pa: Dictionary = PLANETS[a]
	var pb: Dictionary = PLANETS[b]
	var dx: float = (pa.x - pb.x) * 20.0
	var dy: float = (pa.y - pb.y) * 12.0
	return maxf(1.0, sqrt(dx * dx + dy * dy))


static func base_fare(a: int, b: int) -> float:
	return roundf(40.0 + 22.0 * dist_au(a, b))


static func route_demand(a: int, b: int) -> float:
	return 14.0 * sqrt(float(PLANETS[a].pop) * float(PLANETS[b].pop))


static func fmt(n: float) -> String:
	var i := int(roundf(n))
	var neg := i < 0
	var s := str(absi(i))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if neg else "") + out + " cr"
