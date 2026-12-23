extends Node2D
## Scène principale : monde isométrique, caméra, saisie tactile, colonie et combats.

const BView := preload("res://scripts/bview.gd")
const UView := preload("res://scripts/uview.gd")
const Battle := preload("res://scripts/battle.gd")
const UIScript := preload("res://scripts/ui.gd")

var mode := "home"
var bg: Control
var world: Node2D
var ground: Sprite2D
var grid_layer: Node2D
var objects: Node2D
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

class Backdrop extends Control:
	var stars := []
	var t := 0.0
	var cam_pos := Vector2.ZERO
	var battle := false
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
		var cols := PackedColorArray([top, top, bot, bot])
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]), cols)
		var neb := [[Vector2(.2, .3), .35, Color(.45, .2, .8, .10)], [Vector2(.8, .65), .45, Color(.1, .5, .9, .09)],
			[Vector2(.6, .15), .25, Color(.9, .3, .6, .07)]]
		if battle:
			neb = [[Vector2(.25, .3), .4, Color(.9, .2, .2, .10)], [Vector2(.75, .7), .45, Color(.9, .5, .1, .08)]]
		for n in neb:
			var c: Vector2 = n[0] * sz - cam_pos * .03
			for k in 6:
				draw_circle(c, n[1] * sz.x * (1.0 - k * .14), n[2])
		for s in stars:
			var p: Vector2 = s[0] * sz - cam_pos * .02 * s[3]
			p = Vector2(fposmod(p.x, sz.x), fposmod(p.y, sz.y))
			var a: float = s[3] * (.6 + .4 * sin(t * 1.5 + s[2]))
			draw_circle(p, s[1], Color(.85, .9, 1, a))

func _ready() -> void:
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	bg = Backdrop.new()
	bl.add_child(bg)
	world = Node2D.new()
	add_child(world)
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
	fx = preload("res://scripts/fx.gd").new()
	fx.z_index = 100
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
	G.building_done.connect(func(b):
		if mode == "home":
			var s: int = D.B[b.t].s
			fx.burst(D.iso(b.x + s / 2.0, b.y + s / 2.0) - Vector2(0, 60), Color("#ffd25a"), 24))
	get_viewport().size_changed.connect(_clamp_cam)
	go_home()
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		dbg[kv[0]] = kv[1] if kv.size() > 1 else "1"

# ------------------------------------------------------------------ tests automatisés (-- scen=... shot=...)
var dbg := {}
var dbg_f := 0

func _dbg_step() -> void:
	dbg_f += 1
	var sc: String = dbg.get("scen", "")
	var shot: String = dbg.get("shot", "/tmp/shot")
	var f := dbg_f
	if f == 15:
		match sc:
			"shop": ui.open_shop(dbg.get("tab", "def"))
			"army": ui.open_army()
			"lab": ui.open_lab()
			"sectors": ui.open_sectors()
			"missions": ui.open_missions()
			"settings": ui.open_settings()
			"select": select(G.core_b().id)
			"place": start_placement("cannon" if G.lim("cannon") > 0 else "laser")
			"upgrade":
				var b := G.by_id(int(dbg.get("id", "8")))
				G.upgrade(b)
				select(b.id)
			"zoom":
				cam.zoom *= 2.0
				_clamp_cam()
			"battle", "raid":
				if dbg.has("rich"):
					G.S.army = {"marine": 20, "titan": 3, "looter": 10, "sapper": 4, "fighter": 3, "cruiser": 1}
					for b in G.S.b:
						if b.t == "core":
							b.l = 3
				start_battle("raid" if sc == "raid" else "sector", int(dbg.get("lv", "1")))
	if (sc == "battle" or sc == "raid") and battle:
		if f == 25:
			var pts := [Vector2(1.5, 14), Vector2(14, 1.5), Vector2(26.5, 14), Vector2(14, 26.5)]
			var k := 0
			for u in D.UORD:
				battle.sel = u
				while battle.avail.get(u, 0) > 0:
					var p: Vector2 = pts[k % 4] + Vector2(randf_range(-1, 1), randf_range(-1, 1))
					k += 1
					var o = battle.deploy(p.x, p.y)
					if o:
						var v := UView.new(o)
						objects.add_child(v)
						o.view = v
			if battle.has_strike:
				battle.sel = "strike"
				battle.deploy(14, 14)
			ui.refresh_battle()
			speed = float(dbg.get("speed", "3"))
		if f % 60 == 0:
			print("PERF f=%d fps=%d process_ms=%.1f step_ms=%.1f ui_ms=%.1f units=%d nodes=%d" % [f, Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, step_us / 1000.0, ui_us / 1000.0, battle.units.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		if f == int(dbg.get("mid", "220")):
			_save(shot + "_mid.png")
		if battle.shown and not dbg.has("done"):
			dbg.done = f
			print("BATTLE stars=%d pct=%d" % [battle.stars(), int(100.0 * battle.des / battle.total)])
		if dbg.has("done") and f == int(dbg.done) + 20:
			_save(shot + "_end.png")
			get_tree().quit()
		return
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
	for c in objects.get_children():
		c.queue_free()
	views.clear()
	sel_id = -1
	P = null
	Art.apply(ground, "g/ground_home")
	ground.scale = Vector2.ONE / 0.75
	bg.battle = false
	speed = 1.0
	sync_home()
	fit_cam()
	ui.set_mode("home")
	G.save_game()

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
	if t == "wall" and G.count("wall") < G.lim("wall") and G.can_afford("cr", G.build_cost("wall")):
		# continuer la rangée de murs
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

# ------------------------------------------------------------------ combat
func start_battle(m: String, lv: int) -> void:
	if G.army_used() <= 0:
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
	if P != null:
		cancel_place()
	mode = "battle"
	G.scene = "battle"
	for c in objects.get_children():
		c.queue_free()
	views.clear()
	fx.clear()
	battle = Battle.new()
	battle.fx = fx
	fx.battle = battle
	battle.setup(m, lv)
	battle.ended.connect(_on_battle_end)
	for b in battle.bs:
		var v := BView.new(b, true, battle)
		objects.add_child(v)
		b.view = v
	Art.apply(ground, "g/ground_battle")
	ground.scale = Vector2.ONE / 0.75
	bg.battle = true
	speed = 1.0
	fit_cam()
	ui.set_mode("battle")
	Sfx.play("alarm")

func end_battle_now() -> void:
	if battle and not battle.over:
		battle.over = true
		battle.end_t = 0.2

func _on_battle_end() -> void:
	var r: Dictionary = battle.finish()
	ui.show_result(r)

func deploy_at(screen: Vector2) -> void:
	var g := D.to_grid(_to_world(screen))
	var was: String = battle.sel
	var u = battle.deploy(g.x, g.y)
	if u:
		var v := UView.new(u)
		objects.add_child(v)
		u.view = v
	elif was != "strike" and not battle.can_deploy_at(g.x, g.y) and was != "":
		Sfx.play("no")
	ui.refresh_battle()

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
	if mode == "battle" and battle:
		acc += minf(dt, .1) * speed
		var n := 0
		var t0 := Time.get_ticks_usec()
		while acc >= 1.0 / 30 and n < 8:
			battle.step(1.0 / 30)
			acc -= 1.0 / 30
			n += 1
		step_us = Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		ui.refresh_battle_live()
		ui_us = Time.get_ticks_usec() - t0
		if pressed and not moved and not pinching:
			hold_t += dt
			if hold_t > .35:
				deploy_t -= dt
				if deploy_t <= 0:
					deploy_t = .12
					deploy_at(press_pos)
		grid_layer.queue_redraw()
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * fx.shake_amt
	bg.cam_pos = cam.position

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
	return minf(vs.x / (D.N * D.HW * 2 * 1.02), vs.y / (D.N * D.HH * 2 * 1.2))

func _zmax() -> float:
	return maxf(1.4, _zmin() * 3)

func fit_cam() -> void:
	var vs := get_viewport_rect().size
	cam.position = Vector2(0, D.N * D.HH)
	var z := minf(vs.x / (D.N * D.HW * 2 * (.55 if mode == "home" else .72)), vs.y / (D.N * D.HH * 2 * .9))
	cam.zoom = Vector2.ONE * clampf(z, _zmin(), _zmax())
	_clamp_cam()

func _clamp_cam() -> void:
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

# ------------------------------------------------------------------ saisie
func _unhandled_input(e: InputEvent) -> void:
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
			var s: int = D.B[b.t].s
			if b.t != "rock" and g.x >= b.x and g.x < b.x + s and g.y >= b.y and g.y < b.y + s:
				# glisser le bâtiment sélectionné pour le déplacer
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
