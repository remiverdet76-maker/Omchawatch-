extends Node2D
## Scène principale : monde isométrique, caméra, saisie tactile, colonie, combats, défenses, rediffusions,
## cycle jour/nuit, cinématique d'ouverture et orientation portrait/paysage.

const BView := preload("res://scripts/bview.gd")
const UView := preload("res://scripts/uview.gd")
const Battle := preload("res://scripts/battle.gd")
const UIScript := preload("res://scripts/ui.gd")

var mode := "home"            # home | battle | intro
var bg: Control
var world: Node2D
var ground: Sprite2D
var scenery: Sprite2D  # décor rendu autour du plateau (plaine, montagnes, installations)
var grid_layer: Node2D
var objects: Node2D
var glow: Node2D
var fx
var cam: Camera2D
var ui
var views := {}               # id -> BView (colonie)
var sel_id := -1
var P = null                  # placement en cours {t, x, y, id, view}
var battle = null
var econ_t := 0.0
var acc := 0.0
var speed := 1.0
var step_us := 0
var ui_us := 0
var day_t := 30.0             # position dans le cycle jour/nuit (s)
var night := 0.0              # 0 = jour, 1 = nuit
const DAY_LEN := 360.0
var glow_tex: Texture2D
var intro_nodes: Array = []
var portrait := false
var resolving = null          # défense résolue en arrière-plan (pas d'affichage)

# saisie
var touches := {}
var pinching := false
var pinch_d := 0.0
var pressed := false
var press_pos := Vector2.ZERO
var moved := false
var hold_t := 0.0
var deploy_t := 0.0
var drag_ghost := false
var drag_off := Vector2.ZERO

class GridLayer extends Node2D:
	var host
	func _draw() -> void:
		host._draw_grid(self)

class GlowLayer extends Node2D:
	var host
	func _draw() -> void:
		host._draw_glow(self)

class Backdrop extends Control:
	var stars := []
	var t := 0.0
	var cam_pos := Vector2.ZERO
	var battle := false
	var night := 0.0
	var outpost := false
	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for i in 260:
			stars.append([Vector2(r.randf(), r.randf()), r.randf_range(.6, 2.6), r.randf() * TAU, r.randf_range(.3, 1)])
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		var sz := size
		var top := Color("#05061a") if not battle else Color("#12040c")
		var bot := Color("#1a1440") if not battle else Color("#3a0f1c")
		if outpost and not battle:
			top = Color("#03101e")
			bot = Color("#0f2a48")
		top = top.lerp(Color("#020210"), night * .6)
		bot = bot.lerp(Color("#0a0820"), night * .6)
		var cols := PackedColorArray([top, top, bot, bot])
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]), cols)
		var neb := [[Vector2(.2, .3), .35, Color(.45, .2, .8, .10)], [Vector2(.8, .65), .45, Color(.1, .5, .9, .09)],
			[Vector2(.6, .15), .25, Color(.9, .3, .6, .07)]]
		if battle:
			neb = [[Vector2(.25, .3), .4, Color(.9, .2, .2, .10)], [Vector2(.75, .7), .45, Color(.9, .5, .1, .08)]]
		elif outpost:
			neb = [[Vector2(.3, .25), .4, Color(.2, .6, .9, .10)], [Vector2(.8, .7), .4, Color(.3, .9, .8, .07)]]
		for n in neb:
			var c: Vector2 = n[0] * sz - cam_pos * .03
			for k in 6:
				draw_circle(c, n[1] * sz.x * (1.0 - k * .14), n[2])
		for s in stars:
			var p: Vector2 = s[0] * sz - cam_pos * .02 * s[3]
			p = Vector2(fposmod(p.x, sz.x), fposmod(p.y, sz.y))
			var a: float = s[3] * (.6 + .4 * sin(t * 1.5 + s[2])) * (1.0 + night * .5)
			draw_circle(p, s[1], Color(.85, .9, 1, minf(1, a)))

func _ready() -> void:
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	bg = Backdrop.new()
	bl.add_child(bg)
	world = Node2D.new()
	add_child(world)
	scenery = Sprite2D.new()
	scenery.z_index = -30
	world.add_child(scenery)
	ground = Sprite2D.new()
	ground.z_index = -20
	world.add_child(ground)
	grid_layer = GridLayer.new()
	grid_layer.host = self
	grid_layer.z_index = -10
	world.add_child(grid_layer)
	objects = Node2D.new()
	objects.y_sort_enabled = true
	world.add_child(objects)
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(.35, Color(1, 1, 1, .45))
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(.5, .5)
	gt.fill_to = Vector2(1, .5)
	gt.width = 128
	gt.height = 128
	glow_tex = gt
	glow = GlowLayer.new()
	glow.host = self
	glow.z_index = 90
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = gm
	world.add_child(glow)
	fx = preload("res://scripts/fx.gd").new()
	fx.z_index = 100
	fx.glow_tex = glow_tex
	world.add_child(fx)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	ui = UIScript.new()
	ui.main = self
	add_child(ui)
	G.changed.connect(_on_changed)
	G.toast.connect(func(t, k): ui.toast(t, k))
	G.floating.connect(func(p, t, c): fx.text(p, t, c))
	G.raid_alert.connect(_on_raid_alert)
	G.building_done.connect(func(b):
		if mode == "home":
			var s: int = D.B[b.t].s
			fx.burst(D.iso(b.x + s / 2.0, b.y + s / 2.0) - Vector2(0, 60), Color("#ffd25a"), 24))
	get_viewport().size_changed.connect(_on_resize)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		dbg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	apply_orientation()
	_on_resize()
	go_home()
	if dbg.has("night"):
		day_t = DAY_LEN * .72
	if int(G.S.tut) == 0 and not dbg.has("scen"):
		play_intro.call_deferred()
	elif not dbg.has("scen"):
		ui.after_load.call_deferred()

# ------------------------------------------------------------------ orientation
func apply_orientation() -> void:
	var o: String = G.S.get("orient", "auto")
	var v := DisplayServer.SCREEN_SENSOR
	if o == "land":
		v = DisplayServer.SCREEN_SENSOR_LANDSCAPE
	elif o == "port":
		v = DisplayServer.SCREEN_SENSOR_PORTRAIT
	DisplayServer.screen_set_orientation(v)

func _on_resize() -> void:
	var ws := get_window().size
	var p := ws.y > ws.x
	var want := Vector2i(720, 1280) if p else Vector2i(1280, 720)
	if get_window().content_scale_size != want:
		get_window().content_scale_size = want
	if p != portrait:
		portrait = p
		if is_node_ready() and mode != "intro":
			fit_cam()
	_clamp_cam()
	if ui and ui.is_node_ready():
		ui.on_resize()

# ------------------------------------------------------------------ tests automatisés (-- scen=... shot=...)
var dbg := {}
var dbg_f := 0

func _dbg_rich() -> void:
	G.S.army = {"marine": 20, "titan": 3, "looter": 10, "sapper": 4, "fighter": 3, "cruiser": 1}
	G.S.sp = {"heal": 1, "freeze": 1, "haste": 1}
	G.S.tut = -1
	for b in G.S.b:
		if b.t == "core":
			b.l = 4
	G.S.b.append({"id": 900, "t": "forge", "x": 3, "y": 3, "l": 3, "busy": null, "store": 0})
	G.S.b.append({"id": 901, "t": "lab", "x": 22, "y": 3, "l": 2, "busy": null, "store": 0})
	for i in 6:
		G.S.b.append({"id": 910 + i, "t": "wall", "x": 6 + i, "y": 21, "l": 2, "busy": null, "store": 0})
	G.S.b.append({"id": 930, "t": "trap_pmine", "x": 14, "y": 6, "l": 1, "busy": null, "store": 0})
	G.S.b.append({"id": 931, "t": "trap_stasis", "x": 10, "y": 11, "l": 1, "busy": null, "store": 0})
	G.S.b.append({"id": 932, "t": "cannon", "x": 21, "y": 9, "l": 3, "busy": null, "store": 0})
	G.S.nid = 1000
	if not G.S.out:
		G.unlock_outpost()
	G.S.tro = 540
	G.econ()
	sync_home()

func _dbg_step() -> void:
	dbg_f += 1
	var sc: String = dbg.get("scen", "")
	var shot: String = dbg.get("shot", "/tmp/shot")
	var f := dbg_f
	if f == 2 and dbg.has("rich"):
		_dbg_rich()
	if f == 15:
		match sc:
			"shop": ui.open_shop(dbg.get("tab", "def"))
			"army": ui.open_army(dbg.get("tab", "units"))
			"lab": ui.open_lab(dbg.get("tab", "units"))
			"sectors": ui.open_sectors()
			"missions": ui.open_missions(dbg.get("tab", "d"))
			"settings": ui.open_settings()
			"chest": ui.open_chest()
			"league": ui.open_league()
			"journal": ui.open_journal()
			"ally": ui.open_alliance()
			"select": select(G.core_b().id)
			"wallrow":
				for b in G.S.b:
					if b.t == "wall":
						select(b.id)
						break
			"place": start_placement("cannon" if G.lim("cannon") > 0 else "laser")
			"intro": play_intro()
			"tut":
				G.S.tut = int(dbg.get("step", "1"))
				ui.refresh()
			"outpost":
				G.switch_colony()
				go_home()
			"upgrade":
				var b := G.by_id(int(dbg.get("id", "8")))
				G.upgrade(b)
				select(b.id)
			"zoom":
				cam.zoom *= 2.0
				_clamp_cam()
			"codes":
				var bc := G.base_code()
				var pb := G.parse_base(bc)
				var sc2 := G.export_save()
				print("CODES base=%d chars parsed=%d buildings save=%d chars import=%s" % [bc.length(), pb.get("base", []).size(), sc2.length(), G.import_save(sc2)])
				G.S.army = {"marine": 10}
				var gift := G.make_gift({"marine": 5})
				G.S.pid = "AUTRE"
				print("GIFT %d chars redeem='%s' reinf=%s again='%s'" % [gift.length(), G.redeem_gift(gift), G.S.reinf, G.redeem_gift(gift)])
				get_tree().quit()
			"defense":
				start_defense(not dbg.has("instant"))
			"battle", "raid", "pvp":
				if sc == "pvp":
					var pb := G.parse_base(G.base_code())
					start_attack("pvp", 0, {"base": pb.base, "name": "Défi amical", "cl": pb.cl})
				else:
					start_attack("raid" if sc == "raid" else "sector", int(dbg.get("lv", "1")))
	if sc in ["battle", "raid", "pvp", "defense", "replay"] and battle:
		if f == 25 and not battle.watch:
			var pts := [Vector2(1.5, 14), Vector2(14, 1.5), Vector2(26.5, 14), Vector2(14, 26.5)]
			var k := 0
			for u in battle.avail.keys():
				battle.sel = u
				while battle.avail.get(u, 0) > 0:
					var p: Vector2 = pts[k % 4] + Vector2(randf_range(-1, 1), randf_range(-1, 1))
					k += 1
					if not battle.act(p.x, p.y):
						break
			for s in battle.spells.keys():
				battle.sel = "s_" + s
				battle.act(13.0 + k % 3, 12.0)
			if battle.has_strike:
				battle.sel = "strike"
				battle.act(14, 14)
			ui.refresh_battle()
			speed = float(dbg.get("speed", "3"))
		if battle.watch and f == 25:
			speed = float(dbg.get("speed", "3"))
		if f == 160 and battle.power == 1:
			battle.use_power()
		if f % 60 == 0:
			print("PERF f=%d fps=%d process_ms=%.1f step_ms=%.1f ui_ms=%.1f units=%d nodes=%d" % [f, Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, step_us / 1000.0, ui_us / 1000.0, battle.units.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		if f == int(dbg.get("mid", "220")):
			_save(shot + "_mid.png")
		if battle.shown and not dbg.has("done"):
			dbg.done = f
			print("BATTLE mode=%s stars=%d pct=%d events=%d" % [battle.mode, battle.stars(), battle.pct(), battle.events.size()])
		if dbg.has("done") and f == int(dbg.done) + 20:
			_save(shot + "_end.png")
			if sc != "replay" and dbg.has("replay_check"):
				# rejoue la bataille et compare le résultat (déterminisme)
				var lg: Dictionary = G.S.logs[0]
				var b2 = Battle.new()
				b2.setup(_replay_cfg(lg))
				b2.resolve()
				print("REPLAY stars=%d pct=%d (original %d/%d) %s" % [b2.stars(), b2.pct(), lg.stars, lg.pct, "OK" if b2.stars() == lg.stars and b2.pct() == lg.pct else "DIFF"])
			if sc == "defense" or sc == "battle":
				if dbg.has("then_replay"):
					dbg.erase("done")
					dbg.scen = "replay"
					dbg.erase("then_replay")
					start_replay(G.S.logs[0])
					return
			get_tree().quit()
		return
	if sc == "defense" and dbg.has("instant") and f == 40:
		_save(shot + "_res.png")
		print("DEFENSE instant logs=%d" % G.S.logs.size())
		get_tree().quit()
	if f == int(dbg.get("at", "70")):
		_save(shot + ".png")
		get_tree().quit()

func _save(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

# ------------------------------------------------------------------ colonie
func go_home() -> void:
	mode = "home"
	G.scene = "home"
	battle = null
	fx.battle = null
	fx.clear()
	_clear_intro()
	for c in objects.get_children():
		c.queue_free()
	views.clear()
	sel_id = -1
	P = null
	Art.apply(ground, "g/ground_outpost" if G.at_outpost() else "g/ground_home")
	ground.scale = Vector2.ONE / 0.75
	_set_scenery("outpost" if G.at_outpost() else "home")
	bg.battle = false
	bg.outpost = G.at_outpost()
	speed = 1.0
	sync_home()
	fit_cam()
	ui.set_mode("home")
	Sfx.track("home")
	G.save_game()

func switch_colony() -> void:
	G.switch_colony()
	go_home()
	ui.toast("Avant-poste Céruléen" if G.at_outpost() else "Colonie principale", "info")

func sync_home() -> void:
	if mode != "home":
		return
	var seen := {}
	for b in G.S.b:
		seen[b.id] = true
		var v = views.get(b.id)
		if v == null:
			v = BView.new(b)
			objects.add_child(v)
			views[b.id] = v
		v.b = b
		v.refresh()
		v.selected = b.id == sel_id
		v.visible = not (P != null and P.id == b.id)
	for id in views.keys():
		if not seen.has(id):
			views[id].queue_free()
			views.erase(id)
	if sel_id >= 0 and not seen.has(sel_id):
		sel_id = -1

func _on_changed() -> void:
	sync_home()
	ui.refresh()

func select(id: int) -> void:
	sel_id = id
	for k in views:
		views[k].selected = k == id
		views[k].queue_redraw()
	ui.show_selection(G.by_id(id) if id >= 0 else {})
	if id >= 0:
		Sfx.play("tap")

func building_at(gx: int, gy: int) -> Dictionary:
	for b in G.S.b:
		var s: int = D.B[b.t].s
		if gx >= b.x and gx < b.x + s and gy >= b.y and gy < b.y + s:
			return b
	return {}

# ------------------------------------------------------------------ placement
func start_placement(t: String, existing := {}) -> void:
	if P != null:
		cancel_place()
	var s: int = D.B[t].s
	var x: int
	var y: int
	if existing:
		x = existing.x
		y = existing.y
	else:
		var c := D.to_grid(cam.position)
		var spot := G.find_spot(s, c.x, c.y)
		if spot.x < 0:
			ui.toast("Plus de place sur l'astéroïde", "bad")
			return
		x = spot.x
		y = spot.y
	var fake := {"id": -1, "t": t, "x": x, "y": y, "l": existing.l if existing else 1, "busy": null, "store": 0}
	var v := BView.new(fake)
	v.ghost = true
	v.z_index = 30
	objects.add_child(v)
	P = {"t": t, "x": x, "y": y, "id": existing.id if existing else -1, "view": v}
	if existing:
		views[existing.id].visible = false
	_update_ghost()
	ui.set_placing(true)
	select(-1)

func _update_ghost() -> void:
	var v = P.view
	v.b.x = P.x
	v.b.y = P.y
	v.place_at(P.x, P.y)
	v.ghost_ok = G.can_place(P.x, P.y, D.B[P.t].s, P.id)
	v.queue_redraw()

func move_ghost_to(gx: float, gy: float) -> void:
	var s: int = D.B[P.t].s
	P.x = clampi(int(floor(gx - s / 2.0 + .5)), 0, D.N - s)
	P.y = clampi(int(floor(gy - s / 2.0 + .5)), 0, D.N - s)
	_update_ghost()

func confirm_place() -> void:
	if P == null:
		return
	var t: String = P.t
	if P.id >= 0:
		var b := G.by_id(P.id)
		if G.move_building(b, P.x, P.y):
			_end_place()
			select(b.id)
		return
	var b := G.place_new(t, P.x, P.y)
	if b.is_empty():
		return
	fx.burst(D.iso(P.x + D.B[t].s / 2.0, P.y + D.B[t].s / 2.0), Color("#ffd25a"), 14)
	if b.busy != null:
		Sfx.voice("v_build")
	if (t == "wall" or t.begins_with("trap_")) and G.count(t) < G.lim(t) and G.can_afford(D.B[t].res, G.build_cost(t)):
		# continuer la rangée de murs / la pose de pièges
		var nx: int = P.x + 1
		var ny: int = P.y
		if not G.can_place(nx, ny, 1, -1):
			var spot := G.find_spot(1, P.x + .5, P.y + .5)
			nx = spot.x
			ny = spot.y
		if nx >= 0:
			P.x = nx
			P.y = ny
			_update_ghost()
			return
	_end_place()

func cancel_place() -> void:
	_end_place()

func _end_place() -> void:
	if P == null:
		return
	P.view.queue_free()
	var id: int = P.id
	P = null
	if id >= 0 and views.has(id):
		views[id].visible = true
	ui.set_placing(false)
	sync_home()

# ------------------------------------------------------------------ combats
func start_attack(m: String, lv: int, extra := {}) -> void:
	if G.army_used() <= 0 and G.reinf_used() <= 0 and (G.hero_busy() or m == ""):
		ui.toast("Aucune troupe ! Entraînez une armée au chantier orbital.", "bad")
		Sfx.play("no")
		return
	if m == "raid":
		var c := G.raid_cost()
		if G.S.res.pl < c:
			ui.toast("Pas assez de plasma pour l'exploration", "bad")
			Sfx.play("no")
			return
		G.S.res.pl -= c
	if G.at_outpost():
		G.switch_colony()
	_start(G.attack_cfg(m, lv, extra))

## Défense de la colonie contre un raid pirate : affichée (watch) ou résolue instantanément.
func start_defense(watch := true) -> void:
	if G.at_outpost():
		G.switch_colony()
	var cfg := G.defense_cfg()
	if not watch:
		var b = Battle.new()
		b.setup(cfg)
		b.resolve()
		var r: Dictionary = b.finish()
		ui.show_result(r)
		return
	_start(cfg)
	Sfx.voice("v_alert")

func _replay_cfg(lg: Dictionary) -> Dictionary:
	var c: Dictionary = lg.cfg.duplicate(true)
	c.replay = true
	return c

func start_replay(lg: Dictionary) -> void:
	_start(_replay_cfg(lg))

func _start(cfg: Dictionary) -> void:
	if P != null:
		cancel_place()
	ui.close_modal()
	mode = "battle"
	G.scene = "battle"
	for c in objects.get_children():
		c.queue_free()
	views.clear()
	fx.clear()
	_clear_intro()
	battle = Battle.new()
	battle.fx = fx
	fx.battle = battle
	battle.spawned.connect(_on_spawned)
	battle.setup(cfg)
	battle.ended.connect(_on_battle_end)
	for b in battle.bs:
		var v := BView.new(b, not battle.defense, battle)
		objects.add_child(v)
		b.view = v
	Art.apply(ground, "g/ground_home" if battle.defense else "g/ground_battle")
	ground.scale = Vector2.ONE / 0.75
	_set_scenery("home" if battle.defense else "battle")
	bg.battle = not battle.defense
	bg.outpost = false
	speed = 1.0
	fit_cam()
	ui.set_mode("battle")
	Sfx.track("battle")
	Sfx.play("alarm")

func _on_spawned(u) -> void:
	var v := UView.new(u)
	objects.add_child(v)
	u.view = v

func end_battle_now() -> void:
	if battle and not battle.over:
		if battle.watch and not battle.replay:
			# défense : on termine la simulation sans affichage
			battle.quiet = true
			var guard := 0
			while not battle.over and guard < 20000:
				battle.step()
				guard += 1
			battle.end_t = 0.2
			return
		battle.over = true
		battle.end_t = 0.2

func _on_battle_end() -> void:
	var r: Dictionary = battle.finish()
	ui.show_result(r)

func deploy_at(screen: Vector2) -> void:
	if battle == null or battle.watch:
		return
	var g := D.to_grid(_to_world(screen))
	var was: String = battle.sel
	if not battle.act(g.x, g.y):
		if was != "strike" and not was.begins_with("s_") and was != "" and not battle.can_deploy_at(g.x, g.y):
			Sfx.play("no")
	ui.refresh_battle()

func _on_raid_alert() -> void:
	if mode == "home" and not ui.modal_layer.visible and P == null and not ui.tut_active():
		ui.show_raid_alert()
	else:
		G.alerted = false

# ------------------------------------------------------------------ cinématique d'ouverture
func play_intro() -> void:
	mode = "intro"
	select(-1)
	ui.set_mode("intro")
	var vs := get_viewport_rect().size
	cam.position = Vector2(-600, -900)
	cam.zoom = Vector2.ONE * .22
	var fz := minf(vs.x / (D.N * D.HW * 2 * .62), vs.y / (D.N * D.HH * 2 * .9))
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "position", Vector2(0, D.N * D.HH), 11.0)
	tw.parallel().tween_property(cam, "zoom", Vector2.ONE * clampf(fz, _zmin(), _zmax()), 11.0)
	# une flotte pirate traverse le ciel au loin
	var ships := [["u/p_cruiser_d1_f0", Vector2(-2600, -500), 1.0], ["u/p_fighter_d1_f0", Vector2(-2400, -700), .8],
		["u/p_fighter_d1_f0", Vector2(-2800, -300), .8], ["u/cruiser_d5_f0", Vector2(2600, 600), 1.2], ["u/fighter_d5_f0", Vector2(2900, 420), .9]]
	for s in ships:
		var sp := Art.sprite(s[0])
		sp.position = s[1]
		sp.scale = Vector2.ONE * s[2]
		sp.z_index = 60
		world.add_child(sp)
		intro_nodes.append(sp)
		var t2 := create_tween()
		var dir := Vector2(1, .45) if s[1].x < 0 else Vector2(-1, -.45)
		t2.tween_property(sp, "position", s[1] + dir * 5200, 14.0)
	ui.play_intro()

func end_intro() -> void:
	_clear_intro()
	if int(G.S.tut) == 0:
		G.S.tut = 1
	G.save_game()
	mode = "home"
	ui.set_mode("home")
	fit_cam()
	Sfx.voice("v_welcome")
	ui.refresh()

func _clear_intro() -> void:
	for n in intro_nodes:
		if is_instance_valid(n):
			n.queue_free()
	intro_nodes.clear()

# ------------------------------------------------------------------ boucle
func _process(dt: float) -> void:
	if dbg.has("scen"):
		_dbg_step()
	econ_t += dt
	if econ_t > .5:
		econ_t = 0
		G.econ()
		if mode == "home":
			ui.refresh_live()
	_daynight(dt)
	if mode == "battle" and battle:
		acc += minf(dt, .1) * speed
		var n := 0
		var t0 := Time.get_ticks_usec()
		while acc >= 1.0 / 30 and n < 12:
			battle.step(1.0 / 30)
			acc -= 1.0 / 30
			n += 1
		step_us = Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		ui.refresh_battle_live()
		ui_us = Time.get_ticks_usec() - t0
		if pressed and not moved and not pinching and not battle.watch:
			hold_t += dt
			if hold_t > .35 and not battle.sel.begins_with("s_") and battle.sel != "strike":
				deploy_t -= dt
				if deploy_t <= 0:
					deploy_t = .12
					deploy_at(press_pos)
		grid_layer.queue_redraw()
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * fx.shake_amt
	bg.cam_pos = cam.position
	ui.tick(dt)

## Cycle jour/nuit (6 min) : teinte du monde, halos des néons la nuit.
func _daynight(dt: float) -> void:
	day_t = fmod(day_t + dt, DAY_LEN)
	var p := day_t / DAY_LEN
	var nf := 0.0
	if p < .45:
		nf = 0.0
	elif p < .55:
		nf = smoothstep(.45, .55, p)
	elif p < .9:
		nf = 1.0
	else:
		nf = 1.0 - smoothstep(.9, 1.0, p)
	if mode == "battle" and battle and not battle.defense:
		nf = .25
	night = nf
	var dusk := 1.0 - absf(nf - .5) * 2.0
	var tint := Color.WHITE.lerp(Color(.42, .48, .82), nf * .85)
	tint = tint.lerp(Color(1.0, .78, .68), dusk * .25)
	ground.modulate = tint
	scenery.modulate = tint
	objects.modulate = tint
	bg.night = nf
	glow.queue_redraw()

const LIGHTS := {"core": ["#c46bff", 3.0, 150], "reactor": ["#3fe4ff", 2.4, 100], "mine": ["#ff5fd2", 2.0, 30],
	"lab": ["#9b5bff", 1.8, 100], "laser": ["#ff5a4a", 1.2, 50], "cannon": ["#7aa8ff", 1.2, 50], "arc": ["#ffb04a", 1.6, 200],
	"missile": ["#ff7a2a", 1.2, 60], "shield": ["#46eaff", 2.6, 110], "forge": ["#b45bff", 2.2, 80], "naval": ["#ffe07a", 2.2, 140],
	"silo": ["#ff5fd2", 1.3, 70], "tank": ["#3fe4ff", 1.3, 70], "yard": ["#46eaff", 1.6, 60], "camp": ["#46eaff", 1.4, 30],
	"hub": ["#46eaff", 1.0, 40], "boss": ["#ff4a6a", 3.4, 200], "trap_stasis": ["#8fd8ff", .5, 5]}

func _draw_glow(c: CanvasItem) -> void:
	var nf := night
	var t := Time.get_ticks_msec() / 1000.0
	var list: Array = []
	if mode == "battle" and battle:
		for b in battle.bs:
			if not b.dead and not b.hidden:
				list.append(b)
	elif mode != "battle":
		list = G.S.b
	var base_a := .08 + .5 * nf
	if base_a < .1:
		return
	for b in list:
		var t2: String = b.t
		if not LIGHTS.has(t2) or int(b.l) <= 0:
			continue
		var L: Array = LIGHTS[t2]
		var s: int = D.B[t2].s
		var p := D.iso(b.x + s / 2.0, b.y + s / 2.0)
		var col := Color(L[0])
		var r: float = L[1] * 90.0
		var fl := .9 + .1 * sin(t * 2.3 + b.x * 1.7 + b.y)
		# flaque de lumière au sol
		c.draw_set_transform(p, 0, Vector2(1, .5))
		c.draw_texture_rect(glow_tex, Rect2(-r * 1.4, -r * 1.4, r * 2.8, r * 2.8), false, Color(col, base_a * .55 * fl))
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		# halo à hauteur de la source
		var hp := p - Vector2(0, L[2])
		c.draw_texture_rect(glow_tex, Rect2(hp - Vector2(r, r) * .7, Vector2(r, r) * 1.4), false, Color(col, base_a * .45 * fl))

func _draw_grid(c: CanvasItem) -> void:
	if mode == "battle" and battle and battle.zone > 0:
		var a := minf(1.0, battle.zone) * .22
		for j in D.N:
			for i in D.N:
				if battle.dep[j * D.N + i] == 0:
					c.draw_colored_polygon(PackedVector2Array([D.iso(i, j), D.iso(i + 1, j), D.iso(i + 1, j + 1), D.iso(i, j + 1)]), Color(1, .2, .2, a))
	elif mode == "home" and P != null:
		var col := Color(1, 1, 1, .08)
		for i in D.N + 1:
			c.draw_line(D.iso(i, 0), D.iso(i, D.N), col, 2)
			c.draw_line(D.iso(0, i), D.iso(D.N, i), col, 2)

# ------------------------------------------------------------------ caméra
func _zmin() -> float:
	var vs := get_viewport_rect().size
	var z := minf(vs.x / (D.N * D.HW * 2 * 1.02), vs.y / (D.N * D.HH * 2 * 1.2))
	# ne jamais dézoomer au-delà du décor rendu (±62 cases en largeur, ±110 en profondeur autour du centre)
	var half_w := SCENERY_U * D.HW - D.N * D.HW * .85
	var half_h := SCENERY_V * D.HH - D.N * D.HH * .9
	return maxf(z, maxf(vs.x / (2 * half_w), vs.y / (2 * half_h)))

const SCENERY_U := 62.0
const SCENERY_V := 110.0

func _set_scenery(theme: String) -> void:
	var nm := "g/env_" + theme
	scenery.visible = Art.has(nm)
	if scenery.visible:
		Art.apply(scenery, nm)
		scenery.scale = Vector2.ONE / 0.36

func _zmax() -> float:
	return maxf(1.4, _zmin() * 3)

func fit_cam() -> void:
	var vs := get_viewport_rect().size
	cam.position = Vector2(0, D.N * D.HH)
	var k := .55 if mode == "home" else .72
	if portrait:
		k = .8 if mode == "home" else .92
	var z := minf(vs.x / (D.N * D.HW * 2 * k), vs.y / (D.N * D.HH * 2 * .9))
	cam.zoom = Vector2.ONE * clampf(z, _zmin(), _zmax())
	_clamp_cam()

func _clamp_cam() -> void:
	if cam == null or mode == "intro":
		return
	var z := clampf(cam.zoom.x, _zmin(), _zmax())
	cam.zoom = Vector2(z, z)
	cam.position.x = clampf(cam.position.x, -D.N * D.HW * .85, D.N * D.HW * .85)
	cam.position.y = clampf(cam.position.y, D.N * D.HH * 2 * .05, D.N * D.HH * 2 * .95)

func _zoom_at(screen: Vector2, f: float) -> void:
	var before := _to_world(screen)
	cam.zoom *= f
	_clamp_cam()
	var after := _to_world(screen)
	cam.position += before - after
	_clamp_cam()

func _to_world(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen

func world_to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p

# ------------------------------------------------------------------ saisie
func _unhandled_input(e: InputEvent) -> void:
	if mode == "intro":
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
		else:
			touches.erase(e.index)
		if touches.size() >= 2:
			pinching = true
			var ks := touches.keys()
			pinch_d = touches[ks[0]].distance_to(touches[ks[1]])
		elif touches.is_empty():
			pinching = false
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position
		if touches.size() >= 2:
			var ks := touches.keys()
			var a: Vector2 = touches[ks[0]]
			var b: Vector2 = touches[ks[1]]
			var d := a.distance_to(b)
			if pinch_d > 10:
				_zoom_at((a + b) / 2, d / pinch_d)
			pinch_d = d
			moved = true
	elif e is InputEventMagnifyGesture:
		_zoom_at(e.position, e.factor)
	elif e is InputEventPanGesture:
		cam.position += e.delta * 20 / cam.zoom.x
		_clamp_cam()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_at(e.position, 1.1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_at(e.position, 1 / 1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_on_press(e.position)
			elif pressed:
				_on_release(e.position)
	elif e is InputEventMouseMotion and pressed:
		if pinching:
			return
		if not moved and e.position.distance_to(press_pos) > 14:
			moved = true
		if moved:
			if drag_ghost and P != null:
				var g := D.to_grid(_to_world(e.position)) + drag_off
				move_ghost_to(g.x, g.y)
			else:
				cam.position -= e.relative / cam.zoom.x
				_clamp_cam()

func _on_press(p: Vector2) -> void:
	pressed = true
	press_pos = p
	moved = false
	hold_t = 0
	deploy_t = 0
	drag_ghost = false
	if mode == "home":
		var g := D.to_grid(_to_world(p))
		if P != null:
			var s: int = D.B[P.t].s
			if g.x >= P.x - .5 and g.x < P.x + s + .5 and g.y >= P.y - .5 and g.y < P.y + s + .5:
				drag_ghost = true
				drag_off = Vector2(P.x + s / 2.0, P.y + s / 2.0) - g
		elif sel_id >= 0:
			var b := G.by_id(sel_id)
			if b.is_empty():
				return
			var s: int = D.B[b.t].s
			if b.t != "rock" and g.x >= b.x and g.x < b.x + s and g.y >= b.y and g.y < b.y + s:
				start_placement(b.t, b)
				drag_ghost = true
				drag_off = Vector2(b.x + s / 2.0, b.y + s / 2.0) - g

func _on_release(p: Vector2) -> void:
	pressed = false
	if pinching:
		return
	if drag_ghost and P != null and P.id >= 0:
		if moved and G.can_place(P.x, P.y, D.B[P.t].s, P.id):
			var id: int = P.id
			G.move_building(G.by_id(id), P.x, P.y)
			_end_place()
			select(id)
			return
		if not moved:
			var id: int = P.id
			_end_place()
			select(id)
			return
	if moved:
		return
	_on_tap(p)

func _on_tap(p: Vector2) -> void:
	if mode == "battle":
		if hold_t <= .35:
			deploy_at(p)
		return
	var g := D.to_grid(_to_world(p))
	if P != null:
		move_ghost_to(g.x, g.y)
		return
	var b := building_at(int(floor(g.x)), int(floor(g.y)))
	if b.is_empty():
		select(-1)
		return
	if D.B[b.t].has("prod") and b.l > 0 and b.busy == null and b.store >= maxf(D.prod_cap(b.l) * .08, 15) and b.id != sel_id:
		var s: int = D.B[b.t].s
		if G.collect(b) > 0:
			fx.burst(D.iso(b.x + s / 2.0, b.y + s / 2.0) - Vector2(0, 120), D.RES_COL[D.B[b.t].prod], 14)
	select(b.id)
