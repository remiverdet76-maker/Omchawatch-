extends Node
## Effets sonores synthétisés au démarrage, musique composée et voix des unités (autoload « Sfx »).

const RATE := 22050
var streams := {}
var last := {}
var pool: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var voice_p: AudioStreamPlayer
var tracks := {}
var cur_track := "home"
var voice_t := 0
var fade: Tween

func _ready() -> void:
	_build()
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	tracks.home = _load_ogg("res://audio/music_home.ogg", true)
	tracks.battle = _load_ogg("res://audio/music_battle.ogg", true)
	music = AudioStreamPlayer.new()
	music.stream = tracks.home
	music.volume_db = -8
	add_child(music)
	voice_p = AudioStreamPlayer.new()
	voice_p.volume_db = 1
	add_child(voice_p)
	call_deferred("update_music")

func update_music() -> void:
	var on: bool = G.S.get("mus", true)
	if on and not music.playing:
		music.play()
	elif not on and music.playing:
		music.stop()

## Change de morceau avec un fondu (« home » ou « battle »).
func track(k: String) -> void:
	if k == cur_track or not tracks.has(k):
		return
	cur_track = k
	if fade:
		fade.kill()
	fade = create_tween()
	fade.tween_property(music, "volume_db", -40.0, .6)
	fade.tween_callback(func():
		music.stream = tracks[k]
		if G.S.get("mus", true):
			music.play())
	fade.tween_property(music, "volume_db", -8.0 if k == "home" else -10.0, .8)

## Réplique radio d'une unité (une à la fois, au plus toutes les 1,2 s).
func voice(k: String) -> void:
	if not G.S.get("snd", true) or not G.S.get("voice", true):
		return
	var t := Time.get_ticks_msec()
	if t - voice_t < 1200 and k != "v_alert":
		return
	var path := "res://audio/%s.ogg" % k
	if not ResourceLoader.exists(path):
		return
	voice_t = t
	voice_p.stream = load(path)
	voice_p.play()

func play(k: String, vol := 0.0) -> void:
	if not G.S.get("snd", true) or not streams.has(k):
		return
	var t := Time.get_ticks_msec()
	if last.get(k, -1000) > t - 55:
		return
	last[k] = t
	for p in pool:
		if not p.playing:
			p.stream = streams[k]
			p.volume_db = vol
			p.play()
			return

# ------------------------------------------------------------------ synthèse
class Buf:
	var d := PackedFloat32Array()
	func _init(sec: float) -> void:
		d.resize(int(sec * RATE) + 1)
	func tone(f0: float, f1: float, dur: float, kind: String, vol: float, delay := 0.0) -> void:
		var n := int(dur * RATE)
		var off := int(delay * RATE)
		var ph := 0.0
		for i in n:
			if off + i >= d.size():
				break
			var t := float(i) / n
			var f := f0 * pow(f1 / f0, t)
			ph += f / RATE
			var x := 0.0
			var fr := ph - floorf(ph)
			match kind:
				"sine":
					x = sin(ph * TAU)
				"square":
					x = 1.0 if fr < 0.5 else -1.0
				"saw":
					x = fr * 2.0 - 1.0
				"tri":
					x = 4.0 * absf(fr - 0.5) - 1.0
			var env := minf(1.0, i / (0.004 * RATE)) * pow(1.0 - t, 1.6)
			d[off + i] += x * vol * env
	func noise(dur: float, vol: float, fc0: float, delay := 0.0, fc1 := 80.0) -> void:
		var n := int(dur * RATE)
		var off := int(delay * RATE)
		var y := 0.0
		for i in n:
			if off + i >= d.size():
				break
			var t := float(i) / n
			var fc := fc0 * pow(fc1 / fc0, t)
			var a := clampf(TAU * fc / RATE, 0.0, 1.0)
			y += a * (randf() * 2.0 - 1.0 - y)
			d[off + i] += y * vol * 2.2 * pow(1.0 - t, 1.3)
	func stream(loop := false) -> AudioStreamWAV:
		var b := PackedByteArray()
		b.resize(d.size() * 2)
		for i in d.size():
			b.encode_s16(i * 2, int(clampf(d[i], -1.0, 1.0) * 32000))
		var s := AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.mix_rate = RATE
		s.stereo = false
		s.data = b
		if loop:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = d.size() - 1
		return s

func _mk(k: String, sec: float, f: Callable) -> void:
	var b := Buf.new(sec)
	f.call(b)
	streams[k] = b.stream()

func _build() -> void:
	_mk("tap", .08, func(b): b.tone(900, 700, .06, "sine", .35))
	_mk("open", .1, func(b): b.tone(500, 900, .09, "tri", .35))
	_mk("build", .25, func(b): b.tone(300, 600, .12, "square", .15); b.tone(600, 1200, .12, "square", .12, .1))
	_mk("done", .45, func(b):
		var fs := [523, 659, 784, 1046]
		for i in 4: b.tone(fs[i], fs[i], .18, "tri", .35, i * .07))
	_mk("coin", .2, func(b): b.tone(1300, 1300, .06, "square", .12); b.tone(1750, 1750, .12, "square", .12, .06))
	_mk("gem", .22, func(b):
		var fs := [1200, 1600, 2000]
		for i in 3: b.tone(fs[i], fs[i] * 1.01, .1, "sine", .3, i * .05))
	_mk("no", .18, func(b): b.tone(220, 160, .16, "square", .18))
	_mk("laser", .14, func(b): b.tone(1500, 300, .12, "saw", .13))
	_mk("shot", .08, func(b): b.tone(900, 500, .06, "square", .08))
	_mk("cannon", .3, func(b): b.noise(.25, .5, 900); b.tone(140, 50, .25, "sine", .5))
	_mk("missile", .45, func(b): b.noise(.4, .3, 2500, 0, 400))
	_mk("zap", .2, func(b):
		for i in 4: b.tone(200 + randf() * 1800, 100, .05, "square", .1, i * .03))
	_mk("boom", .75, func(b): b.noise(.7, .8, 1400, 0, 60); b.tone(90, 30, .6, "sine", .6))
	_mk("die", .17, func(b): b.tone(500, 120, .15, "tri", .2))
	_mk("deploy", .09, func(b): b.tone(400, 800, .07, "sine", .25))
	_mk("alarm", .75, func(b):
		for i in 3: b.tone(600, 900, .2, "saw", .13, i * .25))
	_mk("strike", 1.25, func(b): b.noise(1.2, .9, 4000, 0, 60); b.tone(60, 25, 1.2, "sine", .7))
	_mk("win", .8, func(b):
		var fs := [392, 523, 659, 784, 1046]
		for i in 5: b.tone(fs[i], fs[i], .3, "tri", .35, i * .11))
	_mk("lose", .85, func(b):
		var fs := [440, 370, 311, 220]
		for i in 4: b.tone(fs[i], fs[i] * .98, .35, "tri", .3, i * .16))

func _load_ogg(path: String, loop: bool) -> AudioStream:
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = loop
	return st
