extends RefCounted
# منطق الاقتصاد — مستورد من مشروع أومر المرجعي (game_state.gd: apply / bonus / add_xp)
# بس بشكل نقي: بيحسب التأثير ويرجّعه، واللعبة هي اللي بتطبّقه. كده ينفع نختبره لوحده.

const Places = preload("res://data/places.gd")

const MAX_STAT := 100.0

# مجموع تأثير الأداة على مفتاح معيّن (مثلاً energy_save من الكرسي + السماعات)
static func bonus(stats: Dictionary, key: String) -> float:
	var total := 0.0
	var items: Dictionary = stats.get("items", {})
	for id in items.keys():
		var it: Dictionary = Places.item(String(id))
		total += float(it.get(key, 0.0))
	return total

# مستوى الخبرة المطلوب للمستوى الحالي (نفس منحنى المرجع)
static func xp_need(level: int) -> int:
	return 100 + (maxi(level, 1) - 1) * 50

# يخطّط لفعل في مكان. بيرجّع:
# {ok, reason, cost, d_money, d_food, d_energy, hours, xp}
static func plan(stats: Dictionary, act: Dictionary) -> Dictionary:
	var out := {
		"ok": false,
		"reason": "",
		"cost": 0,
		"d_money": 0,
		"d_food": 0.0,
		"d_energy": 0.0,
		"hours": 0.0,
		"xp": 0,
	}
	var money := int(stats.get("money", 0))
	var cost := int(act.get("cost", 0))
	if cost > money:
		out["reason"] = "الرصيد مش كافي — محتاج " + str(cost) + " جنيه"
		return out

	var en := float(act.get("energy", 0))
	if en < 0.0:
		# الأدوات بتقلل استهلاك الطاقة، بحد أقصى ٦٠٪
		var save := clampf(bonus(stats, "energy_save"), 0.0, 0.6)
		en = en * (1.0 - save)
		if float(stats.get("energy", 0.0)) < -en:
			out["reason"] = "طاقتك مش كفاية — ارتاح أو اشرب قهوة الأول"
			return out

	out["ok"] = true
	out["cost"] = cost
	out["d_money"] = -cost + int(act.get("money", 0))
	out["d_food"] = float(act.get("food", 0))
	out["d_energy"] = en
	out["hours"] = float(act.get("hours", 0.0))
	out["xp"] = int(act.get("xp", 0))
	return out

# بيطبّق الخطة على قاموس stats ويرجّع القيم الجديدة (من غير ما يلمس الوقت أو الخبرة)
static func apply_stats(stats: Dictionary, p: Dictionary) -> void:
	stats["money"] = int(stats.get("money", 0)) + int(p.get("d_money", 0))
	stats["food"] = clampf(float(stats.get("food", 60.0)) + float(p.get("d_food", 0.0)), 0.0, MAX_STAT)
	stats["energy"] = clampf(float(stats.get("energy", 60.0)) + float(p.get("d_energy", 0.0)), 0.0, MAX_STAT)

# الخبرة مع مضاعف الأدوات، وترقية المستوى بتمنح فلوس (زي المرجع)
static func grant_xp(stats: Dictionary, amount: int) -> Dictionary:
	var mult := 1.0 + bonus(stats, "xp_mult")
	var gained := int(round(float(amount) * mult))
	var level := int(stats.get("level", 1))
	var xp := int(stats.get("xp", 0)) + gained
	var levels := 0
	var bonus_money := 0
	while xp >= xp_need(level):
		xp -= xp_need(level)
		level += 1
		levels += 1
		bonus_money += 200 * level
	stats["level"] = level
	stats["xp"] = xp
	if bonus_money > 0:
		stats["money"] = int(stats.get("money", 0)) + bonus_money
	return {"gained": gained, "levels": levels, "money": bonus_money, "level": level, "xp": xp}
