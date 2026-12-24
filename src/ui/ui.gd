class_name Ui extends CanvasLayer
## HUD、行囊、技能樹、選單、小地圖。
const INK := Color("e6dccb"); const DIM := Color("a99b86"); const GOLD := Color("d3a75c"); const EDGE := Color("5d4a33")
var g; var root := Control.new(); var hud := Control.new(); var over := Overlay.new(); var font := SystemFont.new(); var bold := SystemFont.new(); var th := Theme.new()
var orb_h: ColorRect; var orb_f: ColorRect; var lh: Label; var lf: Label; var xp: ColorRect; var slots: Array[Dictionary] = []; var bossbar: Control; var bossfill: ColorRect; var pain_r: TextureRect; var quest: Label; var quest2: Label; var ban: Label; var ban2: Label; var ban_t := 0.0; var pts: Button
var title: Control; var inv: Control; var tree: Control; var menu: Control; var dead: Control; var grid: GridContainer; var eqg: GridContainer; var detail: VBoxContainer; var statl: Label; var ashl: Label; var tnodes: VBoxContainer; var sel = null; var panel: Control = null

class Overlay extends Control:
	var u
	func _draw() -> void: u.draw_over(self)

func _init(game) -> void:
	g = game; font.font_names = PackedStringArray(["Songti TC", "Noto Serif CJK TC", "PingFang TC"]); font.font_weight = 500; bold.font_names = font.font_names; bold.font_weight = 900
	th.default_font = font; th.default_font_size = 20; th.set_color("font_color", "Label", INK)
	th.set_stylebox("normal", "Button", box(Color("1b1511"), EDGE)); th.set_stylebox("hover", "Button", box(Color("3a2a1c"), GOLD)); th.set_stylebox("pressed", "Button", box(Color("5a2417"), GOLD)); th.set_stylebox("disabled", "Button", box(Color("12100e"), Color("33291d"))); th.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), GOLD, 2))
	th.set_color("font_color", "Button", INK); th.set_color("font_hover_color", "Button", Color.WHITE); th.set_color("font_disabled_color", "Button", Color("6d6252"))

static func box(bg: Color, bd: Color, w := 1, m := 10) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = bd; s.set_border_width_all(w); s.set_content_margin_all(m); return s
func lab(t: String, z := 20, c := INK, b := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", z); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .9)); l.add_theme_constant_override("shadow_offset_y", 2); l.add_theme_constant_override("shadow_outline_size", 6); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if b: l.add_theme_font_override("font", bold)
	return l
func but(t: String, f: Callable, w := 0) -> Button: var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(w, 46); b.pressed.connect(func(): g.sfx("click"); f.call()); return b
func rect(c: Color, p: Vector2, s: Vector2) -> ColorRect: var r := ColorRect.new(); r.color = c; r.position = p; r.size = s; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
func full(c: Control) -> Control: c.set_anchors_preset(Control.PRESET_FULL_RECT); return c
func icon(n: String) -> Texture2D: return load("res://assets/icons/%s.svg" % n)

func _ready() -> void:
	root.theme = th; full(root); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	var vg := TextureRect.new(); var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(0, 0, 0, 0)); gr.set_color(1, Color(.01, .01, .02, .82)); gr.set_offset(0, .52); gt.gradient = gr; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(.5, .47); gt.fill_to = Vector2(1.08, 1.0); vg.texture = gt; vg.stretch_mode = TextureRect.STRETCH_SCALE; full(vg); vg.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(vg)
	pain_r = TextureRect.new(); var pg := gt.duplicate(); var pr := Gradient.new(); pr.set_color(0, Color(.6, .03, .01, 0)); pr.set_color(1, Color(.75, .03, .01, 1)); pr.set_offset(0, .35); pg.gradient = pr; pain_r.texture = pg; pain_r.stretch_mode = TextureRect.STRETCH_SCALE; pain_r.modulate.a = 0; pain_r.mouse_filter = Control.MOUSE_FILTER_IGNORE; full(pain_r); root.add_child(pain_r)
	over.u = self; full(over); over.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(over); full(hud); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.visible = false; root.add_child(hud); _hud()
	ban = lab("", 56, INK, true); ban2 = lab("", 24, GOLD); for l in [ban, ban2]: l.set_anchors_preset(Control.PRESET_CENTER_TOP); l.grow_horizontal = Control.GROW_DIRECTION_BOTH; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(l)
	ban.position.y = 210; ban2.position.y = 285; ban.modulate.a = 0; ban2.modulate.a = 0
	_title(); inv = _window("行囊", Vector2(1240, 730)); _inv(); tree = _window("技能樹", Vector2(1120, 780)); tnodes = VBoxContainer.new(); tnodes.add_theme_constant_override("separation", 12); tree.get_meta("body").add_child(tnodes); menu = _window("選單", Vector2(560, 620)); _menu()
	dead = full(ColorRect.new()); dead.color = Color(.09, .005, .005, .75); dead.visible = false; root.add_child(dead); var c := full(CenterContainer.new()); dead.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 24); c.add_child(v); var l := lab("你已殞落", 88, Color("d8372a"), true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l); v.add_child(but("於入口復甦", func(): dead.visible = false; g.revive(), 340))

# ---------- HUD ----------
func _orb(a: Color, b: Color) -> ColorRect:
	var r := ColorRect.new(); r.size = Vector2(176, 176); var m := ShaderMaterial.new(); m.shader = load("res://shaders/orb.gdshader"); m.set_shader_parameter("a", a); m.set_shader_parameter("b", b); var n := NoiseTexture2D.new(); n.seamless = true; n.width = 128; n.height = 128; n.noise = FastNoiseLite.new(); m.set_shader_parameter("noise_t", n); r.material = m; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
func _hud() -> void:
	var b := Control.new(); b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(b)
	var bar := Panel.new(); bar.add_theme_stylebox_override("panel", box(Color(.07, .055, .045, .94), Color("6b543a"), 2)); bar.position = Vector2(-352, -112); bar.size = Vector2(704, 100); b.add_child(bar); b.add_child(rect(Color("2c2218"), Vector2(-346, -106), Vector2(692, 2)))
	orb_h = _orb(Color(.86, .07, .03), Color(.2, .008, .005)); orb_h.position = Vector2(-520, -186); b.add_child(orb_h); orb_f = _orb(Color(.95, .5, .1), Color(.28, .08, .01)); orb_f.position = Vector2(344, -186); b.add_child(orb_f)
	lh = lab("", 21, INK, true); lh.size = Vector2(176, 30); lh.position = Vector2(-520, -112); lf = lab("", 21, INK, true); lf.size = Vector2(176, 30); lf.position = Vector2(344, -112); for l in [lh, lf]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(l)
	for i in 8:
		var s := Button.new(); s.position = Vector2(-336 + i * 85, -100); s.size = Vector2(76, 76); s.focus_mode = Control.FOCUS_NONE; s.add_theme_stylebox_override("normal", box(Color("241710"), Color("7a6040"), 2, 8)); s.add_theme_stylebox_override("hover", box(Color("3d2517"), GOLD, 2, 8)); s.add_theme_stylebox_override("pressed", box(Color("5a2417"), GOLD, 2, 8)); s.icon = icon("s%d" % i); s.expand_icon = true; s.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(s)
		s.tooltip_text = "%s\n%s%s" % [Data.SKILLS[i].n, Data.SKILLS[i].d, "\n冷卻 %s 秒" % Data.SKILLS[i].cd if Data.SKILLS[i].cd else ""]; if i > 1: s.pressed.connect(func(): g.P.cast(i, _auto()))
		var c := rect(Color(0, 0, 0, .76), Vector2(2, 2), Vector2(72, 0)); s.add_child(c); var n := lab("", 28, INK, true); n.size = Vector2(76, 76); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; s.add_child(n)
		var k := lab(Data.SKILLS[i].key, 15); k.size = Vector2(76, 18); k.position = Vector2(0, 66); k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; s.add_child(k); slots.append({b = s, c = c, n = n})
	b.add_child(rect(Color("0a0806"), Vector2(-352, -10), Vector2(704, 7))); xp = rect(Color("d9b05e"), Vector2(-351, -9), Vector2(0, 5)); b.add_child(xp)
	pts = but("可分配技能點", func(): toggle(tree)); pts.position = Vector2(-110, -172); pts.size = Vector2(220, 46); pts.focus_mode = Control.FOCUS_NONE; pts.add_theme_stylebox_override("normal", box(Color("5a3a12"), GOLD, 2)); b.add_child(pts)
	quest = lab("", 30, GOLD, true); quest.position = Vector2(28, 20); quest2 = lab("", 19); quest2.position = Vector2(28, 62); hud.add_child(quest); hud.add_child(quest2)
	bossbar = Control.new(); bossbar.set_anchors_preset(Control.PRESET_CENTER_TOP); hud.add_child(bossbar); var bl := lab(Data.FOES.boss.n, 28, INK, true); bl.position = Vector2(-300, 18); bl.size = Vector2(600, 36); bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bossbar.add_child(bl); bossbar.add_child(rect(Color("8a6a44"), Vector2(-322, 60), Vector2(644, 22))); bossbar.add_child(rect(Color("0c0504"), Vector2(-320, 62), Vector2(640, 18))); bossfill = rect(Color("b3200f"), Vector2(-319, 63), Vector2(638, 16)); bossbar.add_child(bossfill)
	var row := HBoxContainer.new(); row.set_anchors_preset(Control.PRESET_TOP_RIGHT); row.grow_horizontal = Control.GROW_DIRECTION_BEGIN; row.position = Vector2(-28, 262); hud.add_child(row); for q in [["行囊 I", func(): toggle(inv)], ["技能 K", func(): toggle(tree)], ["選單", func(): toggle(menu)]]: var w := but(q[0], q[1]); w.focus_mode = Control.FOCUS_NONE; row.add_child(w)
func _auto() -> Vector2: var n: Array = g.near(g.P.p, 11); n.sort_custom(func(a, b): return a.p.distance_to(g.P.p) < b.p.distance_to(g.P.p)); return n[0].p if n else g.P.p + g.P.dir() * 5

func say(a: String, b := "") -> void: ban.text = a; ban2.text = b; ban_t = 3.0
func pain(k: float) -> void: pain_r.modulate.a = clampf(.25 + k * 1.5, 0, .8)
func start() -> void: title.visible = false; hud.visible = true
func show_dead() -> void: dead.visible = true
func key(k: int) -> bool:
	if g.P.dead: return true
	match k:
		KEY_I, KEY_C: toggle(inv); return true
		KEY_K: toggle(tree); return true
		KEY_ESCAPE: toggle(panel if panel else menu); return true
	return false
func toggle(w: Control) -> void:
	if g.P.dead: return
	var on := panel != w; for x in [inv, tree, menu]: x.visible = false
	panel = w if on else null; if on: w.visible = true
	g.paused = on; g.hold_l = false; g.hold_r = false; sel = null; if w == inv: draw_inv()
	if w == tree: draw_tree()
	if not on: g.save()

func tick(dt: float) -> void:
	var P: Player = g.P; var S: Dictionary = g.S; ban_t -= dt; ban.modulate.a = move_toward(ban.modulate.a, 1.0 if ban_t > .5 else 0.0, dt * 3); ban2.modulate.a = ban.modulate.a; over.queue_redraw()
	if not hud.visible: return
	orb_h.material.set_shader_parameter("v", P.hp / g.ST.life); orb_f.material.set_shader_parameter("v", P.fury / 100.0); lh.text = "%d / %d" % [maxi(0, roundi(P.hp)), roundi(g.ST.life)]; lf.text = str(maxi(0, roundi(P.fury))); xp.size.x = 702.0 * S.xp / Data.need_xp(S.lvl)
	for i in 8:
		var c: float = P.cd[i]; var m: float = Data.SKILLS[i].cd; var s := slots[i]; var h := 72.0 * clampf(c / m, 0, 1) if m else 0.0; s.c.size.y = h; s.c.position.y = 74 - h; s.n.text = str(P.pots) if i == 7 else str(ceili(c)) if c > .05 and m > 1 else ""
		s.b.self_modulate = Color(.35, .35, .35) if (i < 6 and S.rank[i] == 0) or (i == 7 and P.pots == 0) or (i == 1 and P.fury < 8) else Color.WHITE
	pts.visible = S.pts > 0; pts.text = "技能點 %d，按 K 分配" % S.pts; pain_r.modulate.a = maxf(pain_r.modulate.a - dt * 1.4, .3 + .12 * sin(g.time * 6) if P.hp < g.ST.life * .25 and not P.dead else 0.0)
	var z: int = g.D.room_at(P.p); quest.text = {start = "墓城入口", yard = "枯骸墓園", hall = "傾頹聖堂", crypt = "沉眠墓窖", ritual = "詛咒聖壇", boss = "燼火祭壇"}[g.D.rooms[z].theme] if z >= 0 else "斷垣迴廊"; quest2.text = "等級 %d，世界層級 %d\n%s" % [S.lvl, S.tier, "踏入血門" if g.portal else "前往祭壇，終結莫瓦倫" if g.seals >= g.need else "擊敗菁英取得聖印　%d / %d" % [g.seals, g.need]]
	var b: Enemy = g.boss; bossbar.visible = b.intro and not b.dead and b.st != "idle"; bossfill.size.x = 638 * maxf(0, b.hp / b.hpm)

func draw_over(o: Control) -> void:
	if not g.started: return
	var cam: Camera3D = g.cam; var dt := o.get_process_delta_time()
	for e: Enemy in g.foes:
		if e.dead or e.kind == "boss" or not e.vis or (e.hp >= e.hpm and g.hover != e and not e.elite): continue
		var p := cam.unproject_position(Vector3(e.p.x, 2.15 * e.rig.size, e.p.y)); var w := 104.0 if e.elite else 64.0
		if e.elite or g.hover == e: _text(o, e.name, p - Vector2(0, 14), 19, Data.ELITE[e.elite][1].lightened(.3) if e.elite else INK)
		o.draw_rect(Rect2(p.x - w / 2 - 2, p.y - 2, w + 4, 10), Color(0, 0, 0, .8)); o.draw_rect(Rect2(p.x - w / 2, p.y, w * maxf(0, e.hp / e.hpm), 6), Color("4a9ade") if e.frz > 0 else Color("b81e14"))
	var used: Array[Rect2] = []
	for d in g.drops:
		d.box = Rect2(); if d.it.has("pot") or d.t < .5 or d.p.distance_to(g.P.p) > 17: continue
		var p := cam.unproject_position(Vector3(d.p.x, .9, d.p.y)); var w: float = bold.get_string_size(d.it.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 24; var r := Rect2(p.x - w / 2, p.y - 15, w, 30)
		for i in 10: if used.any(func(u): return u.intersects(r)): r.position.y -= 33
		used.append(r); d.box = r; var c: Color = Data.RCOL[d.it.r]; o.draw_rect(r, Color("3a2c1e") if g.hover_loot == d else Color(.04, .035, .03, .86)); o.draw_rect(r, c, false, 2.0 if d.it.r == 3 else 1.0); _text(o, d.it.name, r.get_center() + Vector2(0, 7), 19, c)
	for i in range(g.nums.size() - 1, -1, -1):
		var n: Dictionary = g.nums[i]; n.t += dt; if n.t > .95: g.nums.remove_at(i); continue
		var c: Color = n.c; c.a = clampf((.95 - n.t) * 4, 0, 1); _text(o, n.s, cam.unproject_position(n.p + Vector3(0, .9 * (1.0 - exp(-n.t * 7)), 0)), int(n.z * (1.0 + (1.1 if n.z > 30 else .6) * maxf(0, 1.0 - n.t * 7))), c)
	_map(o)
func _text(o: Control, s: String, p: Vector2, z: int, c: Color) -> void:
	var q := p - Vector2(bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x / 2, 0); o.draw_string_outline(bold, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 7, Color(.05, .02, .015, c.a)); o.draw_string(bold, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)

func _map(o: Control) -> void:
	var c := Vector2(o.size.x - 140, 136); var R := 112.0; var k := 2.6; var P: Player = g.P; var D: Dungeon = g.D; o.draw_circle(c, R, Color(.03, .028, .035, .82)); var rot := PI / 4
	var to := func(q: Vector2) -> Vector2: return ((q - P.p) * k).rotated(rot)
	var x0 := floori(P.p.x / 4); var z0 := floori(P.p.y / 4); o.draw_set_transform(c, rot, Vector2.ONE)
	for z in range(z0 - 11, z0 + 12): for x in range(x0 - 11, x0 + 12):
		if D.is_floor(x, z):
			var q := (Vector2(x * 4 + 2, z * 4 + 2) - P.p) * k; if q.length() > R - 8: continue
			var rm := D.zone[z * Dungeon.N + x] - 2; o.draw_rect(Rect2(q - Vector2(2, 2) * k, Vector2(4, 4) * k), Color("5b4c3f") if g.explored.has(rm) else Color("2f2824"))
	o.draw_set_transform(Vector2.ZERO)
	var dot := func(q: Vector2, r: float, col: Color): var v: Vector2 = to.call(q); if v.length() < R - 6: o.draw_circle(c + v, r, col)
	for f in g.level.fires: dot.call(f.p, 2.0, Color("d9823a"))
	for h in g.level.chests: if not h.open: dot.call(h.p, 4.0, Color("ffd860"))
	if g.level.shrine and g.level.shrine.state == 0: dot.call(g.level.shrine.p, 5.0, Color("b06aff"))
	for e in g.foes: if not e.dead and e.vis: dot.call(e.p, 7.0 if e.kind == "boss" else 4.5 if e.elite else 3.0, Color("ff4a20") if e.kind == "boss" else Color("ffb04a") if e.elite else Color("d8281c"))
	for e in g.foes: if e.elite and not e.dead and not e.vis and g.seals < g.need: var v: Vector2 = to.call(e.p); o.draw_circle(c + v.limit_length(R - 10), 4, Color("ffb04a"))
	if g.portal: dot.call(g.portal.p, 6.0, Color("ff3030"))
	var bd: Vector2 = to.call(D.rooms[D.boss_room].c); if bd.length() > R - 14: bd = bd.normalized() * (R - 10)
	o.draw_colored_polygon(PackedVector2Array([c + bd + Vector2(0, -8), c + bd + Vector2(7, 0), c + bd + Vector2(0, 8), c + bd + Vector2(-7, 0)]), Color("ff7a30"))
	var f := Vector2(sin(P.a), cos(P.a)).rotated(rot); var s := f.orthogonal(); o.draw_colored_polygon(PackedVector2Array([c + f * 9, c - f * 6 + s * 6, c - f * 3, c - f * 6 - s * 6]), Color.WHITE)
	o.draw_arc(c, R, 0, TAU, 72, Color("0b0907"), 9, true); o.draw_arc(c, R, 0, TAU, 72, Color("8a6d43"), 3, true)

# ---------- 視窗 ----------
func _title() -> void:
	title = full(Control.new()); root.add_child(title); var sh := TextureRect.new(); var t := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(.01, .008, .015, .93)); gr.set_color(1, Color(.01, .008, .015, 0)); t.gradient = gr; t.fill_to = Vector2(.62, 0); sh.texture = t; full(sh); sh.stretch_mode = TextureRect.STRETCH_SCALE; title.add_child(sh)
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); v.grow_vertical = Control.GROW_DIRECTION_BEGIN; v.position = Vector2(110, -90); v.add_theme_constant_override("separation", 14); title.add_child(v); v.add_child(lab("燼夜墓城", 132, INK, true)); var d := lab("主教莫瓦倫以亡者之骨重燃聖火。\n穿過墓園與傾頹的聖堂，在祭壇前終結他。", 24); v.add_child(d)
	v.add_child(lab("左鍵　移動、攻擊、拾取　　　右鍵　按住旋風斬\nWASD　移動，左鍵朝游標揮砍　　　1 2 3 4　技能\n空白鍵　閃避　　　Q　藥水　　　E　拾取　　　I　行囊　　　K　技能樹", 19, DIM)); var b := but("繼續征途（等級 %d）" % g.S.lvl if g.S.lvl > 1 or g.S.tier > 1 else "踏入墓城", g.start_game, 330); b.custom_minimum_size.y = 62; b.add_theme_font_size_override("font_size", 27); b.add_theme_stylebox_override("normal", box(Color("6b160e"), Color("d08a55"), 2)); b.add_theme_stylebox_override("hover", box(Color("8f2115"), Color("ffb070"), 2)); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(b); b.call_deferred("grab_focus")
func _window(n: String, s: Vector2) -> Control:
	var w := full(ColorRect.new()); w.color = Color(.01, .008, .015, .62); w.visible = false; root.add_child(w); var c := full(CenterContainer.new()); w.add_child(c); var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(Color("15100df7"), Color("6b543a"), 2, 26)); p.custom_minimum_size = s; c.add_child(p); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 16); p.add_child(v)
	var h := HBoxContainer.new(); v.add_child(h); var l := lab(n, 34, INK, true); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l); h.add_child(but("關閉", func(): toggle(w), 90)); w.set_meta("body", v); return w
func _menu() -> void:
	var v: VBoxContainer = menu.get_meta("body")
	for q in [["音量", "vol", 0.0, 1.0, .05], ["3D 解析度比例（越低越順）", "scale", .5, 1.0, .01]]:
		var l := lab("", 20); v.add_child(l); var s := HSlider.new(); s.min_value = q[2]; s.max_value = q[3]; s.step = q[4]; s.value = g.S[q[1]]; s.custom_minimum_size.y = 34; v.add_child(s); var f := func(x: float): g.S[q[1]] = x; l.text = "%s　%d%%" % [q[0], roundi(x * 100)]; g.apply_settings()
		s.value_changed.connect(f); l.text = "%s　%d%%" % [q[0], roundi(s.value * 100)]
	v.add_child(but("切換全螢幕", func(): var w := g.get_window() as Window; w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN)); v.add_child(but("繼續遊戲", func(): toggle(menu)))
	var rb := but("重新開始（刪除進度）", func(): pass)
	rb.pressed.connect(_reset.bind(rb)); v.add_child(rb); v.add_child(but("儲存並離開", _quit))

var _armed := false
func _quit() -> void: g.save(); g.get_tree().quit()
func _reset(rb: Button) -> void:
	if not _armed: _armed = true; rb.text = "再按一次確認，等級與裝備將全部消失"; return
	var n := Data.fresh(); n.vol = g.S.vol; n.scale = g.S.scale; n.seed = randi() % 100000
	_armed = false; rb.text = "重新開始（刪除進度）"; g.S = n; g.ST = Data.stats(n); toggle(menu); g.enter(); g.save()

func _inv() -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 30); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; inv.get_meta("body").add_child(h)
	var a := VBoxContainer.new(); a.custom_minimum_size.x = 300; h.add_child(a); a.add_child(lab("已裝備", 21, GOLD)); eqg = GridContainer.new(); eqg.columns = 4; a.add_child(eqg); statl = lab("", 19); a.add_child(statl)
	var b := VBoxContainer.new(); h.add_child(b); ashl = lab("", 21, GOLD); b.add_child(ashl); grid = GridContainer.new(); grid.columns = 6; b.add_child(grid)
	b.add_child(but("分解所有普通與魔法裝備", _salvage_low))
	detail = VBoxContainer.new(); detail.custom_minimum_size.x = 330; detail.add_theme_constant_override("separation", 6); h.add_child(detail)
func _salvage_low() -> void:
	for it in g.S.bag: if it.r < 2: g.S.ash += Data.salvage(it)
	g.S.bag = g.S.bag.filter(func(i): return i.r >= 2); sel = null; draw_inv()
func _salvage(it: Dictionary) -> void:
	g.S.ash += Data.salvage(it); g.S.bag = g.S.bag.filter(func(i): return not is_same(i, it)); sel = null; draw_inv.call_deferred()
func _click(it: Dictionary, slot: String) -> void:
	if is_same(sel, it) and slot == "": equip(it)
	else: sel = it; g.sfx("click"); draw_inv.call_deferred()
func _cell(it, slot := "") -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(68, 68); b.expand_icon = true; b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if it:
		var c: Color = Data.RCOL[it.r]; b.icon = icon(it.slot); for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]: b.add_theme_color_override(k, c)
		b.add_theme_stylebox_override("normal", box(c.darkened(.82), Color.WHITE if is_same(sel, it) else c, 2, 9)); b.tooltip_text = it.name; b.pressed.connect(_click.bind(it, slot))
		if slot == "" and Data.score(it) > Data.score(g.S.eq.get(it.slot, {st = {}, up = 0, pow = false})): var l := lab("▲", 16, Color("8fd16a")); l.position = Vector2(48, 2); b.add_child(l)
	else:
		b.disabled = true; b.add_theme_stylebox_override("disabled", box(Color("0b0908"), Color("33291d"), 1, 9)); if slot: b.icon = icon(slot); b.add_theme_color_override("icon_disabled_color", Color("3b3126"))
	return b
func equip(it: Dictionary) -> void:
	var i := -1; for k in g.S.bag.size(): if is_same(g.S.bag[k], it): i = k
	if i < 0: return
	var old = g.S.eq.get(it.slot); g.S.eq[it.slot] = it
	if old: g.S.bag[i] = old
	else: g.S.bag.remove_at(i)
	g.sfx("loot"); draw_inv.call_deferred()
func draw_inv() -> void:
	var S: Dictionary = g.S; g.ST = Data.stats(S); g.P.hp = minf(g.P.hp, g.ST.life); var T: Dictionary = g.ST; for x in [grid, eqg, detail]: for c in x.get_children(): c.queue_free()
	for k in Data.SLOTS: eqg.add_child(_cell(S.eq.get(k), k))
	for i in Data.BAG: grid.add_child(_cell(S.bag[i] if i < S.bag.size() else null))
	ashl.text = "背包 %d / %d　　聖灰 %d" % [S.bag.size(), Data.BAG, S.ash]; statl.text = "\n攻擊力　%d\n生命上限　%d\n減傷　%d%%\n暴擊率　%d%%\n暴擊傷害　+%d%%\n攻擊速度　+%d%%\n移動速度　+%d%%\n冷卻縮減　%d%%" % [T.atk, T.life, T.dr * 100, T.crit, T.cdmg, T.aspd, T.mspd, T.cdr]
	if sel == null: var l := lab("選擇一件裝備查看屬性。\n再點一次背包中的裝備可直接穿上。\n分解裝備可得聖灰，用來強化已裝備的物品。", 19, DIM); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 320; detail.add_child(l); return
	var it: Dictionary = sel; var cur = S.eq.get(it.slot); var on := is_same(cur, it); var add := func(s: String, z: int, c: Color): var l := lab(s, z, c); l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY; l.custom_minimum_size.x = 320; detail.add_child(l)
	add.call(it.name + (" +%d" % it.up if it.up else ""), 26, Data.RCOL[it.r]); add.call("%s%s，物品等級 %d" % [Data.RARITY[it.r], Data.SLOTS[it.slot][0], it.il], 18, DIM); for k in it.st: add.call(Data.fmt(k, Data.item_stat(it, k)), 19, INK)
	if it.pow: add.call(Data.POWER[it.slot], 19, Color("ef9a4a"))
	if on:
		var c := Data.upgrade_cost(it); var b := but("強化 +8%%（聖灰 %d）" % c if it.up < Data.MAX_UPGRADE else "已強化至上限", func(): S.ash -= c; it.up += 1; g.sfx("level", -6); draw_inv.call_deferred()); b.disabled = it.up >= Data.MAX_UPGRADE or S.ash < c; detail.add_child(b)
	else:
		if cur: add.call("與已裝備相比", 19, GOLD); var ks := {}; ks.merge(it.st); ks.merge(cur.st); for k in ks: var v := Data.item_stat(it, k) - Data.item_stat(cur, k); if absf(v) > .04: add.call(Data.fmt(k, v), 18, Color("8fd16a") if v > 0 else Color("e0644f"))
		detail.add_child(but("裝備", equip.bind(it))); detail.add_child(but("分解（聖灰 +%d）" % Data.salvage(it), _salvage.bind(it)))

func draw_tree() -> void:
	for c in tnodes.get_children(): c.queue_free()
	var S: Dictionary = g.S; tnodes.add_child(lab("可用技能點　%d" % S.pts, 22, GOLD))
	for grp in [["主動技能", Data.SKILLS.slice(0, 6), "rank", Data.MAX_RANK, "s"], ["被動技能", Data.PASSIVES, "pas", Data.MAX_PASSIVE, "p"]]:
		tnodes.add_child(lab(grp[0], 23, GOLD, true)); var gd := GridContainer.new(); gd.columns = 2; gd.add_theme_constant_override("h_separation", 26); gd.add_theme_constant_override("v_separation", 10); tnodes.add_child(gd)
		for i in 6:
			var q: Dictionary = grp[1][i]; var n: int = S[grp[2]][i]; var h := HBoxContainer.new(); h.custom_minimum_size = Vector2(510, 74); h.add_theme_constant_override("separation", 12); gd.add_child(h); var t := TextureRect.new(); t.texture = icon("%s%d" % [grp[4], i]); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.custom_minimum_size = Vector2(58, 58); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; t.modulate = Color.WHITE if n else Color(.35, .35, .35); h.add_child(t)
			var l := lab("%s　%d / %d\n%s" % [q.n, n, grp[3], q.d if grp[4] == "s" else "每級 %s +%d%%，目前 +%d%%" % [q.d, q.v, q.v * n]], 17); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY; h.add_child(l)
			var b := but("強化" if n else "學習", func(): S.pts -= 1; S[grp[2]][i] += 1; g.ST = Data.stats(S); g.sfx("level", -6); draw_tree.call_deferred(), 84); b.disabled = S.pts <= 0 or n >= grp[3]; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
