extends CanvasLayer
## Interface : HUD, panneaux de sélection, boutique, armée, laboratoire, carte, missions, réglages.

var main
var root: Control
var th: Theme
var font_b: Font
var font_x: Font

# HUD colonie
var home_hud: Control
var res_bars := {}
var lvl_lbl: Label
var xp_bar: ProgressBar
var tro_lbl: Label
var drone_lbl: Label
var mis_badge: Label
var sel_panel: PanelContainer
var sel_title: Label
var sel_sub: Label
var sel_row: HBoxContainer
var place_bar: Control
var place_lbl: Label
# HUD combat
var bat_hud: Control
var b_name: Label
var b_time: Label
var b_pct: Label
var b_stars
var b_loot: Label
var b_cards: HBoxContainer
var b_hint: Label
var b_speed: Button
# fenêtres
var modal_layer: Control
var modal_panel: PanelContainer
var modal_title: Label
var modal_body: VBoxContainer
var modal_scroll: ScrollContainer
var modal_kind := ""
var modal_arg = null
var toasts: VBoxContainer
var sel_key := ""
var home_btns: Array = []

const C_PANEL := Color(0.05, 0.07, 0.18, 0.92)
const C_EDGE := Color("#3fd6ff")
const C_GOLD := Color("#ffc83a")
const C_GREEN := Color("#36d67a")
const C_RED := Color("#ff4a5a")
const C_BLUE := Color("#2f7bff")
const C_GREY := Color("#59607a")
const C_PURPLE := Color("#9b5bff")

# ------------------------------------------------------------------ composants
class Stars extends Control:
	var n := 0
	var big := false
	func _init(p_n := 0, p_big := false) -> void:
		n = p_n
		big = p_big
		custom_minimum_size = Vector2(150, 50) if big else Vector2(84, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_n(v: int) -> void:
		if v != n:
			n = v
			queue_redraw()
	func _draw() -> void:
		var r := size.y * .48
		for i in 3:
			var c := Vector2(r + i * (size.x - 2 * r) / 2.0, size.y / 2)
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI / 2 + k * PI / 5
				var rr := r if k % 2 == 0 else r * .45
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, Color(0, 0, 0, .5) if i >= n else Color("#ffc83a"))
			pts.append(pts[0])
			draw_polyline(pts, Color(1, 1, 1, .5) if i >= n else Color("#fff2a8"), 2)

class Planet extends Control:
	var hue := 0.0
	var red := false
	func _init(h: float, sz := 70.0) -> void:
		hue = h
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) * .45
		draw_circle(c, r * 1.15, Color.from_hsv(hue, .8, .9, .18))
		for k in 12:
			var f := 1.0 - k / 12.0
			draw_circle(c - Vector2(r, r) * .25 * (1 - f), r * f, Color.from_hsv(hue, .55 + .3 * (1 - f), .25 + .65 * (1 - f)))
		draw_arc(c, r * 1.02, PI * .1, PI * .9, 24, Color.from_hsv(hue, .4, 1, .5), 2)

func _ready() -> void:
	layer = 10
	font_b = _font("res://fonts/Exo2-Bold.woff2")
	font_x = _font("res://fonts/Exo2-ExtraBold.woff2")
	th = Theme.new()
	th.default_font = font_b
	th.default_font_size = 22
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = th
	add_child(root)
	_build_home()
	_build_battle()
	_build_modal()
	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toasts.position = Vector2(-300, 120)
	toasts.custom_minimum_size = Vector2(600, 0)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(toasts)

func _font(path: String) -> Font:
	var f = load(path)
	var fb = load("res://fonts/DejaVuSans-Bold.ttf")
	if f and fb:
		f.fallbacks = [fb]
	return f if f else ThemeDB.fallback_font

# ------------------------------------------------------------------ fabriques
func sbox(bg: Color, edge := Color(0, 0, 0, 0), radius := 14, bw := 0, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * .6
	s.content_margin_bottom = pad * .6
	s.anti_aliasing = true
	return s

func panel(bg := C_PANEL, edge := Color(C_EDGE, .55), radius := 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(bg, edge, radius, 2, 14))
	return p

func lbl(t: String, sz := 22, col := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_constant_override("outline_size", maxi(4, sz / 5))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .75))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func btn(t: String, col := C_BLUE, cb := Callable(), min_size := Vector2(0, 64), fs := 22) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_font_override("font", font_x)
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, .6))
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, .5))
	_style_btn(b, col)
	b.focus_mode = Control.FOCUS_NONE
	if cb.is_valid():
		b.pressed.connect(func(): Sfx.play("tap"); cb.call())
	return b

func _style_btn(b: Button, col: Color) -> void:
	var n := sbox(col, col.lightened(.45), 14, 3, 16)
	n.shadow_color = Color(0, 0, 0, .45)
	n.shadow_size = 4
	n.shadow_offset = Vector2(0, 4)
	var h := sbox(col.lightened(.12), col.lightened(.6), 14, 3, 16)
	h.shadow_color = n.shadow_color
	h.shadow_size = 4
	h.shadow_offset = Vector2(0, 4)
	var p := sbox(col.darkened(.2), col.lightened(.3), 14, 3, 16)
	var d := sbox(C_GREY.darkened(.3), C_GREY, 14, 3, 16)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func icon(name: String, sz := 36.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Art.tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(sz, sz)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func cost_row(r: String, n: float, sz := 22, ok := true) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var txt := D.fmt(n)
	if r == "et" and G.infinite():
		txt = "0"
	h.add_child(lbl(txt, sz, Color.WHITE if ok else Color("#ff8080")))
	h.add_child(icon("ui/ic_" + r, sz * 1.3))
	return h

func bar(col: Color, h := 14.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, h)
	p.add_theme_stylebox_override("background", sbox(Color(0, 0, 0, .55), Color(1, 1, 1, .2), 7, 1, 0))
	p.add_theme_stylebox_override("fill", sbox(col, Color(0, 0, 0, 0), 7, 0, 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func anchored(c: Control, preset: int, off := Vector2.ZERO) -> Control:
	root.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 0)
	c.position += off
	return c

# ------------------------------------------------------------------ HUD colonie
func _build_home() -> void:
	home_hud = Control.new()
	home_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	home_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(home_hud)
	# profil
	var pf := panel()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	pf.add_child(hb)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", sbox(C_BLUE, C_EDGE, 30, 3, 6))
	badge.custom_minimum_size = Vector2(60, 60)
	lvl_lbl = lbl("1", 28)
	lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(lvl_lbl)
	hb.add_child(badge)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(190, 0)
	vb.add_child(lbl("Commandant", 20, C_EDGE))
	xp_bar = bar(C_PURPLE, 12)
	vb.add_child(xp_bar)
	var r2 := HBoxContainer.new()
	tro_lbl = lbl("0 trophées", 18, C_GOLD)
	drone_lbl = lbl("Drones 2/2", 18, Color("#a8f0ff"))
	r2.add_child(tro_lbl)
	r2.add_child(spacer())
	r2.add_child(drone_lbl)
	vb.add_child(r2)
	hb.add_child(vb)
	home_hud.add_child(pf)
	pf.position = Vector2(16, 14)
	# ressources
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	for r in ["cr", "pl", "et"]:
		var p := panel(Color(0.03, 0.05, 0.14, .88), Color(D.RES_COL[r], .6), 12)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(210, 0)
		v.add_theme_constant_override("separation", 2)
		var t := lbl("0", 22)
		var bb := bar(D.RES_COL[r], 10)
		v.add_child(t)
		v.add_child(bb)
		h.add_child(v)
		h.add_child(icon("ui/ic_" + r, 44))
		p.add_child(h)
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		var rr: String = r
		b.pressed.connect(func(): Sfx.play("tap"); open_fill(rr))
		p.add_child(b)
		rv.add_child(p)
		res_bars[r] = [t, bb]
	home_hud.add_child(rv)
	rv.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	# boutons
	var atk := btn("ATTAQUER", Color("#e8641e"), func(): open_sectors(), Vector2(190, 120), 30)
	home_hud.add_child(atk)
	atk.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 18)
	home_btns.append(atk)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	br.add_child(btn("Réglages", C_GREY, func(): open_settings(), Vector2(120, 80), 20))
	var mb := btn("Missions", C_PURPLE, func(): open_missions(), Vector2(130, 80), 20)
	mis_badge = lbl("", 20)
	var bd := PanelContainer.new()
	bd.add_theme_stylebox_override("panel", sbox(C_RED, Color.WHITE, 14, 2, 6))
	bd.add_child(mis_badge)
	bd.position = Vector2(100, -12)
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mb.add_child(bd)
	br.add_child(mb)
	br.add_child(btn("Armée", C_BLUE, func(): open_army(), Vector2(130, 80), 22))
	br.add_child(btn("BOUTIQUE", C_GREEN.darkened(.1), func(): open_shop("res"), Vector2(170, 100), 26))
	home_hud.add_child(br)
	br.alignment = BoxContainer.ALIGNMENT_END
	br.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	home_btns.append(br)
	# panneau de sélection
	sel_panel = panel()
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sel_title = lbl("", 26)
	sel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_sub = lbl("", 18, Color("#bcd6ff"))
	sel_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_row = HBoxContainer.new()
	sel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sel_row.add_theme_constant_override("separation", 10)
	sv.add_child(sel_title)
	sv.add_child(sel_sub)
	sv.add_child(sel_row)
	sel_panel.add_child(sv)
	home_hud.add_child(sel_panel)
	sel_panel.visible = false
	# barre de placement
	var pb := panel()
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 14)
	ph.add_child(btn("Annuler", C_RED, func(): main.cancel_place(), Vector2(150, 70)))
	place_lbl = lbl("", 22)
	place_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ph.add_child(place_lbl)
	ph.add_child(btn("Placer", C_GREEN, func(): main.confirm_place(), Vector2(150, 70)))
	pb.add_child(ph)
	place_bar = pb
	home_hud.add_child(pb)
	pb.visible = false

func _center_bottom(c: Control, margin := 18.0) -> void:
	c.reset_size()
	var vs := root.get_viewport_rect().size
	c.position = Vector2((vs.x - c.size.x) / 2, vs.y - c.size.y - margin)

func set_mode(m: String) -> void:
	home_hud.visible = m == "home"
	bat_hud.visible = m == "battle"
	close_modal()
	if m == "battle":
		_build_cards()
		refresh_battle()
		b_hint.visible = true
	else:
		show_selection({})
		refresh()

func set_placing(on: bool) -> void:
	place_bar.visible = on
	for c in home_btns:
		c.visible = not on
	if on:
		sel_panel.visible = false
		var t: String = main.P.t
		place_lbl.text = D.B[t].n + ("" if main.P.id >= 0 else "  ·  " + D.fmt(G.build_cost(t)) + " " + D.RES_NAME[D.B[t].res])
		_center_bottom.call_deferred(place_bar)

func refresh() -> void:
	if not home_hud.visible:
		return
	for r in res_bars:
		var cap := G.cap_of(r)
		var v: float = G.S.res[r]
		if r == "et" and G.infinite():
			res_bars[r][0].text = "∞  illimité"
			res_bars[r][1].value = 100
		else:
			res_bars[r][0].text = D.fmt(v) + ("" if r == "et" else "  / " + D.fmt(cap))
			res_bars[r][1].value = 100.0 * (1.0 if r == "et" else v / maxf(1, cap))
	lvl_lbl.text = str(G.S.lvl)
	xp_bar.value = 100.0 * G.S.xp / D.xp_need(G.S.lvl)
	tro_lbl.text = "%d trophées" % G.S.tro
	drone_lbl.text = "Drones %d/%d" % [G.hubs() - G.busy_n(), G.hubs()]
	var mc := G.mis_claimable()
	mis_badge.text = str(mc)
	mis_badge.get_parent().visible = mc > 0
	if main.sel_id >= 0:
		show_selection(G.by_id(main.sel_id), true)
	if modal_kind in ["army", "lab", "missions", "shop", "fill"]:
		_rebuild_modal()

func refresh_live() -> void:
	refresh()

# ------------------------------------------------------------------ sélection
func show_selection(b: Dictionary, soft := false) -> void:
	if b.is_empty() or main.P != null:
		sel_panel.visible = false
		sel_key = ""
		return
	var d: Dictionary = D.B[b.t]
	var key := "%d|%d|%s|%d|%s" % [b.id, b.l, b.busy != null, int(b.store), G.S.res.hash()]
	if soft and key == sel_key and b.busy == null:
		return
	sel_key = key
	sel_title.text = d.n if b.t == "rock" else "%s  ·  niveau %d" % [d.n, b.l]
	var sub := ""
	if b.busy != null:
		sub = "Amélioration vers le niveau %d : %s" % [b.busy.to, D.fmt_t(float(b.busy.end) - G.now())]
	elif d.has("prod"):
		sub = "Production : %s/h  ·  en réserve %s / %s" % [D.fmt(D.prod_rate(b.l)), D.fmt(b.store), D.fmt(D.prod_cap(b.l))]
	elif d.has("store"):
		sub = "Capacité : %s" % D.fmt(D.store_cap(b.l))
	elif b.t == "camp":
		sub = "Capacité d'armée : %d" % D.camp_cap(b.l)
	elif d.cat == "def":
		sub = "Dégâts : %d / tir  ·  portée %s" % [D.dmg_of(b.t, b.l), d.rng]
	sel_sub.text = sub
	for c in sel_row.get_children():
		c.queue_free()
	if b.t == "rock":
		sel_row.add_child(_action("Retirer\n%s plasma" % D.fmt(60 * G.core_lvl()), C_RED, func(): G.remove_rock(b); main.select(-1)))
	else:
		sel_row.add_child(_action("Infos", C_GREY, func(): open_info(b)))
		if b.busy != null:
			var c := D.speed_cost(float(b.busy.end) - G.now())
			sel_row.add_child(_action("Terminer\n" + ("gratuit" if G.infinite() else "%d éther" % c), C_GREEN, func(): G.speed_up(b)))
		elif b.l < d.max:
			var w := G.why(b)
			var cost := D.up_cost(b.t, b.l + 1)
			var a := _action("Améliorer\n%s %s" % [D.fmt(cost), D.RES_NAME[d.res]], C_GOLD.darkened(.15), func(): G.upgrade(b))
			if w != "":
				a.modulate = Color(1, 1, 1, .6)
			sel_row.add_child(a)
		if d.has("prod"):
			sel_row.add_child(_action("Récolter", D.RES_COL[d.prod].darkened(.35), func(): G.collect(b)))
		if b.t == "yard" or b.t == "camp":
			sel_row.add_child(_action("Entraîner", C_BLUE, func(): open_army()))
		if b.t == "lab" and b.l > 0:
			sel_row.add_child(_action("Recherche", C_PURPLE, func(): open_lab()))
		if b.t != "core":
			sel_row.add_child(_action("Déplacer", C_GREY, func(): main.start_placement(b.t, b)))
	sel_panel.visible = true
	_center_bottom.call_deferred(sel_panel, 150)

func _action(t: String, col: Color, cb: Callable) -> Button:
	return btn(t, col, cb, Vector2(130, 70), 18)

# ------------------------------------------------------------------ HUD combat
func _build_battle() -> void:
	bat_hud = Control.new()
	bat_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	bat_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bat_hud)
	var tl := panel()
	var tv := VBoxContainer.new()
	b_name = lbl("", 24, Color("#ffb0a0"))
	b_loot = lbl("", 20)
	tv.add_child(b_name)
	tv.add_child(b_loot)
	tl.add_child(tv)
	bat_hud.add_child(tl)
	tl.position = Vector2(16, 14)
	var tr := panel()
	var trv := VBoxContainer.new()
	trv.alignment = BoxContainer.ALIGNMENT_CENTER
	b_time = lbl("3:00", 30)
	b_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_pct = lbl("0 %", 26, C_GOLD)
	b_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_stars = Stars.new(0, false)
	trv.add_child(b_time)
	trv.add_child(b_pct)
	trv.add_child(b_stars)
	tr.add_child(trv)
	bat_hud.add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	b_cards = HBoxContainer.new()
	b_cards.add_theme_constant_override("separation", 8)
	bat_hud.add_child(b_cards)
	var br := VBoxContainer.new()
	br.add_theme_constant_override("separation", 8)
	b_speed = btn("Vitesse x1", C_BLUE, func():
		main.speed = 2.0 if main.speed == 1.0 else 1.0
		b_speed.text = "Vitesse x%d" % int(main.speed), Vector2(150, 60), 18)
	br.add_child(b_speed)
	br.add_child(btn("Terminer", C_RED, func(): main.end_battle_now(), Vector2(150, 64)))
	bat_hud.add_child(br)
	br.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	br.position.y += 170
	b_hint = lbl("Touchez le terrain hors de la zone rouge pour déployer — maintenez pour un déploiement continu", 22, Color("#d8ecff"))
	b_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bat_hud.add_child(b_hint)
	b_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	b_hint.position.y = 120
	bat_hud.visible = false

func _build_cards() -> void:
	for c in b_cards.get_children():
		c.queue_free()
	var bt = main.battle
	for u in D.UORD:
		if bt.avail.get(u, 0) <= 0:
			continue
		var card := _card_btn(Art.uthumb(u), D.U[u].n, func(): bt.sel = u; refresh_battle())
		card.set_meta("u", u)
		b_cards.add_child(card)
	if bt.has_strike:
		var card := _card_btn(Art.tex("ui/ic_et"), "Frappe", func():
			if bt.strike:
				bt.sel = "strike"
			refresh_battle())
		card.set_meta("u", "strike")
		b_cards.add_child(card)
	_place_cards.call_deferred()

func _place_cards() -> void:
	b_cards.reset_size()
	var vs := root.get_viewport_rect().size
	b_cards.position = Vector2((vs.x - b_cards.size.x) / 2, vs.y - b_cards.size.y - 14)

func _card_btn(tex: Texture2D, name: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 138)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.play("tap"); cb.call())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	var ic := TextureRect.new()
	ic.texture = tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var n := lbl(name, 16)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var c := lbl("", 22, C_GOLD)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.name = "count"
	v.add_child(c)
	b.add_child(v)
	return b

func refresh_battle() -> void:
	var bt = main.battle
	if bt == null:
		return
	b_name.text = bt.name
	for card in b_cards.get_children():
		var u: String = card.get_meta("u")
		var n: int = bt.strike if u == "strike" else bt.avail.get(u, 0)
		var cnt: Label = card.find_child("count", true, false)
		if cnt:
			cnt.text = ("x%d" % n) if u != "strike" else ("prête" if n else "utilisée")
		var selc: bool = u == bt.sel
		var col := Color("#1d3a7a") if n > 0 else Color("#2a2a36")
		var s := sbox(col, C_GOLD if selc else Color(1, 1, 1, .25), 14, 5 if selc else 2, 6)
		for st in ["normal", "hover", "pressed", "disabled"]:
			card.add_theme_stylebox_override(st, s)
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.modulate = Color(1, 1, 1, 1 if n > 0 else .45)
	if bt.deployed_any:
		b_hint.visible = false

func refresh_battle_live() -> void:
	var bt = main.battle
	if bt == null:
		return
	var t := maxi(0, int(ceil(bt.t_left)))
	b_time.text = "%d:%02d" % [t / 60, t % 60]
	b_pct.text = "%d %%" % int(floor(100.0 * bt.des / bt.total))
	b_stars.set_n(bt.stars())
	b_loot.text = "Butin : %s cristal · %s plasma" % [D.fmt(bt.got.cr), D.fmt(bt.got.pl)]
	if Engine.get_process_frames() % 10 == 0:
		refresh_battle()

func show_result(r: Dictionary) -> void:
	var win: bool = r.stars > 0
	open_modal("Victoire !" if win else "Défaite", "result")
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	var st := Stars.new(r.stars, true)
	st.custom_minimum_size = Vector2(300, 90)
	var sc := CenterContainer.new()
	sc.add_child(st)
	v.add_child(sc)
	var p := lbl("%d %% détruit" % r.pct, 40, C_GOLD)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(p)
	var nm := lbl(r.name, 22, Color("#bcd6ff"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 30)
	h.add_child(cost_row("cr", r.cr, 30))
	h.add_child(cost_row("pl", r.pl, 30))
	if r.et:
		var e := cost_row("et", r.et, 30)
		e.get_child(0).text = "+%d" % r.et
		h.add_child(e)
	v.add_child(h)
	var info := "+%d XP  ·  troupes engagées : %d" % [r.xp, r.used]
	if r.tro:
		info += "  ·  trophées : %s%d" % ["+" if r.tro > 0 else "", r.tro]
	var il := lbl(info, 20)
	il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(il)
	var c := CenterContainer.new()
	c.add_child(btn("Retour à la colonie", C_GREEN, func(): main.go_home(), Vector2(320, 76), 24))
	v.add_child(c)
	modal_body.add_child(v)
	modal_layer.get_child(0).mouse_filter = Control.MOUSE_FILTER_STOP

# ------------------------------------------------------------------ fenêtres
func _build_modal() -> void:
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(modal_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, .03, .6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and modal_kind != "result":
			close_modal())
	modal_layer.add_child(dim)
	modal_panel = panel(Color(0.04, 0.06, 0.16, .97), C_EDGE, 22)
	modal_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(modal_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	modal_panel.add_child(v)
	var top := HBoxContainer.new()
	modal_title = lbl("", 32, C_EDGE)
	top.add_child(modal_title)
	top.add_child(spacer())
	var x := btn("Fermer", C_RED, func(): close_modal(), Vector2(130, 56), 20)
	x.name = "close"
	top.add_child(x)
	v.add_child(top)
	modal_scroll = ScrollContainer.new()
	modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(modal_scroll)
	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation", 12)
	modal_scroll.add_child(modal_body)
	modal_layer.visible = false

func open_modal(title: String, kind: String, arg = null) -> void:
	modal_kind = kind
	modal_arg = arg
	modal_title.text = title
	for c in modal_body.get_children():
		modal_body.remove_child(c)
		c.queue_free()
	var vs := root.get_viewport_rect().size
	var m := Vector2(maxf(40, vs.x * .06), maxf(24, vs.y * .05))
	if kind in ["fill", "result", "info"]:
		m = Vector2(maxf(40, (vs.x - 820) / 2), maxf(24, (vs.y - 560) / 2))
	modal_panel.offset_left = m.x
	modal_panel.offset_right = -m.x
	modal_panel.offset_top = m.y
	modal_panel.offset_bottom = -m.y
	modal_panel.find_child("close", true, false).visible = kind != "result"
	modal_layer.visible = true
	if kind != "result":
		Sfx.play("open")

func close_modal() -> void:
	modal_layer.visible = false
	modal_kind = ""

func _rebuild_modal() -> void:
	var sc := modal_scroll.scroll_vertical
	match modal_kind:
		"army":
			open_army()
		"lab":
			open_lab()
		"missions":
			open_missions()
		"shop":
			open_shop(modal_arg)
		"fill":
			open_fill(modal_arg)
	modal_scroll.set_deferred("scroll_vertical", sc)

func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g

func _cols(w: float) -> int:
	var vs := root.get_viewport_rect().size
	return maxi(2, int((vs.x * .88 - 40) / w))

func _card(w := 230.0, h := 290.0, col := Color(0.09, 0.13, 0.3, 1)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", sbox(col, Color(C_EDGE, .4), 16, 2, 8))
	b.add_theme_stylebox_override("hover", sbox(col.lightened(.08), Color(C_EDGE, .8), 16, 2, 8))
	b.add_theme_stylebox_override("pressed", sbox(col.darkened(.1), C_GOLD, 16, 3, 8))
	b.add_theme_stylebox_override("disabled", sbox(Color(0.1, 0.1, 0.14), Color(1, 1, 1, .15), 16, 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var v := VBoxContainer.new()
	v.name = "v"
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	return b

func _thumb(tex: Texture2D, h := 150.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(0, h)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _clbl(t: String, sz := 20, col := Color.WHITE) -> Label:
	var l := lbl(t, sz, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

# --- boutique
const SHOP_TABS := {"res": ["Ressources", ["mine", "reactor", "silo", "tank"]],
	"def": ["Défenses", ["laser", "cannon", "missile", "arc", "wall"]],
	"army": ["Armée", ["yard", "camp", "lab"]], "other": ["Drones", ["hub"]]}

func open_shop(tab = "res") -> void:
	open_modal("Boutique", "shop", tab)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for k in SHOP_TABS:
		var kk: String = k
		tabs.add_child(btn(SHOP_TABS[k][0], C_BLUE if k == tab else C_GREY, func(): open_shop(kk), Vector2(170, 56), 20))
	modal_body.add_child(tabs)
	var g := _grid(_cols(244))
	modal_body.add_child(g)
	for t in SHOP_TABS[tab][1]:
		var d: Dictionary = D.B[t]
		var c := _card()
		var v: VBoxContainer = c.get_node("v")
		v.add_child(_thumb(Art.thumb(t)))
		v.add_child(_clbl(d.n, 20))
		var n := G.count(t)
		var l := G.lim(t)
		var locked := l == 0
		var full := n >= l
		var cost := G.build_cost(t)
		if locked:
			var need := 1
			for i in 8:
				if d.lim[i] > 0:
					need = i + 1
					break
			v.add_child(_clbl("Noyau niveau %d requis" % need, 17, Color("#ff9a8a")))
			c.disabled = true
		elif full:
			v.add_child(_clbl("Limite atteinte (%d/%d)" % [n, l], 17, Color("#ffd28a")))
			c.disabled = true
		else:
			v.add_child(cost_row(d.res, cost, 22, G.can_afford(d.res, cost)))
			var tm := D.b_time(t, 1)
			v.add_child(_clbl("%d/%d  ·  %s" % [n, l, "instantané" if tm == 0 else D.fmt_t(tm)], 17, Color("#bcd6ff")))
			var tt: String = t
			c.pressed.connect(func():
				Sfx.play("tap")
				close_modal()
				main.start_placement(tt))
		g.add_child(c)

# --- infos bâtiment
func open_info(b: Dictionary) -> void:
	var d: Dictionary = D.B[b.t]
	open_modal("%s — niveau %d" % [d.n, b.l], "info")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var tr := _thumb(Art.thumb(b.t, b.l), 220)
	tr.custom_minimum_size = Vector2(260, 220)
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var desc := lbl(d.d, 20, Color("#d8e6ff"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var lines := ["Points de structure : %s" % D.fmt(D.hp_of(b.t, b.l))]
	if d.has("prod"):
		lines.append("Production : %s / heure" % D.fmt(D.prod_rate(b.l)))
		lines.append("Réserve max : %s" % D.fmt(D.prod_cap(b.l)))
	if d.has("store"):
		lines.append("Capacité : %s" % D.fmt(D.store_cap(b.l)))
	if b.t == "core":
		lines.append("Capacité du Noyau : %s de chaque" % D.fmt(D.core_cap(b.l)))
	if b.t == "camp":
		lines.append("Capacité d'armée : %d" % D.camp_cap(b.l))
	if d.cat == "def":
		lines.append("Dégâts par tir : %d  ·  cadence %.2fs" % [D.dmg_of(b.t, b.l), d.rate])
		lines.append("Portée : %s  ·  cibles : %s" % [d.rng, "air et sol" if d.get("air") and d.get("gnd") else ("sol" if d.get("gnd") else "air")])
	if b.l < d.max and b.t != "rock":
		lines.append("Prochain niveau : %s %s  ·  %s" % [D.fmt(D.up_cost(b.t, b.l + 1)), D.RES_NAME[d.res],
			"instantané" if D.b_time(b.t, b.l + 1) == 0 else D.fmt_t(D.b_time(b.t, b.l + 1))])
	for s in lines:
		v.add_child(lbl(s, 20))
	h.add_child(v)
	modal_body.add_child(h)

# --- armée
func open_army() -> void:
	open_modal("Armée", "army")
	var cap := G.army_cap()
	var used := G.army_used()
	var q := G.queued()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.add_child(lbl("Capacité :  %d%s / %d" % [used, (" (+%d)" % q) if q else "", cap], 24))
	var pb := bar(C_GREEN, 18)
	pb.value = 100.0 * used / maxf(1, cap)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pb)
	modal_body.add_child(top)
	# armée actuelle
	var cur := HBoxContainer.new()
	cur.add_theme_constant_override("separation", 14)
	cur.add_child(lbl("Prête :", 20, Color("#bcd6ff")))
	for u in D.UORD:
		var n := int(G.S.army.get(u, 0))
		if n > 0:
			cur.add_child(icon(Art.unit_name(u, 7, 0), 52))
			cur.add_child(lbl("x%d" % n, 22, C_GOLD))
	modal_body.add_child(cur)
	# file d'assemblage
	if not G.S.q.is_empty():
		var qh := HBoxContainer.new()
		qh.add_theme_constant_override("separation", 8)
		qh.add_child(lbl("File :", 20, Color("#bcd6ff")))
		var groups := []
		for u in G.S.q:
			if groups.size() and groups[-1][0] == u:
				groups[-1][1] += 1
			else:
				groups.append([u, 1])
		var idx := 0
		for gi in groups.size():
			var gr: Array = groups[gi]
			idx += gr[1]
			var last := idx - 1
			var c := _card(90, 100)
			var v: VBoxContainer = c.get_node("v")
			v.add_child(_thumb(Art.uthumb(gr[0]), 56))
			v.add_child(_clbl("x%d" % gr[1], 18, C_GOLD))
			c.pressed.connect(func(): G.unqueue(last))
			qh.add_child(c)
		qh.add_child(spacer())
		var rem := G.train_remaining()
		qh.add_child(btn("Terminer  %s\n%s" % [D.fmt_t(rem), "gratuit" if G.infinite() else "%d éther" % D.speed_cost(rem)],
			C_GREEN, func(): G.speed_train(), Vector2(190, 80), 18))
		modal_body.add_child(qh)
	var g := _grid(_cols(214))
	modal_body.add_child(g)
	var yl := G.yard_lvl()
	for u in D.UORD:
		var d: Dictionary = D.U[u]
		var c := _card(200, 270)
		var v: VBoxContainer = c.get_node("v")
		v.add_child(_thumb(Art.uthumb(u), 120))
		v.add_child(_clbl("%s  niv. %d" % [d.n, G.ulv(u)], 19))
		if d.yard > yl:
			v.add_child(_clbl("Chantier niveau %d requis" % d.yard, 16, Color("#ff9a8a")))
			c.disabled = true
		else:
			v.add_child(cost_row("pl", d.cost, 20, G.S.res.pl >= d.cost))
			v.add_child(_clbl("%ss  ·  place %d" % [d.t, d.sp], 16, Color("#bcd6ff")))
			var uu: String = u
			c.pressed.connect(func(): G.train(uu))
		g.add_child(c)
	var tip := lbl("Touchez une unité pour l'ajouter à la file, touchez la file pour annuler.", 18, Color("#8fa8d8"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(tip)

# --- laboratoire
func open_lab() -> void:
	open_modal("Laboratoire xéno", "lab")
	if G.S.rs != null:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.add_child(icon(Art.unit_name(G.S.rs.u, 7, 0), 64))
		var rem := float(G.S.rs.end) - G.now()
		h.add_child(lbl("Recherche : %s niveau %d  ·  %s" % [D.U[G.S.rs.u].n, G.S.rs.l, D.fmt_t(rem)], 22))
		h.add_child(spacer())
		h.add_child(btn("Terminer\n%s" % ("gratuit" if G.infinite() else "%d éther" % D.speed_cost(rem)), C_GREEN,
			func(): G.speed_research(), Vector2(170, 76), 18))
		modal_body.add_child(h)
	var g := _grid(_cols(214))
	modal_body.add_child(g)
	for u in D.UORD:
		var d: Dictionary = D.U[u]
		var l := G.ulv(u)
		var c := _card(200, 290)
		var v: VBoxContainer = c.get_node("v")
		v.add_child(_thumb(Art.uthumb(u), 120))
		v.add_child(_clbl("%s  niv. %d" % [d.n, l], 19))
		v.add_child(_clbl("PV %d · dégâts %d" % [D.u_hp(u, l), D.u_dmg(u, l)], 15, Color("#bcd6ff")))
		if d.yard > G.yard_lvl():
			v.add_child(_clbl("Unité verrouillée", 16, Color("#ff9a8a")))
			c.disabled = true
		elif l >= 6:
			v.add_child(_clbl("Niveau maximum", 16, C_GOLD))
			c.disabled = true
		elif l >= G.u_max():
			v.add_child(_clbl("Améliorez le laboratoire", 16, Color("#ffd28a")))
			c.disabled = true
		else:
			v.add_child(cost_row("pl", D.res_cost(u, l), 20, G.S.res.pl >= D.res_cost(u, l)))
			v.add_child(_clbl(D.fmt_t(D.res_time(l)), 16, Color("#bcd6ff")))
			var uu: String = u
			c.pressed.connect(func(): G.research(uu))
			c.disabled = G.S.rs != null
		g.add_child(c)

# --- carte galactique
func open_sectors() -> void:
	open_modal("Carte galactique", "sectors")
	var raid := panel(Color(0.2, 0.05, 0.1, .9), Color("#ff6a5a"), 16)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 16)
	var pl := Planet.new(0.98, 80)
	rh.add_child(pl)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(lbl("Exploration libre", 24, Color("#ffb0a0")))
	var rd := lbl("Pillez un avant-poste pirate adapté à votre Noyau et gagnez des trophées.", 18, Color("#e0d0d8"))
	rd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(rd)
	rh.add_child(rv)
	rh.add_child(btn("Trouver une cible\n%s plasma" % D.fmt(G.raid_cost()), C_RED, func(): main.start_battle("raid", 0), Vector2(230, 80), 19))
	raid.add_child(rh)
	modal_body.add_child(raid)
	var g := _grid(_cols(200))
	modal_body.add_child(g)
	var unlocked := true
	for i in range(1, 25):
		var st := G.sec_stars(i)
		var c := _card(186, 250)
		var v: VBoxContainer = c.get_node("v")
		var pc := CenterContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(Planet.new(fmod(i * 47 / 360.0, 1.0), 86))
		v.add_child(pc)
		v.add_child(_clbl("%d · %s" % [i, D.SECT[i - 1]], 18))
		var sc := CenterContainer.new()
		sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sc.add_child(Stars.new(st))
		v.add_child(sc)
		if not unlocked:
			v.add_child(_clbl("Verrouillé", 16, Color("#8890a8")))
			c.disabled = true
		else:
			v.add_child(_clbl("Noyau conseillé : %d" % mini(8, 1 + (i - 1) / 3), 15, Color("#bcd6ff")))
			var ii := i
			c.pressed.connect(func(): Sfx.play("tap"); main.start_battle("sector", ii))
		g.add_child(c)
		if st == 0:
			unlocked = false

# --- missions
func open_missions() -> void:
	open_modal("Missions", "missions")
	for i in G.MIS.size():
		var m: Array = G.MIS[i]
		var done: bool = i in G.S.mc
		var ok := G.mis_ok(i)
		var p := panel(Color(0.08, 0.12, 0.28, .95) if not done else Color(0.06, 0.08, 0.12, .9), Color(C_EDGE, .3), 12)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.add_child(lbl(m[0], 22, Color.WHITE if not done else Color(1, 1, 1, .45)))
		h.add_child(spacer())
		var r := cost_row("et", m[3], 22)
		r.get_child(0).text = "+%d" % m[3]
		h.add_child(r)
		if done:
			h.add_child(lbl("Réclamée", 20, Color("#8fa8d8")))
		elif ok:
			var ii: int = i
			h.add_child(btn("Réclamer", C_GREEN, func(): G.claim(ii), Vector2(150, 56), 20))
		else:
			h.add_child(lbl("En cours", 20, Color("#8fa8d8")))
		p.add_child(h)
		modal_body.add_child(p)

# --- réglages
func open_settings() -> void:
	open_modal("Réglages", "settings")
	var mk := func(t: String, key: String, on_change: Callable):
		var c := CheckButton.new()
		c.text = t
		c.button_pressed = G.S.get(key, true)
		c.add_theme_font_size_override("font_size", 26)
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(func(v):
			G.S[key] = v
			on_change.call()
			G.save_game()
			G.changed.emit())
		modal_body.add_child(c)
	mk.call("Effets sonores", "snd", func(): pass)
	mk.call("Musique", "mus", func(): Sfx.update_music())
	mk.call("Gemmes (éther) illimitées", "inf", func(): pass)
	var info := lbl("Avec les gemmes illimitées, terminer un chantier, un entraînement ou une recherche est gratuit et instantané, et l'éther permet de remplir vos réserves (touchez une barre de ressource).", 18, Color("#9fb4e0"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(info)
	var c := CenterContainer.new()
	c.add_child(btn("Nouvelle partie", C_RED, func(): _confirm_reset(), Vector2(260, 64), 20))
	modal_body.add_child(c)
	var cr := lbl("Nova Bastion — jeu original. Modèles 3D modélisés et rendus avec Blender, moteur Godot.", 16, Color("#6f80a8"))
	cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.add_child(cr)

func _confirm_reset() -> void:
	open_modal("Nouvelle partie ?", "info")
	var l := lbl("Toute la progression de la colonie sera effacée.", 22)
	modal_body.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	h.add_child(btn("Annuler", C_GREY, func(): open_settings(), Vector2(200, 64)))
	h.add_child(btn("Effacer", C_RED, func():
		G.reset_game()
		close_modal()
		main.go_home(), Vector2(200, 64)))
	modal_body.add_child(h)

# --- remplir une ressource
func open_fill(r: String) -> void:
	if r == "et":
		if G.infinite():
			toast("Gemmes illimitées activées", "good")
		else:
			toast("Gagnez de l'éther avec les missions, les astéroïdes et les secteurs", "info")
		return
	open_modal("Réserve de %s" % D.RES_NAME[r], "fill", r)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.add_child(lbl("%s / %s" % [D.fmt(G.S.res[r]), D.fmt(G.cap_of(r))], 30))
	var c := G.fill_cost(r)
	var t := "Remplir la réserve — " + ("gratuit (gemmes illimitées)" if G.infinite() else "%d éther" % c)
	var b := btn(t, C_GREEN, func(): G.fill(r), Vector2(420, 76), 22)
	b.disabled = c <= 0
	v.add_child(b)
	var tip := lbl("Augmentez la capacité avec des silos, des réservoirs et en améliorant le Noyau.", 18, Color("#9fb4e0"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tip)
	modal_body.add_child(v)

# ------------------------------------------------------------------ messages
func toast(text: String, kind := "info") -> void:
	var col: Color = {"good": Color(0.1, 0.45, 0.25, .95), "bad": Color(0.55, 0.1, 0.15, .95)}.get(kind, Color(0.1, 0.15, 0.35, .95))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(col, Color(1, 1, 1, .4), 14, 2, 16))
	var l := lbl(text, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.add_child(p)
	while toasts.get_child_count() > 3:
		toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, .4)
	tw.tween_callback(p.queue_free)
