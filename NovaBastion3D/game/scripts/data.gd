extends Node
## Données statiques et formules de Nova Bastion (autoload « D »).

const N := 28
const HW := 64.0          # demi-largeur d'une case à l'écran (px monde)
const HH := 32.0          # demi-hauteur d'une case
const HZ := 78.4          # px par unité de hauteur (projection des rendus)

const B := {
	"core": {"n": "Noyau de commande", "s": 4, "max": 8, "cat": "core", "hp": 2000, "res": "cr",
		"costs": [0, 1000, 4000, 12000, 30000, 70000, 150000, 320000],
		"times": [0, 30, 120, 300, 600, 1200, 2400, 3600], "lim": [1, 1, 1, 1, 1, 1, 1, 1],
		"d": "Le cœur de la colonie. Son niveau débloque de nouveaux bâtiments et de nouveaux paliers d'amélioration."},
	"mine": {"n": "Extracteur de cristal", "s": 3, "max": 8, "cat": "res", "hp": 520, "res": "pl", "base": 150, "g": 2.1,
		"lim": [1, 2, 3, 3, 4, 4, 5, 5], "prod": "cr", "d": "Fore le cœur des astéroïdes pour en extraire du cristal."},
	"reactor": {"n": "Réacteur à plasma", "s": 3, "max": 8, "cat": "res", "hp": 520, "res": "cr", "base": 150, "g": 2.1,
		"lim": [1, 2, 3, 3, 4, 4, 5, 5], "prod": "pl", "d": "Condense le vent stellaire en plasma."},
	"silo": {"n": "Silo de cristal", "s": 3, "max": 8, "cat": "res", "hp": 900, "res": "pl", "base": 300, "g": 2.2,
		"lim": [1, 1, 2, 2, 3, 3, 4, 4], "store": "cr", "d": "Stocke le cristal raffiné. Augmente votre capacité de cristal."},
	"tank": {"n": "Réservoir de plasma", "s": 3, "max": 8, "cat": "res", "hp": 900, "res": "cr", "base": 300, "g": 2.2,
		"lim": [1, 1, 2, 2, 3, 3, 4, 4], "store": "pl", "d": "Stocke le plasma sous confinement magnétique."},
	"hub": {"n": "Nid de drones", "s": 2, "max": 1, "cat": "other", "hp": 420, "res": "cr",
		"lim": [2, 2, 3, 3, 4, 4, 5, 5], "hubCost": [0, 0, 2500, 10000, 40000, 90000],
		"d": "Abrite un drone bâtisseur. Chaque drone permet un chantier simultané."},
	"yard": {"n": "Chantier orbital", "s": 3, "max": 5, "cat": "army", "hp": 750, "res": "pl", "base": 250, "g": 2.8,
		"lim": [1, 1, 1, 1, 1, 1, 1, 1], "d": "Assemble vos troupes. Chaque niveau débloque une nouvelle unité."},
	"camp": {"n": "Base de déploiement", "s": 3, "max": 6, "cat": "army", "hp": 650, "res": "pl", "base": 250, "g": 2.4,
		"lim": [1, 1, 2, 2, 3, 3, 4, 4], "d": "Héberge votre armée. Chaque niveau augmente la capacité."},
	"lab": {"n": "Laboratoire xéno", "s": 3, "max": 5, "cat": "army", "hp": 750, "res": "pl", "base": 5000, "g": 2.5,
		"lim": [0, 0, 1, 1, 1, 1, 1, 1], "d": "Recherche des améliorations pour vos unités."},
	"laser": {"n": "Tourelle laser", "s": 2, "max": 8, "cat": "def", "hp": 450, "res": "cr", "base": 250, "g": 2.2,
		"lim": [1, 2, 2, 3, 3, 4, 4, 5], "dmg": 8.0, "rate": 0.45, "rng": 7.0, "air": true, "gnd": true, "h": 0.9,
		"d": "Tir rapide. Touche les cibles au sol et les vaisseaux."},
	"cannon": {"n": "Canon ionique", "s": 3, "max": 8, "cat": "def", "hp": 700, "res": "cr", "base": 800, "g": 2.15,
		"lim": [0, 1, 1, 2, 2, 3, 3, 3], "dmg": 70.0, "rate": 1.5, "rng": 6.5, "splash": 1.1, "gnd": true, "h": 1.1,
		"d": "Projectiles à dégâts de zone. Cibles au sol uniquement."},
	"missile": {"n": "Batterie de missiles", "s": 3, "max": 7, "cat": "def", "hp": 650, "res": "cr", "base": 3000, "g": 2.1,
		"lim": [0, 0, 1, 1, 2, 2, 3, 3], "dmg": 120.0, "rate": 2.8, "rng": 10.0, "min": 3.0, "splash": 1.3, "air": true,
		"gnd": true, "airMul": 1.7, "h": 1.5, "d": "Très longue portée, redoutable contre les vaisseaux. Angle mort rapproché."},
	"arc": {"n": "Pylône à arc", "s": 2, "max": 6, "cat": "def", "hp": 520, "res": "cr", "base": 8000, "g": 2.0,
		"lim": [0, 0, 0, 1, 1, 2, 2, 3], "dmg": 55.0, "rate": 1.3, "rng": 5.5, "chain": 4, "air": true, "gnd": true, "h": 2.3,
		"d": "Décharge électrique qui rebondit sur plusieurs ennemis."},
	"wall": {"n": "Mur d'énergie", "s": 1, "max": 8, "cat": "wall", "hp": 380, "res": "cr", "base": 50, "g": 2.3, "t0": 0,
		"lim": [10, 25, 40, 60, 80, 100, 125, 150], "d": "Barrière qui bloque les troupes au sol."},
	"rock": {"n": "Astéroïde", "s": 2, "cat": "rock", "hp": 1, "max": 1, "lim": [0, 0, 0, 0, 0, 0, 0, 0],
		"d": "Un bloc de roche truffé d'éther. Retirez-le pour récupérer des gemmes."},
}
const SHOP_ORDER := ["mine", "reactor", "silo", "tank", "laser", "cannon", "missile", "arc", "wall", "yard", "camp", "lab", "hub"]

const U := {
	"marine": {"n": "Fantassin", "sp": 1, "hp": 110.0, "dps": 16.0, "rng": 2.2, "spd": 1.8, "pref": "any", "cost": 25, "t": 3, "yard": 1,
		"d": "Soldat polyvalent armé d'un fusil à impulsions."},
	"looter": {"n": "Pilleur", "sp": 1, "hp": 70.0, "dps": 13.0, "rng": 0.9, "spd": 2.8, "pref": "res", "resMul": 2.0, "cost": 45, "t": 4, "yard": 2,
		"d": "Rapide. Cible les ressources et leur inflige le double de dégâts."},
	"sapper": {"n": "Saboteur", "sp": 2, "hp": 50.0, "blast": 40.0, "wallMul": 14.0, "rng": 0.7, "spd": 2.4, "pref": "wall", "cost": 90, "t": 6, "yard": 2,
		"d": "Drone kamikaze qui pulvérise les murs d'énergie."},
	"titan": {"n": "Titan", "sp": 5, "hp": 1000.0, "dps": 30.0, "rng": 1.1, "spd": 1.05, "pref": "def", "cost": 280, "t": 15, "yard": 3,
		"d": "Exosquelette blindé qui fonce sur les défenses."},
	"fighter": {"n": "Chasseur", "sp": 4, "hp": 240.0, "dps": 36.0, "rng": 3.0, "spd": 2.6, "air": true, "pref": "any", "cost": 380, "t": 12, "yard": 4,
		"d": "Vaisseau rapide qui survole les murs."},
	"cruiser": {"n": "Croiseur", "sp": 14, "hp": 2800.0, "dps": 90.0, "splash": 1.3, "rng": 3.6, "spd": 0.85, "air": true, "pref": "def", "cost": 1700, "t": 40, "yard": 5,
		"d": "Forteresse volante aux canons à plasma. Cible les défenses."},
}
const UORD := ["marine", "looter", "sapper", "titan", "fighter", "cruiser"]
const UFRAMES := {"marine": 4, "looter": 1, "sapper": 1, "titan": 4, "fighter": 1, "cruiser": 1}
const UHEIGHT := {"marine": 0.0, "looter": 0.0, "sapper": 0.0, "titan": 0.0, "fighter": 112.0, "cruiser": 184.0}

const SECT := ["Kryos", "Vesperia", "Nadir-7", "Halcyon", "Obsidia", "Tarn", "Zéphyrine", "Mordax", "Ilyon", "Cendrelune",
	"Aurore", "Xyl", "Bastion Rouge", "Nébula Prime", "Orphée", "Sidéra", "Korvax", "Lumen", "Thalass", "Vortex",
	"Écho-9", "Calyx", "Ombrelune", "Trône du Néant"]

const RES_NAME := {"cr": "cristal", "pl": "plasma", "et": "éther"}
const RES_COL := {"cr": Color("#ff5fd2"), "pl": Color("#3fe4ff"), "et": Color("#62f0a4")}

# ------------------------------------------------------------------ formules
static func nice(v: float) -> int:
	if v < 100:
		return int(round(v / 5.0) * 5)
	var p := pow(10.0, floor(log(v) / log(10.0)) - 1)
	return int(round(v / p) * p)

static func up_cost(t: String, l: int) -> int:
	var d: Dictionary = B[t]
	if d.has("costs"):
		return d.costs[l - 1]
	return nice(d.base * pow(d.g, l - 1))

static func b_time(t: String, l: int) -> int:
	var d: Dictionary = B[t]
	if d.has("times"):
		return d.times[l - 1]
	if d.has("t0") or t == "hub":
		return 0
	return mini(10800, int(round(10 * pow(2.15, l - 1))))

static func hp_of(t: String, l: int) -> float:
	return round(B[t].hp * pow(1.28, maxi(1, l) - 1))

static func dmg_of(t: String, l: int) -> float:
	return B[t].dmg * pow(1.26, maxi(1, l) - 1)

static func prod_rate(l: int) -> float:
	return 1000.0 * pow(1.42, l - 1)

static func prod_cap(l: int) -> float:
	return prod_rate(l) * 0.5

static func store_cap(l: int) -> float:
	return 1500.0 * pow(1.9, l - 1)

static func core_cap(l: int) -> float:
	return 1500.0 * pow(1.8, l - 1)

static func camp_cap(l: int) -> int:
	return 20 + 10 * (l - 1)

static func u_hp(u: String, l: int) -> float:
	return U[u].hp * pow(1.2, l - 1)

static func u_dmg(u: String, l: int) -> float:
	return (U[u].get("dps", U[u].get("blast", 0.0))) * pow(1.2, l - 1)

static func res_cost(u: String, l: int) -> int:
	return nice(U[u].cost * 40 * pow(2.2, l - 1))

static func res_time(l: int) -> int:
	return int(round(45 * pow(2.1, l - 1)))

static func xp_need(l: int) -> int:
	return 40 + l * 30

static func speed_cost(s: float) -> int:
	return maxi(1, int(ceil(s / 60.0)))

static func tier_of(l: int) -> int:
	return clampi((maxi(l, 1) - 1) / 2, 0, 3)

static func iso(x: float, y: float) -> Vector2:
	return Vector2((x - y) * HW, (x + y) * HH)

static func to_grid(p: Vector2) -> Vector2:
	return Vector2((p.y / HH + p.x / HW) * 0.5, (p.y / HH - p.x / HW) * 0.5)

static func fmt(n: float) -> String:
	var v := int(floor(n))
	if v >= 1000000:
		var s := String.num(v / 1e6, 0 if v >= 10000000 else 1)
		return s.replace(".", ",") + "M"
	if v >= 100000:
		return str(v / 1000) + "k"
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0 and s[i - 1] != "-":
			out = " " + out
	return out

static func fmt_t(sec: float) -> String:
	var s := maxi(0, int(ceil(sec)))
	if s < 60:
		return "%ds" % s
	var m := s / 60
	if m < 60:
		return "%dm" % m + (" %ds" % (s % 60) if s % 60 else "")
	var h := m / 60
	return "%dh" % h + (" %dm" % (m % 60) if m % 60 else "")

## PRNG déterministe (mulberry32) pour générer les bases ennemies.
class Rng:
	var a: int
	func _init(seed: int) -> void:
		a = seed & 0xFFFFFFFF
	func next() -> float:
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t := a
		t = _imul(t ^ (t >> 15), t | 1)
		t = (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0
	static func _imul(x: int, y: int) -> int:
		return (x * y) & 0xFFFFFFFF
