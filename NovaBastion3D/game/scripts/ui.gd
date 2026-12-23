extends CanvasLayer
## Interface : HUD, sélection, boutique, armée (troupes, sorts, héros), laboratoire (unités, technologies),
## carte, missions (quotidiennes, hebdomadaires, succès), coffre, ligue, journal et rediffusions, alliance,
## réglages et sauvegarde, cinématique d'ouverture et tutoriel. S'adapte au portrait et au paysage.

var main
var root: Control
var th: Theme
var font_b: Font
var font_x: Font

# HUD colonie
var home_hud: Control
var res_bars := {}
var lvl_lbl: Label
var name_lbl: Label
var xp_bar: ProgressBar
var tro_lbl: Label
var league_ic: TextureRect
var drone_lbl: Label
var sel_panel: PanelContainer
var sel_title: Label
var sel_sub: Label
var sel_row: HFlowContainer
var place_bar: Control
var place_lbl: Label
var atk_btn: Button
var army_btn: Button
var shop_btn: Button
var bottom_right: HBoxContainer
var left_col: VBoxContainer
var right_col: VBoxContainer
var btn_quest: Button
var btn_chest: Button
var btn_journal: Button
var btn_league: Button
var btn_ally: Button
var btn_colony: Button
var badges := {}
var home_btns: Array = []
# HUD combat
var bat_hud: Control
var b_name: Label
var b_time: Label
var b_pct: Label
var b_stars
var b_loot: Label
var b_cards: HFlowContainer
var b_hint: Label
var b_speed: Button
var b_end: Button
var b_power: Button
var b_banner: PanelContainer
var b_banner_lbl: Label
var b_shield: ProgressBar
# fenêtres
var modal_layer: Control
var modal_dim: ColorRect
var modal_panel: PanelContainer
var modal_title: Label
var modal_body: VBoxContainer
var modal_scroll: ScrollContainer
var modal_kind := ""
var modal_arg = null
var toasts: VBoxContainer
var sel_key := ""
var last_result := {}
# cinématique et tutoriel
var intro_layer: Control
var intro_lbl: Label
var intro_title: Label
var tut_panel: PanelContainer
var tut_lbl: Label
var tut_ptr: Control
var tut_target = null
var tsec := 0.0

const C_PANEL := Color(0.05, 0.07, 0.18, 0.92)
const C_EDGE := Color("#3fd6ff")
const C_GOLD := Color("#ffc83a")
const C_GREEN := Color("#36d67a")
const C_RED := Color("#ff4a5a")
const C_BLUE := Color("#2f7bff")
const C_GREY := Color("#59607a")
const C_PURPLE := Color("#9b5bff")
const C_SUB := Color("#bcd6ff")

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
	var boss := false
	func _init(h: float, sz := 70.0, p_boss := false) -> void:
		hue = h
		boss = p_boss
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
		if boss:
			draw_arc(c, r * 1.25, 0, TAU, 40, Color(1, .3, .4, .9), 4)

## Pointeur animé du tutoriel.
class Pointer extends Control:
	var host
	func _draw() -> void:
		host._draw_pointer(self)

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
	_build_tutorial()
	_build_modal()
	_build_intro()
	toasts = VBoxContainer.new()
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(toasts)
	on_resize()

func _font(path: String) -> Font:
	var f = load(path)
	var fb = load("res://fonts/DejaVuSans-Bold.ttf")
	if f and fb:
		f.fallbacks = [fb]
	return f if f else ThemeDB.fallback_font

func vs() -> Vector2:
	return root.get_viewport_rect().size

func is_portrait() -> bool:
	var v := vs()
	return v.y > v.x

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

func wlbl(t: String, sz := 20, col := Color("#d8e6ff")) -> Label:
	var l := lbl(t, sz, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

func gain_row(r: String, n: float, sz := 26) -> HBoxContainer:
	var h := cost_row(r, absf(n), sz)
	(h.get_child(0) as Label).text = ("+" if n >= 0 else "−") + D.fmt(absf(n))
	if n < 0:
		(h.get_child(0) as Label).add_theme_color_override("font_color", Color("#ff9a8a"))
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

func hrow(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h

func centered(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc

func _badge(parent: Control, key: String, x := 58.0) -> void:
	var bd := PanelContainer.new()
	bd.add_theme_stylebox_override("panel", sbox(C_RED, Color.WHITE, 14, 2, 6))
	var l := lbl("", 18)
	bd.add_child(l)
	bd.position = Vector2(x, -10)
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bd.visible = false
	parent.add_child(bd)
	badges[key] = l

func _set_badge(key: String, n: int) -> void:
	var l: Label = badges[key]
	l.text = str(n)
	l.get_parent().visible = n > 0

## Petit bouton carré avec icône (colonnes latérales).
func side_btn(tex: String, t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(84, 84)
	b.focus_mode = Control.FOCUS_NONE
	var st := sbox(Color(0.06, 0.09, 0.22, .92), Color(C_EDGE, .6), 18, 2, 4)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sbox(Color(0.1, 0.14, 0.3, .95), C_EDGE, 18, 2, 4))
	b.add_theme_stylebox_override("pressed", sbox(Color(0.04, 0.06, 0.14, .95), C_GOLD, 18, 3, 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	var ic := icon(tex, 48)
	ic.name = "ic"
	ic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(ic)
	var l := lbl(t, 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	b.add_child(v)
	b.pressed.connect(func(): Sfx.play("tap"); cb.call())
	return b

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
	vb.custom_minimum_size = Vector2(200, 0)
	name_lbl = lbl("Commandant", 20, C_EDGE)
	vb.add_child(name_lbl)
	xp_bar = bar(C_PURPLE, 12)
	vb.add_child(xp_bar)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 4)
	league_ic = icon("ui/league0", 26)
	r2.add_child(league_ic)
	tro_lbl = lbl("0", 18, C_GOLD)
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
		v.custom_minimum_size = Vector2(200, 0)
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
	# colonne gauche
	left_col = VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 10)
	btn_quest = side_btn("ui/ic_et", "Missions", func(): open_missions("d"))
	_badge(btn_quest, "quest")
	btn_chest = side_btn("ui/chest0", "Coffre", func(): open_chest())
	_badge(btn_chest, "chest")
	btn_league = side_btn("ui/league0", "Ligue", func(): open_league())
	btn_journal = side_btn("u/p_cruiser_d7_f0", "Journal", func(): open_journal())
	_badge(btn_journal, "journal")
	for b in [btn_quest, btn_chest, btn_league, btn_journal]:
		left_col.add_child(b)
	home_hud.add_child(left_col)
	left_col.position = Vector2(16, 124)
	home_btns.append(left_col)
	# colonne droite
	right_col = VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 10)
	btn_ally = side_btn("u/hero_d7_f0", "Alliance", func(): open_alliance())
	btn_colony = side_btn("b/naval_p1", "Avant-poste", func(): main.switch_colony())
	var bset := side_btn("b/hub_p0", "Réglages", func(): open_settings())
	for b in [btn_ally, btn_colony, bset]:
		right_col.add_child(b)
	home_hud.add_child(right_col)
	home_btns.append(right_col)
	# boutons du bas
	atk_btn = btn("ATTAQUER", Color("#e8641e"), func(): open_sectors(), Vector2(190, 110), 30)
	home_hud.add_child(atk_btn)
	home_btns.append(atk_btn)
	bottom_right = HBoxContainer.new()
	bottom_right.add_theme_constant_override("separation", 10)
	army_btn = btn("Armée", C_BLUE, func(): open_army("units"), Vector2(140, 90), 24)
	shop_btn = btn("BOUTIQUE", C_GREEN.darkened(.1), func(): open_shop("res"), Vector2(180, 100), 26)
	bottom_right.add_child(army_btn)
	bottom_right.add_child(shop_btn)
	home_hud.add_child(bottom_right)
	home_btns.append(bottom_right)
	# panneau de sélection
	sel_panel = panel()
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sel_title = lbl("", 26)
	sel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_sub = lbl("", 18, C_SUB)
	sel_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel_row = HFlowContainer.new()
	sel_row.alignment = FlowContainer.ALIGNMENT_CENTER
	sel_row.add_theme_constant_override("h_separation", 10)
	sel_row.add_theme_constant_override("v_separation", 10)
	sv.add_child(sel_title)
	sv.add_child(sel_sub)
	sv.add_child(sel_row)
	sel_panel.add_child(sv)
	home_hud.add_child(sel_panel)
	sel_panel.visible = false
	# barre de placement
	var pb := panel()
	var pv := VBoxContainer.new()
	place_lbl = lbl("", 22)
	place_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(place_lbl)
	var ph := hrow(14)
	ph.add_child(btn("Annuler", C_RED, func(): main.cancel_place(), Vector2(160, 70)))
	ph.add_child(btn("Placer", C_GREEN, func(): main.confirm_place(), Vector2(160, 70)))
	pv.add_child(ph)
	pb.add_child(pv)
	place_bar = pb
	home_hud.add_child(pb)
	pb.visible = false

## Recalcule les positions qui dépendent de la taille de l'écran (portrait / paysage).
func on_resize() -> void:
	if root == null:
		return
	var v := vs()
	atk_btn.reset_size()
	atk_btn.position = Vector2(18, v.y - atk_btn.size.y - 18)
	bottom_right.reset_size()
	bottom_right.position = Vector2(v.x - bottom_right.size.x - 18, v.y - bottom_right.size.y - 18)
	right_col.reset_size()
	right_col.position = Vector2(v.x - right_col.size.x - 16, 250)
	if is_portrait():
		left_col.position = Vector2(16, 250)
	else:
		left_col.position = Vector2(16, 124)
	toasts.custom_minimum_size = Vector2(minf(600, v.x - 40), 0)
	toasts.position = Vector2((v.x - toasts.custom_minimum_size.x) / 2, 120 if not is_portrait() else 260)
	tut_panel.custom_minimum_size.x = minf(640, v.x - 220)
	tut_panel.reset_size()
	tut_panel.position = Vector2((v.x - tut_panel.size.x) / 2, 14 if not is_portrait() else 250)
	if sel_panel.visible:
		_place_sel()
	if place_bar.visible:
		_center_bottom(place_bar)
	if bat_hud.visible:
		_place_cards()
	b_banner.reset_size()
	b_banner.position = Vector2((v.x - b_banner.size.x) / 2, 14 if not is_portrait() else 200)
	if modal_layer.visible and modal_kind != "":
		_fit_modal()

func _center_bottom(c: Control, margin := 18.0) -> void:
	c.reset_size()
	var v := vs()
	c.position = Vector2((v.x - c.size.x) / 2, v.y - c.size.y - margin)

func _place_sel() -> void:
	var v := vs()
	var n := sel_row.get_child_count()
	var w := minf(n * 152.0, v.x - 70)
	sel_row.custom_minimum_size = Vector2(w, 0)
	sel_panel.reset_size()
	var bottom := 140.0 if not is_portrait() else 150.0
	sel_panel.position = Vector2((v.x - sel_panel.size.x) / 2, v.y - sel_panel.size.y - bottom)

func set_mode(m: String) -> void:
	home_hud.visible = m == "home"
	bat_hud.visible = m == "battle"
	intro_layer.visible = m == "intro"
	close_modal()
	if m == "battle":
		_build_cards()
		refresh_battle()
		var bt = main.battle
		b_hint.visible = not bt.watch
		b_banner.visible = bt.watch
		b_banner_lbl.text = "REDIFFUSION" if bt.replay else "DÉFENSE — les pirates attaquent la colonie !"
		b_shield.visible = bt.defense and bt.shield_max > 0
		b_speed.text = "Vitesse x1"
		b_end.text = "Quitter" if bt.replay else ("Passer" if bt.defense else "Terminer")
		b_power.visible = false
		on_resize.call_deferred()
	elif m == "home":
		show_selection({})
		refresh()
		on_resize.call_deferred()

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
	name_lbl.text = G.S.name + ("  ·  Avant-poste" if G.at_outpost() else "")
	xp_bar.value = 100.0 * G.S.xp / D.xp_need(G.S.lvl)
	tro_lbl.text = "%d  %s" % [G.S.tro, D.LEAGUES[G.league()][0]]
	var lt := Art.tex("ui/league%d" % G.league())
	league_ic.texture = lt
	(btn_league.find_child("ic", true, false) as TextureRect).texture = lt
	drone_lbl.text = "Drones %d/%d" % [G.hubs() - G.busy_n(), G.hubs()]
	_set_badge("quest", G.tasks_claimable())
	_set_badge("chest", 1 if G.chest_ready() else 0)
	_set_badge("journal", int(G.S.newlog))
	(btn_chest.find_child("ic", true, false) as TextureRect).texture = Art.tex("ui/chest0" if G.chest_ready() else "ui/chest1")
	btn_colony.visible = G.S.out
	(btn_colony.find_child("ic", true, false) as TextureRect).texture = Art.tex("b/core_p1" if G.at_outpost() else "b/naval_p1")
	(btn_colony.get_child(0).get_child(1) as Label).text = "Colonie" if G.at_outpost() else "Avant-poste"
	atk_btn.disabled = false
	if main.sel_id >= 0:
		show_selection(G.by_id(main.sel_id), true)
	if modal_kind in ["army", "lab", "missions", "shop", "fill", "chest"]:
		_rebuild_modal()

func refresh_live() -> void:
	refresh()

## Appelé une fois au démarrage (hors cinématique) : coffre du jour.
func after_load() -> void:
	if int(G.S.tut) < 0 and G.chest_ready():
		open_chest()

# ------------------------------------------------------------------ sélection
func show_selection(b: Dictionary, soft := false) -> void:
	if b.is_empty() or main.P != null:
		sel_panel.visible = false
		sel_key = ""
		return
	var d: Dictionary = D.B[b.t]
	var key := "%d|%d|%s|%d|%s|%s" % [b.id, b.l, b.busy != null, int(b.store), G.S.res.hash(), is_portrait()]
	if soft and key == sel_key and b.busy == null:
		return
	sel_key = key
	sel_title.text = d.n if b.t == "rock" else "%s  ·  niveau %d" % [d.n, b.l]
	var sub := ""
	if b.busy != null:
		sub = "Amélioration vers le niveau %d : %s" % [b.busy.to, D.fmt_t(float(b.busy.end) - G.now())]
	elif d.has("prod"):
		var ext := 1.0 + 0.12 * G.tech("extract")
		sub = "Production : %s/h  ·  en réserve %s / %s" % [D.fmt(D.prod_rate(b.l) * ext), D.fmt(b.store), D.fmt(D.prod_cap(b.l) * ext)]
	elif d.has("store"):
		sub = "Capacité : %s" % D.fmt(D.store_cap(b.l))
	elif b.t == "camp":
		sub = "Capacité d'armée : %d" % D.camp_cap(b.l)
	elif d.cat == "def":
		sub = "Dégâts : %d / tir  ·  portée %s" % [D.dmg_of(b.t, b.l) * (1 + .06 * G.tech("optics")), d.rng]
	elif d.cat == "trap":
		sub = "Piège invisible pour les pirates"
	elif b.t == "forge":
		sub = "Emplacements de sorts : %d" % G.spell_cap()
	elif b.t == "naval":
		sub = "Assemblage +%d %%  ·  +%d places d'armée" % [15 * b.l, 5 * b.l]
	elif b.t == "shield":
		sub = "Absorbe %s dégâts pendant les raids" % D.fmt(800 * b.l)
	sel_sub.text = sub
	for c in sel_row.get_children():
		sel_row.remove_child(c)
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
			a.name = "upgrade"
			if w != "":
				a.modulate = Color(1, 1, 1, .6)
			sel_row.add_child(a)
		if b.t == "wall" and b.busy == null and b.l < d.max:
			var row := G.wall_row(b)
			if row.size() > 1:
				sel_row.add_child(_action("Rangée de %d\n%s cristal" % [row.size(), D.fmt(G.row_cost(row))], C_PURPLE,
					func(): G.upgrade_row(G.wall_row(b))))
		if d.has("prod"):
			sel_row.add_child(_action("Récolter", D.RES_COL[d.prod].darkened(.35), func(): G.collect(b)))
		if b.t == "yard" or b.t == "camp" or b.t == "naval":
			sel_row.add_child(_action("Entraîner", C_BLUE, func(): open_army("units")))
		if b.t == "forge" and b.l > 0:
			sel_row.add_child(_action("Sorts", C_PURPLE, func(): open_army("spells")))
		if b.t == "lab" and b.l > 0:
			sel_row.add_child(_action("Recherche", C_PURPLE, func(): open_lab("units")))
		if b.t == "core":
			sel_row.add_child(_action("Héroïne", C_GOLD.darkened(.3), func(): open_army("hero")))
		if b.t != "core":
			sel_row.add_child(_action("Déplacer", C_GREY, func(): main.start_placement(b.t, b)))
	sel_panel.visible = true
	_place_sel.call_deferred()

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
	b_name = lbl("", 22, Color("#ffb0a0"))
	b_loot = lbl("", 19)
	tv.add_child(b_name)
	tv.add_child(b_loot)
	b_shield = bar(Color("#46eaff"), 12)
	b_shield.custom_minimum_size = Vector2(260, 12)
	tv.add_child(b_shield)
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
	b_cards = HFlowContainer.new()
	b_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	b_cards.add_theme_constant_override("h_separation", 8)
	b_cards.add_theme_constant_override("v_separation", 8)
	bat_hud.add_child(b_cards)
	var br := VBoxContainer.new()
	br.add_theme_constant_override("separation", 8)
	b_speed = btn("Vitesse x1", C_BLUE, func():
		var bt = main.battle
		var steps := [1.0, 2.0, 4.0] if bt and bt.watch else [1.0, 2.0]
		var i := steps.find(main.speed)
		main.speed = steps[(i + 1) % steps.size()]
		b_speed.text = "Vitesse x%d" % int(main.speed), Vector2(150, 60), 18)
	br.add_child(b_speed)
	b_end = btn("Terminer", C_RED, func(): main.end_battle_now(), Vector2(150, 64))
	br.add_child(b_end)
	bat_hud.add_child(br)
	br.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	br.position.y += 170
	b_power = btn("ONDE NOVA", Color("#d89a1a"), func():
		if main.battle and main.battle.use_power():
			b_power.visible = false, Vector2(170, 76), 22)
	bat_hud.add_child(b_power)
	b_power.visible = false
	b_hint = lbl("Touchez le terrain hors de la zone rouge pour déployer — maintenez pour un déploiement continu", 22, Color("#d8ecff"))
	b_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bat_hud.add_child(b_hint)
	b_banner = panel(Color(0.3, 0.05, 0.1, .9), Color("#ff6a5a"), 14)
	b_banner_lbl = lbl("", 22, Color("#ffd0c8"))
	b_banner.add_child(b_banner_lbl)
	bat_hud.add_child(b_banner)
	bat_hud.visible = false

func _build_cards() -> void:
	for c in b_cards.get_children():
		b_cards.remove_child(c)
		c.queue_free()
	var bt = main.battle
	if bt.watch:
		return
	if bt.avail.get("hero", 0) > 0:
		_add_card("hero", Art.uthumb("hero"), "Vega")
	for u in D.UORD:
		if bt.avail.get(u, 0) > 0:
			_add_card(u, Art.uthumb(u), D.U[u].n)
	for u in D.UORD:
		if bt.avail.get("r_" + u, 0) > 0:
			_add_card("r_" + u, Art.uthumb(u), "Renfort")
	for k in D.SORD:
		if bt.spells.get(k, 0) > 0:
			_add_card("s_" + k, Art.tex("ui/sp_" + k), D.SPELLS[k].n)
	if bt.has_strike:
		_add_card("strike", Art.tex("ui/ic_et"), "Frappe")

func _add_card(key: String, tex: Texture2D, nm: String) -> void:
	var bt = main.battle
	var card := _card_btn(tex, nm, func():
		bt.sel = key
		refresh_battle())
	card.set_meta("u", key)
	b_cards.add_child(card)

func _place_cards() -> void:
	var v := vs()
	var n := b_cards.get_child_count()
	var per := maxi(1, int((v.x - 30) / 108))
	var w := minf(n, per) * 108.0
	var rows := int(ceil(float(n) / per))
	var h := rows * 128.0 + maxi(0, rows - 1) * 8.0
	b_cards.custom_minimum_size = Vector2(w, h)
	b_cards.size = Vector2(w, h)
	b_cards.position = Vector2((v.x - w) / 2, v.y - h - 14)
	b_power.position = Vector2(18, b_cards.position.y - 90) if is_portrait() else Vector2(18, v.y - 230)
	b_hint.custom_minimum_size = Vector2(minf(900, v.x - 60), 0)
	b_hint.reset_size()
	b_hint.position = Vector2((v.x - b_hint.size.x) / 2, 120 if not is_portrait() else 230)

func _card_btn(tex: Texture2D, name: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 128)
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
	var n := lbl(name, 15)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var c := lbl("", 20, C_GOLD)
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
		var n: int = 0
		var txt := ""
		if u == "strike":
			n = bt.strike
			txt = "prête" if n else "utilisée"
		elif u.begins_with("s_"):
			n = bt.spells.get(u.substr(2), 0)
			txt = "x%d" % n
		elif u == "hero":
			n = bt.avail.get("hero", 0)
			txt = "niv. %d" % bt.hero_lv if n else "au combat"
		else:
			n = bt.avail.get(u, 0)
			txt = "x%d" % n
		var cnt: Label = card.find_child("count", true, false)
		if cnt:
			cnt.text = txt
		var selc: bool = u == bt.sel
		var col := Color("#1d3a7a") if n > 0 else Color("#2a2a36")
		if u.begins_with("s_") and n > 0:
			col = Color("#3a1d6a")
		elif u == "hero" and n > 0:
			col = Color("#6a4a10")
		elif u.begins_with("r_") and n > 0:
			col = Color("#16504a")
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
	b_pct.text = "%d %%" % bt.pct()
	b_stars.set_n(bt.stars())
	if bt.defense:
		b_loot.text = "Pertes : %s cristal · %s plasma" % [D.fmt(bt.got.cr), D.fmt(bt.got.pl)]
		if bt.shield_max > 0:
			b_shield.value = 100.0 * bt.shield / bt.shield_max
	elif bt.mode == "pvp":
		b_loot.text = "Défi amical — sans butin"
	else:
		b_loot.text = "Butin : %s cristal · %s plasma" % [D.fmt(bt.got.cr), D.fmt(bt.got.pl)]
	var pw: bool = bt.power == 1 and bt.hero != null and bt.hero.hp > 0 and not bt.watch and not bt.over
	if pw != b_power.visible:
		b_power.visible = pw
	if pw:
		b_power.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.3, .9), .5 + .5 * sin(tsec * 6))
	if Engine.get_process_frames() % 10 == 0:
		refresh_battle()

func show_result(r: Dictionary) -> void:
	last_result = r
	var win: bool = r.stars > 0
	var title := "Victoire !" if win else "Défaite"
	if r.mode == "defense":
		title = "Raid repoussé !" if r.stars == 0 else "La colonie a été pillée"
		win = r.stars == 0
	if r.replay:
		title = "Fin de la rediffusion"
	open_modal(title, "result")
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	var st := Stars.new(r.stars, true)
	st.custom_minimum_size = Vector2(300, 90)
	v.add_child(centered(st))
	var p := lbl("%d %% détruit" % r.pct, 40, C_GOLD if win or r.mode != "defense" else Color("#ff9a8a"))
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(p)
	var nm := lbl(r.name, 22, C_SUB)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	if not r.replay:
		var h := hrow(30)
		if r.mode != "pvp":
			h.add_child(gain_row("cr", r.cr, 30))
			h.add_child(gain_row("pl", r.pl, 30))
		if r.et:
			h.add_child(gain_row("et", r.et, 30))
		v.add_child(h)
		var info := ""
		if r.mode == "defense":
			info = "Vos défenses ont tenu bon !" if r.stars == 0 else "Les pirates ont emporté une partie de vos réserves."
			if r.get("shield", 0) > 0:
				info += "  Bouclier : %s dégâts absorbés." % D.fmt(r.shield)
		else:
			info = "+%d XP  ·  troupes engagées : %d" % [r.xp, r.used]
			if r.get("bonus", 0.0) > 0:
				info += "  ·  bonus de ligue +%d %%" % int(r.bonus * 100)
			if r.get("boss", false):
				info += "  ·  Vaisseau-mère détruit !"
		if r.tro:
			info += "  ·  trophées : %s%d" % ["+" if r.tro > 0 else "", r.tro]
		var il := wlbl(info, 20, Color.WHITE)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(il)
	var row := hrow(16)
	row.add_child(btn("Retour à la colonie", C_GREEN, func(): main.go_home(), Vector2(300, 76), 24))
	if not r.replay and not G.S.logs.is_empty():
		row.add_child(btn("Revoir", C_BLUE, func(): main.start_replay(G.S.logs[0]), Vector2(170, 76), 24))
	v.add_child(row)
	modal_body.add_child(v)
	if win:
		Sfx.voice("v_victory")
	elif not r.replay:
		Sfx.voice("v_defeat")

# ------------------------------------------------------------------ fenêtres
func _build_modal() -> void:
	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(modal_layer)
	modal_dim = ColorRect.new()
	modal_dim.color = Color(0, 0, .03, .6)
	modal_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and not modal_kind in ["result", "alert"]:
			close_modal())
	modal_layer.add_child(modal_dim)
	modal_panel = panel(Color(0.04, 0.06, 0.16, .97), C_EDGE, 22)
	modal_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(modal_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	modal_panel.add_child(v)
	var top := HBoxContainer.new()
	modal_title = lbl("", 30, C_EDGE)
	modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(modal_title)
	var x := btn("Fermer", C_RED, func(): close_modal(), Vector2(120, 56), 20)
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

const SMALL := ["fill", "result", "info", "alert", "chest", "confirm"]

func _fit_modal() -> void:
	var v := vs()
	var m := Vector2(maxf(16, v.x * .05), maxf(20, v.y * .05))
	if modal_kind in SMALL:
		m = Vector2(maxf(16, (v.x - 860) / 2), maxf(24, (v.y - 600) / 2))
	modal_panel.offset_left = m.x
	modal_panel.offset_right = -m.x
	modal_panel.offset_top = m.y
	modal_panel.offset_bottom = -m.y

func open_modal(title: String, kind: String, arg = null) -> void:
	modal_kind = kind
	modal_arg = arg
	modal_title.text = title
	for c in modal_body.get_children():
		modal_body.remove_child(c)
		c.queue_free()
	_fit_modal()
	modal_panel.find_child("close", true, false).visible = not kind in ["result", "alert"]
	modal_layer.visible = true
	if not kind in ["result", "alert"]:
		Sfx.play("open")

func close_modal() -> void:
	modal_layer.visible = false
	modal_kind = ""

func _rebuild_modal() -> void:
	var sc := modal_scroll.scroll_vertical
	match modal_kind:
		"army":
			open_army(modal_arg)
		"lab":
			open_lab(modal_arg)
		"missions":
			open_missions(modal_arg)
		"shop":
			open_shop(modal_arg)
		"fill":
			open_fill(modal_arg)
		_:
			return
	modal_scroll.set_deferred("scroll_vertical", sc)

func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g

func _cols(w: float) -> int:
	return maxi(2, int((vs().x * .9 - 40) / w))

func _card(w := 230.0, h := 290.0, col := Color(0.09, 0.13, 0.3, 1)) -> Button:
	if is_portrait():
		w = minf(w, (vs().x * .9 - 70) / 2.0)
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

func _tabs(items: Array, cur: String, cb: Callable) -> HFlowContainer:
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 10)
	for it in items:
		var k: String = it[0]
		tabs.add_child(btn(it[1], C_BLUE if k == cur else C_GREY, func(): cb.call(k), Vector2(160, 54), 19))
	return tabs

func _section(t: String) -> Label:
	return lbl(t, 24, C_EDGE)

func _line_panel(col := Color(0.08, 0.12, 0.28, .95)) -> PanelContainer:
	return panel(col, Color(C_EDGE, .3), 12)

# --- boutique
const SHOP_TABS := {"res": ["Ressources", ["mine", "reactor", "silo", "tank"]],
	"def": ["Défenses", ["laser", "cannon", "missile", "arc", "wall"]],
	"trap": ["Pièges", ["trap_pmine", "trap_stasis", "trap_amine"]],
	"army": ["Armée", ["yard", "camp", "lab", "forge", "naval"]], "other": ["Divers", ["hub", "shield"]]}

func open_shop(tab = "res") -> void:
	open_modal("Boutique" + (" — avant-poste" if G.at_outpost() else ""), "shop", tab)
	var items := []
	for k in SHOP_TABS:
		var any := false
		for t in SHOP_TABS[k][1]:
			if G.allowed(t):
				any = true
		if any:
			items.append([k, SHOP_TABS[k][0]])
	modal_body.add_child(_tabs(items, tab, func(k): open_shop(k)))
	var g := _grid(_cols(244))
	modal_body.add_child(g)
	for t in SHOP_TABS[tab][1]:
		if not G.allowed(t):
			continue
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
			v.add_child(_clbl("%d/%d  ·  %s" % [n, l, "instantané" if tm == 0 else D.fmt_t(tm)], 17, C_SUB))
			var tt: String = t
			c.pressed.connect(func():
				Sfx.play("tap")
				close_modal()
				main.start_placement(tt))
		g.add_child(c)
	if tab == "trap":
		modal_body.add_child(wlbl("Les pièges sont invisibles pour les pirates : ils se déclenchent au passage des troupes ennemies lors des raids.", 18, Color("#9fb4e0")))
	if G.S.out and not G.at_outpost() and tab == "army":
		modal_body.add_child(wlbl("Le chantier naval et le bouclier planétaire se construisent sur l'avant-poste.", 18, Color("#9fb4e0")))

# --- infos bâtiment
func open_info(b: Dictionary) -> void:
	var d: Dictionary = D.B[b.t]
	open_modal("%s — niveau %d" % [d.n, b.l], "info")
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 20)
	var tr := _thumb(Art.thumb(b.t, b.l), 220)
	tr.custom_minimum_size = Vector2(260, 220)
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(minf(460, vs().x - 120), 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(wlbl(d.d, 20))
	var hp_m := 1.0 + .08 * G.tech("armor")
	var lines := ["Points de structure : %s" % D.fmt(D.hp_of(b.t, b.l) * hp_m)]
	if d.has("prod"):
		lines.append("Production : %s / heure" % D.fmt(D.prod_rate(b.l) * (1 + .12 * G.tech("extract"))))
		lines.append("Réserve max : %s" % D.fmt(D.prod_cap(b.l)))
	if d.has("store"):
		lines.append("Capacité : %s" % D.fmt(D.store_cap(b.l)))
	if b.t == "core":
		lines.append("Capacité du Noyau : %s de chaque" % D.fmt(D.core_cap(b.l)))
	if b.t == "camp":
		lines.append("Capacité d'armée : %d" % D.camp_cap(b.l))
	if d.cat == "def":
		lines.append("Dégâts par tir : %d  ·  cadence %.2fs" % [D.dmg_of(b.t, b.l) * (1 + .06 * G.tech("optics")), d.rate])
		lines.append("Portée : %s  ·  cibles : %s" % [d.rng, "air et sol" if d.get("air") and d.get("gnd") else ("sol" if d.get("gnd") else "air")])
	if d.cat == "trap":
		if d.has("dmg"):
			lines.append("Dégâts : %d" % (d.dmg * pow(1.3, b.l - 1)))
		if d.has("stun"):
			lines.append("Immobilise %.1f s" % (d.stun + .5 * (b.l - 1)))
	if b.l < d.max and b.t != "rock":
		lines.append("Prochain niveau : %s %s  ·  %s" % [D.fmt(D.up_cost(b.t, b.l + 1)), D.RES_NAME[d.res],
			"instantané" if D.b_time(b.t, b.l + 1) == 0 else D.fmt_t(D.b_time(b.t, b.l + 1))])
	for s in lines:
		v.add_child(lbl(s, 20))
	h.add_child(v)
	modal_body.add_child(h)

# --- armée : troupes, sorts, héroïne
func open_army(tab = "units") -> void:
	open_modal("Armée", "army", tab)
	modal_body.add_child(_tabs([["units", "Troupes"], ["spells", "Sorts"], ["hero", "Héroïne"]], tab, func(k): open_army(k)))
	match tab:
		"spells":
			_army_spells()
		"hero":
			_army_hero()
		_:
			_army_units()

func _army_units() -> void:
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
	var cur := HFlowContainer.new()
	cur.add_theme_constant_override("h_separation", 12)
	cur.add_child(lbl("Prête :", 20, C_SUB))
	for u in D.UORD:
		var n := int(G.S.army.get(u, 0))
		if n > 0:
			cur.add_child(icon(Art.unit_name(u, 7, 0), 52))
			cur.add_child(lbl("x%d" % n, 22, C_GOLD))
	if G.reinf_used() > 0:
		cur.add_child(lbl("  Renforts :", 20, Color("#7fe9c8")))
		for u in G.S.reinf:
			if int(G.S.reinf[u]) > 0:
				cur.add_child(icon(Art.unit_name(u, 7, 0), 44))
				cur.add_child(lbl("x%d" % int(G.S.reinf[u]), 20, Color("#7fe9c8")))
	modal_body.add_child(cur)
	if not G.S.q.is_empty():
		var qh := HFlowContainer.new()
		qh.add_theme_constant_override("h_separation", 8)
		qh.add_child(lbl("File :", 20, C_SUB))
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
			v.add_child(_clbl("%ss  ·  place %d" % [snappedf(G.utime(u), .1), d.sp], 16, C_SUB))
			var uu: String = u
			c.pressed.connect(func(): G.train(uu))
		g.add_child(c)
	modal_body.add_child(wlbl("Touchez une unité pour l'ajouter à la file, touchez la file pour annuler.", 18, Color("#8fa8d8")))

func _army_spells() -> void:
	var fl := G.forge_lvl()
	if fl <= 0:
		modal_body.add_child(wlbl("Construisez la forge de sorts (boutique → Armée, Noyau niveau 3) pour distiller des sorts de combat.", 22))
		return
	modal_body.add_child(lbl("Sorts prêts : %d / %d" % [G.spells_n(), G.spell_cap()], 24))
	var cur := HFlowContainer.new()
	cur.add_theme_constant_override("h_separation", 10)
	for k in D.SORD:
		var n := int(G.S.sp.get(k, 0))
		if n > 0:
			cur.add_child(icon("ui/sp_" + k, 52))
			cur.add_child(lbl("x%d" % n, 22, C_GOLD))
	modal_body.add_child(cur)
	if not G.S.spq.is_empty():
		var qh := HFlowContainer.new()
		qh.add_theme_constant_override("h_separation", 8)
		qh.add_child(lbl("Distillation :", 20, C_SUB))
		for i in G.S.spq.size():
			var ii: int = i
			var c := _card(80, 90)
			(c.get_node("v") as VBoxContainer).add_child(_thumb(Art.tex("ui/sp_" + G.S.spq[i]), 60))
			c.pressed.connect(func(): G.unbrew(ii))
			qh.add_child(c)
		var rem := G.spell_remaining()
		qh.add_child(btn("Terminer  %s\n%s" % [D.fmt_t(rem), "gratuit" if G.infinite() else "%d éther" % D.speed_cost(rem)],
			C_GREEN, func(): G.speed_spells(), Vector2(190, 80), 18))
		modal_body.add_child(qh)
	var g := _grid(_cols(250))
	modal_body.add_child(g)
	for k in D.SORD:
		var d: Dictionary = D.SPELLS[k]
		var c := _card(236, 300)
		var v: VBoxContainer = c.get_node("v")
		v.add_child(_thumb(Art.tex("ui/sp_" + k), 100))
		v.add_child(_clbl(d.n, 21, d.col))
		v.add_child(_clbl(d.d, 15, C_SUB))
		if not G.spell_unlocked(k):
			v.add_child(_clbl("Forge niveau %d requise" % (D.SORD.find(k) + 1), 16, Color("#ff9a8a")))
			c.disabled = true
		else:
			v.add_child(cost_row("pl", d.cost, 20, G.S.res.pl >= d.cost))
			var kk: String = k
			c.pressed.connect(func(): G.brew(kk))
		g.add_child(c)

func _army_hero() -> void:
	var l := G.hero_l()
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 20)
	var tr := _thumb(Art.tex("u/hero_d7_f0"), 240)
	tr.custom_minimum_size = Vector2(220, 240)
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(minf(520, vs().x - 120), 0)
	v.add_child(lbl("%s — niveau %d" % [D.HERO.n, l], 28, C_GOLD))
	v.add_child(wlbl(D.HERO.d, 19))
	v.add_child(lbl("Points de vie : %s" % D.fmt(D.HERO.hp * pow(1.12, l - 1)), 20))
	v.add_child(lbl("Dégâts/s : %d  ·  Onde nova : %d" % [D.HERO.dps * pow(1.12, l - 1), 350 * pow(1.15, l - 1)], 20))
	v.add_child(lbl("Niveau max actuel : %d (Noyau %d)" % [G.hero_max(), G.core_lvl()], 18, C_SUB))
	if G.hero_busy():
		var rem := float(G.S.hero.end) - G.now()
		v.add_child(lbl("Entraînement vers le niveau %d : %s — indisponible au combat" % [l + 1, D.fmt_t(rem)], 19, Color("#ffd28a")))
		v.add_child(btn("Terminer — %s" % ("gratuit" if G.infinite() else "%d éther" % D.speed_cost(rem)), C_GREEN,
			func(): G.hero_speed(), Vector2(300, 68), 20))
	elif l < D.HERO.max:
		var row := hrow(12)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_child(btn("Améliorer", C_GOLD.darkened(.2), func(): G.hero_upgrade(), Vector2(200, 68), 22))
		row.add_child(cost_row("pl", D.hero_cost(l + 1), 22, G.S.res.pl >= D.hero_cost(l + 1)))
		row.add_child(lbl(D.fmt_t(D.hero_time(l + 1)), 20, C_SUB))
		v.add_child(row)
		var w := G.hero_why()
		if w != "":
			v.add_child(lbl(w, 18, Color("#ff9a8a")))
	h.add_child(v)
	modal_body.add_child(h)

# --- laboratoire : unités et technologies
func open_lab(tab = "units") -> void:
	open_modal("Laboratoire xéno", "lab", tab)
	modal_body.add_child(_tabs([["units", "Unités"], ["tech", "Technologies"]], tab, func(k): open_lab(k)))
	if G.S.rs != null:
		var h := hrow(12)
		h.alignment = BoxContainer.ALIGNMENT_BEGIN
		var nm := ""
		if G.S.rs.has("tk"):
			nm = D.TECH[G.S.rs.tk].n
		else:
			h.add_child(icon(Art.unit_name(G.S.rs.u, 7, 0), 64))
			nm = D.U[G.S.rs.u].n
		var rem := float(G.S.rs.end) - G.now()
		h.add_child(wlbl("Recherche : %s niveau %d  ·  %s" % [nm, G.S.rs.l, D.fmt_t(rem)], 22, Color.WHITE))
		h.add_child(btn("Terminer\n%s" % ("gratuit" if G.infinite() else "%d éther" % D.speed_cost(rem)), C_GREEN,
			func(): G.speed_research(), Vector2(170, 76), 18))
		modal_body.add_child(h)
	if tab == "tech":
		_lab_tech()
		return
	var g := _grid(_cols(214))
	modal_body.add_child(g)
	for u in D.UORD:
		var d: Dictionary = D.U[u]
		var l := G.ulv(u)
		var c := _card(200, 290)
		var v: VBoxContainer = c.get_node("v")
		v.add_child(_thumb(Art.uthumb(u), 120))
		v.add_child(_clbl("%s  niv. %d" % [d.n, l], 19))
		v.add_child(_clbl("PV %d · dégâts %d" % [D.u_hp(u, l), D.u_dmg(u, l)], 15, C_SUB))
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
			v.add_child(_clbl(D.fmt_t(D.res_time(l)), 16, C_SUB))
			var uu: String = u
			c.pressed.connect(func(): G.research(uu))
			c.disabled = G.S.rs != null
		g.add_child(c)

func _lab_tech() -> void:
	var mx := G.tech_max()
	if mx <= 0:
		modal_body.add_child(wlbl("Construisez le laboratoire xéno pour accéder à l'arbre des technologies.", 22))
		return
	modal_body.add_child(wlbl("Niveau maximum des technologies : %d (niveau du laboratoire)" % mx, 19, C_SUB))
	for k in D.TORD:
		var d: Dictionary = D.TECH[k]
		var l := G.tech(k)
		var p := _line_panel()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(lbl("%s  —  niveau %d" % [d.n, l], 22, C_GOLD if l > 0 else Color.WHITE))
		v.add_child(wlbl(d.d, 17, C_SUB))
		var pips := HBoxContainer.new()
		for i in 5:
			var r := ColorRect.new()
			r.custom_minimum_size = Vector2(36, 8)
			r.color = C_GOLD if i < l else Color(1, 1, 1, .15)
			pips.add_child(r)
		v.add_child(pips)
		h.add_child(v)
		if l >= 5:
			h.add_child(lbl("Max", 20, C_GOLD))
		elif l >= mx:
			h.add_child(lbl("Labo niv. %d" % (l + 1), 18, Color("#ffd28a")))
		else:
			var c := D.tech_cost(k, l + 1)
			h.add_child(cost_row(d.res, c, 20, G.can_afford(d.res, c)))
			var kk: String = k
			var b := btn("Rechercher", C_PURPLE, func(): G.tech_research(kk), Vector2(150, 60), 18)
			b.disabled = G.S.rs != null
			h.add_child(b)
		p.add_child(h)
		modal_body.add_child(p)

# --- carte galactique
func open_sectors() -> void:
	open_modal("Carte galactique", "sectors")
	var raid := panel(Color(0.2, 0.05, 0.1, .9), Color("#ff6a5a"), 16)
	var rh := HFlowContainer.new()
	rh.add_theme_constant_override("h_separation", 16)
	rh.add_child(Planet.new(0.98, 80))
	var rv := VBoxContainer.new()
	rv.custom_minimum_size = Vector2(minf(420, vs().x - 200), 0)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(lbl("Pillage — joueurs pirates", 24, Color("#ffb0a0")))
	rv.add_child(wlbl("Attaquez la base d'un capitaine rival de votre ligue (%s) : butin, trophées, bonus de ligue +%d %%." % [D.LEAGUES[G.league()][0], D.LEAGUES[G.league()][3]], 18, Color("#e0d0d8")))
	rh.add_child(rv)
	rh.add_child(btn("Trouver un adversaire\n%s plasma" % D.fmt(G.raid_cost()), C_RED, func(): main.start_attack("raid", 0), Vector2(240, 80), 19))
	raid.add_child(rh)
	modal_body.add_child(raid)
	var pvp := panel(Color(0.05, 0.15, 0.2, .9), Color("#5ae8d0"), 16)
	var ph := HFlowContainer.new()
	ph.add_theme_constant_override("h_separation", 16)
	ph.add_child(Planet.new(0.45, 80))
	var pv := VBoxContainer.new()
	pv.custom_minimum_size = Vector2(minf(420, vs().x - 200), 0)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_child(lbl("Défi amical", 24, Color("#a0ffe8")))
	pv.add_child(wlbl("Attaquez la vraie base d'un ami à partir de son code de base (onglet Alliance). Sans butin ni perte de troupes... si ce n'est celles engagées !", 18, Color("#d0e8e8")))
	ph.add_child(pv)
	ph.add_child(btn("Défier un ami", Color("#1a9a8a"), func(): open_alliance("challenge"), Vector2(240, 80), 20))
	pvp.add_child(ph)
	modal_body.add_child(pvp)
	var g := _grid(_cols(200))
	modal_body.add_child(g)
	var unlocked := true
	for i in range(1, 25):
		var st := G.sec_stars(i)
		var boss := i % 6 == 0
		var c := _card(186, 260, Color(0.22, 0.07, 0.12, 1) if boss else Color(0.09, 0.13, 0.3, 1))
		var v: VBoxContainer = c.get_node("v")
		v.add_child(centered(Planet.new(fmod(i * 47 / 360.0, 1.0), 86, boss)))
		v.add_child(_clbl("%d · %s" % [i, D.SECT[i - 1]], 18))
		v.add_child(centered(Stars.new(st)))
		if not unlocked:
			v.add_child(_clbl("Verrouillé", 16, Color("#8890a8")))
			c.disabled = true
		else:
			v.add_child(_clbl("VAISSEAU-MÈRE" if boss else "Noyau conseillé : %d" % mini(8, 1 + (i - 1) / 3), 15,
				Color("#ff8a9a") if boss else C_SUB))
			var ii: int = i
			c.pressed.connect(func(): Sfx.play("tap"); main.start_attack("sector", ii))
		g.add_child(c)
		if st == 0:
			unlocked = false

# --- missions
func open_missions(tab = "d") -> void:
	open_modal("Missions", "missions", tab)
	modal_body.add_child(_tabs([["d", "Quotidiennes"], ["a", "Succès"]], tab, func(k): open_missions(k)))
	if tab == "a":
		for i in G.MIS.size():
			var m: Array = G.MIS[i]
			var done: bool = i in G.S.mc
			_mission_row(m[0], 1 if (done or G.mis_ok(i)) else 0, 1, m[3], done, G.mis_ok(i), func(): G.claim(i))
		return
	var left := 86400.0 - fposmod(G.now() + Time.get_time_zone_from_system().get("bias", 0) * 60, 86400.0)
	modal_body.add_child(_section("Aujourd'hui  ·  nouvelles missions dans %s" % D.fmt_t(left)))
	for t in G.task_list("d"):
		var ii: int = t.i
		_mission_row(t.txt, t.prog, t.n, t.rew, t.done, t.prog >= t.n, func(): G.task_claim("d", ii))
	modal_body.add_child(_section("Cette semaine"))
	for t in G.task_list("w"):
		var ii: int = t.i
		_mission_row(t.txt, t.prog, t.n, t.rew, t.done, t.prog >= t.n, func(): G.task_claim("w", ii))

func _mission_row(txt: String, prog: int, n: int, rew: int, done: bool, ok: bool, cb: Callable) -> void:
	var p := _line_panel(Color(0.08, 0.12, 0.28, .95) if not done else Color(0.06, 0.08, 0.12, .9))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(wlbl(txt, 21, Color.WHITE if not done else Color(1, 1, 1, .45)))
	if n > 1:
		var pb := bar(C_GREEN, 10)
		pb.value = 100.0 * prog / n
		v.add_child(pb)
		v.add_child(lbl("%d / %d" % [prog, n], 16, C_SUB))
	h.add_child(v)
	h.add_child(gain_row("et", rew, 22))
	if done:
		h.add_child(lbl("Réclamée", 18, Color("#8fa8d8")))
	elif ok:
		h.add_child(btn("Réclamer", C_GREEN, cb, Vector2(140, 56), 19))
	else:
		h.add_child(lbl("En cours", 18, Color("#8fa8d8")))
	p.add_child(h)
	modal_body.add_child(p)

# --- coffre de connexion
func open_chest() -> void:
	open_modal("Coffre quotidien", "chest")
	var ready := G.chest_ready()
	var day := G.chest_streak()
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	for d in range(1, 8):
		var cur := d == day
		var past := d < day or (d == day and not ready)
		var p := PanelContainer.new()
		var col := Color(0.1, 0.3, 0.15) if past else (Color(0.35, 0.25, 0.05) if cur else Color(0.08, 0.1, 0.2))
		p.add_theme_stylebox_override("panel", sbox(col, C_GOLD if cur else Color(1, 1, 1, .2), 10, 3 if cur else 1, 8))
		p.custom_minimum_size = Vector2(84, 0)
		var v := VBoxContainer.new()
		var l1 := lbl("Jour %d" % d, 16, C_GOLD if cur else Color.WHITE)
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l2 := lbl("+%d" % G.chest_reward(d).et, 18, D.RES_COL.et)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l1)
		v.add_child(l2)
		p.add_child(v)
		row.add_child(p)
	modal_body.add_child(row)
	var img := _thumb(Art.tex("ui/chest0" if ready else "ui/chest1"), 200)
	img.name = "chestimg"
	modal_body.add_child(img)
	var info := _clbl("", 22)
	info.name = "chestinfo"
	modal_body.add_child(info)
	if ready:
		info.text = "Jour %d de votre série de connexion" % day
		var b := btn("OUVRIR LE COFFRE", C_GOLD.darkened(.25), func(): _open_chest_anim(), Vector2(320, 80), 26)
		b.name = "openbtn"
		modal_body.add_child(centered(b))
	else:
		var left := 86400.0 - fposmod(G.now() + Time.get_time_zone_from_system().get("bias", 0) * 60, 86400.0)
		info.text = "Déjà ouvert aujourd'hui — prochain coffre dans %s" % D.fmt_t(left)

func _open_chest_anim() -> void:
	var img: TextureRect = modal_body.find_child("chestimg", true, false)
	var ob = modal_body.find_child("openbtn", true, false)
	if ob:
		ob.get_parent().queue_free()
	var tw := create_tween()
	tw.tween_property(img, "scale", Vector2(1.08, .92), .12)
	tw.tween_property(img, "scale", Vector2(.95, 1.06), .12)
	tw.tween_property(img, "scale", Vector2(1.1, .9), .1)
	tw.tween_callback(func():
		var r := G.open_chest()
		img.texture = Art.tex("ui/chest1")
		img.pivot_offset = img.size / 2
		var info: Label = modal_body.find_child("chestinfo", true, false)
		info.text = "Récompenses :"
		var h := hrow(24)
		h.add_child(gain_row("et", r.get("et", 0), 30))
		h.add_child(gain_row("cr", r.get("cr", 0), 30))
		h.add_child(gain_row("pl", r.get("pl", 0), 30))
		modal_body.add_child(h)
		if r.has("sp"):
			var hs := hrow(10)
			hs.add_child(icon("ui/sp_" + r.sp, 48))
			hs.add_child(lbl("+1 sort de %s" % D.SPELLS[r.sp].n, 22, D.SPELLS[r.sp].col))
			modal_body.add_child(hs))
	tw.tween_property(img, "scale", Vector2.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# --- ligue et saison
func open_league() -> void:
	open_modal("Ligue — saison %d" % int(G.S.season.n), "league")
	var lg := G.league()
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 20)
	var tr := _thumb(Art.tex("ui/league%d" % lg), 150)
	tr.custom_minimum_size = Vector2(150, 150)
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(minf(480, vs().x - 120), 0)
	v.add_child(lbl("Ligue %s" % D.LEAGUES[lg][0], 32, C_GOLD))
	v.add_child(lbl("%d trophées  ·  record de la saison : %d" % [G.S.tro, int(G.S.season.best)], 21))
	if lg < D.LEAGUES.size() - 1:
		var nx: int = D.LEAGUES[lg + 1][1]
		var pb := bar(C_GOLD, 14)
		pb.value = 100.0 * (G.S.tro - D.LEAGUES[lg][1]) / maxf(1, nx - D.LEAGUES[lg][1])
		v.add_child(pb)
		v.add_child(lbl("Prochaine ligue (%s) à %d trophées" % [D.LEAGUES[lg + 1][0], nx], 18, C_SUB))
	v.add_child(lbl("Fin de saison dans %s" % D.fmt_t(G.season_left()), 20, Color("#ffd28a")))
	h.add_child(v)
	modal_body.add_child(h)
	modal_body.add_child(_section("Récompenses de fin de saison"))
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for i in D.LEAGUES.size():
		var L: Array = D.LEAGUES[i]
		var c := _card(150, 210, Color(0.16, 0.14, 0.05, 1) if i == lg else Color(0.09, 0.13, 0.3, 1))
		var cv: VBoxContainer = c.get_node("v")
		cv.add_child(_thumb(Art.tex("ui/league%d" % i), 70))
		cv.add_child(_clbl(L[0], 19, C_GOLD if i == lg else Color.WHITE))
		cv.add_child(_clbl("dès %d" % L[1], 15, C_SUB))
		cv.add_child(_clbl("+%d éther" % L[2], 16, D.RES_COL.et))
		cv.add_child(_clbl("butin +%d %%" % L[3], 15, C_SUB))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(c)
	modal_body.add_child(g)
	modal_body.add_child(_section("Classement"))
	var rk := G.ranking()
	for i in mini(rk.size(), 20):
		var e: Dictionary = rk[i]
		var p := _line_panel(Color(0.2, 0.17, 0.05, .95) if e.get("me", false) else (Color(0.05, 0.18, 0.16, .95) if e.get("friend", false) else Color(0.07, 0.1, 0.22, .95)))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		r.add_child(lbl("%d." % (i + 1), 20, C_SUB))
		r.add_child(icon("ui/league%d" % D.league_of(e.tro), 28))
		var n := lbl(e.n + ("  · ami" if e.get("friend", false) else ""), 20)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(n)
		r.add_child(lbl(str(e.tro), 20, C_GOLD))
		p.add_child(r)
		modal_body.add_child(p)

# --- journal des combats et rediffusions
func open_journal(tab = "def") -> void:
	G.S.newlog = 0
	open_modal("Journal de bord", "journal", tab)
	modal_body.add_child(_tabs([["def", "Défenses"], ["att", "Attaques"]], tab, func(k): open_journal(k)))
	var any := false
	for lg in G.S.logs:
		if lg.k != tab:
			continue
		any = true
		var p := _line_panel(Color(0.2, 0.06, 0.1, .9) if lg.k == "def" and int(lg.stars) > 0 else Color(0.07, 0.12, 0.25, .95))
		var h := HFlowContainer.new()
		h.add_theme_constant_override("h_separation", 14)
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(minf(380, vs().x - 140), 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(lbl(str(lg.name), 21))
		var ago := G.now() - float(lg.t)
		var res := ""
		if lg.k == "def":
			res = "Raid repoussé" if int(lg.stars) == 0 else "Pillage"
		else:
			res = "Victoire" if int(lg.stars) > 0 else "Défaite"
		v.add_child(lbl("il y a %s  ·  %s  ·  %d %%" % [D.fmt_t(ago), res, int(lg.pct)], 17, C_SUB))
		h.add_child(v)
		h.add_child(Stars.new(int(lg.stars)))
		var gr := hrow(10)
		gr.add_child(gain_row("cr", float(lg.cr), 18))
		gr.add_child(gain_row("pl", float(lg.pl), 18))
		if int(lg.tro) != 0:
			gr.add_child(lbl("%s%d tr." % ["+" if int(lg.tro) > 0 else "", int(lg.tro)], 18, C_GOLD))
		h.add_child(gr)
		var l2: Dictionary = lg
		h.add_child(btn("Revoir", C_BLUE, func(): main.start_replay(l2), Vector2(130, 56), 19))
		p.add_child(h)
		modal_body.add_child(p)
	if not any:
		modal_body.add_child(wlbl("Aucun combat enregistré pour l'instant." if tab == "att" else "Aucun raid pirate pour l'instant. Les pirates attaquent la colonie toutes les quelques heures dès le Noyau niveau 2 — préparez vos défenses et vos pièges !", 20))
	if tab == "def" and G.core_lvl() >= 2:
		modal_body.add_child(centered(btn("Simuler un raid d'entraînement", C_GREY, func(): main.start_defense(true), Vector2(380, 60), 19)))

func show_raid_alert() -> void:
	open_modal("Alerte ! Flotte pirate en approche", "alert")
	Sfx.play("alarm")
	Sfx.voice("v_alert")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.add_child(_thumb(Art.tex("u/p_cruiser_d7_f0"), 160))
	v.add_child(wlbl("Des pirates attaquent votre colonie ! Vos défenses, vos pièges et le bouclier planétaire vont riposter automatiquement.", 21, Color.WHITE))
	var h := hrow(16)
	h.add_child(btn("Regarder la défense", C_RED, func(): main.start_defense(true), Vector2(280, 76), 22))
	h.add_child(btn("Résoudre", C_GREY, func(): main.start_defense(false), Vector2(200, 76), 22))
	v.add_child(h)
	modal_body.add_child(v)

# --- alliance et multijoueur asynchrone
func _code_box(ph: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.custom_minimum_size = Vector2(0, 56)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 18)
	return e

func _paste_row(ph: String, label: String, col: Color, cb: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var e := _code_box(ph)
	h.add_child(e)
	h.add_child(btn("Coller", C_GREY, func(): e.text = DisplayServer.clipboard_get(), Vector2(110, 56), 18))
	h.add_child(btn(label, col, func(): cb.call(e.text), Vector2(160, 56), 18))
	modal_body.add_child(h)

func _copy(code: String, what: String) -> void:
	DisplayServer.clipboard_set(code)
	toast("%s copié dans le presse-papiers — envoyez-le par message à vos amis" % what, "good")

func open_alliance(tab = "ally") -> void:
	open_modal("Alliance et amis", "ally", tab)
	modal_body.add_child(_tabs([["ally", "Alliance"], ["challenge", "Défis"], ["gift", "Renforts"]], tab, func(k): open_alliance(k)))
	match tab:
		"challenge":
			modal_body.add_child(_section("Partager ma base"))
			modal_body.add_child(wlbl("Copiez le code de votre base et envoyez-le à un ami : il pourra l'attaquer en défi amical depuis son téléphone.", 19))
			modal_body.add_child(centered(btn("Copier le code de ma base", C_BLUE, func(): _copy(G.base_code(), "Code de base"), Vector2(360, 64), 20)))
			modal_body.add_child(_section("Attaquer la base d'un ami"))
			_paste_row("Collez ici le code de base (NBB1…)", "Attaquer", C_RED, func(code):
				var pb := G.parse_base(code)
				if pb.is_empty():
					toast("Code de base invalide", "bad")
					return
				main.start_attack("pvp", 0, {"base": pb.base, "cl": pb.cl, "name": "Défi : base de %s" % pb.who.n}))
		"gift":
			modal_body.add_child(_section("Envoyer des renforts"))
			modal_body.add_child(wlbl("Choisissez jusqu'à 30 places de troupes à offrir : elles quittent votre armée et votre ami les reçoit en renfort, utilisables dans son prochain combat.", 19))
			var sel := {}
			var g := HFlowContainer.new()
			g.add_theme_constant_override("h_separation", 10)
			var tot := lbl("0 / 30 places", 20, C_GOLD)
			for u in D.UORD:
				var have := int(G.S.army.get(u, 0))
				if have <= 0:
					continue
				var uu: String = u
				var c := _card(150, 190)
				var cv: VBoxContainer = c.get_node("v")
				cv.add_child(_thumb(Art.uthumb(u), 90))
				var cl := _clbl("0 / %d" % have, 18, C_GOLD)
				cv.add_child(cl)
				c.pressed.connect(func():
					var used := 0
					for k in sel:
						used += D.U[k].sp * sel[k]
					if int(sel.get(uu, 0)) < have and used + D.U[uu].sp <= 30:
						sel[uu] = int(sel.get(uu, 0)) + 1
					else:
						sel[uu] = 0
					cl.text = "%d / %d" % [sel[uu], have]
					var u2 := 0
					for k in sel:
						u2 += D.U[k].sp * sel[k]
					tot.text = "%d / 30 places" % u2)
				g.add_child(c)
			modal_body.add_child(g)
			if g.get_child_count() == 0:
				modal_body.add_child(wlbl("Votre armée est vide : entraînez des troupes d'abord.", 19, Color("#ffd28a")))
			var h := hrow(14)
			h.add_child(tot)
			h.add_child(btn("Créer le colis", C_GREEN, func():
				var code := G.make_gift(sel)
				if code == "":
					toast("Sélectionnez des troupes (30 places maximum)", "bad")
					return
				_copy(code, "Colis de renforts")
				open_alliance("gift"), Vector2(220, 60), 20))
			modal_body.add_child(h)
			modal_body.add_child(_section("Recevoir des renforts  (%d / %d places)" % [G.reinf_used(), G.gift_room()]))
			_paste_row("Collez ici le code de renforts (NBT1…)", "Recevoir", C_GREEN, func(code):
				var err := G.redeem_gift(code)
				if err != "":
					toast(err, "bad")
				else:
					toast("Renforts reçus ! Ils apparaîtront dans votre prochain combat.", "good")
					open_alliance("gift"))
		_:
			var al: Dictionary = G.S.ally
			if al.is_empty():
				modal_body.add_child(wlbl("Fondez une alliance et partagez son nom : vos amis la rejoignent en recevant l'un de vos codes (base ou renforts) puis en touchant « Rejoindre ».", 20))
				var h := HBoxContainer.new()
				h.add_theme_constant_override("separation", 8)
				var e := _code_box("Nom de l'alliance")
				h.add_child(e)
				h.add_child(btn("Fonder", C_GREEN, func(): G.create_ally(e.text); open_alliance("ally"), Vector2(160, 56), 20))
				modal_body.add_child(h)
			else:
				modal_body.add_child(lbl("%s  [%s]" % [al.name, al.tag], 30, C_GOLD))
				modal_body.add_child(_section("Membres"))
				var me := _line_panel(Color(0.2, 0.17, 0.05, .95))
				me.add_child(lbl("%s (vous) — %d trophées" % [G.S.name, G.S.tro], 20))
				modal_body.add_child(me)
				for pid in al.get("members", {}):
					var m: Dictionary = al.members[pid]
					var p := _line_panel()
					p.add_child(lbl("%s — %d trophées · vu il y a %s" % [m.n, int(m.tro), D.fmt_t(G.now() - float(m.t))], 20))
					modal_body.add_child(p)
				modal_body.add_child(centered(btn("Quitter l'alliance", C_RED, func(): G.leave_ally(); open_alliance("ally"), Vector2(260, 56), 18)))
			# joueurs rencontrés : proposer de rejoindre leur alliance
			var others := {}
			for pid in G.S.seen:
				var s: Dictionary = G.S.seen[pid]
				if s.tag != "" and s.tag != al.get("tag", ""):
					others[s.tag] = s.ally
			if not others.is_empty():
				modal_body.add_child(_section("Alliances de vos amis"))
				for tg in others:
					var p := _line_panel()
					var h := HBoxContainer.new()
					var n := lbl("%s  [%s]" % [others[tg], tg], 20)
					n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					h.add_child(n)
					var t2: String = tg
					var n2: String = others[tg]
					h.add_child(btn("Rejoindre", C_GREEN, func(): G.join_ally(n2, t2); open_alliance("ally"), Vector2(150, 52), 18))
					p.add_child(h)
					modal_body.add_child(p)
			modal_body.add_child(wlbl("Multijoueur asynchrone sans serveur : tout passe par des codes à copier-coller (messagerie, SMS…). Un vrai serveur en ligne permettrait le matchmaking automatique.", 16, Color("#7f90b8")))

# --- réglages
func open_settings() -> void:
	open_modal("Réglages", "settings")
	var mk := func(t: String, key: String, on_change: Callable):
		var c := CheckButton.new()
		c.text = t
		c.button_pressed = G.S.get(key, true)
		c.add_theme_font_size_override("font_size", 24)
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(func(v):
			G.S[key] = v
			on_change.call()
			G.save_game()
			G.changed.emit())
		modal_body.add_child(c)
	mk.call("Effets sonores", "snd", func(): pass)
	mk.call("Musique", "mus", func(): Sfx.update_music())
	mk.call("Voix des unités", "voice", func(): pass)
	mk.call("Gemmes (éther) illimitées", "inf", func(): pass)
	modal_body.add_child(wlbl("Avec les gemmes illimitées, terminer un chantier, un entraînement ou une recherche est gratuit et instantané.", 17, Color("#9fb4e0")))
	modal_body.add_child(_section("Orientation de l'écran"))
	var oh := HFlowContainer.new()
	oh.add_theme_constant_override("h_separation", 10)
	for o in [["auto", "Automatique"], ["land", "Paysage"], ["port", "Portrait"]]:
		var k: String = o[0]
		oh.add_child(btn(o[1], C_BLUE if G.S.orient == k else C_GREY, func():
			G.S.orient = k
			G.save_game()
			main.apply_orientation()
			open_settings(), Vector2(190, 56), 19))
	modal_body.add_child(oh)
	modal_body.add_child(_section("Nom du commandant"))
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	var ne := _code_box("Votre nom")
	ne.text = G.S.name
	ne.max_length = 20
	nh.add_child(ne)
	nh.add_child(btn("Valider", C_GREEN, func():
		if ne.text.strip_edges() != "":
			G.S.name = ne.text.strip_edges()
			G.save_game()
			refresh()
			toast("Nom enregistré", "good"), Vector2(150, 56), 19))
	modal_body.add_child(nh)
	modal_body.add_child(_section("Sauvegarde"))
	modal_body.add_child(wlbl("Votre partie est sauvegardée en continu sur le téléphone et incluse dans la sauvegarde automatique Android (Google). Pour la transférer sur un autre appareil, copiez le code de sauvegarde et collez-le sur l'autre téléphone.", 17, Color("#9fb4e0")))
	modal_body.add_child(centered(btn("Copier le code de sauvegarde", C_BLUE, func(): _copy(G.export_save(), "Code de sauvegarde"), Vector2(380, 60), 19)))
	_paste_row("Collez un code de sauvegarde (NBS1…)", "Importer", C_GOLD.darkened(.3), func(code):
		if G.import_save(code):
			toast("Sauvegarde importée !", "good")
			main.go_home()
		else:
			toast("Code de sauvegarde invalide", "bad"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_child(btn("Revoir l'introduction", C_PURPLE, func(): close_modal(); main.play_intro(), Vector2(280, 60), 19))
	row.add_child(btn("Nouvelle partie", C_RED, func(): _confirm_reset(), Vector2(240, 60), 19))
	modal_body.add_child(row)
	modal_body.add_child(wlbl("Nova Bastion — jeu original. Modèles 3D modélisés et rendus avec Blender, musique composée et synthétisée pour le jeu, moteur Godot.", 15, Color("#6f80a8")))

func _confirm_reset() -> void:
	open_modal("Nouvelle partie ?", "confirm")
	modal_body.add_child(wlbl("Toute la progression de la colonie sera effacée.", 22, Color.WHITE))
	var h := hrow(20)
	h.add_child(btn("Annuler", C_GREY, func(): open_settings(), Vector2(200, 64)))
	h.add_child(btn("Effacer", C_RED, func():
		G.reset_game()
		close_modal()
		main.go_home()
		main.play_intro(), Vector2(200, 64)))
	modal_body.add_child(h)

# --- remplir une ressource
func open_fill(r: String) -> void:
	if r == "et":
		if G.infinite():
			toast("Gemmes illimitées activées", "good")
		else:
			toast("Gagnez de l'éther avec les missions, le coffre, les astéroïdes et les secteurs", "info")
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
	v.add_child(wlbl("Augmentez la capacité avec des silos, des réservoirs et en améliorant le Noyau.", 18, Color("#9fb4e0")))
	modal_body.add_child(v)

# ------------------------------------------------------------------ cinématique d'ouverture
const INTRO := [
	"An 2387. Les routes stellaires sont tombées aux mains des flottes pirates.",
	"Aux confins de la Bordure, un astéroïde oublié abrite une dernière colonie libre…",
	"Ses extracteurs, ses réacteurs et ses tourelles sont tout ce qui la sépare du pillage.",
	"Commandant, la colonie attend vos ordres.",
]

func _build_intro() -> void:
	intro_layer = Control.new()
	intro_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(intro_layer)
	for top in [true, false]:
		var bar_r := ColorRect.new()
		bar_r.color = Color.BLACK
		bar_r.anchor_right = 1
		if top:
			bar_r.anchor_bottom = .11
		else:
			bar_r.anchor_top = .89
			bar_r.anchor_bottom = 1
		bar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		intro_layer.add_child(bar_r)
	intro_lbl = lbl("", 30, Color("#e8f0ff"))
	intro_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_lbl.anchor_left = .08
	intro_lbl.anchor_right = .92
	intro_lbl.anchor_top = .7
	intro_lbl.anchor_bottom = .86
	intro_layer.add_child(intro_lbl)
	intro_title = lbl("NOVA BASTION", 84, Color("#7fe9ff"))
	intro_title.add_theme_font_override("font", font_x)
	intro_title.add_theme_constant_override("outline_size", 18)
	intro_title.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.3, .9))
	intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_title.anchor_right = 1
	intro_title.anchor_top = .3
	intro_title.anchor_bottom = .45
	intro_layer.add_child(intro_title)
	var skip := btn("Passer", C_GREY, func(): _end_intro(), Vector2(140, 56), 20)
	skip.anchor_left = 1
	skip.anchor_right = 1
	skip.offset_left = -160
	skip.offset_right = -20
	skip.offset_top = 16
	skip.offset_bottom = 72
	intro_layer.add_child(skip)
	intro_layer.visible = false

var intro_tw: Tween

func play_intro() -> void:
	close_modal()
	intro_layer.visible = true
	intro_title.modulate.a = 0
	intro_lbl.modulate.a = 0
	if intro_tw:
		intro_tw.kill()
	intro_tw = create_tween()
	for line in INTRO:
		var l: String = line
		intro_tw.tween_callback(func(): intro_lbl.text = l)
		intro_tw.tween_property(intro_lbl, "modulate:a", 1.0, .7)
		intro_tw.tween_interval(2.2)
		intro_tw.tween_property(intro_lbl, "modulate:a", 0.0, .5)
	intro_tw.tween_property(intro_title, "modulate:a", 1.0, .8)
	intro_tw.tween_interval(1.6)
	intro_tw.tween_property(intro_title, "modulate:a", 0.0, .6)
	intro_tw.tween_callback(_end_intro)

func _end_intro() -> void:
	if intro_tw:
		intro_tw.kill()
	intro_layer.visible = false
	if main.mode == "intro":
		main.end_intro()

# ------------------------------------------------------------------ tutoriel
const TUT := {
	1: "Touchez la bulle de cristal au-dessus de l'extracteur pour récolter votre production.",
	2: "Touchez l'extracteur de cristal, puis « Améliorer » : un drone bâtisseur s'en charge.",
	3: "Ouvrez « Armée » et entraînez 5 fantassins.",
	4: "Touchez « ATTAQUER » et lancez l'assaut sur le secteur 1, Kryos.",
	5: "Bravo ! Ouvrez votre coffre quotidien pour récupérer vos récompenses.",
}

func _build_tutorial() -> void:
	tut_ptr = Pointer.new()
	tut_ptr.host = self
	tut_ptr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tut_ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tut_ptr)
	tut_panel = panel(Color(0.08, 0.06, 0.22, .95), C_GOLD, 16)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(icon("u/hero_d7_f0", 64))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl("Vega — tutoriel", 18, C_GOLD))
	tut_lbl = wlbl("", 20, Color.WHITE)
	v.add_child(tut_lbl)
	h.add_child(v)
	h.add_child(btn("Passer", C_GREY, func(): _tut_finish(true), Vector2(100, 50), 16))
	tut_panel.add_child(h)
	root.add_child(tut_panel)
	tut_panel.visible = false

func tut_active() -> bool:
	return int(G.S.tut) > 0

func _tut_finish(skipped := false) -> void:
	G.S.tut = -1
	if not skipped:
		G.S.res.et += 50
		toast("Tutoriel terminé ! +50 éther. Bonne conquête, commandant.", "good")
	G.save_game()
	tut_panel.visible = false
	refresh()

func _tut_update() -> void:
	var step := int(G.S.tut)
	var show: bool = step > 0 and main.mode == "home" and not intro_layer.visible
	tut_target = null
	if step > 0:
		var nxt := step
		match step:
			1:
				if int(G.S.st.get("collect", 0)) >= 1:
					nxt = 2
			2:
				if int(G.S.st.get("up", 0)) >= 1:
					nxt = 3
			3:
				if int(G.S.st.get("trained_q", 0)) >= 5:
					nxt = 4
			4:
				if G.sec_stars(1) >= 1:
					nxt = 5
			5:
				if not G.chest_ready():
					_tut_finish()
					return
		if nxt != step:
			G.S.tut = nxt
			step = nxt
			Sfx.play("done")
			G.save_game()
	tut_panel.visible = show and not (modal_layer.visible and modal_kind in ["result", "alert"])
	if not tut_panel.visible:
		tut_ptr.queue_redraw()
		return
	tut_lbl.text = "Étape %d/5 — %s" % [step, TUT.get(step, "")]
	if modal_layer.visible:
		tut_target = null
	else:
		match step:
			1, 2:
				if step == 2 and sel_panel.visible:
					var up = sel_row.find_child("upgrade", false, false)
					if up:
						tut_target = up
				if tut_target == null:
					for b in G.S.b:
						if b.t == "mine":
							var s: int = D.B.mine.s
							tut_target = main.world_to_screen(D.iso(b.x + s / 2.0, b.y + s / 2.0) - Vector2(0, 150 if step == 1 else 40))
							break
			3:
				tut_target = army_btn
			4:
				tut_target = atk_btn
			5:
				tut_target = btn_chest
	tut_ptr.queue_redraw()

func _draw_pointer(c: Control) -> void:
	if tut_target == null or not tut_panel.visible:
		return
	var p := Vector2.ZERO
	var r := 50.0
	if tut_target is Control:
		var ct: Control = tut_target
		if not ct.is_visible_in_tree():
			return
		var rc := ct.get_global_rect()
		p = rc.get_center()
		r = maxf(rc.size.x, rc.size.y) * .62
	else:
		p = tut_target
	var k := fmod(tsec, 1.2) / 1.2
	c.draw_arc(p, r + 6 * sin(tsec * 5), 0, TAU, 48, Color(1, .85, .3, .95), 5)
	c.draw_arc(p, r * (1 + k * .6), 0, TAU, 48, Color(1, .85, .3, .6 * (1 - k)), 4)
	var tip := p + Vector2(0, -r - 10 - 10 * absf(sin(tsec * 4)))
	c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-22, -36), tip + Vector2(22, -36)]), Color(1, .85, .3))
	c.draw_rect(Rect2(tip + Vector2(-9, -76), Vector2(18, 42)), Color(1, .85, .3))

func tick(dt: float) -> void:
	tsec += dt
	if Engine.get_process_frames() % 6 == 0:
		_tut_update()
	elif tut_panel.visible:
		tut_ptr.queue_redraw()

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
	var v := vs()
	if modal_layer.visible:
		toasts.position.y = v.y - 230
	else:
		toasts.position.y = 120 if not is_portrait() else 260
	toasts.add_child(p)
	while toasts.get_child_count() > 3:
		toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, .4)
	tw.tween_callback(p.queue_free)
