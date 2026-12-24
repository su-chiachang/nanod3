class_name Bot extends RefCounted
## 自動遊玩：給煙霧測試、效能量測與截圖用。執行：godot -- --bot --shots --secs=60
var g; var shots := false; var secs := 1e9; var ft := PackedFloat32Array(); var el := 0.0; var next := 3.0; var n := 0; var goal := -1; var wait := 0.0; var warp := false; var bench := false; var nofoes := false; var frozen := 0.0
func _init(game, args: PackedStringArray) -> void:
	g = game; shots = args.has("--shots"); warp = args.has("--bossroom")
	for a in args: if a.begins_with("--secs="): secs = float(a.get_slice("=", 1))
	for a in args: if a.begins_with("--off="):
		for k in a.get_slice("=", 1).split(","):
			if k == "ssao": g.env.ssao_enabled = false
			elif k == "fog": g.env.volumetric_fog_enabled = false
			elif k == "glow": g.env.glow_enabled = false
			elif k == "shadow": g.sun.shadow_enabled = false
			elif k == "lights": for f in g.level.fires: f.light.visible = false
			elif k == "over": g.ui.visible = false
			elif k == "parts": for f in g.level.fires: f.part.visible = false
			elif k == "props": for m in g.level.get_children(): if m is MultiMeshInstance3D and not m.multimesh.use_colors: m.visible = false
			elif k == "floor": for m2 in g.level.get_children(): if m2 is MultiMeshInstance3D and m2.multimesh.use_colors: m2.visible = false
			elif k == "foes": nofoes = true
			elif k == "bilinear": g.get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			elif k == "fxaa": g.get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			elif k == "half": g.get_viewport().scaling_3d_scale = .5
	bench = args.has("--bench")
	if bench: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); g.S.lvl = 20; g.S.rank = [2, 2, 2, 2, 2, 2]; g.ST = Data.stats(g.S); g.P.p = g.D.rooms[2].c + Vector2(2, 2); g.focus = g.P.p
	if warp: g.seals = 9; g.S.lvl = 7; g.S.rank = [3, 3, 3, 2, 2, 2]; g.ST = Data.stats(g.S); g.P.hp = g.ST.life; g.P.p = g.D.rooms[g.D.boss_room].c + Vector2(0, 8)

func think(dt: float) -> void:
	var P: Player = g.P; var S: Dictionary = g.S
	if P.dead: return
	if bench:
		P.inv = 1
		while g.foes.filter(func(e): return not e.dead and e.p.distance_to(P.p) < 16).size() < 30: g.raise(g._around(P.p, 10), 30)
	while S.pts > 0:
		var i: int = [3, 4, 5, 0, 2, 1][S.lvl % 6]; S.pts -= 1
		if S.lvl % 3 == 0 and S.pas[S.lvl / 3 % 6] < 5: S.pas[S.lvl / 3 % 6] += 1
		else: S.rank[i] = mini(8, S.rank[i] + 1)
		g.ST = Data.stats(S)
	for it in S.bag.duplicate():
		S.bag.erase(it)
		if Data.score(it) > Data.score(S.eq[it.slot]): S.eq[it.slot] = it
		else: S.ash += Data.salvage(it)
		g.ST = Data.stats(S)
	for k in S.eq:
		var it: Dictionary = S.eq[k]; if it.up < 5 and S.ash >= Data.upgrade_cost(it): S.ash -= Data.upgrade_cost(it); it.up += 1; g.ST = Data.stats(S)
	if P.hp < g.ST.life * .45: P.cast(7, P.p)
	var c: Array = g.foes.filter(func(e): return not e.dead and e.p.distance_to(P.p) < 14 and (e != g.boss or g.seals >= g.need) and g.D.los(P.p, e.p, Dungeon.SIGHT))
	c.sort_custom(func(a, b): return a.p.distance_to(P.p) < b.p.distance_to(P.p)); g.hold_r = false
	for s in g.strikes: if s.c.distance_to(P.p) < s.r + .4 and s.t < .45 and P.cd[6] <= 0: P.cast(6, P.p + (P.p - s.c).normalized() * 4 + Vector2(.1, 0)); return
	if c:
		var e: Enemy = c[0]; g.aim = e.p; var d := e.p.distance_to(P.p); var cl: int = c.filter(func(q): return q.p.distance_to(P.p) < 4.5).size()
		if cl >= 3 or e.kind == "boss" or e.elite:
			if S.rank[5]: P.cast(5, e.p)
			if S.rank[4] and d < 4.5: P.cast(4, e.p)
		if S.rank[3] and d > 3 and d < 9 and (c.size() > 2 or e.kind == "boss"): P.cast(3, e.p)
		if d < 8: P.cast(2, e.p)
		if cl >= 2 and P.fury > 30 or P.act == "whirl" and cl > 0: g.hold_r = true
		elif P.act == "" and P.tgt != e: P.tgt = e; P.path.clear(); P.repath = 0
		return
	if g.drops.size() and P.loot == null:
		var q: Array = g.drops.filter(func(x): return not x.it.has("pot") and x.p.distance_to(P.p) < 14); if q: P.loot = q[0]
	if P.loot != null: return
	for h in g.level.chests: if not h.open and not h.locked and h.p.distance_to(P.p) < 16: _walk(h.p + Vector2(sin(h.node.rotation.y), cos(h.node.rotation.y)) * 1.2, dt); return
	if g.portal: _walk(g.portal.p, dt); return
	if g.seals < g.need and goal == g.D.boss_room:
		var el: Array = g.foes.filter(func(e): return e.elite and not e.dead); if el: _walk(el[0].p, dt); return
	if g.level.shrine and g.level.shrine.state == 1: _walk(g.level.shrine.p + Vector2(0, 2), dt); return
	if g.boss.st != "idle" and not g.boss.dead: _walk(g.boss.p, dt); return
	# 依距離起點遠近逐一探索，Boss 房最後
	if goal < 0 or g.explored.has(goal) and P.p.distance_to(g.D.rooms[goal].c) < 5:
		var left := range(g.D.rooms.size()).filter(func(i): return i != goal and not done.has(i) and i != g.D.boss_room); if goal >= 0: done[goal] = 1
		left.sort_custom(func(a, b): return g.D.rooms[a].dist < g.D.rooms[b].dist); goal = left[0] if left else g.D.boss_room
	_walk(g.D.rooms[goal].c + Vector2(1.9 if g.D.rooms[goal].theme != "ritual" else 0.0, 1.9), dt)
var done := {}
var cost := Vector4.ZERO  # process、算繪 CPU、GPU、frame setup（ms 累計）
func _walk(p: Vector2, dt: float) -> void: wait -= dt; if g.P.goal == null or wait <= 0: wait = 1.5; g.P.go_to(p)

func after(raw: float) -> void:
	el += raw
	if nofoes: for e in g.foes: e.rig.visible = false
	if g.stop > 0: frozen += raw
	if el > 2:
		var v: RID = g.get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(v, true)
		cost += Vector4(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, RenderingServer.viewport_get_measured_render_time_cpu(v), RenderingServer.viewport_get_measured_render_time_gpu(v), RenderingServer.get_frame_setup_time_cpu())
	if el > 2: ft.append(raw * 1000)
	if shots and el > next and (not OS.get_cmdline_user_args().has("--hits") or g.stop > .05): next += 4.0; DirAccess.make_dir_recursive_absolute("res://reports/screenshots"); g.get_viewport().get_texture().get_image().save_jpg("res://reports/screenshots/%s_%02d.jpg" % ["boss" if warp else "shot", n], .9); n += 1
	if el > secs:
		var s := Array(ft); s.sort(); var sum := 0.0; for x in s: sum += x
		var m := sum / s.size(); print("PERF frames=%d avg_ms=%.2f fps=%.1f p95_ms=%.2f p99_ms=%.2f max_ms=%.1f draws=%d prims=%d vram_mb=%.0f mem_mb=%.0f gpu=%s res=%s scale=%.2f" % [s.size(), m, 1000 / m, s[int(s.size() * .95)], s[int(s.size() * .99)], s[-1], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, RenderingServer.get_video_adapter_name(), g.get_viewport().get_visible_rect().size, g.S.scale])
		print("COST process=%.1f render_cpu=%.1f gpu=%.1f setup=%.1f foes=%d" % [cost.x / s.size(), cost.y / s.size(), cost.z / s.size(), cost.w / s.size(), g.foes.filter(func(e): return not e.dead and e.vis).size()])
		print("HITSTOP %.0f%%" % (100 * frozen / el)); print("RUN lvl=%d kills=%d hp=%d explored=%d boss_dead=%s dead=%s" % [g.S.lvl, g.kills, g.P.hp, g.explored.size(), g.boss.dead, g.P.dead]); g.get_tree().quit()
