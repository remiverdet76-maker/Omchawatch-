extends Node
## État de la partie, économie et sauvegarde (autoload « G »).

signal changed                      # ressources / bâtiments modifiés -> rafraîchir l'interface
signal toast(text: String, kind: String)
signal building_done(b: Dictionary)
signal floating(pos: Vector2, text: String, col: Color)

const SAVE_PATH := "user://nova_bastion.json"
var S: Dictionary = {}
var scene := "home"

func _ready() -> void:
	if not load_game():
		new_game()
	econ()

func now() -> float:
	return Time.get_unix_time_from_system()

# ------------------------------------------------------------------ partie
func new_game() -> void:
	S = {"v": 3, "res": {"cr": 1200.0, "pl": 1200.0, "et": 300.0}, "xp": 0, "lvl": 1, "tro": 0, "b": [], "nid": 1,
		"army": {"marine": 20}, "q": [], "qs": now(), "lab": {}, "rs": null, "sec": {}, "mc": [], "st": {},
		"snd": true, "mus": true, "inf": true, "last": now()}
	_extra_defaults(S)
	_add("core", 12, 12)
	_add("hub", 8, 13)
	_add("hub", 18, 13)
	_add("mine", 8, 8, 1, 320)
	_add("reactor", 17, 8, 1, 280)
	_add("silo", 11, 17)
	_add("tank", 15, 17)
	_add("laser", 12, 9)
	_add("yard", 20, 17)
	_add("camp", 19, 21)
	var r := D.Rng.new(42)
	var k := 0
	var tries := 0
	while k < 9 and tries < 400:
		tries += 1
		var x := 2 + int(r.next() * (D.N - 5))
		var y := 2 + int(r.next() * (D.N - 5))
		if can_place(x, y, 2, -1, 1):
			_add("rock", x, y)
			k += 1

func _add(t: String, x: int, y: int, l := 1, store := 0.0) -> Dictionary:
	var b := {"id": S.nid, "t": t, "x": x, "y": y, "l": l, "busy": null, "store": store}
	S.nid += 1
	S.b.append(b)
	return b

func save_game() -> void:
	S.last = now()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(S))

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY or not d.has("b"):
		return false
	S = d
	_migrate()
	return true

## Champs ajoutés par la version 3 (héros, sorts, avant-poste, ligues, défenses, alliance…).
func _extra_defaults(d: Dictionary) -> void:
	var t := now()
	var ex := {"name": "Commandant", "pid": _rand_id(10), "hero": {"l": 1, "end": 0.0}, "sp": {}, "spq": [], "sps": t,
		"tech": {}, "at": "home", "alt": [], "out": false, "season": {"start": t, "best": 0, "n": 1},
		"daily": {}, "weekly": {}, "login": {"d": -1, "streak": 0}, "logs": [], "raid_t": t + 1800.0, "newlog": 0,
		"tut": 0, "voice": true, "orient": "auto", "reinf": {}, "ally": {}, "seen": {}, "redeemed": [], "lastgift": 0.0}
	for k in ex:
		if not d.has(k):
			d[k] = ex[k]

func _rand_id(n: int) -> String:
	var abc := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for i in n:
		out += abc[randi() % abc.length()]
	return out

func _migrate() -> void:
	var defaults := {"res": {"cr": 0.0, "pl": 0.0, "et": 0.0}, "xp": 0, "lvl": 1, "tro": 0, "b": [], "nid": 1, "army": {},
		"q": [], "qs": now(), "lab": {}, "rs": null, "sec": {}, "mc": [], "st": {}, "snd": true, "mus": true, "inf": true, "last": now()}
	for k in defaults:
		if not S.has(k):
			S[k] = defaults[k]
	if int(S.get("v", 2)) < 3:
		S.tut = -1
		S.v = 3
	_extra_defaults(S)
	S.b = _clean_list(S.b)
	S.alt = _clean_list(S.alt)
	S.hero.l = int(S.hero.l)
	S.tro = int(S.tro)
	for k in S.sp:
		S.sp[k] = int(S.sp[k])
	for k in S.tech:
		S.tech[k] = int(S.tech[k])
	for k in S.reinf:
		S.reinf[k] = int(S.reinf[k])
	S.spq = S.spq.filter(func(k): return D.SPELLS.has(k))
	S.tut = int(S.tut)
	S.nid = int(S.nid)
	S.lvl = int(S.lvl)
	S.xp = int(S.xp)
	S.tro = int(S.tro)
	for u in S.army:
		S.army[u] = int(S.army[u])
	for u in S.lab:
		S.lab[u] = int(S.lab[u])
	var mc := []
	for i in S.mc:
		mc.append(int(i))
	S.mc = mc
	S.q = S.q.filter(func(u): return D.U.has(u))
	if S.rs != null:
		S.rs.l = int(S.rs.l)

func _clean_list(lst: Array) -> Array:
	var keep := []
	for b in lst:
		if typeof(b) != TYPE_DICTIONARY or not D.B.has(b.get("t", "")):
			continue
		for k in ["id", "x", "y", "l"]:
			b[k] = int(b[k])
		if b.get("store") == null:
			b.store = 0.0
		if b.get("busy") != null:
			b.busy.to = int(b.busy.to)
		keep.append(b)
	return keep

func reset_game() -> void:
	var inf: bool = S.get("inf", true)
	var nm: String = S.get("name", "Commandant")
	new_game()
	S.inf = inf
	S.name = nm
	save_game()
	changed.emit()

# ------------------------------------------------------------------ requêtes
func home_b() -> Array:
	return S.b if S.at == "home" else S.alt

func out_b() -> Array:
	return S.alt if S.at == "home" else S.b

func all_b() -> Array:
	return S.b + S.alt

func at_outpost() -> bool:
	return S.at == "out"

## Types de bâtiments constructibles sur la colonie affichée.
func allowed(t: String) -> bool:
	if at_outpost():
		return t in D.OUTPOST_TYPES
	return not D.B[t].get("outpost", false) and t != "boss"

func core_b() -> Dictionary:
	for b in home_b():
		if b.t == "core":
			return b
	return {}

func core_lvl() -> int:
	var c := core_b()
	return maxi(1, c.l) if c else 1

func lim(t: String, cl := -1) -> int:
	if cl < 0:
		cl = core_lvl()
	return D.B[t].lim[mini(cl, 8) - 1]

func count(t: String) -> int:
	var n := 0
	for b in S.b:
		if b.t == t:
			n += 1
	return n

func build_cost(t: String) -> int:
	if t == "hub":
		var hc: Array = D.B.hub.hubCost
		var c := count("hub")
		return hc[c] if c < hc.size() else 150000
	return D.up_cost(t, 1)

func cap_lvl(t: String) -> int:
	return D.B.core.max if t == "core" else mini(D.B[t].max, core_lvl() + 1)

func cap_of(r: String) -> int:
	if r == "et":
		return 1000000000
	var c := D.core_cap(core_lvl())
	for b in all_b():
		if b.l > 0 and D.B[b.t].get("store") == r:
			c += D.store_cap(b.l)
	return int(floor(c))

func army_cap() -> int:
	var c := 0
	for b in all_b():
		if b.t == "camp" and b.l > 0:
			c += D.camp_cap(b.l)
		elif b.t == "naval" and b.l > 0:
			c += 5 * b.l
	return c

func army_used() -> int:
	var n := 0
	for u in S.army:
		if D.U.has(u):
			n += D.U[u].sp * int(S.army[u])
	return n

func queued() -> int:
	var n := 0
	for u in S.q:
		n += D.U[u].sp
	return n

func yard_lvl() -> int:
	for b in home_b():
		if b.t == "yard":
			return b.l
	return 0

func lab_b() -> Dictionary:
	for b in home_b():
		if b.t == "lab" and b.l > 0:
			return b
	return {}

func u_max() -> int:
	var l := lab_b()
	return mini(6, l.l + 1) if l else 1

func ulv(u: String) -> int:
	return int(S.lab.get(u, 1))

func hubs() -> int:
	var n := 0
	for b in home_b():
		if b.t == "hub":
			n += 1
	return n

func busy_n() -> int:
	var n := 0
	for b in all_b():
		if b.busy != null:
			n += 1
	return n

func by_id(id: int) -> Dictionary:
	for b in S.b:
		if b.id == id:
			return b
	return {}

func raid_cost() -> int:
	return 40 * core_lvl() * core_lvl()

func infinite() -> bool:
	return S.get("inf", true)

func ether() -> float:
	return S.res.et

# ------------------------------------------------------------------ grille
func occ_grid(ex: int) -> PackedInt32Array:
	var o := PackedInt32Array()
	o.resize(D.N * D.N)
	o.fill(-1)
	for b in S.b:
		if b.id == ex:
			continue
		var s: int = D.B[b.t].s
		for i in range(b.x, b.x + s):
			for j in range(b.y, b.y + s):
				if i >= 0 and j >= 0 and i < D.N and j < D.N:
					o[j * D.N + i] = b.id
	return o

func can_place(x: int, y: int, s: int, ex: int, pad := 0) -> bool:
	if x < 0 or y < 0 or x + s > D.N or y + s > D.N:
		return false
	var o := occ_grid(ex)
	for i in range(x - pad, x + s + pad):
		for j in range(y - pad, y + s + pad):
			if i < 0 or j < 0 or i >= D.N or j >= D.N:
				continue
			if o[j * D.N + i] >= 0:
				return false
	return true

func find_spot(s: int, cx: float, cy: float) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 1e9
	var o := occ_grid(-1)
	for x in range(0, D.N - s + 1):
		for y in range(0, D.N - s + 1):
			var d := pow(x + s / 2.0 - cx, 2) + pow(y + s / 2.0 - cy, 2)
			if d >= bd:
				continue
			var ok := true
			for i in range(x, x + s):
				for j in range(y, y + s):
					if o[j * D.N + i] >= 0:
						ok = false
						break
				if not ok:
					break
			if ok:
				bd = d
				best = Vector2i(x, y)
	return best

# ------------------------------------------------------------------ économie
func add_xp(n: int) -> void:
	S.xp += n
	var up := false
	while S.xp >= D.xp_need(S.lvl):
		S.xp -= D.xp_need(S.lvl)
		S.lvl += 1
		S.res.et += 10
		up = true
	if up:
		toast.emit("Niveau de commandant %d ! +10 éther" % S.lvl, "good")
		Sfx.play("gem")

func add_res(r: String, n: float) -> float:
	var cap := cap_of(r)
	var before: float = S.res[r]
	S.res[r] = maxf(before, minf(cap, before + n))
	return S.res[r] - before

func econ() -> void:
	var t := now()
	var dt: float = t - float(S.last)
	if not (dt > 0):
		dt = 0
	S.last = t
	var ext := 1.0 + 0.12 * tech("extract")
	for b in all_b():
		if b.busy != null and t >= float(b.busy.end):
			var to := int(b.busy.to)
			b.l = to
			b.busy = null
			add_xp(maxi(2, int(round(sqrt(D.b_time(b.t, to)) * 1.5))))
			if scene == "home":
				toast.emit("%s — niveau %d terminé" % [D.B[b.t].n, to], "good")
				Sfx.play("done")
				if b.t == "core" and to >= D.OUTPOST_CORE and not S.out:
					unlock_outpost()
			building_done.emit(b)
			changed.emit()
		var d: Dictionary = D.B[b.t]
		if d.has("prod") and b.l > 0 and b.busy == null:
			b.store = minf(D.prod_cap(b.l) * ext, float(b.store) + D.prod_rate(b.l) * ext / 3600.0 * dt)
	while S.q.size() > 0:
		var u: String = S.q[0]
		var tt: float = utime(u)
		if float(S.qs) + tt > t:
			break
		if army_used() + D.U[u].sp > army_cap():
			S.qs = t
			break
		S.army[u] = int(S.army.get(u, 0)) + 1
		S.q.remove_at(0)
		S.qs = float(S.qs) + tt
		S.st.trained = int(S.st.get("trained", 0)) + 1
		changed.emit()
	if S.q.is_empty():
		S.qs = t
	if S.rs != null and t >= float(S.rs.end):
		var nm := ""
		if S.rs.has("tk"):
			S.tech[S.rs.tk] = int(S.rs.l)
			nm = D.TECH[S.rs.tk].n
		else:
			S.lab[S.rs.u] = int(S.rs.l)
			nm = D.U[S.rs.u].n
		if scene == "home":
			toast.emit("Recherche terminée : %s niveau %d" % [nm, S.rs.l], "good")
			Sfx.play("done")
		S.rs = null
		changed.emit()
	# sorts
	while S.spq.size() > 0:
		var k: String = S.spq[0]
		if float(S.sps) + D.SPELLS[k].t > t:
			break
		if spells_n() >= spell_cap():
			S.sps = t
			break
		S.sp[k] = int(S.sp.get(k, 0)) + 1
		S.spq.remove_at(0)
		S.sps = float(S.sps) + D.SPELLS[k].t
		changed.emit()
	if S.spq.is_empty():
		S.sps = t
	# héros
	if float(S.hero.end) > 0 and t >= float(S.hero.end):
		S.hero.l = int(S.hero.l) + 1
		S.hero.end = 0.0
		if scene == "home":
			toast.emit("%s passe au niveau %d !" % [D.HERO.n, S.hero.l], "good")
			Sfx.play("done")
		changed.emit()
	_season_check()
	_periodic_check()

func can_afford(r: String, n: float) -> bool:
	if r == "et" and infinite():
		return true
	return S.res[r] >= n

func spend(r: String, n: float) -> void:
	if r == "et" and infinite():
		return
	S.res[r] -= n

func why(b: Dictionary) -> String:
	var d: Dictionary = D.B[b.t]
	if b.busy != null:
		return "Déjà en chantier"
	if b.l >= d.max:
		return "Niveau maximum atteint"
	if b.l >= cap_lvl(b.t):
		return "Améliorez d'abord le Noyau (niveau %d max)" % b.l
	if D.b_time(b.t, b.l + 1) > 0 and busy_n() >= hubs():
		return "Aucun drone libre — attendez ou construisez un nid de drones"
	var c := D.up_cost(b.t, b.l + 1)
	if not can_afford(d.res, c):
		return "Pas assez de %s" % D.RES_NAME[d.res]
	if c > cap_of(d.res):
		return "Capacité de stockage insuffisante"
	return ""

func upgrade(b: Dictionary) -> bool:
	var w := why(b)
	if w != "":
		toast.emit(w, "bad")
		Sfx.play("no")
		return false
	var d: Dictionary = D.B[b.t]
	var c := D.up_cost(b.t, b.l + 1)
	var tm := D.b_time(b.t, b.l + 1)
	spend(d.res, c)
	if tm <= 0:
		b.l += 1
		add_xp(1)
	else:
		b.busy = {"end": now() + tm, "to": b.l + 1, "dur": tm}
	Sfx.play("build")
	S.st.up = int(S.st.get("up", 0)) + 1
	save_game()
	changed.emit()
	return true

func speed_up(b: Dictionary) -> void:
	if b.busy == null:
		return
	var c := D.speed_cost(float(b.busy.end) - now())
	if not can_afford("et", c):
		toast.emit("Pas assez d'éther", "bad")
		Sfx.play("no")
		return
	spend("et", c)
	b.busy.end = now()
	econ()
	Sfx.play("gem")
	save_game()

func collect(b: Dictionary) -> float:
	var d: Dictionary = D.B[b.t]
	if not d.has("prod") or b.store < 1:
		return 0
	var got := add_res(d.prod, b.store)
	if got < 1:
		toast.emit("Stockage de %s plein" % D.RES_NAME[d.prod], "bad")
		Sfx.play("no")
		return 0
	b.store -= got
	S.st.collect = int(S.st.get("collect", 0)) + 1
	var s: int = d.s
	floating.emit(D.iso(b.x + s / 2.0, b.y + s / 2.0) - Vector2(0, 150), "+" + D.fmt(got), D.RES_COL[d.prod])
	Sfx.play("coin")
	changed.emit()
	return got

func collect_all() -> void:
	for b in S.b:
		if D.B[b.t].has("prod") and b.store >= 1:
			collect(b)

func remove_rock(b: Dictionary) -> bool:
	var c := 60 * core_lvl()
	if S.res.pl < c:
		toast.emit("Pas assez de plasma", "bad")
		Sfx.play("no")
		return false
	S.res.pl -= c
	var g := 3 + randi() % 10
	S.res.et += g
	S.st.rocks = int(S.st.get("rocks", 0)) + 1
	floating.emit(D.iso(b.x + 1, b.y + 1) - Vector2(0, 80), "+%d éther" % g, D.RES_COL.et)
	Sfx.play("gem")
	S.b.erase(b)
	save_game()
	changed.emit()
	return true

## Achat de ressources avec de l'éther (remplit le stockage).
func fill_cost(r: String) -> int:
	var missing: float = cap_of(r) - S.res[r]
	return 0 if missing <= 0 else maxi(1, int(ceil(missing / 250.0)))

func fill(r: String) -> void:
	var c := fill_cost(r)
	if c <= 0:
		toast.emit("Stockage de %s déjà plein" % D.RES_NAME[r], "bad")
		return
	if not can_afford("et", c):
		toast.emit("Pas assez d'éther", "bad")
		Sfx.play("no")
		return
	spend("et", c)
	S.res[r] = float(cap_of(r))
	Sfx.play("coin")
	save_game()
	changed.emit()

func place_new(t: String, x: int, y: int) -> Dictionary:
	var d: Dictionary = D.B[t]
	if not allowed(t):
		toast.emit("Construction impossible ici", "bad")
		return {}
	if count(t) >= lim(t):
		toast.emit("Limite atteinte pour ce niveau de Noyau", "bad")
		Sfx.play("no")
		return {}
	var c := build_cost(t)
	var tm := D.b_time(t, 1)
	if not can_afford(d.res, c):
		toast.emit("Pas assez de %s" % D.RES_NAME[d.res], "bad")
		Sfx.play("no")
		return {}
	if tm > 0 and busy_n() >= hubs():
		toast.emit("Aucun drone libre", "bad")
		Sfx.play("no")
		return {}
	if not can_place(x, y, d.s, -1):
		Sfx.play("no")
		return {}
	spend(d.res, c)
	var b := _add(t, x, y, 0 if tm > 0 else 1)
	if tm > 0:
		b.busy = {"end": now() + tm, "to": 1, "dur": tm}
	else:
		add_xp(1)
	S.st.built = int(S.st.get("built", 0)) + 1
	Sfx.play("build")
	save_game()
	changed.emit()
	return b

func move_building(b: Dictionary, x: int, y: int) -> bool:
	if not can_place(x, y, D.B[b.t].s, b.id):
		Sfx.play("no")
		return false
	b.x = x
	b.y = y
	Sfx.play("build")
	save_game()
	changed.emit()
	return true

# ------------------------------------------------------------------ armée
func train(u: String) -> void:
	var d: Dictionary = D.U[u]
	if d.yard > yard_lvl():
		toast.emit("Améliorez le chantier au niveau %d" % d.yard, "bad")
		Sfx.play("no")
		return
	if army_used() + queued() + d.sp > army_cap():
		toast.emit("Capacité d'armée atteinte — améliorez vos bases de déploiement", "bad")
		Sfx.play("no")
		return
	if S.res.pl < d.cost:
		toast.emit("Pas assez de plasma", "bad")
		Sfx.play("no")
		return
	S.res.pl -= d.cost
	S.st.trained_q = int(S.st.get("trained_q", 0)) + 1
	if S.q.is_empty():
		S.qs = now()
	S.q.append(u)
	Sfx.play("tap")
	changed.emit()

func unqueue(i: int) -> void:
	if i < 0 or i >= S.q.size():
		return
	var u: String = S.q[i]
	S.q.remove_at(i)
	S.res.pl = minf(cap_of("pl"), S.res.pl + D.U[u].cost)
	if i == 0:
		S.qs = now()
	Sfx.play("tap")
	changed.emit()

func train_remaining() -> float:
	if S.q.is_empty():
		return 0
	var cur: String = S.q[0]
	var p := clampf((now() - float(S.qs)) / utime(cur), 0, 1)
	var tot := 0.0
	for u in S.q:
		tot += utime(u)
	return tot - p * utime(cur)

func speed_train() -> void:
	if S.q.is_empty():
		return
	var c := D.speed_cost(train_remaining())
	if not can_afford("et", c):
		toast.emit("Pas assez d'éther", "bad")
		Sfx.play("no")
		return
	var room := army_cap() - army_used()
	if queued() > room:
		toast.emit("Pas assez de place dans les bases de déploiement", "bad")
		Sfx.play("no")
		return
	spend("et", c)
	for u in S.q:
		S.army[u] = int(S.army.get(u, 0)) + 1
		S.st.trained = int(S.st.get("trained", 0)) + 1
	S.q.clear()
	S.qs = now()
	Sfx.play("gem")
	save_game()
	changed.emit()

func research(u: String) -> void:
	var l := ulv(u)
	var c := D.res_cost(u, l)
	if S.rs != null:
		toast.emit("Une recherche est déjà en cours", "bad")
		Sfx.play("no")
		return
	if D.U[u].yard > yard_lvl():
		toast.emit("Unité verrouillée", "bad")
		Sfx.play("no")
		return
	if l >= u_max():
		toast.emit("Améliorez le laboratoire", "bad")
		Sfx.play("no")
		return
	if S.res.pl < c:
		toast.emit("Pas assez de plasma", "bad")
		Sfx.play("no")
		return
	S.res.pl -= c
	S.rs = {"u": u, "l": l + 1, "end": now() + D.res_time(l), "dur": D.res_time(l)}
	Sfx.play("build")
	save_game()
	changed.emit()

func speed_research() -> void:
	if S.rs == null:
		return
	var c := D.speed_cost(float(S.rs.end) - now())
	if not can_afford("et", c):
		toast.emit("Pas assez d'éther", "bad")
		Sfx.play("no")
		return
	spend("et", c)
	S.rs.end = now()
	econ()
	Sfx.play("gem")
	save_game()

# ------------------------------------------------------------------ missions
const MIS := [
	["Récoltez un extracteur", "collect", 1, 10],
	["Entraînez 10 unités", "trained", 10, 15],
	["Conquérez le secteur 1", "sec", 1, 20],
	["Retirez un astéroïde", "rocks", 1, 10],
	["Construisez un 2ᵉ extracteur de cristal", "count_mine", 2, 15],
	["Améliorez le Noyau au niveau 2", "core", 2, 30],
	["Placez 10 murs d'énergie", "count_wall", 10, 20],
	["Obtenez 3 étoiles sur un secteur", "three", 1, 25],
	["Construisez un canon ionique", "built_cannon", 1, 20],
	["Améliorez le Noyau au niveau 3", "core", 3, 50],
	["Construisez le laboratoire xéno", "built_lab", 1, 30],
	["Conquérez le secteur 8", "sec", 8, 50],
	["Détruisez 200 bâtiments ennemis", "des", 200, 60],
	["Gagnez 100 trophées", "tro", 100, 60],
	["Améliorez le Noyau au niveau 5", "core", 5, 100],
	["Conquérez le secteur 16", "sec", 16, 120],
	["Conquérez les 24 secteurs", "sec", 24, 300],
]

func sec_stars(i: int) -> int:
	return int(S.sec.get(str(i), 0))

func mis_ok(i: int) -> bool:
	var m: Array = MIS[i]
	var k: String = m[1]
	var n: int = m[2]
	match k:
		"sec":
			return sec_stars(n) >= 1
		"core":
			return core_lvl() >= n
		"three":
			for v in S.sec.values():
				if int(v) >= 3:
					return true
			return false
		"tro":
			return S.tro >= n
		"count_mine":
			return count("mine") >= n
		"count_wall":
			return count("wall") >= n
		"built_cannon", "built_lab":
			var t := k.substr(6)
			for b in S.b:
				if b.t == t and b.l > 0:
					return true
			return false
		_:
			return int(S.st.get(k, 0)) >= n

func mis_claimable() -> int:
	var c := 0
	for i in MIS.size():
		if not (i in S.mc) and mis_ok(i):
			c += 1
	return c

func claim(i: int) -> void:
	if i in S.mc or not mis_ok(i):
		return
	S.mc.append(i)
	S.res.et += MIS[i][3]
	Sfx.play("gem")
	toast.emit("+%d éther" % MIS[i][3], "good")
	save_game()
	changed.emit()

func home_wall_at(x: int, y: int) -> bool:
	for b in S.b:
		if b.t == "wall" and int(b.x) == x and int(b.y) == y:
			return true
	return false

# ================================================================== version 3
signal raid_alert
signal season_end(reward: int, league: int)

func tech(k: String) -> int:
	return int(S.tech.get(k, 0))

func naval_lvl() -> int:
	for b in all_b():
		if b.t == "naval":
			return b.l
	return 0

func shield_lvl() -> int:
	for b in all_b():
		if b.t == "shield":
			return b.l
	return 0

## Temps d'assemblage d'une unité (logistique, chantier naval).
func utime(u: String) -> float:
	return D.U[u].t * maxf(0.4, 1.0 - 0.1 * tech("logistics")) / (1.0 + 0.15 * naval_lvl())

# ------------------------------------------------------------------ sorts
func forge_lvl() -> int:
	for b in home_b():
		if b.t == "forge":
			return b.l
	return 0

func spell_cap() -> int:
	var l := forge_lvl()
	return 0 if l <= 0 else l + 1

func spells_n() -> int:
	var n := 0
	for k in S.sp:
		n += int(S.sp[k])
	return n

func spell_unlocked(k: String) -> bool:
	return forge_lvl() >= D.SORD.find(k) + 1

func brew(k: String) -> void:
	var d: Dictionary = D.SPELLS[k]
	if not spell_unlocked(k):
		toast.emit("Améliorez la forge de sorts", "bad")
		Sfx.play("no")
		return
	if spells_n() + S.spq.size() >= spell_cap():
		toast.emit("Plus d'emplacement de sort libre", "bad")
		Sfx.play("no")
		return
	if S.res.pl < d.cost:
		toast.emit("Pas assez de plasma", "bad")
		Sfx.play("no")
		return
	S.res.pl -= d.cost
	if S.spq.is_empty():
		S.sps = now()
	S.spq.append(k)
	Sfx.play("tap")
	changed.emit()

func unbrew(i: int) -> void:
	if i < 0 or i >= S.spq.size():
		return
	var k: String = S.spq[i]
	S.spq.remove_at(i)
	S.res.pl = minf(cap_of("pl"), S.res.pl + D.SPELLS[k].cost)
	if i == 0:
		S.sps = now()
	changed.emit()

func spell_remaining() -> float:
	if S.spq.is_empty():
		return 0
	var tot := 0.0
	for k in S.spq:
		tot += D.SPELLS[k].t
	return tot - clampf(now() - float(S.sps), 0, D.SPELLS[S.spq[0]].t)

func speed_spells() -> void:
	var c := D.speed_cost(spell_remaining())
	if S.spq.is_empty() or not can_afford("et", c):
		return
	spend("et", c)
	for k in S.spq:
		S.sp[k] = int(S.sp.get(k, 0)) + 1
	S.spq.clear()
	S.sps = now()
	Sfx.play("gem")
	save_game()
	changed.emit()

# ------------------------------------------------------------------ héros
func hero_l() -> int:
	return int(S.hero.l)

func hero_busy() -> bool:
	return float(S.hero.end) > 0

func hero_max() -> int:
	return mini(D.HERO.max, core_lvl() * 2)

func hero_why() -> String:
	if hero_busy():
		return "Entraînement en cours"
	if hero_l() >= D.HERO.max:
		return "Niveau maximum"
	if hero_l() >= hero_max():
		return "Améliorez le Noyau"
	if S.res.pl < D.hero_cost(hero_l() + 1):
		return "Pas assez de plasma"
	return ""

func hero_upgrade() -> void:
	var w := hero_why()
	if w != "":
		toast.emit(w, "bad")
		Sfx.play("no")
		return
	var l := hero_l() + 1
	S.res.pl -= D.hero_cost(l)
	S.hero.end = now() + D.hero_time(l)
	S.hero.dur = D.hero_time(l)
	Sfx.play("build")
	save_game()
	changed.emit()

func hero_speed() -> void:
	if not hero_busy():
		return
	var c := D.speed_cost(float(S.hero.end) - now())
	if not can_afford("et", c):
		toast.emit("Pas assez d'éther", "bad")
		return
	spend("et", c)
	S.hero.end = now()
	econ()
	Sfx.play("gem")
	save_game()

# ------------------------------------------------------------------ technologies
func tech_max() -> int:
	var l := lab_b()
	return l.l if l else 0

func tech_research(k: String) -> void:
	var l := tech(k)
	var d: Dictionary = D.TECH[k]
	var c := D.tech_cost(k, l + 1)
	if S.rs != null:
		toast.emit("Une recherche est déjà en cours", "bad")
		Sfx.play("no")
		return
	if l >= tech_max():
		toast.emit("Améliorez le laboratoire", "bad")
		Sfx.play("no")
		return
	if not can_afford(d.res, c):
		toast.emit("Pas assez de %s" % D.RES_NAME[d.res], "bad")
		Sfx.play("no")
		return
	spend(d.res, c)
	var tm := int(D.res_time(l + 1) * 1.5)
	S.rs = {"tk": k, "l": l + 1, "end": now() + tm, "dur": tm}
	Sfx.play("build")
	save_game()
	changed.emit()

# ------------------------------------------------------------------ avant-poste
func unlock_outpost() -> void:
	S.out = true
	var save_b: Array = S.b
	var save_at: String = S.at
	# génère la seconde colonie dans S.b le temps de la construction
	S.b = []
	S.at = "out"
	_add("mine", 9, 9, 1, 200)
	_add("reactor", 16, 9, 1, 200)
	_add("silo", 12, 15)
	var r := D.Rng.new(77)
	var k := 0
	var tries := 0
	while k < 8 and tries < 400:
		tries += 1
		var x := 2 + int(r.next() * (D.N - 5))
		var y := 2 + int(r.next() * (D.N - 5))
		if can_place(x, y, 2, -1, 1):
			_add("rock", x, y)
			k += 1
	S.alt = S.b
	S.b = save_b
	S.at = save_at
	toast.emit("Nouvel astéroïde découvert : l'avant-poste Céruléen est disponible !", "good")
	save_game()

func switch_colony() -> void:
	if not S.out:
		return
	var tmp: Array = S.b
	S.b = S.alt
	S.alt = tmp
	S.at = "home" if S.at == "out" else "out"
	save_game()

# ------------------------------------------------------------------ murs en rangée
## Murs alignés et contigus de même niveau (sur l'axe le plus long).
func wall_row(b: Dictionary) -> Array:
	var at := {}
	for w in S.b:
		if w.t == "wall":
			at[Vector2i(w.x, w.y)] = w
	var best := [b]
	for ax in [Vector2i(1, 0), Vector2i(0, 1)]:
		var row := [b]
		for sgn in [-1, 1]:
			var p: Vector2i = Vector2i(b.x, b.y) + ax * sgn
			while at.has(p) and at[p].l == b.l and at[p].busy == null:
				row.append(at[p])
				p += ax * sgn
		if row.size() > best.size():
			best = row
	return best

func row_cost(row: Array) -> int:
	var c := 0
	for w in row:
		c += D.up_cost("wall", w.l + 1)
	return c

func upgrade_row(row: Array) -> void:
	if row.is_empty():
		return
	var b: Dictionary = row[0]
	if b.l >= D.B.wall.max or b.l >= cap_lvl("wall"):
		toast.emit("Améliorez d'abord le Noyau", "bad")
		Sfx.play("no")
		return
	var c := row_cost(row)
	if not can_afford("cr", c):
		toast.emit("Pas assez de cristal (%s requis)" % D.fmt(c), "bad")
		Sfx.play("no")
		return
	if c > cap_of("cr"):
		toast.emit("Capacité de stockage insuffisante", "bad")
		Sfx.play("no")
		return
	spend("cr", c)
	for w in row:
		w.l += 1
	add_xp(row.size())
	S.st.up = int(S.st.get("up", 0)) + 1
	toast.emit("%d murs améliorés au niveau %d" % [row.size(), b.l], "good")
	Sfx.play("build")
	save_game()
	changed.emit()

# ------------------------------------------------------------------ ligues et saisons
const SEASON_LEN := 7 * 86400.0

func league() -> int:
	return D.league_of(S.tro)

func season_left() -> float:
	return float(S.season.start) + SEASON_LEN - now()

func _add_tro(n: int) -> void:
	S.tro = maxi(0, S.tro + n)
	S.season.best = maxi(int(S.season.best), S.tro)

func _season_check() -> void:
	if season_left() > 0:
		return
	var lg := D.league_of(int(S.season.best))
	var reward: int = D.LEAGUES[lg][2]
	S.res.et += reward
	if S.tro > 400:
		S.tro = 400 + (S.tro - 400) / 2
	S.season = {"start": now(), "best": S.tro, "n": int(S.season.n) + 1}
	season_end.emit(reward, lg)
	toast.emit("Fin de saison — ligue %s : +%d éther" % [D.LEAGUES[lg][0], reward], "good")
	save_game()

# ------------------------------------------------------------------ quotidiennes, hebdomadaires, coffre
const DAILY := [["Récoltez 5 fois vos extracteurs", "collect", 5, 5], ["Entraînez 15 unités", "trained", 15, 5],
	["Remportez 2 combats", "wins", 2, 8], ["Lancez 2 améliorations", "up", 2, 5], ["Détruisez 25 bâtiments", "des", 25, 6],
	["Lancez un sort en combat", "spells", 1, 5], ["Repoussez un raid pirate", "def_wins", 1, 8],
	["Utilisez l'Onde nova de Vega", "power", 1, 5], ["Gagnez 6 étoiles", "stars", 6, 8]]
const WEEKLY := [["Gagnez 30 étoiles", "stars", 30, 40], ["Remportez 12 combats", "wins", 12, 40],
	["Entraînez 150 unités", "trained", 150, 30], ["Détruisez 300 bâtiments", "des", 300, 40],
	["Lancez 10 sorts", "spells", 10, 30], ["Repoussez 3 raids pirates", "def_wins", 3, 35]]

func today() -> int:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return int(floor((now() + bias * 60) / 86400.0))

func _pick(pool: Array, n: int, seed: int) -> Array:
	var r := D.Rng.new(seed)
	var idx := []
	for i in pool.size():
		idx.append(i)
	for i in range(idx.size() - 1, 0, -1):
		var j := int(r.next() * (i + 1))
		var t = idx[i]
		idx[i] = idx[j]
		idx[j] = t
	return idx.slice(0, n)

func _stat(k: String) -> int:
	return int(S.st.get(k, 0))

func _tasks_roll() -> void:
	var d := today()
	if int(S.daily.get("d", -1)) != d:
		var base := {}
		for m in DAILY:
			base[m[1]] = _stat(m[1])
		S.daily = {"d": d, "ids": _pick(DAILY, 3, d * 31 + 7), "base": base, "done": []}
	var w := (d + 3) / 7
	if int(S.weekly.get("w", -1)) != w:
		var base := {}
		for m in WEEKLY:
			base[m[1]] = _stat(m[1])
		S.weekly = {"w": w, "ids": _pick(WEEKLY, 2, w * 17 + 3), "base": base, "done": []}

func task_list(kind: String) -> Array:
	_tasks_roll()
	var st: Dictionary = S.daily if kind == "d" else S.weekly
	var pool: Array = DAILY if kind == "d" else WEEKLY
	var out := []
	for i in st.ids:
		var m: Array = pool[int(i)]
		var prog := _stat(m[1]) - int(st.base.get(m[1], 0))
		out.append({"i": int(i), "txt": m[0], "n": m[2], "rew": m[3], "prog": mini(prog, m[2]), "done": int(i) in st.done})
	return out

func task_claim(kind: String, i: int) -> void:
	var st: Dictionary = S.daily if kind == "d" else S.weekly
	for t in task_list(kind):
		if t.i == i and not t.done and t.prog >= t.n:
			st.done.append(i)
			S.res.et += t.rew
			add_res("cr", 300.0 * core_lvl() * (1 if kind == "d" else 5))
			toast.emit("+%d éther" % t.rew, "good")
			Sfx.play("gem")
			save_game()
			changed.emit()

func tasks_claimable() -> int:
	var n := 0
	for k in ["d", "w"]:
		for t in task_list(k):
			if not t.done and t.prog >= t.n:
				n += 1
	return n + mis_claimable()

func chest_ready() -> bool:
	return int(S.login.d) < today()

func chest_streak() -> int:
	var d := today()
	if int(S.login.d) == d - 1:
		return int(S.login.streak) % 7 + 1
	if int(S.login.d) == d:
		return int(S.login.streak)
	return 1

func chest_reward(day: int) -> Dictionary:
	var cl := core_lvl()
	var r := {"et": 5 * day + (20 if day == 7 else 0), "cr": 400.0 * day * cl, "pl": 400.0 * day * cl}
	if day >= 4:
		r.sp = "heal" if day < 7 else "haste"
	return r

func open_chest() -> Dictionary:
	if not chest_ready():
		return {}
	var day := chest_streak()
	var r := chest_reward(day)
	S.login = {"d": today(), "streak": day}
	S.res.et += r.et
	r.cr = add_res("cr", r.cr)
	r.pl = add_res("pl", r.pl)
	if r.has("sp"):
		S.sp[r.sp] = int(S.sp.get(r.sp, 0)) + 1
	Sfx.play("win")
	save_game()
	changed.emit()
	return r

# ------------------------------------------------------------------ raids pirates
func raid_due() -> bool:
	return core_lvl() >= 2 and int(S.tut) < 0 and now() >= float(S.raid_t) and scene == "home"

func _periodic_check() -> void:
	if raid_due() and not alerted:
		alerted = true
		raid_alert.emit()

var alerted := false

func next_raid() -> void:
	alerted = false
	S.raid_t = now() + randf_range(3, 6) * 3600.0

func defense_cfg() -> Dictionary:
	var base := []
	for b in home_b():
		if b.t == "rock" or b.l <= 0:
			continue
		base.append({"t": b.t, "x": b.x, "y": b.y, "l": b.l})
	return {"mode": "defense", "seed": randi() % 1000000000, "base": base, "cl": core_lvl(),
		"loot": {"cr": floor(S.res.cr * .18), "pl": floor(S.res.pl * .18)}, "shield": 800 * shield_lvl(),
		"armor": tech("armor"), "optics": tech("optics"), "name": "Raid de " + rival_name(randi() % 9999)}

func apply_defense(bt) -> Dictionary:
	var st: int = bt.stars()
	var lost_cr := minf(S.res.cr, floor(bt.got.cr))
	var lost_pl := minf(S.res.pl, floor(bt.got.pl))
	S.res.cr -= lost_cr
	S.res.pl -= lost_pl
	var tro := 8 if st == 0 else -st * 5
	_add_tro(tro)
	if st == 0:
		S.st.def_wins = int(S.st.get("def_wins", 0)) + 1
	_log("def", bt, {"stars": st, "pct": bt.pct(), "cr": -lost_cr, "pl": -lost_pl, "tro": tro})
	S.newlog = int(S.newlog) + 1
	next_raid()
	Sfx.play("win" if st == 0 else "lose")
	save_game()
	return {"stars": st, "pct": bt.pct(), "cr": -lost_cr, "pl": -lost_pl, "et": 0, "tro": tro, "xp": 0, "used": 0,
		"name": bt.name, "mode": "defense", "replay": false, "shield": bt.shield_max - bt.shield}

# ------------------------------------------------------------------ attaques
const RIVALS := ["Zorgath", "Nyx Varenne", "Kaelis", "Draxx", "Orla Thorne", "Vex", "Morrigan-9", "Sable", "Korr",
	"Ilyana", "Rook", "Tessaly", "Grimm", "Astra Vale", "Jax", "Nebulon", "Selka", "Ragnor", "Cyra", "Volt"]

func rival_name(seed: int) -> String:
	return "Capitaine " + RIVALS[seed % RIVALS.size()]

func attack_cfg(mode: String, lv: int, extra := {}) -> Dictionary:
	var cl := core_lvl()
	var seed := lv * 7919 + 101 if mode == "sector" else randi() % 1000000000
	var c := {"mode": mode, "lv": lv, "seed": seed, "cl": cl, "army": S.army.duplicate(), "ulv": S.lab.duplicate(),
		"hero": 0 if hero_busy() else hero_l(), "spells": S.sp.duplicate(), "strike": cl >= 2, "strike_cl": cl,
		"thrust": tech("thrust"), "reinf": S.reinf.duplicate()}
	if mode == "raid":
		var tro := maxi(0, S.tro + (seed % 60) - 30)
		c.name = "%s · %d trophées" % [rival_name(seed), tro]
	for k in extra:
		c[k] = extra[k]
	return c

func apply_attack(bt) -> Dictionary:
	var st: int = bt.stars()
	var mode: String = bt.mode
	for u in bt.used:
		var k: String = u
		if k == "hero":
			continue
		if k.begins_with("r_"):
			var uu := k.substr(2)
			S.reinf[uu] = maxi(0, int(S.reinf.get(uu, 0)) - bt.used[u])
		else:
			S.army[k] = maxi(0, int(S.army.get(k, 0)) - bt.used[u])
	var n_sp := 0
	for k in bt.sp_used:
		S.sp[k] = maxi(0, int(S.sp.get(k, 0)) - bt.sp_used[k])
		n_sp += bt.sp_used[k]
	var gcr := 0.0
	var gpl := 0.0
	var et := 0
	var tro := 0
	var bonus := 0.0
	if mode != "pvp":
		var lb: float = D.LEAGUES[league()][3] / 100.0 if mode == "raid" and st > 0 else 0.0
		gcr = add_res("cr", floor(bt.got.cr * (1 + lb)))
		gpl = add_res("pl", floor(bt.got.pl * (1 + lb)))
		bonus = lb
	if mode == "sector":
		var prev := sec_stars(bt.lv)
		if st > prev:
			et = (st - prev) * (3 + int(ceil(bt.lv / 2.0)))
			if bt.boss != null and bt.boss.dead and prev == 0:
				et += 25 + bt.lv * 2
			S.sec[str(bt.lv)] = st
	elif mode == "raid":
		tro = st * 7 + 3 if st > 0 else -6
		_add_tro(tro)
	S.res.et += et
	S.st.des = _stat("des") + bt.des
	S.st.stars = _stat("stars") + st
	S.st.spells = _stat("spells") + n_sp
	if bt.power == 2:
		S.st.power = _stat("power") + 1
	if st > 0:
		S.st.wins = _stat("wins") + 1
	var xp: int = 4 + st * 3 + (bt.lv if mode == "sector" else bt.cl * 3) / 3
	if mode == "pvp":
		xp = 2
	add_xp(xp)
	var n_used := 0
	for u in bt.used:
		n_used += bt.used[u]
	_log("att", bt, {"stars": st, "pct": bt.pct(), "cr": gcr, "pl": gpl, "tro": tro})
	Sfx.play("win" if st > 0 else "lose")
	save_game()
	return {"stars": st, "pct": bt.pct(), "cr": gcr, "pl": gpl, "et": et, "tro": tro, "xp": xp, "used": n_used,
		"name": bt.name, "mode": mode, "replay": false, "bonus": bonus, "boss": bt.boss != null and bt.boss.dead}

# ------------------------------------------------------------------ journal (rediffusions)
func _log(kind: String, bt, res: Dictionary) -> void:
	var e := {"k": kind, "t": now(), "name": bt.name, "cfg": bt.log_entry()}
	for k in res:
		e[k] = res[k]
	S.logs.push_front(e)
	while S.logs.size() > 10:
		S.logs.pop_back()

# ------------------------------------------------------------------ codes à partager (sauvegarde, base, renforts)
func _pack(prefix: String, d: Dictionary) -> String:
	var raw := JSON.stringify(d).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	return prefix + Marshalls.raw_to_base64(raw)

func _unpack(prefix: String, code: String) -> Variant:
	code = code.strip_edges().replace("\n", "").replace(" ", "")
	if not code.begins_with(prefix):
		return null
	var raw := Marshalls.base64_to_raw(code.substr(prefix.length()))
	if raw.is_empty():
		return null
	var txt := raw.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	var d = JSON.parse_string(txt)
	return d if typeof(d) == TYPE_DICTIONARY else null

func export_save() -> String:
	save_game()
	return _pack("NBS1.", S)

func import_save(code: String) -> bool:
	var d = _unpack("NBS1.", code)
	if d == null or not d.has("b") or not d.has("res") or typeof(d.b) != TYPE_ARRAY:
		return false
	var keep := S
	S = d
	_migrate()
	if core_b().is_empty():
		S = keep
		return false
	S.last = now()
	save_game()
	changed.emit()
	return true

func _me() -> Dictionary:
	return {"n": S.name, "pid": S.pid, "tro": S.tro, "ally": S.ally.get("name", ""), "tag": S.ally.get("tag", "")}

func base_code() -> String:
	var lst := []
	for b in home_b():
		if b.t != "rock" and b.l > 0:
			lst.append([b.t, b.x, b.y, b.l])
	var d := _me()
	d.b = lst
	d.cl = core_lvl()
	return _pack("NBB1.", d)

## Décode et valide une base partagée par un autre joueur.
func parse_base(code: String) -> Dictionary:
	var d = _unpack("NBB1.", code)
	if d == null or typeof(d.get("b")) != TYPE_ARRAY:
		return {}
	var occ := {}
	var base := []
	var core := false
	for e in d.b:
		if typeof(e) != TYPE_ARRAY or e.size() < 4 or typeof(e[0]) != TYPE_STRING:
			continue
		var t: String = e[0]
		if not D.B.has(t) or D.B[t].get("outpost", false) or t == "rock" or t == "boss":
			continue
		var s: int = D.B[t].s
		var x := int(e[1])
		var y := int(e[2])
		var l := clampi(int(e[3]), 1, D.B[t].max)
		if x < 0 or y < 0 or x + s > D.N or y + s > D.N:
			continue
		var free := true
		for i in range(x, x + s):
			for j in range(y, y + s):
				if occ.has(Vector2i(i, j)):
					free = false
		if not free or base.size() >= 400:
			continue
		for i in range(x, x + s):
			for j in range(y, y + s):
				occ[Vector2i(i, j)] = true
		base.append({"t": t, "x": x, "y": y, "l": l})
		if t == "core":
			core = true
	if not core:
		return {}
	var who := {"n": str(d.get("n", "Inconnu")).left(24), "pid": str(d.get("pid", "")).left(16), "tro": int(d.get("tro", 0)),
		"ally": str(d.get("ally", "")).left(24), "tag": str(d.get("tag", "")).left(8)}
	_meet(who)
	return {"base": base, "who": who, "cl": clampi(int(d.get("cl", 1)), 1, 8)}

func gift_room() -> int:
	return 20 + 5 * core_lvl()

func reinf_used() -> int:
	var n := 0
	for u in S.reinf:
		n += D.U[u].sp * int(S.reinf[u])
	return n

## Crée un colis de renforts (les troupes quittent votre armée).
func make_gift(units: Dictionary) -> String:
	var tot := 0
	var clean := {}
	for u in units:
		var n := mini(int(units[u]), int(S.army.get(u, 0)))
		if n > 0 and D.U.has(u) and u != "hero":
			clean[u] = n
			tot += D.U[u].sp * n
	if clean.is_empty() or tot > 30:
		return ""
	for u in clean:
		S.army[u] = int(S.army[u]) - clean[u]
	var d := _me()
	d.u = clean
	d.lv = {}
	for u in clean:
		d.lv[u] = ulv(u)
	d.nonce = _rand_id(12)
	S.st.gifts = _stat("gifts") + 1
	save_game()
	changed.emit()
	return _pack("NBT1.", d)

func redeem_gift(code: String) -> String:
	var d = _unpack("NBT1.", code)
	if d == null or typeof(d.get("u")) != TYPE_DICTIONARY:
		return "Code de renforts invalide"
	var nonce := str(d.get("nonce", ""))
	if nonce == "" or nonce in S.redeemed:
		return "Ce colis a déjà été reçu"
	if str(d.get("pid", "")) == S.pid:
		return "Vous ne pouvez pas recevoir vos propres renforts"
	var add := 0
	var clean := {}
	for u in d.u:
		if D.U.has(u) and u != "hero":
			clean[u] = clampi(int(d.u[u]), 0, 30)
			add += D.U[u].sp * clean[u]
	if add <= 0 or add > 30:
		return "Code de renforts invalide"
	if reinf_used() + add > gift_room():
		return "Plus de place pour les renforts (%d/%d)" % [reinf_used(), gift_room()]
	for u in clean:
		S.reinf[u] = int(S.reinf.get(u, 0)) + clean[u]
	S.redeemed.append(nonce)
	while S.redeemed.size() > 200:
		S.redeemed.pop_front()
	_meet({"n": str(d.get("n", "?")).left(24), "pid": str(d.get("pid", "")).left(16), "tro": int(d.get("tro", 0)),
		"ally": str(d.get("ally", "")).left(24), "tag": str(d.get("tag", "")).left(8)})
	save_game()
	changed.emit()
	return ""

# ------------------------------------------------------------------ alliance
func create_ally(nm: String) -> void:
	nm = nm.strip_edges().left(24)
	if nm == "":
		return
	S.ally = {"name": nm, "tag": _rand_id(6), "members": {}}
	save_game()
	changed.emit()

func join_ally(nm: String, tag: String) -> void:
	S.ally = {"name": nm, "tag": tag, "members": S.ally.get("members", {})}
	save_game()
	changed.emit()

func leave_ally() -> void:
	S.ally = {}
	save_game()
	changed.emit()

## Mémorise un joueur rencontré via un code ; s'il est de la même alliance, il devient membre.
func _meet(who: Dictionary) -> void:
	if who.pid == "" or who.pid == S.pid:
		return
	S.seen[who.pid] = {"n": who.n, "tro": who.tro, "ally": who.ally, "tag": who.tag, "t": now()}
	if S.ally.has("tag") and who.tag == S.ally.tag:
		S.ally.members[who.pid] = {"n": who.n, "tro": who.tro, "t": now()}

## Classement : vous, les joueurs rencontrés et des rivaux de la ligue.
func ranking() -> Array:
	var out := [{"n": S.name + " (vous)", "tro": S.tro, "me": true}]
	for pid in S.seen:
		out.append({"n": S.seen[pid].n, "tro": int(S.seen[pid].tro), "friend": true})
	var r := D.Rng.new(int(S.season.n) * 97 + league())
	for i in 18:
		var t := maxi(0, int(S.tro + (r.next() - .45) * 300))
		out.append({"n": rival_name(int(r.next() * 1000)) + " " + str(int(r.next() * 90) + 10), "tro": t})
	out.sort_custom(func(a, b): return a.tro > b.tro)
	return out
