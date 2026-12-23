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
	S = {"v": 2, "res": {"cr": 1200.0, "pl": 1200.0, "et": 300.0}, "xp": 0, "lvl": 1, "tro": 0, "b": [], "nid": 1,
		"army": {"marine": 20}, "q": [], "qs": now(), "lab": {}, "rs": null, "sec": {}, "mc": [], "st": {},
		"snd": true, "mus": true, "inf": true, "last": now()}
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

func _migrate() -> void:
	var defaults := {"res": {"cr": 0.0, "pl": 0.0, "et": 0.0}, "xp": 0, "lvl": 1, "tro": 0, "b": [], "nid": 1, "army": {},
		"q": [], "qs": now(), "lab": {}, "rs": null, "sec": {}, "mc": [], "st": {}, "snd": true, "mus": true, "inf": true, "last": now()}
	for k in defaults:
		if not S.has(k):
			S[k] = defaults[k]
	var keep := []
	for b in S.b:
		if not D.B.has(b.t):
			continue
		for k in ["id", "x", "y", "l"]:
			b[k] = int(b[k])
		if b.get("store") == null:
			b.store = 0.0
		if b.get("busy") != null:
			b.busy.to = int(b.busy.to)
		keep.append(b)
	S.b = keep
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

func reset_game() -> void:
	var inf: bool = S.get("inf", true)
	new_game()
	S.inf = inf
	save_game()
	changed.emit()

# ------------------------------------------------------------------ requêtes
func core_b() -> Dictionary:
	for b in S.b:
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
	for b in S.b:
		if b.l > 0 and D.B[b.t].get("store") == r:
			c += D.store_cap(b.l)
	return int(floor(c))

func army_cap() -> int:
	var c := 0
	for b in S.b:
		if b.t == "camp" and b.l > 0:
			c += D.camp_cap(b.l)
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
	for b in S.b:
		if b.t == "yard":
			return b.l
	return 0

func lab_b() -> Dictionary:
	for b in S.b:
		if b.t == "lab" and b.l > 0:
			return b
	return {}

func u_max() -> int:
	var l := lab_b()
	return mini(6, l.l + 1) if l else 1

func ulv(u: String) -> int:
	return int(S.lab.get(u, 1))

func hubs() -> int:
	return count("hub")

func busy_n() -> int:
	var n := 0
	for b in S.b:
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
	for b in S.b:
		if b.busy != null and t >= float(b.busy.end):
			var to := int(b.busy.to)
			b.l = to
			b.busy = null
			add_xp(maxi(2, int(round(sqrt(D.b_time(b.t, to)) * 1.5))))
			if scene == "home":
				toast.emit("%s — niveau %d terminé" % [D.B[b.t].n, to], "good")
				Sfx.play("done")
			building_done.emit(b)
			changed.emit()
		var d: Dictionary = D.B[b.t]
		if d.has("prod") and b.l > 0 and b.busy == null:
			b.store = minf(D.prod_cap(b.l), float(b.store) + D.prod_rate(b.l) / 3600.0 * dt)
	while S.q.size() > 0:
		var u: String = S.q[0]
		var tt: float = D.U[u].t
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
		S.lab[S.rs.u] = int(S.rs.l)
		if scene == "home":
			toast.emit("Recherche terminée : %s niveau %d" % [D.U[S.rs.u].n, S.rs.l], "good")
			Sfx.play("done")
		S.rs = null
		changed.emit()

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
	var p := clampf((now() - float(S.qs)) / D.U[cur].t, 0, 1)
	var tot := 0.0
	for u in S.q:
		tot += D.U[u].t
	return tot - p * D.U[cur].t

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
	S.rs = {"u": u, "l": l + 1, "end": now() + D.res_time(l)}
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
