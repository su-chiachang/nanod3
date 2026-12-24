class_name Bot extends RefCounted
## 自動遊玩：給煙霧測試、效能量測與截圖用。執行：godot -- --bot --shots --secs=60
var g; var shots := false; var secs := 1e9; var ft := PackedFloat32Array(); var el := 0.0; var next := 3.0; var n := 0; var goal := -1; var wait := 0.0; var warp := false
func _init(game, args: PackedStringArray) -> void:
	g = game; shots = args.has("--shots"); warp = args.has("--bossroom")
	for a in args: if a.begins_with("--secs="): secs = float(a.get_slice("=", 1))
	if warp: g.S.lvl = 7; g.S.rank = [3, 3, 3, 2, 2, 2]; g.ST = Data.stats(g.S); g.P.hp = g.ST.life; g.P.p = g.D.rooms[g.D.boss_room].c + Vector2(0, 8)

func think(dt: float) -> void:
	var P: Player = g.P; var S: Dictionary = g.S
	if P.dead: return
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
	var c: Array = g.foes.filter(func(e): return not e.dead and e.p.distance_to(P.p) < 14 and g.D.los(P.p, e.p))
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
	if g.level.shrine and g.level.shrine.state == 1: return
	# 依距離起點遠近逐一探索，Boss 房最後
	if goal < 0 or g.explored.has(goal) and P.p.distance_to(g.D.rooms[goal].c) < 5:
		var left := range(g.D.rooms.size()).filter(func(i): return i != goal and not done.has(i) and i != g.D.boss_room); if goal >= 0: done[goal] = 1
		left.sort_custom(func(a, b): return g.D.rooms[a].dist < g.D.rooms[b].dist); goal = left[0] if left else g.D.boss_room
	_walk(g.D.rooms[goal].c + Vector2(1.9 if g.D.rooms[goal].theme != "ritual" else 0.0, 1.9), dt)
var done := {}
func _walk(p: Vector2, dt: float) -> void: wait -= dt; if g.P.goal == null or wait <= 0: wait = 1.5; g.P.go_to(p)

func after(raw: float) -> void:
	el += raw
	if el > 2: ft.append(raw * 1000)
	if shots and el > next: next += 4.0; DirAccess.make_dir_recursive_absolute("res://reports/screenshots"); g.get_viewport().get_texture().get_image().save_jpg("res://reports/screenshots/shot_%02d.jpg" % n, .9); n += 1
	if el > secs:
		var s := Array(ft); s.sort(); var sum := 0.0; for x in s: sum += x
		var m := sum / s.size(); print("PERF frames=%d avg_ms=%.2f fps=%.1f p95_ms=%.2f p99_ms=%.2f max_ms=%.1f draws=%d prims=%d vram_mb=%.0f mem_mb=%.0f gpu=%s res=%s scale=%.2f" % [s.size(), m, 1000 / m, s[int(s.size() * .95)], s[int(s.size() * .99)], s[-1], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, RenderingServer.get_video_adapter_name(), g.get_viewport().get_visible_rect().size, g.S.scale])
		print("RUN lvl=%d kills=%d hp=%d explored=%d boss_dead=%s dead=%s" % [g.S.lvl, g.kills, g.P.hp, g.explored.size(), g.boss.dead, g.P.dead]); g.get_tree().quit()
