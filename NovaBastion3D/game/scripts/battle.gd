extends RefCounted
## Simulation des combats : génération des bases ennemies, IA des troupes et des défenses.

signal ended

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
	func center() -> Vector2:
		return Vector2(x + s / 2.0, y + s / 2.0)

class BU:
	var u: String
	var x: float
	var y: float
	var hp: float
	var mhp: float
	var lv: int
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
	var view = null

const N := D.N
var mode := "sector"
var lv := 1
var cl := 1
var bs: Array[BB] = []
var units: Array[BU] = []
var proj: Array = []
var occ := PackedInt32Array()
var dep := PackedByteArray()
var t_left := 180.0
var avail := {}
var used := {}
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
var fx = null            # nœud d'effets (main.gd fournit beam/boom/etc.)
var path_budget := 0
var deployed_any := false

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
	put.call("core", c0, c0, cl)
	var R := 4 + mini(3, level / 6)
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
	# mélange déterministe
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
	place.call("hub", 1, "out", place)
	place.call("hub", 1, "out", place)
	var loot_base: float = D.nice(1400 * pow(1.85, cl - 1)) * (.8 + r.next() * .5) if raid_cl else float(D.nice(450 * pow(1.3, level - 1)))
	return {"bs": out, "cl": cl, "dl": dl, "loot": {"cr": round(loot_base), "pl": round(loot_base * (.9 + r.next() * .2))}}

# ------------------------------------------------------------------ démarrage
func setup(p_mode: String, p_lv: int) -> void:
	mode = p_mode
	lv = p_lv
	var ccl := G.core_lvl()
	var seed := lv * 7919 + 101 if mode == "sector" else randi()
	var g := gen_base(lv if mode == "sector" else ccl * 3 - 1, seed, ccl if mode == "raid" else 0)
	cl = g.cl
	loot = g.loot
	for d in g.bs:
		var b := BB.new()
		b.id = d.id
		b.t = d.t
		b.x = d.x
		b.y = d.y
		b.l = d.l
		b.s = D.B[b.t].s
		b.hp = D.hp_of(b.t, b.l)
		b.mhp = b.hp
		b.cd = randf() * .8
		b.ang = randf() * TAU
		bs.append(b)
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
		for i in range(b.x, b.x + b.s):
			for j in range(b.y, b.y + b.s):
				occ[j * N + i] = b.id
		for i in range(b.x - 1, b.x + b.s + 1):
			for j in range(b.y - 1, b.y + b.s + 1):
				if i >= 0 and j >= 0 and i < N and j < N:
					dep[j * N + i] = 0
	for u in D.UORD:
		if int(G.S.army.get(u, 0)) > 0:
			avail[u] = int(G.S.army[u])
	sel = first_avail()
	has_strike = ccl >= 2
	strike = 1 if has_strike else 0
	total = bs.filter(func(b): return b.t != "wall").size()
	name = "Secteur %d · %s" % [lv, D.SECT[lv - 1]] if mode == "sector" else "Avant-poste pirate"

func first_avail() -> String:
	for u in D.UORD:
		if avail.get(u, 0) > 0:
			return u
	return "strike" if strike else ""

func wall_at(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= N or y >= N:
		return false
	var o := occ[y * N + x]
	return o >= 0 and bs[o].t == "wall" and not bs[o].dead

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
	"laser": 56, "cannon": 60, "missile": 60, "arc": 92, "wall": 34, "rock": 36}

func b_pos(b: BB, h := -1.0) -> Vector2:
	var c := b.center()
	return D.iso(c.x, c.y) - Vector2(0, HT[b.t] * 0.9 if h < 0 else h)

func pick_target(u: BU) -> BB:
	var pref: String = D.U[u.u].pref
	var best: BB = null
	var bd := 1e9
	for ps in 2:
		if best:
			break
		for b in bs:
			if b.dead:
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
	var rng: float = D.U[u.u].rng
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
	var cl := PackedByteArray()
	cl.resize(NN)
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
		if cl[k]:
			continue
		cl[k] = 1
		var x := k % N
		var y := k / N
		if fdist(x + .5, y + .5, tg) <= rng + .25:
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
				if cl[nk]:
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
	var st: float = D.U[u.u].spd * dt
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
	if b.dead:
		return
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
			Sfx.play("boom")
		else:
			fx.burst(p, Color("#7fe9ff"), 10)
			Sfx.play("die")
		if b.t == "core":
			core_dead = true
			fx.boom(p - Vector2(0, 80), 2.0)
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
		fx.burst(p, Color("#ffb04a") if u.air else Color("#46eaff"), 20 if u.air else 8)
		if u.air:
			fx.boom(p, 1.2 if u.u == "cruiser" else .6)
		Sfx.play("die")

func u_attack(u: BU, tg: BB, dt: float) -> void:
	var d: Dictionary = D.U[u.u]
	u.mv = false
	var c := tg.center()
	if absf(c.x - u.x) + absf(c.y - u.y) > .05:
		u.dir = Art.dir8(c.x - u.x, c.y - u.y)
	u.cd -= dt
	if u.cd > 0:
		return
	if u.u == "sapper":
		for b in bs:
			if not b.dead and fdist(u.x, u.y, b) <= 1.3:
				hit_b(b, D.u_dmg("sapper", u.lv) * (d.wallMul if b.t == "wall" else 1.0))
		u.hp = 0
		fx.boom(u_pos(u), .7)
		Sfx.play("boom")
		return
	u.cd = .9
	var dmg := D.u_dmg(u.u, u.lv) * .9
	if d.has("resMul") and (D.B[tg.t].cat == "res" or tg.t == "core"):
		dmg *= d.resMul
	var p1 := u_pos(u)
	var p2 := b_pos(tg)
	if d.has("splash"):
		fx.orb(p1, p2, 40, Color("#46eaff"), .3)
		proj.append({"k": "p", "tx": c.x, "ty": c.y, "t": 0.0, "life": .3, "dmg": dmg, "splash": d.splash, "team": 0})
		Sfx.play("cannon", -6)
	else:
		var col := Color("#7fffd4") if u.u == "titan" else Color("#46eaff")
		var w := 7.0 if u.u == "titan" else (5.0 if u.u == "fighter" else 3.5)
		fx.beam(p1, p2 + Vector2(randf_range(-20, 20), randf_range(-14, 14)), col, w, .09)
		hit_b(tg, dmg)
		Sfx.play("shot", -6)

func u_step(u: BU, dt: float) -> void:
	if u.hp <= 0:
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
	var dmg := D.dmg_of(b.t, b.l)
	var p0 := muzzle(b)
	var p1 := u_pos(u)
	match b.t:
		"laser":
			fx.beam(p0, p1, Color("#ff4a3a"), 6, .1)
			hit_u(u, dmg)
			Sfx.play("laser", -4)
		"cannon":
			fx.orb(p0, p1 + Vector2(0, 0 if u.air else 12), 60, Color("#7aa8ff"), .45)
			proj.append({"k": "c", "tx": u.x, "ty": u.y, "t": 0.0, "life": .45, "dmg": dmg, "splash": d.splash, "team": 1, "gnd": true})
			Sfx.play("cannon")
		"missile":
			b.rl = 1
			proj.append({"k": "m", "p": p0 - Vector2(0, 20), "u": u, "last": p1, "t": 0.0, "spd": 840.0,
				"dmg": dmg * (d.airMul if u.air else 1.0), "splash": d.splash})
			Sfx.play("missile")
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
			Sfx.play("zap")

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
			if not b.dead and fdist(p.tx, p.ty, b) <= p.splash:
				hit_b(b, p.dmg)
		fx.ring(gp - Vector2(0, 40), 8, 100, Color("#46eaff"), .3)

# ------------------------------------------------------------------ déploiement
func can_deploy_at(gx: float, gy: float) -> bool:
	var ix := int(floor(gx))
	var iy := int(floor(gy))
	return ix >= 0 and iy >= 0 and ix < N and iy < N and dep[iy * N + ix] == 1

func deploy(gx: float, gy: float) -> BU:
	if over:
		return null
	if sel == "strike":
		if not strike:
			return null
		strike = 0
		fx.strike_mark(D.iso(gx, gy), 2.4 * D.HW * 1.4, 1.1)
		pending = {"x": gx, "y": gy, "t": 1.1}
		sel = first_avail()
		Sfx.play("alarm")
		deployed_any = true
		return null
	var u := sel
	if u == "" or avail.get(u, 0) <= 0:
		return null
	if not can_deploy_at(gx, gy):
		zone = 1.5
		return null
	avail[u] -= 1
	used[u] = used.get(u, 0) + 1
	var lvl := G.ulv(u)
	var o := BU.new()
	o.u = u
	o.x = gx
	o.y = gy
	o.hp = D.u_hp(u, lvl)
	o.mhp = o.hp
	o.lv = lvl
	o.cd = randf() * .4
	o.ox = randf_range(-.25, .25)
	o.oy = randf_range(-.25, .25)
	o.ph = randf() * 10
	o.air = D.U[u].get("air", false)
	units.append(o)
	deployed_any = true
	fx.ring(D.iso(gx, gy), 4, 52, Color("#46eaff"), .35)
	Sfx.play("deploy")
	if avail[u] <= 0:
		sel = first_avail()
	return o

# ------------------------------------------------------------------ boucle
func step(dt: float) -> void:
	path_budget = 2
	if over:
		end_t -= dt
		if end_t <= 0 and not shown:
			shown = true
			ended.emit()
	else:
		t_left -= dt
	zone = maxf(0, zone - dt)
	for b in bs:
		if b.hit > 0:
			b.hit -= dt
		if not b.dead and D.B[b.t].cat == "def" and not over:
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
			var dmg := 500.0 + 400.0 * G.core_lvl()
			for b in bs:
				if not b.dead and fdist(x, y, b) <= 2.4:
					hit_b(b, dmg)
			fx.boom(D.iso(x, y), 2.2)
			fx.shake(18)
			Sfx.play("strike")
	for u in units:
		if u.hp <= 0 and u.view:
			u.view.queue_free()
			u.view = null
	units = units.filter(func(u): return u.hp > 0)
	if not over:
		var pct := float(des) / total
		var alive := units.size() > 0
		var left := false
		for u in avail:
			if avail[u] > 0:
				left = true
		if t_left <= 0 or pct >= 1 or (not alive and not left and not strike and pending == null and deployed_any):
			over = true
			end_t = 2.0 if pct >= 1 else 1.2

func stars() -> int:
	var p := float(des) / total
	return (1 if p >= .5 else 0) + (1 if core_dead else 0) + (1 if p >= 1 else 0)

## Applique le résultat à la partie et renvoie le résumé pour l'écran de fin.
func finish() -> Dictionary:
	var st := stars()
	var pct := int(floor(float(des) / total * 100))
	for u in used:
		G.S.army[u] = maxi(0, int(G.S.army.get(u, 0)) - used[u])
	var gcr := G.add_res("cr", floor(got.cr))
	var gpl := G.add_res("pl", floor(got.pl))
	var et := 0
	var tro := 0
	if mode == "sector":
		var prev := G.sec_stars(lv)
		if st > prev:
			et = (st - prev) * (3 + int(ceil(lv / 2.0)))
			G.S.sec[str(lv)] = st
	else:
		tro = st * 7 + 3 if st > 0 else -6
		G.S.tro = maxi(0, G.S.tro + tro)
	G.S.res.et += et
	G.S.st.des = int(G.S.st.get("des", 0)) + des
	var xp := 4 + st * 3 + (lv if mode == "sector" else cl * 3) / 3
	G.add_xp(xp)
	Sfx.play("win" if st > 0 else "lose")
	G.save_game()
	var n_used := 0
	for u in used:
		n_used += used[u]
	return {"stars": st, "pct": pct, "cr": gcr, "pl": gpl, "et": et, "tro": tro, "xp": xp, "used": n_used, "name": name}
