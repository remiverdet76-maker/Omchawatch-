extends RefCounted
## Simulation des combats : génération des bases, IA des troupes et des défenses, héros, sorts, pièges,
## défense de la colonie contre les pirates et rediffusions.
## La simulation est déterministe : une partie se rejoue à l'identique à partir de sa configuration
## (cfg) et de la liste horodatée des actions (events).

signal ended
signal spawned(u)

class BB:
	var id: int
	var t: String
	var x: int
	var y: int
	var l: int
	var s: int
	var hp: float
	var mhp: float
	var dead := false
	var cd := 0.0
	var ang := 0.0
	var tg = null
	var hit := 0.0
	var ld := {"cr": 0.0, "pl": 0.0}
	var rl := 0.0
	var view = null
	var trap := false
	var hidden := false
	var frz := 0.0
	var dmul := 1.0
	func center() -> Vector2:
		return Vector2(x + s / 2.0, y + s / 2.0)

class BU:
	var u: String
	var x: float
	var y: float
	var hp: float
	var mhp: float
	var lv: int
	var dmg := 0.0
	var spd := 1.0
	var cd := 0.0
	var ox := 0.0
	var oy := 0.0
	var tg = null
	var wt = null
	var path := PackedInt32Array()
	var has_path := false
	var pi := 0
	var rp := false
	var mv := false
	var dir := 7
	var ph := 0.0
	var air := false
	var pirate := false
	var stun := 0.0
	var haste := 0.0
	var view = null

## Effets muets (résolution instantanée d'une défense, tests).
class NullFx:
	var battle = null
	func beam(_a, _b, _c, _w, _l) -> void: pass
	func orb(_a, _b, _r, _c, _l) -> void: pass
	func ring(_p, _a, _b, _c, _l) -> void: pass
	func bolt(_p, _c, _l) -> void: pass
	func strike_mark(_p, _r, _d) -> void: pass
	func flash(_p, _r, _c, _l = .25) -> void: pass
	func burst(_p, _c, _n = 16, _s = 180.0) -> void: pass
	func puff(_p, _n = 6, _s = 20.0) -> void: pass
	func trail(_p) -> void: pass
	func boom(_p, _s = 1.0) -> void: pass
	func shake(_a) -> void: pass
	func text(_p, _s, _c) -> void: pass
	func zone(_p, _r, _c, _l) -> void: pass
	func light(_p, _r, _c, _l) -> void: pass

const N := D.N
const DT := 1.0 / 30.0
var cfg := {}
var mode := "sector"
var lv := 1
var cl := 1
var bs: Array[BB] = []
var units: Array[BU] = []
var proj: Array = []
var zones: Array = []
var occ := PackedInt32Array()
var dep := PackedByteArray()
var t_left := 180.0
var avail := {}
var used := {}
var spells := {}
var sp_used := {}
var sel := ""
var strike := 0
var has_strike := false
var des := 0
var total := 0
var core_dead := false
var got := {"cr": 0.0, "pl": 0.0}
var loot := {}
var over := false
var end_t := 0.0
var shown := false
var zone := 3.0
var pending = null
var name := ""
var fx = null
var path_budget := 0
var deployed_any := false
var rng: D.Rng
var tick := 0
var events: Array = []      # [tick, type, a, x, y]
var ev_i := 0
var watch := false          # le joueur regarde (défense ou rediffusion) : pas d'action possible
var replay := false
var defense := false        # les pirates attaquent la colonie du joueur
var quiet := false
var shield := 0.0
var shield_max := 0.0
var hero: BU = null
var hero_lv := 0
var power := 0              # 1 = pouvoir du héros disponible
var voiced := {}
var boss: BB = null

# ------------------------------------------------------------------ génération
static func gen_base(level: int, seed: int, raid_cl: int) -> Dictionary:
	var r := D.Rng.new(seed)
	var cl := raid_cl if raid_cl else mini(8, 1 + (level - 1) / 3)
	var dl := clampi(raid_cl - (1 if r.next() < .4 else 0), 1, 8) if raid_cl else clampi(1 + int(floor((level - 1) / 2.6)), 1, 8)
	var out := []
	var o := PackedInt32Array()
	o.resize(N * N)
	o.fill(-1)
	var clear := func(x: int, y: int, s: int, pad: int) -> bool:
		if x < 3 or y < 3 or x + s > N - 3 or y + s > N - 3:
			return false
		for i in range(x - pad, x + s + pad):
			for j in range(y - pad, y + s + pad):
				if i < 0 or j < 0 or i >= N or j >= N:
					continue
				if o[j * N + i] >= 0:
					return false
		return true
	var put := func(t: String, x: int, y: int, l: int) -> void:
		var b := {"id": out.size(), "t": t, "x": x, "y": y, "l": clampi(l, 1, D.B[t].max)}
		out.append(b)
		var s: int = D.B[t].s
		for i in range(x, x + s):
			for j in range(y, y + s):
				o[j * N + i] = b.id
	var jit := func(l: int) -> int:
		return clampi(l + (-1 if r.next() < .25 else 0), 1, 8)
	var c0 := N / 2 - 2
	var boss_lv := level % 6 == 0 and raid_cl == 0
	put.call("core", c0, c0, cl)
	var R := 4 + mini(3, level / 6) + (1 if boss_lv else 0)
	var lo := N / 2 - R
	var hi := N / 2 + R
	var in_ring := func(x: int, y: int, s: int) -> bool:
		return x + s > lo - 1 and x < hi + 1 and y + s > lo - 1 and y < hi + 1
	var place := func(t: String, l: int, zone: String, me: Callable) -> void:
		var s: int = D.B[t].s
		var best := Vector2i(-1, -1)
		var bsc := -1.0
		for k in 70:
			var x: int
			var y: int
			if zone == "in":
				x = lo + int(r.next() * (hi - lo - s + 1))
				y = lo + int(r.next() * (hi - lo - s + 1))
			else:
				x = 3 + int(r.next() * (N - 6 - s + 1))
				y = 3 + int(r.next() * (N - 6 - s + 1))
				if in_ring.call(x, y, s):
					continue
			if not clear.call(x, y, s, 1 if k < 45 else 0):
				continue
			var sc := r.next() * .3
			if D.B[t].cat == "def":
				var md := 99.0
				for ob in out:
					if D.B[ob.t].cat == "def":
						md = minf(md, Vector2(ob.x - x, ob.y - y).length())
				sc += minf(md, 8)
			if sc > bsc:
				bsc = sc
				best = Vector2i(x, y)
		if best.x < 0 and zone == "in":
			me.call(t, l, "out", me)
			return
		if best.x >= 0:
			put.call(t, best.x, best.y, jit.call(l))
	var L := func(t: String) -> int:
		return D.B[t].lim[mini(cl, 8) - 1]
	if boss_lv:
		place.call("boss", level / 6 * 2, "in", place)
	var n_def := {}
	if raid_cl:
		n_def = {"laser": L.call("laser"), "cannon": L.call("cannon"), "missile": L.call("missile"), "arc": L.call("arc")}
	else:
		n_def = {"laser": mini(5, 1 + level / 3), "cannon": mini(3, 1 + (level - 2) / 5) if level >= 2 else 0,
			"missile": mini(3, 1 + (level - 7) / 6) if level >= 7 else 0, "arc": mini(3, 1 + (level - 12) / 5) if level >= 12 else 0}
	var n_sto: int = L.call("silo") if raid_cl else 1 + level / 9
	for i in n_sto:
		place.call("silo", dl, "in", place)
		place.call("tank", dl, "in", place)
	var defs := []
	for t in ["laser", "cannon", "missile", "arc"]:
		for i in n_def[t]:
			defs.append(t)
	for i in range(defs.size() - 1, 0, -1):
		var j := int(r.next() * (i + 1))
		var tmp = defs[i]
		defs[i] = defs[j]
		defs[j] = tmp
	for t in defs:
		place.call(t, dl, "in", place)
	if level >= 2 or raid_cl >= 2:
		var gap := 0.05 if raid_cl else (0.22 if level < 6 else (0.08 if level < 12 else 0.0))
		var wl := clampi(int(ceil(dl * .9)), 1, 8)
		for i in range(lo - 1, hi + 1):
			for j in range(lo - 1, hi + 1):
				if not (i == lo - 1 or i == hi or j == lo - 1 or j == hi):
					continue
				if o[j * N + i] >= 0:
					continue
				if r.next() < gap:
					continue
				put.call("wall", i, j, wl)
	var n_col: int = L.call("mine") if raid_cl else 1 + level / 4
	for i in n_col:
		place.call("mine", dl, "out", place)
		place.call("reactor", dl, "out", place)
	place.call("yard", dl, "out", place)
	for i in (L.call("camp") if raid_cl else 1 + level / 8):
		place.call("camp", dl, "out", place)
	if level >= 8 or raid_cl >= 3:
		place.call("lab", dl, "out", place)
	if level >= 10 or raid_cl >= 3:
		place.call("forge", mini(4, dl / 2 + 1), "out", place)
	place.call("hub", 1, "out", place)
	place.call("hub", 1, "out", place)
	# pièges cachés, entre les défenses et autour du noyau
	var traps := []
	var tl := clampi(dl / 2 + 1, 1, 4)
	var eff := level if raid_cl == 0 else raid_cl * 3
	for i in mini(6, eff / 3):
		traps.append("trap_pmine")
	for i in mini(3, maxi(0, (eff - 5) / 4)):
		traps.append("trap_stasis")
	for i in mini(3, maxi(0, (eff - 8) / 4)):
		traps.append("trap_amine")
	for t in traps:
		for k in 40:
			var x := lo - 3 + int(r.next() * (hi - lo + 6))
			var y := lo - 3 + int(r.next() * (hi - lo + 6))
			if x >= 2 and y >= 2 and x < N - 2 and y < N - 2 and o[y * N + x] < 0:
				put.call(t, x, y, tl)
				break
	var loot_base: float = D.nice(1400 * pow(1.85, cl - 1)) * (.8 + r.next() * .5) if raid_cl else float(D.nice(450 * pow(1.3, level - 1)))
	if boss_lv:
		loot_base *= 2.0
	return {"bs": out, "cl": cl, "dl": dl, "loot": {"cr": round(loot_base), "pl": round(loot_base * (.9 + r.next() * .2))}}

# ------------------------------------------------------------------ démarrage
## cfg : mode (sector|raid|pvp|defense), lv, seed, base, army, ulv, hero, spells, strike, thrust, armor, optics,
## shield, cl, name, loot, events (rediffusion), replay.
func setup(p_cfg: Dictionary) -> void:
	cfg = p_cfg
	mode = cfg.mode
	lv = int(cfg.get("lv", 1))
	replay = cfg.get("replay", false)
	defense = mode == "defense"
	watch = replay or defense
	rng = D.Rng.new(int(cfg.seed) ^ 0x5bd1e995)
	if fx == null:
		fx = NullFx.new()
	var g := {}
	if mode == "sector" or mode == "raid":
		g = gen_base(lv if mode == "sector" else int(cfg.cl) * 3 - 1, int(cfg.seed), int(cfg.cl) if mode == "raid" else 0)
		cl = g.cl
		loot = g.loot
	else:
		var lst := []
		for d in cfg.base:
			lst.append(d)
		g = {"bs": lst}
		cl = int(cfg.get("cl", 1))
		loot = cfg.get("loot", {"cr": 0.0, "pl": 0.0}).duplicate()
	var hp_mul := 1.0 + 0.08 * int(cfg.get("armor", 0))
	var dmg_mul := 1.0 + 0.06 * int(cfg.get("optics", 0))
	var i := 0
	for d in g.bs:
		var t: String = d.t
		if not D.B.has(t) or t == "rock" or int(d.l) <= 0 or D.B[t].get("outpost", false):
			continue
		var b := BB.new()
		b.id = i
		i += 1
		b.t = t
		b.x = int(d.x)
		b.y = int(d.y)
		b.l = int(d.l)
		b.s = D.B[t].s
		b.trap = D.B[t].cat == "trap"
		b.hidden = b.trap and not defense
		b.hp = D.hp_of(t, b.l) * hp_mul
		b.mhp = b.hp
		b.dmul = dmg_mul
		b.cd = rng.next() * .8
		b.ang = rng.next() * TAU
		bs.append(b)
		if t == "boss":
			boss = b
	var share := func(f: float, r: String, t: String) -> void:
		var list := bs.filter(func(b): return b.t == t)
		for b in list:
			b.ld[r] += loot[r] * f / list.size()
	share.call(.2, "cr", "core")
	share.call(.2, "pl", "core")
	share.call(.2, "cr", "mine")
	share.call(.2, "pl", "reactor")
	share.call(.6, "cr", "silo")
	share.call(.6, "pl", "tank")
	occ.resize(N * N)
	occ.fill(-1)
	dep.resize(N * N)
	dep.fill(1)
	for b in bs:
		if b.trap:
			continue
		for x in range(b.x, b.x + b.s):
			for y in range(b.y, b.y + b.s):
				occ[y * N + x] = b.id
		for x in range(b.x - 1, b.x + b.s + 1):
			for y in range(b.y - 1, b.y + b.s + 1):
				if x >= 0 and y >= 0 and x < N and y < N:
					dep[y * N + x] = 0
	var army: Dictionary = cfg.get("army", {})
	for u in D.UORD:
		if int(army.get(u, 0)) > 0:
			avail[u] = int(army[u])
	var reinf: Dictionary = cfg.get("reinf", {})
	for u in reinf:
		if D.U.has(u) and int(reinf[u]) > 0:
			avail["r_" + u] = int(reinf[u])
	hero_lv = int(cfg.get("hero", 0))
	if hero_lv > 0:
		avail["hero"] = 1
	var sp: Dictionary = cfg.get("spells", {})
	for k in D.SORD:
		if int(sp.get(k, 0)) > 0:
			spells[k] = int(sp[k])
	has_strike = cfg.get("strike", false)
	strike = 1 if has_strike else 0
	shield = float(cfg.get("shield", 0))
	shield_max = shield
	total = bs.filter(func(b): return b.t != "wall" and not b.trap).size()
	t_left = 150.0 if defense else 180.0
	name = cfg.get("name", "")
	if name == "":
		match mode:
			"sector":
				name = "Secteur %d · %s" % [lv, D.SECT[lv - 1]] + (" — Vaisseau-mère" if boss else "")
			"defense":
				name = "Défense de la colonie"
			_:
				name = "Base adverse"
	events = cfg.get("events", []).duplicate(true)
	if defense and events.is_empty():
		_pirate_script()
	sel = first_avail()

func first_avail() -> String:
	for u in ["hero"] + D.UORD:
		if avail.get(u, 0) > 0:
			return u
	for u in D.UORD:
		if avail.get("r_" + u, 0) > 0:
			return "r_" + u
	for k in D.SORD:
		if spells.get(k, 0) > 0:
			return "s_" + k
	return "strike" if strike else ""

func wall_at(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= N or y >= N:
		return false
	var o := occ[y * N + x]
	return o >= 0 and bs[o].t == "wall" and not bs[o].dead

func _sfx(k: String, v := 0.0) -> void:
	if not quiet:
		Sfx.play(k, v)

func _voice(k: String) -> void:
	if quiet or voiced.has(k):
		return
	voiced[k] = true
	Sfx.voice(k)

# ------------------------------------------------------------------ IA des pirates (défense)
func _edge_point(side: int, f: float) -> Vector2:
	for depth in 8:
		var c := 0.6 + depth * 0.5
		var p: Vector2
		match side:
			0: p = Vector2(1 + f * (N - 2), c)
			1: p = Vector2(N - c, 1 + f * (N - 2))
			2: p = Vector2(1 + f * (N - 2), N - c)
			_: p = Vector2(c, 1 + f * (N - 2))
		if can_deploy_at(p.x, p.y):
			return p
	return Vector2(-1, -1)

func _pirate_script() -> void:
	var pool := ["marine", "looter"]
	if cl >= 2:
		pool.append("sapper")
	if cl >= 3:
		pool.append("titan")
	if cl >= 4:
		pool.append("fighter")
	if cl >= 6:
		pool.append("cruiser")
	var room := mini(110, 10 + 9 * cl)
	var comp := []
	var guard := 0
	while room > 0 and guard < 400:
		guard += 1
		var u: String = pool[int(rng.next() * pool.size())]
		if D.U[u].sp <= room:
			comp.append(u)
			room -= D.U[u].sp
	var order := {"titan": 0, "sapper": 1, "marine": 2, "looter": 3, "fighter": 4, "cruiser": 5}
	comp.sort_custom(func(a, b): return order[a] < order[b])
	var side_a := int(rng.next() * 4)
	var side_b := (side_a + 1 + int(rng.next() * 3)) % 4
	var t := 45
	var n := comp.size()
	for k in n:
		var u: String = comp[k]
		var air: bool = D.U[u].get("air", false)
		var side := side_a if k < n * 0.55 else side_b
		if air:
			side = int(rng.next() * 4)
		if k == int(n * 0.55):
			t += 150
		if air and t < 360:
			t = 360
		var p := _edge_point(side, 0.25 + rng.next() * 0.5)
		if p.x < 0:
			continue
		events.append([t, "u", "p_" + u, snappedf(p.x, 1.0 / 64), snappedf(p.y, 1.0 / 64)])
		t += 2 + int(rng.next() * 4)
	events.sort_custom(func(a, b): return a[0] < b[0])
	for u in comp:
		avail["p_" + u] = int(avail.get("p_" + u, 0)) + 1

# ------------------------------------------------------------------ outils
static func fdist(x: float, y: float, b: BB) -> float:
	var dx := maxf(maxf(b.x - x, 0.0), x - (b.x + b.s))
	var dy := maxf(maxf(b.y - y, 0.0), y - (b.y + b.s))
	return sqrt(dx * dx + dy * dy)

func u_pos(u: BU) -> Vector2:
	var h := 0.0
	if u.air:
		h = D.UHEIGHT[u.u]
	else:
		h = 50.0 if u.u == "titan" else 26.0
	return D.iso(u.x, u.y) - Vector2(0, h)

const HT := {"core": 150, "mine": 90, "reactor": 84, "silo": 84, "tank": 84, "hub": 52, "yard": 74, "camp": 40, "lab": 84,
	"laser": 56, "cannon": 60, "missile": 60, "arc": 92, "wall": 34, "rock": 36, "forge": 80, "boss": 190,
	"trap_pmine": 10, "trap_stasis": 10, "trap_amine": 30}

func b_pos(b: BB, h := -1.0) -> Vector2:
	var c := b.center()
	return D.iso(c.x, c.y) - Vector2(0, HT.get(b.t, 60) * 0.9 if h < 0 else h)

func pick_target(u: BU) -> BB:
	var pref: String = D.U[u.u].pref
	var best: BB = null
	var bd := 1e9
	for ps in 2:
		if best:
			break
		for b in bs:
			if b.dead or b.trap:
				continue
			var cat: String = D.B[b.t].cat
			if ps == 1:
				if b.t == "wall":
					continue
			else:
				var ok := false
				match pref:
					"def":
						ok = cat == "def"
					"res":
						ok = cat == "res" or b.t == "core"
					"wall":
						ok = b.t == "wall"
					_:
						ok = b.t != "wall"
				if not ok:
					continue
			var dd := fdist(u.x, u.y, b)
			if dd < bd:
				bd = dd
				best = b
	return best

# Tas binaire minimal pour l'A*.
var _hk := PackedFloat32Array()
var _hv := PackedInt32Array()

func _push(f: float, k: int) -> void:
	_hk.append(f)
	_hv.append(k)
	var i := _hk.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if _hk[p] <= _hk[i]:
			break
		var tk := _hk[p]; _hk[p] = _hk[i]; _hk[i] = tk
		var tv := _hv[p]; _hv[p] = _hv[i]; _hv[i] = tv
		i = p

func _pop() -> int:
	var top := _hv[0]
	var n := _hk.size() - 1
	_hk[0] = _hk[n]
	_hv[0] = _hv[n]
	_hk.resize(n)
	_hv.resize(n)
	var i := 0
	while true:
		var l := i * 2 + 1
		var rr := l + 1
		var m := i
		if l < n and _hk[l] < _hk[m]:
			m = l
		if rr < n and _hk[rr] < _hk[m]:
			m = rr
		if m == i:
			break
		var tk := _hk[m]; _hk[m] = _hk[i]; _hk[i] = tk
		var tv := _hv[m]; _hv[m] = _hv[i]; _hv[i] = tv
		i = m
	return top

func _blocked(k: int) -> bool:
	var o := occ[k]
	return o >= 0 and not bs[o].dead

func find_path(u: BU, tg: BB) -> bool:
	var rng_u: float = D.U[u.u].rng
	var NN := N * N
	var sx := clampi(int(floor(u.x)), 0, N - 1)
	var sy := clampi(int(floor(u.y)), 0, N - 1)
	var st := sy * N + sx
	var g := PackedFloat32Array()
	g.resize(NN)
	g.fill(1e9)
	var from := PackedInt32Array()
	from.resize(NN)
	from.fill(-1)
	var closed := PackedByteArray()
	closed.resize(NN)
	var tc := tg.center()
	_hk.clear()
	_hv.clear()
	g[st] = 0
	_push(0, st)
	var found := -1
	var it := 0
	while _hk.size() > 0 and it < 4000:
		it += 1
		var k := _pop()
		if closed[k]:
			continue
		closed[k] = 1
		var x := k % N
		var y := k / N
		if fdist(x + .5, y + .5, tg) <= rng_u + .25:
			found = k
			break
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var nx: int = x + dx
				var ny: int = y + dy
				if nx < 0 or ny < 0 or nx >= N or ny >= N:
					continue
				var nk := ny * N + nx
				if closed[nk]:
					continue
				var c := 1.414 if dx != 0 and dy != 0 else 1.0
				if dx != 0 and dy != 0 and (_blocked(y * N + nx) or _blocked(ny * N + x)):
					continue
				var o := occ[nk]
				if o >= 0 and not bs[o].dead:
					var ob := bs[o]
					if ob.t == "wall":
						c += 3 + ob.hp / 90.0
					elif ob != tg:
						continue
				var ng := g[k] + c
				if ng < g[nk]:
					g[nk] = ng
					from[nk] = k
					_push(ng + Vector2(nx + .5 - tc.x, ny + .5 - tc.y).length() * .9, nk)
	if found < 0:
		u.has_path = false
		return false
	var p := PackedInt32Array()
	var k2 := found
	while k2 != st and k2 >= 0:
		p.append(k2)
		k2 = from[k2]
	p.reverse()
	u.path = p
	u.has_path = true
	return true

func move_to(u: BU, tx: float, ty: float, dt: float) -> bool:
	var dx := tx - u.x
	var dy := ty - u.y
	var dd := sqrt(dx * dx + dy * dy)
	var st: float = D.U[u.u].spd * u.spd * (1.8 if u.haste > 0 else 1.0) * dt
	u.mv = true
	if dd > 0.001:
		u.dir = Art.dir8(dx, dy)
	if dd <= st:
		u.x = tx
		u.y = ty
		return true
	u.x += dx / dd * st
	u.y += dy / dd * st
	return false

# ------------------------------------------------------------------ dégâts
func hit_b(b: BB, dmg: float) -> void:
	if b.dead or b.trap:
		return
	if shield > 0:
		var a := minf(shield, dmg * .6)
		shield -= a
		dmg -= a
		if rng.next() < .2:
			fx.ring(b_pos(b), 20, 60 + b.s * 20, Color("#7fe9ff"), .3)
	var prev := b.hp
	b.hp -= dmg
	b.hit = .12
	var f := minf(prev, dmg) / b.mhp
	got.cr += b.ld.cr * f
	got.pl += b.ld.pl * f
	if b.hp <= 0:
		b.hp = 0
		b.dead = true
		for i in range(b.x, b.x + b.s):
			for j in range(b.y, b.y + b.s):
				occ[j * N + i] = -1
		var p := b_pos(b, 20)
		if b.t != "wall":
			des += 1
			fx.boom(p, b.s / 2.2)
			fx.light(p, 160 + b.s * 60, Color("#ffb04a"), .6)
			_sfx("boom")
		else:
			fx.burst(p, Color("#7fe9ff"), 10)
			_sfx("die")
		if b.t == "core":
			core_dead = true
			fx.boom(p - Vector2(0, 80), 2.0)
		if b.t == "boss":
			fx.boom(p - Vector2(0, 120), 2.6)
			fx.shake(22)
		for u in units:
			if u.air:
				continue
			if b.t == "wall" or u.tg == b or u.wt == b:
				u.rp = true

func hit_u(u: BU, dmg: float) -> void:
	if u.hp <= 0:
		return
	u.hp -= dmg
	if u.hp <= 0:
		u.hp = 0
		var p := u_pos(u)
		fx.burst(p, Color("#ffb04a") if u.air else (Color("#ff7a2a") if u.pirate else Color("#46eaff")), 20 if u.air else 8)
		if u.air:
			fx.boom(p, 1.2 if u.u == "cruiser" else .6)
		_sfx("die")

func u_attack(u: BU, tg: BB, dt: float) -> void:
	var d: Dictionary = D.U[u.u]
	u.mv = false
	var c := tg.center()
	if absf(c.x - u.x) + absf(c.y - u.y) > .05:
		u.dir = Art.dir8(c.x - u.x, c.y - u.y)
	u.cd -= dt
	if u.cd > 0:
		return
	var hm := 1.4 if u.haste > 0 else 1.0
	if u.u == "sapper":
		for b in bs:
			if not b.dead and not b.trap and fdist(u.x, u.y, b) <= 1.3:
				hit_b(b, u.dmg * hm * (d.wallMul if b.t == "wall" else 1.0))
		u.hp = 0
		fx.boom(u_pos(u), .7)
		_sfx("boom")
		return
	u.cd = .9
	var dmg := u.dmg * .9 * hm
	if d.has("resMul") and (D.B[tg.t].cat == "res" or tg.t == "core"):
		dmg *= d.resMul
	var p1 := u_pos(u)
	var p2 := b_pos(tg)
	var col := Color("#ff7a2a") if u.pirate else Color("#46eaff")
	if d.has("splash"):
		fx.orb(p1, p2, 40, col, .3)
		proj.append({"k": "p", "tx": c.x, "ty": c.y, "t": 0.0, "life": .3, "dmg": dmg, "splash": d.splash, "team": 0})
		_sfx("cannon", -6)
	else:
		if u.u == "titan":
			col = Color("#ffb07a") if u.pirate else Color("#7fffd4")
		elif u.u == "hero":
			col = Color("#ffd25a")
		var w := 7.0 if u.u == "titan" or u.u == "hero" else (5.0 if u.u == "fighter" else 3.5)
		fx.beam(p1, p2 + Vector2(randf_range(-20, 20), randf_range(-14, 14)), col, w, .09)
		hit_b(tg, dmg)
		_sfx("shot", -6)

func u_step(u: BU, dt: float) -> void:
	if u.hp <= 0:
		return
	if u.haste > 0:
		u.haste -= dt
	if u.stun > 0:
		u.stun -= dt
		u.mv = false
		return
	var d: Dictionary = D.U[u.u]
	u.mv = false
	if u.wt != null and u.wt.dead:
		u.wt = null
	if u.tg == null or u.tg.dead:
		u.tg = pick_target(u)
		u.has_path = false
		u.wt = null
		if u.tg == null:
			return
	var tg: BB = u.wt if u.wt != null else u.tg
	if fdist(u.x, u.y, tg) <= d.rng:
		u_attack(u, tg, dt)
		return
	u.wt = null
	var c: Vector2 = u.tg.center()
	if u.air:
		move_to(u, c.x + u.ox, c.y + u.oy, dt)
		return
	if (not u.has_path or u.rp) and path_budget > 0:
		path_budget -= 1
		u.rp = false
		u.pi = 0
		find_path(u, u.tg)
	if not u.has_path or u.pi >= u.path.size():
		move_to(u, c.x, c.y, dt)
		return
	var k := u.path[u.pi]
	var o := occ[k]
	if o >= 0:
		var ob := bs[o]
		if not ob.dead and ob.t == "wall" and ob != u.tg:
			u.wt = ob
			if fdist(u.x, u.y, ob) <= maxf(d.rng, .95):
				u_attack(u, ob, dt)
				return
	if move_to(u, (k % N) + .5 + u.ox, (k / N) + .5 + u.oy, dt):
		u.pi += 1

func in_range(b: BB, u: BU) -> bool:
	var d: Dictionary = D.B[b.t]
	if u.hp <= 0:
		return false
	if u.air and not d.get("air", false):
		return false
	if not u.air and not d.get("gnd", false):
		return false
	var c := b.center()
	var dd := Vector2(u.x - c.x, u.y - c.y).length()
	return dd <= d.rng and dd >= d.get("min", 0.0)

func muzzle(b: BB) -> Vector2:
	var d: Dictionary = D.B[b.t]
	var c := b.center()
	var base := D.iso(c.x, c.y) - Vector2(0, d.h * D.HZ)
	if b.t == "laser" or b.t == "cannon":
		var L := 0.75 if b.t == "laser" else 1.2
		base += D.iso(cos(b.ang) * L, sin(b.ang) * L)
	return base

func d_step(b: BB, dt: float) -> void:
	var d: Dictionary = D.B[b.t]
	if b.frz > 0:
		b.frz -= dt
		return
	b.cd -= dt
	if b.rl > 0:
		b.rl -= dt / d.rate
	if b.tg != null and not in_range(b, b.tg):
		b.tg = null
	var c := b.center()
	if b.tg == null:
		var bd := 1e9
		for u in units:
			if not in_range(b, u):
				continue
			var dd := Vector2(u.x - c.x, u.y - c.y).length()
			if dd < bd:
				bd = dd
				b.tg = u
	if b.tg == null:
		b.ang += dt * .3
		return
	var u: BU = b.tg
	var ta := atan2(u.y - c.y, u.x - c.x)
	var da := fposmod(ta - b.ang + PI, TAU) - PI
	b.ang += clampf(da, -dt * 6, dt * 6)
	if b.cd > 0:
		return
	b.cd = d.rate
	var dmg := D.dmg_of(b.t, b.l) * b.dmul
	var p0 := muzzle(b)
	var p1 := u_pos(u)
	match b.t:
		"laser":
			fx.beam(p0, p1, Color("#ff4a3a") if not defense else Color("#46eaff"), 6, .1)
			hit_u(u, dmg)
			_sfx("laser", -4)
		"cannon":
			fx.orb(p0, p1 + Vector2(0, 0 if u.air else 12), 60, Color("#7aa8ff"), .45)
			proj.append({"k": "c", "tx": u.x, "ty": u.y, "t": 0.0, "life": .45, "dmg": dmg, "splash": d.splash, "team": 1, "gnd": true})
			_sfx("cannon")
		"missile":
			b.rl = 1
			proj.append({"k": "m", "p": p0 - Vector2(0, 20), "u": u, "last": p1, "t": 0.0, "spd": 840.0,
				"dmg": dmg * (d.airMul if u.air else 1.0), "splash": d.splash})
			_sfx("missile")
		"arc":
			var pts := PackedVector2Array([p0])
			var hit := {}
			var cur: BU = u
			var dm := dmg
			for i in d.chain:
				if cur == null:
					break
				hit[cur] = true
				pts.append(u_pos(cur))
				hit_u(cur, dm)
				dm *= .75
				var nb: BU = null
				var nd := 2.2
				for o in units:
					if o.hp <= 0 or hit.has(o):
						continue
					var dd := Vector2(o.x - cur.x, o.y - cur.y).length()
					if dd < nd:
						nd = dd
						nb = o
				cur = nb
			fx.bolt(pts, Color("#ffb04a"), .18)
			fx.light(p0, 140, Color("#ffb04a"), .2)
			_sfx("zap")
		"boss":
			# salve : jusqu'à `volley` cibles différentes
			var tgs: Array[BU] = [u]
			for o in units:
				if tgs.size() >= d.volley:
					break
				if o != u and in_range(b, o):
					tgs.append(o)
			for k in tgs.size():
				var o: BU = tgs[k]
				var a := p0 + Vector2((k - 1) * 46, 10)
				fx.orb(a, u_pos(o), 90, Color("#ff5a7a"), .5)
				proj.append({"k": "c", "tx": o.x, "ty": o.y, "t": 0.0, "life": .5, "dmg": dmg, "splash": d.splash, "team": 1, "gnd": false})
			fx.light(p0, 220, Color("#ff5a7a"), .3)
			_sfx("cannon")

func trap_step(b: BB) -> void:
	var d: Dictionary = D.B[b.t]
	if b.frz > 0:
		b.frz -= DT
		return
	var c := b.center()
	var hit: BU = null
	for u in units:
		if u.hp <= 0:
			continue
		if u.air != d.get("air", false):
			continue
		if Vector2(u.x - c.x, u.y - c.y).length() <= d.trig:
			hit = u
			break
	if hit == null:
		return
	b.dead = true
	b.hidden = false
	var p := D.iso(c.x, c.y)
	var lvm := pow(1.3, b.l - 1)
	match b.t:
		"trap_pmine":
			for u in units:
				if not u.air and Vector2(u.x - c.x, u.y - c.y).length() <= d.splash:
					hit_u(u, d.dmg * lvm)
			fx.boom(p - Vector2(0, 20), 1.0)
			fx.light(p, 260, Color("#ff7a3a"), .5)
			_sfx("boom")
		"trap_stasis":
			for u in units:
				if not u.air and Vector2(u.x - c.x, u.y - c.y).length() <= d.splash:
					u.stun = d.stun + 0.5 * (b.l - 1)
			fx.ring(p, 10, d.splash * D.HW * 1.4, Color("#8fd8ff"), .6)
			fx.zone(p, d.splash, Color("#8fd8ff"), d.stun)
			fx.light(p, 220, Color("#8fd8ff"), 1.0)
			_sfx("zap")
		"trap_amine":
			hit_u(hit, d.dmg * lvm)
			fx.boom(u_pos(hit), .8)
			fx.light(u_pos(hit), 200, Color("#ffb04a"), .4)
			_sfx("missile")

func proj_step(p: Dictionary, dt: float) -> void:
	p.t += dt
	if p.k == "m":
		var u: BU = p.u
		var tp: Vector2 = u_pos(u) if u.hp > 0 else p.last
		p.last = tp
		var dv: Vector2 = tp - p.p
		var st: float = p.spd * dt
		fx.trail(p.p)
		p.a = dv.angle()
		if dv.length() <= st:
			p.dead = true
			for o in units:
				if o.hp > 0 and Vector2(o.x - u.x, o.y - u.y).length() <= p.splash:
					hit_u(o, p.dmg)
			fx.boom(tp, .45)
			return
		p.p += dv.normalized() * st
		return
	if p.t < p.life:
		return
	p.dead = true
	var gp := D.iso(p.tx, p.ty)
	if p.team == 1:
		for u in units:
			if u.hp <= 0 or (p.get("gnd", false) and u.air):
				continue
			if Vector2(u.x - p.tx, u.y - p.ty).length() <= p.splash:
				hit_u(u, p.dmg)
		fx.ring(gp, 8, p.splash * D.HW * 1.4, Color("#7aa8ff"), .3)
		fx.burst(gp, Color("#9ac0ff"), 8)
	else:
		for b in bs:
			if not b.dead and not b.trap and fdist(p.tx, p.ty, b) <= p.splash:
				hit_b(b, p.dmg)
		fx.ring(gp - Vector2(0, 40), 8, 100, Color("#46eaff"), .3)

# ------------------------------------------------------------------ actions
func can_deploy_at(gx: float, gy: float) -> bool:
	var ix := int(floor(gx))
	var iy := int(floor(gy))
	return ix >= 0 and iy >= 0 and ix < N and iy < N and dep[iy * N + ix] == 1

## Action du joueur (enregistrée pour la rediffusion). Renvoie true si elle a eu lieu.
func act(gx: float, gy: float) -> bool:
	if over or watch:
		return false
	var x := snappedf(gx, 1.0 / 64)
	var y := snappedf(gy, 1.0 / 64)
	var ev := []
	if sel == "strike":
		if not strike:
			return false
		ev = [tick, "k", "", x, y]
	elif sel.begins_with("s_"):
		var k := sel.substr(2)
		if spells.get(k, 0) <= 0:
			return false
		ev = [tick, "s", k, x, y]
	else:
		if sel == "" or avail.get(sel, 0) <= 0:
			return false
		if not can_deploy_at(x, y):
			zone = 1.5
			return false
		ev = [tick, "u", sel, x, y]
	events.append(ev)
	_apply(ev)
	if sel != "" and sel != "strike" and not sel.begins_with("s_") and avail.get(sel, 0) <= 0:
		sel = first_avail()
	elif sel.begins_with("s_") and spells.get(sel.substr(2), 0) <= 0:
		sel = first_avail()
	elif sel == "strike" and not strike:
		sel = first_avail()
	return true

func use_power() -> bool:
	if over or watch or power != 1 or hero == null or hero.hp <= 0:
		return false
	var ev := [tick, "p", "", 0.0, 0.0]
	events.append(ev)
	_apply(ev)
	return true

func _apply(ev: Array) -> void:
	var k: String = ev[1]
	var a: String = ev[2]
	var x: float = ev[3]
	var y: float = ev[4]
	deployed_any = true
	match k:
		"k":
			strike = 0
			fx.strike_mark(D.iso(x, y), 2.4 * D.HW * 1.4, 1.1)
			pending = {"x": x, "y": y, "t": 1.1}
			_sfx("alarm")
		"s":
			spells[a] = int(spells.get(a, 0)) - 1
			sp_used[a] = int(sp_used.get(a, 0)) + 1
			var sd: Dictionary = D.SPELLS[a]
			zones.append({"k": a, "x": x, "y": y, "r": sd.r, "t": sd.dur})
			fx.zone(D.iso(x, y), sd.r, sd.col, sd.dur)
			fx.light(D.iso(x, y), sd.r * D.HW * 1.6, sd.col, sd.dur)
			fx.ring(D.iso(x, y), 10, sd.r * D.HW * 1.4, sd.col, .5)
			_sfx("strike", -8)
			if a == "freeze":
				for b in bs:
					if not b.dead and fdist(x, y, b) <= sd.r and (D.B[b.t].cat == "def" or b.trap):
						b.frz = sd.dur
		"p":
			power = 2
			var l := hero_lv
			var dmg := 350.0 * pow(1.15, l - 1)
			for b in bs:
				if not b.dead and not b.trap and fdist(hero.x, hero.y, b) <= 3.2:
					hit_b(b, dmg)
			for u in units:
				if u.hp > 0 and not u.pirate and Vector2(u.x - hero.x, u.y - hero.y).length() <= 4.5:
					u.hp = minf(u.mhp, u.hp + u.mhp * .4)
			var hp := D.iso(hero.x, hero.y)
			fx.ring(hp, 20, 3.2 * D.HW * 1.4, Color("#ffd25a"), .7)
			fx.ring(hp, 10, 4.5 * D.HW * 1.4, Color("#3fe89a"), .9)
			fx.light(hp, 420, Color("#ffd25a"), .8)
			fx.shake(10)
			_sfx("strike")
			_voice("v_hero_power")
		"u":
			avail[a] = int(avail.get(a, 0)) - 1
			used[a] = int(used.get(a, 0)) + 1
			_spawn(a, x, y)

func _spawn(key: String, gx: float, gy: float) -> BU:
	var u := key
	var pir := false
	var lvl := 1
	if key.begins_with("r_"):
		u = key.substr(2)
		lvl = int(cfg.get("ulv", {}).get(u, 1))
	elif key.begins_with("p_"):
		u = key.substr(2)
		pir = true
		lvl = clampi(cl / 2, 1, 6)
	elif key != "hero":
		lvl = int(cfg.get("ulv", {}).get(u, 1))
	var o := BU.new()
	o.u = u
	o.x = gx
	o.y = gy
	o.pirate = pir
	if u == "hero":
		o.lv = hero_lv
		o.hp = D.HERO.hp * pow(1.12, hero_lv - 1)
		o.dmg = D.HERO.dps * pow(1.12, hero_lv - 1)
		hero = o
		power = 1
	else:
		o.lv = lvl
		o.hp = D.u_hp(u, lvl)
		o.dmg = D.u_dmg(u, lvl)
	if not pir:
		o.spd = 1.0 + 0.08 * int(cfg.get("thrust", 0))
	o.mhp = o.hp
	o.cd = rng.next() * .4
	o.ox = (rng.next() - .5) * .5
	o.oy = (rng.next() - .5) * .5
	o.ph = rng.next() * 10
	o.air = D.U[u].get("air", false)
	units.append(o)
	fx.ring(D.iso(gx, gy), 4, 52, Color("#ff7a2a") if pir else Color("#46eaff"), .35)
	_sfx("deploy")
	_voice("v_" + u)
	spawned.emit(o)
	return o

# ------------------------------------------------------------------ boucle
func step(dt := DT) -> void:
	while ev_i < events.size() and int(events[ev_i][0]) <= tick:
		if watch:
			_apply(events[ev_i])
		ev_i += 1
	tick += 1
	path_budget = 2
	if over:
		end_t -= dt
		if end_t <= 0 and not shown:
			shown = true
			ended.emit()
	else:
		t_left -= dt
	zone = maxf(0, zone - dt)
	for z in zones:
		z.t -= dt
		if z.k == "heal" or z.k == "haste":
			for u in units:
				if u.hp <= 0 or u.pirate:
					continue
				if Vector2(u.x - z.x, u.y - z.y).length() <= z.r:
					if z.k == "heal":
						u.hp = minf(u.mhp, u.hp + maxf(40.0, u.mhp * .12) * dt)
					else:
						u.haste = .3
	zones = zones.filter(func(z): return z.t > 0)
	for b in bs:
		if b.hit > 0:
			b.hit -= dt
		if b.dead or over:
			continue
		if b.trap:
			trap_step(b)
		elif D.B[b.t].has("rate"):
			d_step(b, dt)
	for u in units:
		u_step(u, dt)
	for p in proj:
		proj_step(p, dt)
	proj = proj.filter(func(p): return not p.get("dead", false))
	if pending != null:
		pending.t -= dt
		if pending.t <= 0:
			var x: float = pending.x
			var y: float = pending.y
			pending = null
			var dmg := 500.0 + 400.0 * int(cfg.get("strike_cl", cl))
			for b in bs:
				if not b.dead and not b.trap and fdist(x, y, b) <= 2.4:
					hit_b(b, dmg)
			fx.boom(D.iso(x, y), 2.2)
			fx.light(D.iso(x, y), 420, Color("#ffd28a"), .8)
			fx.shake(18)
			_sfx("strike")
	for u in units:
		if u.hp <= 0 and u.view:
			u.view.queue_free()
			u.view = null
	units = units.filter(func(u): return u.hp > 0)
	if not over:
		var pct := float(des) / maxi(1, total)
		var alive := units.size() > 0
		var left := false
		for u in avail:
			if avail[u] > 0:
				left = true
		if watch and ev_i < events.size():
			left = true
		if t_left <= 0 or pct >= 1 or (not alive and not left and not strike and pending == null and deployed_any):
			over = true
			end_t = 2.0 if pct >= 1 else 1.2

func stars() -> int:
	var p := float(des) / maxi(1, total)
	return (1 if p >= .5 else 0) + (1 if core_dead else 0) + (1 if p >= 1 else 0)

func pct() -> int:
	return int(floor(float(des) / maxi(1, total) * 100))

## Résout la bataille d'un coup (sans affichage) : utilisé pour les défenses hors écran.
func resolve() -> void:
	quiet = true
	var guard := 0
	while not shown and guard < 20000:
		step(DT)
		guard += 1

## Applique le résultat à la partie et renvoie le résumé pour l'écran de fin.
func finish() -> Dictionary:
	var st := stars()
	var pc := pct()
	var res := {"stars": st, "pct": pc, "cr": 0, "pl": 0, "et": 0, "tro": 0, "xp": 0, "used": 0, "name": name,
		"mode": mode, "replay": replay}
	if replay:
		return res
	if defense:
		return G.apply_defense(self)
	return G.apply_attack(self)

## Configuration + actions, pour rejouer ce combat.
func log_entry() -> Dictionary:
	var c := cfg.duplicate(true)
	c.erase("replay")
	c.events = events.duplicate(true)
	return c
