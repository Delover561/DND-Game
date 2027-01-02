extends RefCounted
## Pure dice math. The authoritative server is the only caller that settles damage.
const SIDES := [4,6,8,10,12,20,100]

static func spec(count: int,sides: int,bonus: int=0) -> Dictionary:
	return {"count":count,"sides":sides,"bonus":bonus}

static func roll(count: int,sides: int,bonus: int=0,critical: bool=false) -> Dictionary:
	if count<1 or count>100 or sides not in SIDES: return {}
	var n:=count*2 if critical else count
	var values: Array[int]=[]
	var total:=bonus
	for i in range(n):
		var face:=randi_range(1,sides)
		values.append(face)
		total+=face
	return {"count":n,"sides":sides,"bonus":bonus,"values":values,"total":total,"critical":critical}

static func formula(count: int,sides: int,bonus: int=0) -> String:
	return "%dd%d"%[count,sides]+("%+d"%bonus if bonus!=0 else "")

static func expression(group: Dictionary) -> String:
	var faces:=PackedStringArray()
	for value in group.get("values",[]): faces.append(str(value))
	return "%s [%s]"%[formula(group["count"],group["sides"],group["bonus"]),", ".join(faces)]

static func describe(groups: Array) -> String:
	var parts:=PackedStringArray()
	var total:=0
	for group in groups:
		if group.is_empty(): continue
		parts.append(expression(group))
		total+=int(group["total"])
	return " + ".join(parts)+" = %d"%maxi(0,total) if not parts.is_empty() else ""
