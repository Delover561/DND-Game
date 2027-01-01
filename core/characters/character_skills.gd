extends RefCounted
## Rules are local and deliberately editable until the session server owns rolls.
const Progress = preload("res://core/characters/character_progress.gd")
const ATTRIBUTES := {"strength":"Сила","dexterity":"Ловкость","constitution":"Телосложение","intelligence":"Интеллект","wisdom":"Мудрость","charisma":"Харизма"}
const SKILLS := {
	"athletics":["Атлетика","strength"],
	"acrobatics":["Акробатика","dexterity"],
	"sleight_of_hand":["Ловкость рук","dexterity"],
	"stealth":["Скрытность","dexterity"],
	"arcana":["Магия","intelligence"],
	"history":["История","intelligence"],
	"investigation":["Расследование","intelligence"],
	"nature":["Природа","intelligence"],
	"religion":["Религия","intelligence"],
	"animal_handling":["Уход за животными","wisdom"],
	"insight":["Проницательность","wisdom"],
	"medicine":["Медицина","wisdom"],
	"perception":["Внимательность","wisdom"],
	"survival":["Выживание","wisdom"],
	"deception":["Обман","charisma"],
	"intimidation":["Запугивание","charisma"],
	"performance":["Выступление","charisma"],
	"persuasion":["Убеждение","charisma"]
}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() > SKILLS.size():
		return false
	for id in data:
		if not SKILLS.has(id) or typeof(data[id]) != TYPE_INT or int(data[id]) < 0 or int(data[id]) > 2:
			return false
	return true

static func proficiency(level: int) -> int:
	return 2 + floori(float(clampi(level,1,20)-1)/4.0)

static func bonus(id: String, attrs: Dictionary, ranks: Dictionary, level: int) -> int:
	if ATTRIBUTES.has(id):
		return Progress.modifier(int(attrs.get(id,10)))
	if not SKILLS.has(id):
		return 0
	var attribute: String = SKILLS[id][1]
	return Progress.modifier(int(attrs.get(attribute,10))) + int(ranks.get(id,0)) * proficiency(level)

static func title(id: String) -> String:
	if ATTRIBUTES.has(id):
		return ATTRIBUTES[id]
	return SKILLS[id][0] if SKILLS.has(id) else ""

## 'advantage' takes the higher face, 'disadvantage' the lower.
## A 1 or 20 is not an automatic failure/success on a skill check.
static func resolve(first: int, second: int, mode: String, modifier: int, dc: int = 0) -> Dictionary:
	if first < 1 or first > 20 or mode not in ["normal","advantage","disadvantage"] or (mode != "normal" and (second < 1 or second > 20)):
		return {}
	var chosen := first
	if mode == "advantage":
		chosen = maxi(first,second)
	elif mode == "disadvantage":
		chosen = mini(first,second)
	var total := chosen + modifier
	return {"first":first,"second":second if mode != "normal" else 0,"face":chosen,"modifier":modifier,"total":total,"dc":dc,"success":total >= dc if dc > 0 else false,"mode":mode}

static func roll(mode: String, modifier: int, dc: int = 0) -> Dictionary:
	return resolve(randi_range(1,20),randi_range(1,20) if mode != "normal" else 0,mode,modifier,dc)
