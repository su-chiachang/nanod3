class_name Data
## 靜態資料表與純函式：技能、敵人、裝備、屬性計算。不碰場景，方便測試。
const SAVE_VERSION := 1
const RARITY := ["普通", "魔法", "稀有", "傳奇"]
const RCOL: Array[Color] = [Color("b9b2a6"), Color("6d93ff"), Color("f0d24e"), Color("ff8a2e")]
const SKILLS := [
	{n = "斬擊", key = "左鍵", cd = 0.0, d = "揮砍前方敵人，每次命中產生怒氣。第三擊更重。"},
	{n = "旋風斬", key = "右鍵", cd = 0.0, d = "按住持續旋轉，可邊移動邊攻擊四周，每秒消耗 24 怒氣。"},
	{n = "烈焰劍波", key = "1", cd = 4.0, d = "朝游標放出貫穿敵人的火焰劍氣。"},
	{n = "裂地躍擊", key = "2", cd = 8.0, d = "躍向游標，落地重創並擊暈範圍內敵人。"},
	{n = "霜寒新星", key = "3", cd = 11.0, d = "爆出寒氣，傷害並冰凍四周敵人 2.5 秒。"},
	{n = "隕星天降", key = "4", cd = 38.0, d = "終極技能。四秒內隕石不斷轟擊游標周圍。"},
	{n = "閃避", key = "空白", cd = 2.6, d = "向移動方向翻滾，期間不受傷害。"},
	{n = "治療藥水", key = "Q", cd = 1.0, d = "立即回復 45% 生命。擊敗敵人有機會補充。"}]
const PASSIVES := [
	{n = "鋼鐵意志", d = "生命上限", k = "life", v = 6}, {n = "殘酷", d = "攻擊力", k = "atk", v = 5},
	{n = "銳眼", d = "暴擊率", k = "crit", v = 2}, {n = "狂怒", d = "怒氣獲得", k = "fury", v = 10},
	{n = "迅足", d = "移動速度", k = "mspd", v = 3}, {n = "燼火親和", d = "技能 1 至 4 傷害", k = "skill", v = 7}]
const MAX_RANK := 8
const MAX_PASSIVE := 5
const MAX_UPGRADE := 5
const BAG := 30
const FOES := {
	skel = {n = "枯骨衛兵", hp = 36.0, dmg = 11.0, sp = 3.3, r = .45, rg = 1.7, xp = 9, wt = .9, act = "swing_r", scale = 1.0, ash = 0},
	ghoul = {n = "食屍鬼", hp = 24.0, dmg = 8.0, sp = 5.1, r = .42, rg = 1.4, xp = 7, wt = .6, act = "claw", scale = .95, ash = 0},
	cult = {n = "燼火信徒", hp = 28.0, dmg = 13.0, sp = 2.7, r = .45, rg = 9.0, xp = 11, wt = .95, act = "cast", scale = 1.0, ash = 0},
	brute = {n = "墓窖屠夫", hp = 140.0, dmg = 27.0, sp = 2.6, r = .85, rg = 2.9, xp = 32, wt = 1.35, act = "over", scale = 1.45, ash = 1},
	boss = {n = "燼冠主教 莫瓦倫", hp = 2600.0, dmg = 34.0, sp = 2.6, r = 1.3, rg = 4.0, xp = 420, wt = 1.5, act = "cast", scale = 2.3, ash = 12}}
const ELITE := {swift = ["迅捷的", Color("4a8aff")], flame = ["爆燃的", Color("ff6a1c")], vamp = ["嗜血的", Color("e0204a")]}
const SLOTS := {weapon = ["武器", ["巨劍", "斷罪劍", "戰刃"], "atk"], helm = ["頭盔", ["戰盔", "角盔", "面甲"], "armor"], chest = ["胸甲", ["鎖甲", "板甲", "戰袍"], "armor"],
	glove = ["護手", ["手甲", "鐵拳", "護腕"], "armor"], boot = ["靴子", ["脛甲", "戰靴", "行靴"], "armor"], amu = ["護符", ["護符", "墜飾", "聖牌"], "life"], ring = ["戒指", ["指環", "印戒", "骨戒"], "life"]}
## 詞綴：名稱、每級係數、是否百分比、單件上限
const AFFIX := {atk = ["攻擊力", 1.1, false, 0], life = ["生命上限", 5.0, false, 0], armor = ["護甲", 2.2, false, 0], crit = ["暴擊率", .35, true, 12], cdmg = ["暴擊傷害", 1.4, true, 60],
	aspd = ["攻擊速度", .6, true, 20], mspd = ["移動速度", .4, true, 15], cdr = ["冷卻縮減", .4, true, 14], leech = ["擊中回復", .35, false, 0]}
const POWER := {weapon = "每第三次斬擊會放出一道烈焰劍波。", helm = "裂地躍擊落地後，再引發一次更大的震波。", chest = "受到致命傷害時改為回復半數生命，每 60 秒一次。",
	glove = "旋風斬會將周圍敵人拉向你。", boot = "閃避會在路徑上留下燃燒的烈焰。", amu = "霜寒新星冰凍的敵人死亡時會炸裂。", ring = "擊殺敵人回復 3% 生命上限。"}

static func fresh() -> Dictionary:
	return {v = SAVE_VERSION, lvl = 1, xp = 0, pts = 0, rank = [1, 1, 1, 0, 0, 0], pas = [0, 0, 0, 0, 0, 0], ash = 0, tier = 1, seed = 1001,
		eq = {weapon = {slot = "weapon", r = 0, il = 1, up = 0, st = {atk = 4.0}, pow = false, name = "缺口巨劍"}}, bag = [], vol = .8, scale = .67}

## 舊版或缺欄位的存檔補上預設值；結構不對就回傳空字典，由呼叫端開新檔
static func migrate(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY or int(d.get("v", 0)) < 1 or int(d.get("v", 0)) > SAVE_VERSION: return {}
	var f := fresh()
	for k in f:
		if not d.has(k) or typeof(d[k]) != typeof(f[k]): d[k] = f[k]
	if d.rank.size() != 6 or d.pas.size() != 6: return {}
	return d

static func need_xp(l: int) -> int: return roundi(55.0 * pow(l, 1.45))
static func item_stat(it: Dictionary, k: String) -> float: return it.st.get(k, 0.0) * (1.0 + .08 * it.up)
static func upgrade_cost(it: Dictionary) -> int: return (it.up + 1) * (it.r + 1) * 3
static func salvage(it: Dictionary) -> int: return 1 + it.r * 2 + it.up

static func stats(S: Dictionary) -> Dictionary:
	var s := {atk = 9.0 + 3.2 * S.lvl, life = 95.0 + 17.0 * S.lvl, armor = 0.0, crit = 6.0, cdmg = 50.0, aspd = 0.0, mspd = 0.0, cdr = 0.0, leech = 0.0, fury = 0.0, skill = 0.0, pw = {}}
	for k in S.eq:
		var it: Dictionary = S.eq[k]
		for a in it.st: s[a] += item_stat(it, a)
		if it.pow: s.pw[k] = true
	for i in 6:
		var p: Dictionary = PASSIVES[i]; var v: float = p.v * S.pas[i]
		if p.k in ["life", "atk"]: s[p.k] *= 1.0 + v / 100.0
		else: s[p.k] += v
	s.dr = s.armor / (s.armor + 45.0 + 16.0 * S.lvl); s.crit = minf(75, s.crit); s.cdr = minf(50, s.cdr)
	return s

static func make_item(rng: RandomNumberGenerator, il: int, r: int, slot := "") -> Dictionary:
	if slot == "": slot = SLOTS.keys()[rng.randi() % SLOTS.size()]
	var st := {}; var base: String = SLOTS[slot][2]
	_roll(rng, st, base, il, (1.7 if slot == "weapon" else 1.2) * (1.0 + r * .22))
	var ks := AFFIX.keys(); ks.erase(base)
	for i in [0, 1, 3, 4][r]: _roll(rng, st, ks.pop_at(rng.randi() % ks.size()), il, .8 + .1 * r)
	var pre: String = ["", "磨損的", ["殘燼", "長夜", "亡者", "聖灰", "枯王", "血月"][rng.randi() % 6] + "之", "莫瓦倫的"][r]
	return {slot = slot, r = r, il = il, up = 0, st = st, pow = r == 3, name = pre + SLOTS[slot][1][rng.randi() % 3]}

static func _roll(rng: RandomNumberGenerator, st: Dictionary, k: String, il: int, m: float) -> void:
	var a: Array = AFFIX[k]; var v: float = (2.0 + a[1] * il if a[2] else a[1] * (il + 3)) * m * rng.randf_range(.8, 1.2)
	if a[3]: v = minf(v, a[3])
	st[k] = snappedf(v, .1) if a[2] or k == "leech" else maxf(1, roundf(v))

static func roll_rarity(rng: RandomNumberGenerator, luck: float) -> int:
	var r := rng.randf() / luck
	return 3 if r < .035 else 2 if r < .2 else 1 if r < .6 else 0

static func fmt(k: String, v: float) -> String:
	return "%s%s%s %s" % ["+" if v > 0 else "", String.num(v, 1).trim_suffix(".0"), "%" if AFFIX[k][2] else "", AFFIX[k][0]]
## 粗略評分，供測試機器人與介面「較佳」標示使用
static func score(it: Dictionary) -> float:
	var w := {atk = 3.0, life = .35, armor = 1.0, crit = 2.5, cdmg = .5, aspd = 1.5, mspd = 1.0, cdr = 1.2, leech = 4.0}; var t := 0.0
	for k in it.st: t += item_stat(it, k) * w[k]
	return t + (12 if it.pow else 0)
