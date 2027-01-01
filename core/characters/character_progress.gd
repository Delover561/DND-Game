extends RefCounted
## Local progression rules. XP is cumulative; level is derived, never stored twice.
const MAX_LEVEL := 20
const MAX_XP := 9999999

static func threshold(level: int) -> int:
	var n := clampi(level, 1, MAX_LEVEL) - 1
	return 150 * n * (n + 1)

static func level_for(xp: int) -> int:
	var result := 1
	for level in range(2, MAX_LEVEL + 1):
		if xp < threshold(level):
			break
		result = level
	return result

static func initial(max_hp: int) -> Dictionary:
	return {"hp": maxi(1, max_hp), "xp": 0}

static func valid(data: Variant, max_hp: int) -> bool:
	if not data is Dictionary:
		return false
	var hp: Variant = data.get("hp")
	var xp: Variant = data.get("xp")
	return typeof(hp) == TYPE_INT and typeof(xp) == TYPE_INT and hp >= 0 and hp <= max_hp and xp >= 0 and xp <= MAX_XP

static func adapted(data: Dictionary, max_hp: int) -> Dictionary:
	if data.is_empty():
		return initial(max_hp)
	return {"hp": clampi(int(data.get("hp",max_hp)), 0, max_hp), "xp": clampi(int(data.get("xp",0)), 0, MAX_XP)}

static func changed_hp(data: Dictionary, max_hp: int, delta: int) -> Dictionary:
	var next := adapted(data, max_hp)
	next["hp"] = clampi(int(next["hp"]) + delta, 0, max_hp)
	return next

static func changed_xp(data: Dictionary, max_hp: int, xp: int) -> Dictionary:
	var next := adapted(data, max_hp)
	next["xp"] = clampi(xp, 0, MAX_XP)
	return next

static func modifier(score: int) -> int:
	return floori((float(score) - 10.0) / 2.0)
