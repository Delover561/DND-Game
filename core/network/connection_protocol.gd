extends RefCounted
## Keep the lobby registration RPC signature unchanged for older builds.
const BUILD := "0.1.0-dev-net01"
const PREFIX := "DNDNET/"

static func registration(nickname: String) -> String:
	return PREFIX+BUILD+"/"+nickname.strip_edges().left(24)

static func decode(value: String) -> Dictionary:
	if not value.begins_with(PREFIX) or value.length()>128: return {"ok":false,"legacy":true}
	var parts:=value.split("/",true,2)
	if parts.size()!=3: return {"ok":false,"legacy":false}
	return {"ok":parts[1]==BUILD,"legacy":false,"build":parts[1].left(40),"name":parts[2].strip_edges().left(24)}

static func endpoint(raw: String,default_port: int) -> Dictionary:
	var address:=raw.strip_edges()
	var port:=default_port
	if address.is_empty() or address.length()>253: return {}
	if address.begins_with("["):
		var end:=address.find("]")
		if end<=1: return {}
		var tail:=address.substr(end+1)
		address=address.substr(1,end-1)
		if not address.is_valid_ip_address() or ":" not in address: return {}
		if not tail.is_empty():
			if not tail.begins_with(":") or not tail.substr(1).is_valid_int(): return {}
			port=int(tail.substr(1))
	elif address.count(":")==1:
		var parts:=address.split(":",true,1)
		if not parts[1].is_valid_int(): return {}
		address=parts[0]
		port=int(parts[1])
	if port<1 or port>65535 or address.is_empty(): return {}
	if not address.is_valid_ip_address():
		for c in address:
			if not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-".contains(c): return {}
		if address.begins_with(".") or address.contains("..") or address.begins_with("-"): return {}
	return {"address":address,"port":port}

static func invite(address: String,port: int) -> String:
	return "[%s]:%d"%[address,port] if ":" in address else "%s:%d"%[address,port]
