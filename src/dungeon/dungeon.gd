class_name Dungeon
## 以 seed 產生房間與走廊，並提供碰撞、視線、尋路。純資料，不建立節點。
const N := 40          # 每邊格數
const C := 4           # 一格 4 公尺
const W := N * C       # 導航格（1 公尺）
const THEMES := ["yard", "hall", "crypt"]
var rng := RandomNumberGenerator.new()
var floor_cells := PackedByteArray()
var zone := PackedByteArray()        # 0 無 1 走廊 2+房間索引
var rooms: Array[Dictionary] = []    # {rect, theme, c}
var nav := PackedByteArray()         # 1 = 不可走
const BODY := .5                      # 主角碰撞半徑，導航留白須與它一致
var solids: Array[Vector3] = []      # (x, z, 半徑)
var _bucket := {}
var _astar := AStarGrid2D.new()
var flow := PackedInt32Array()
var start := Vector2.ZERO
var trunk := {}                    # 主幹道經過的格子，禁止放實體場景物
var boss_room := 0
var start_room := 0

func _init(sd: int) -> void:
	rng.seed = sd
	floor_cells.resize(N * N); zone.resize(N * N); nav.resize(W * W); flow.resize(W * W)
	_place(Vector2i(7, 7))
	var tries := 0
	while rooms.size() < 12 and tries < 900: tries += 1; _place(Vector2i(rng.randi_range(4, 6), rng.randi_range(4, 6)))
	var edges := _connect()
	# 起點取離 Boss 房最遠的房間
	var dist := _hops(edges, boss_room)
	for k in dist: if dist[k] > dist[start_room]: start_room = k
	dist = _hops(edges, start_room)  # 難度依「離起點幾間房」遞增
	for i in rooms.size(): rooms[i].dist = dist.get(i, 0); rooms[i].theme = THEMES[rng.randi() % 3]
	rooms[boss_room].theme = "boss"; rooms[start_room].theme = "start"
	var mid := rooms.filter(func(r): return r.theme not in ["boss", "start"])
	mid[rng.randi() % mid.size()].theme = "ritual"
	start = rooms[start_room].c
	for z in W: for x in W: nav[z * W + x] = 0 if floor_cells[(z / C) * N + x / C] else 1

func _place(s: Vector2i) -> bool:
	var r := Rect2i(Vector2i(rng.randi_range(2, N - s.x - 2), rng.randi_range(2, N - s.y - 2)), s)
	for o in rooms: if o.rect.grow(2).intersects(r): return false
	for z in range(r.position.y, r.end.y): for x in range(r.position.x, r.end.x): floor_cells[z * N + x] = 1; zone[z * N + x] = 2 + rooms.size()
	rooms.append({rect = r, c = (Vector2(r.position) + Vector2(r.size) * .5) * C}); return true

func _connect() -> Array:
	var inn := [0]; var edges := []
	while inn.size() < rooms.size():
		var best := [1e9, 0, 0]
		for a in inn: for b in rooms.size():
			if b not in inn:
				var d: float = rooms[a].c.distance_to(rooms[b].c)
				if d < best[0] and not (a == 0 and inn.size() > 1): best = [d, a, b]
		inn.append(best[2]); edges.append([best[1], best[2]])
	# 多開一條環路，避免全是死路
	for k in 12:
		var a := rng.randi_range(1, rooms.size() - 1); var b := rng.randi_range(1, rooms.size() - 1)
		if a != b and [a, b] not in edges and [b, a] not in edges and rooms[a].c.distance_to(rooms[b].c) < 50: edges.append([a, b]); break
	for e in edges:
		var p: Vector2i = rooms[e[0]].rect.get_center(); var q: Vector2i = rooms[e[1]].rect.get_center(); var hx := rng.randf() < .5
		for i in 2:
			while (p.x != q.x) if hx else (p.y != q.y):
				if hx: p.x += signi(q.x - p.x)
				else: p.y += signi(q.y - p.y)
				var k := p.y * N + p.x; trunk[p] = true
				if not floor_cells[k]: floor_cells[k] = 1; zone[k] = 1
			hx = not hx
	return edges

func is_floor(x: int, z: int) -> bool: return x >= 0 and z >= 0 and x < N and z < N and floor_cells[z * N + x] == 1
func open_at(p: Vector2) -> bool: return is_floor(floori(p.x / C), floori(p.y / C))
func _hops(edges: Array, from: int) -> Dictionary:
	var dist := {from: 0}; var q := [from]
	while q:
		var a: int = q.pop_front()
		for e in edges:
			var b: int = e[1] if e[0] == a else e[0] if e[1] == a else -1
			if b >= 0 and not dist.has(b): dist[b] = dist[a] + 1; q.append(b)
	return dist

func blocked(x: int, z: int) -> bool: return x < 0 or z < 0 or x >= W or z >= W or nav[z * W + x] == 1
func room_at(p: Vector2) -> int:
	var x := floori(p.x / C); var z := floori(p.y / C)
	return zone[z * N + x] - 2 if is_floor(x, z) else -1

## 半徑 r 的實體是否會壓到主幹道
func on_trunk(p: Vector2, r: float) -> bool:
	var c := Vector2i(floori(p.x / C), floori(p.y / C))
	for z in range(-1, 2): for x in range(-1, 2):
		var k := c + Vector2i(x, z)
		if trunk.has(k):
			var q := (Vector2(k) + Vector2(.5, .5)) * C
			if q.distance_to(p) < r + .85: return true
			for o: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				if trunk.has(k + o) and Geometry2D.get_closest_point_to_segment(p, q, q + Vector2(o) * C).distance_to(p) < r + .85: return true
	return false

func add_solid(p: Vector2, r: float) -> void:
	solids.append(Vector3(p.x, p.y, r))
	for z in range(floori(p.y - r - BODY), ceili(p.y + r + BODY)): for x in range(floori(p.x - r - BODY), ceili(p.x + r + BODY)):
		if Vector2(x + .5, z + .5).distance_to(p) < r + BODY and x >= 0 and z >= 0 and x < W and z < W: nav[z * W + x] = 1
	for z in range(floori((p.y - r) / C), floori((p.y + r) / C) + 1): for x in range(floori((p.x - r) / C), floori((p.x + r) / C) + 1):
		var k := Vector2i(x, z)
		if not _bucket.has(k): _bucket[k] = []
		_bucket[k].append(Vector3(p.x, p.y, r))

## 場景物都放好後呼叫一次
func finish() -> void:
	# 與起點不相連的小空格（擺設圍出的孤島）一律視為不可走，否則掉落物或敵人會落在到不了的地方
	update_flow(start, W * W)
	for i in W * W: if flow[i] == 0: nav[i] = 1
	_astar.region = Rect2i(0, 0, W, W); _astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _astar.update()
	for z in W: for x in W: if nav[z * W + x]: _astar.set_point_solid(Vector2i(x, z))

## 將圓推出障礙物，天然形成貼牆滑行
func resolve(p: Vector2, r: float) -> Vector2:
	if not open_at(p):  # 已被推進牆內：回到最近的地板，不可從牆的另一側穿出
		var best := p; var bd := 1e9; var cc := Vector2i(floori(p.x / C), floori(p.y / C))
		for z in range(-2, 3): for x in range(-2, 3):
			var k := cc + Vector2i(x, z)
			if is_floor(k.x, k.y):
				var lo := Vector2(k) * C; var q := p.clamp(lo + Vector2(r, r), lo + Vector2(C - r, C - r)); var d := q.distance_squared_to(p)
				if d < bd: bd = d; best = q
		p = best
	for it in 2:
		var cx := floori(p.x / C); var cz := floori(p.y / C)
		for z in range(cz - 1, cz + 2): for x in range(cx - 1, cx + 2):
			if not is_floor(x, z):
				var lo := Vector2(x, z) * C; var q := p.clamp(lo, lo + Vector2(C, C)); var d := p - q; var l := d.length()
				if l < r:
					if l > .0001: p = q + d / l * r
					else:
						var m := p - (lo + Vector2(C, C) * .5)
						p = Vector2(lo.x + (C + r if m.x > 0 else -r), p.y) if absf(m.x) > absf(m.y) else Vector2(p.x, lo.y + (C + r if m.y > 0 else -r))
			for s in _bucket.get(Vector2i(x, z), []):
				var d := p - Vector2(s.x, s.y); var l := d.length(); var m: float = s.z + r
				if l < m: p = Vector2(s.x, s.y) + (d / l if l > .001 else Vector2.RIGHT) * m
	return p

## 半徑 BODY 的圓能否由 a 直走到 b。已貼著障礙物時，往外離開不算被擋
## body 給 SIGHT 則只判斷視線（攻擊、索敵用）
const SIGHT := .1
func los(a: Vector2, b: Vector2, body := BODY) -> bool:
	var n := ceili(a.distance_to(b) / .45); var side := (b - a).normalized().orthogonal() * maxf(body - .06, .04); var last := Vector2i(-1, -1)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if not open_at(p + side) or not open_at(p - side): return false
		var c := Vector2i(floori(p.x / C), floori(p.y / C))
		if c == last: continue
		last = c
		for z in range(-1, 2): for x in range(-1, 2):
			for s in _bucket.get(c + Vector2i(x, z), []):
				var o := Vector2(s.x, s.y); var d := Geometry2D.get_closest_point_to_segment(o, a, b).distance_to(o)
				if d < s.z + body - .04 and a.distance_to(o) > d + .02: return false
	return true

func nearest_open(p: Vector2) -> Vector2i:
	var c := Vector2i(clampi(floori(p.x), 0, W - 1), clampi(floori(p.y), 0, W - 1))
	for r in 12:
		var best := Vector2i(-1, -1); var bd := 1e9
		for z in range(c.y - r, c.y + r + 1): for x in range(c.x - r, c.x + r + 1):
			if maxi(absi(x - c.x), absi(z - c.y)) == r and not blocked(x, z):
				var d := Vector2(x + .5, z + .5).distance_to(p)
				if d < bd: bd = d; best = Vector2i(x, z)
		if best.x >= 0: return best
	return Vector2i(-1, -1)

func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array(); var s := nearest_open(a); var e := nearest_open(b)
	if s.x < 0 or e.x < 0: return out
	var ids := _astar.get_id_path(s, e); var i := 0; var cur := a
	# 拉直：每次跳到仍看得到的最遠節點
	while i < ids.size():
		var j := mini(i + 14, ids.size() - 1)
		while j > i and not los(cur, Vector2(ids[j]) + Vector2(.5, .5)): j -= 1
		cur = Vector2(ids[j]) + Vector2(.5, .5); out.append(cur); i = j + 1
	return out

## 以主角為中心的 BFS 距離場，敵群共用
func update_flow(p: Vector2, reach := 26) -> void:
	flow.fill(0); var s := nearest_open(p)
	if s.x < 0: return
	var q := PackedInt32Array([s.y * W + s.x]); flow[q[0]] = 1; var i := 0
	while i < q.size():
		var k := q[i]; i += 1; var d := flow[k]
		if d > reach: break
		for o in [1, -1, W, -W]:
			var m: int = k + o
			if m >= 0 and m < W * W and flow[m] == 0 and nav[m] == 0: flow[m] = d + 1; q.append(m)

func flow_dir(p: Vector2) -> Vector2:
	var x := floori(p.x); var z := floori(p.y); var best := 1 << 30; var dir := Vector2.ZERO
	for dz in range(-1, 2): for dx in range(-1, 2):
		if (dx or dz) and not blocked(x + dx, z + dz) and not (dx and dz and (blocked(x + dx, z) or blocked(x, z + dz))):
			var f := flow[(z + dz) * W + x + dx]
			if f > 0 and f < best: best = f; dir = Vector2(x + dx + .5, z + dz + .5) - p
	return dir.normalized()

func free_spot(room: Rect2i, r: float, margin := 1.4) -> Vector2:
	for i in 40:
		var p := Vector2(rng.randf_range(room.position.x * C + margin, room.end.x * C - margin), rng.randf_range(room.position.y * C + margin, room.end.y * C - margin))
		if not blocked(floori(p.x), floori(p.y)) and resolve(p, r).distance_to(p) < .05: return p
	var c := nearest_open((Vector2(room.position) + Vector2(room.size) * .5) * C)
	return Vector2(c) + Vector2(.5, .5)
