extends Node
## Only the master measures ENet RTT; clients never report their own ping.
const INTERVAL:=2.0
const STALE_MS:=8000
var values: Dictionary={}
var updated_at:=0
var elapsed:=INTERVAL
var manager: Node
signal changed

func reset() -> void:
	values.clear()
	updated_at=0
	elapsed=INTERVAL
	changed.emit()

func _process(delta: float) -> void:
	if not is_instance_valid(manager): return
	if not manager.is_host:
		if updated_at>0 and Time.get_ticks_msec()-updated_at>STALE_MS: reset()
		return
	if manager.network_peer==null: return
	elapsed+=delta
	if elapsed<INTERVAL: return
	elapsed=0.0
	var next: Dictionary={}
	for key in manager.players:
		var id:=int(key)
		if id<=1: continue
		var peer: ENetPacketPeer=manager.network_peer.get_peer(id)
		if peer==null or peer.get_state()!=ENetPacketPeer.STATE_CONNECTED: continue
		next[id]=clampi(roundi(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)),0,60000)
	values=next
	updated_at=Time.get_ticks_msec()
	for id in next: _receive_metrics.rpc_id(id,next)
	changed.emit()

@rpc("authority","call_remote","unreliable_ordered")
func _receive_metrics(raw: Dictionary) -> void:
	if not is_instance_valid(manager) or manager.is_host or manager.is_connecting or manager.reconnecting or raw.size()>7: return
	var fixed: Dictionary={}
	for id in raw:
		if id is int and id>1 and raw[id] is int and raw[id]>=0 and raw[id]<=60000 and manager.players.has(id): fixed[id]=raw[id]
	values=fixed
	updated_at=Time.get_ticks_msec()
	changed.emit()

func ping(id: int) -> int:
	if id<=1 or not manager.players.has(id): return -1
	if updated_at==0 or Time.get_ticks_msec()-updated_at>STALE_MS: return -1
	return int(values.get(id,-1))
