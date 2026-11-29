extends Node
## Online play: other players in the same room appear on foot or in their car; shots, run-overs and
## blasts that hit them are sent to them (each client is authoritative over its own player).
## Traffic, pedestrians and police stay local. Relay: server/worker.js (Cloudflare Worker).
##   ?room=ABCD (web) or -- --room=ABCD joins a room; --relay=ws://127.0.0.1:8787 overrides the relay.

const RELAY := "wss://downtown-rampage-relay.example.workers.dev"   # set to the deployed Worker URL
const SEND_HZ := 12.0
const KILL_PAY := 500

var m
var ws: WebSocketPeer
var relay := RELAY
var room := ""
var my_id := 0
var remotes := {}            # id -> RemotePlayer
var send_t := 0.0
var last_hitter := 0
var last_hit_t := -INF
var run_cd := {}             # id -> Game.clock of last run-over hit sent
var status := ""             # "", "connecting", "online", "offline"
var _was_dying := false
var dbg := false

signal changed

func setup(main_) -> void:
	m = main_
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="): room = a.substr(7)
		elif a.begins_with("--relay="): relay = a.substr(8)
		elif a.begins_with("--nettest="): dbg = true
	if OS.has_feature("web"):
		var qs := str(JavaScriptBridge.eval("window.location.search", true))
		for kv in qs.trim_prefix("?").split("&"):
			if kv.begins_with("room="): room = kv.substr(5)
			elif kv.begins_with("relay="): relay = kv.substr(6).uri_decode()
	if room != "": join(room)

static func new_code() -> String:
	var abc := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var s := ""
	for i in 4: s += abc[randi() % abc.length()]
	return s

func join(code: String) -> void:
	leave()
	room = code.strip_edges().to_upper()
	var re := RegEx.create_from_string("^[A-Z0-9]{4,8}$")
	if re.search(room) == null:
		Game.message.emit("BAD ROOM CODE", Color(1, 0.4, 0.4)); room = ""; return
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 16
	var err := ws.connect_to_url("%s/room/%s" % [relay.trim_suffix("/"), room])
	status = "connecting" if err == OK else "offline"
	if OS.has_feature("web"):   # shareable link
		JavaScriptBridge.eval("history.replaceState(null, '', '?room=%s')" % room)
	changed.emit()

func leave() -> void:
	if ws: ws.close()
	ws = null
	for id in remotes.keys(): _drop(id)
	my_id = 0
	status = ""
	changed.emit()

func online() -> bool:
	return status == "online"

func send(o: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(o))

func _physics_process(dt: float) -> void:
	if ws == null: return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				_on_msg(ws.get_packet().get_string_from_utf8())
		WebSocketPeer.STATE_CLOSED:
			if status != "offline":
				status = "offline"
				Game.message.emit("DISCONNECTED", Color(1, 0.4, 0.4))
				for id in remotes.keys(): _drop(id)
				changed.emit()
			return
	if not online(): return
	send_t += dt
	if send_t >= 1.0 / SEND_HZ:
		send_t = 0.0
		_send_state()
	# a player we ran over / killed: credit the killer when we die
	var dying: bool = m.player.dying
	if dying and not _was_dying and last_hitter != 0 and Game.clock - last_hit_t < 6.0:
		send({"t": "kill", "to": last_hitter})
		if dbg: print("NETDBG sent kill to ", last_hitter)
		last_hitter = 0
	_was_dying = dying
	_run_over_check()

func _send_state() -> void:
	var tgt: Node3D = m.player_target()
	var car: Car = m.player_car
	send({"t": "s", "x": snappedf(tgt.global_position.x, 0.01), "z": snappedf(tgt.global_position.z, 0.01),
		"r": snappedf(tgt.rotation.y, 0.001), "c": car.car_type if car else "",
		"v": snappedf(car.speed(), 0.1) if car else 0.0,
		"hp": roundi(m.player.health), "ch": roundi(car.health) if car else 0, "w": Game.wanted,
		"d": m.player.dying})

func _on_msg(txt: String) -> void:
	var o = JSON.parse_string(txt)
	if typeof(o) != TYPE_DICTIONARY: return
	var from := int(o.get("from", 0))
	match str(o.get("t", "")):
		"welcome":
			my_id = int(o.get("id", 0))
			status = "online"
			Game.message.emit("ONLINE  ·  ROOM " + room, Color(0.5, 1.0, 0.8))
			changed.emit()
		"join":
			Game.message.emit("PLAYER %d JOINED" % from, Color(0.5, 1.0, 0.8))
		"leave":
			if remotes.has(from): Game.message.emit("PLAYER %d LEFT" % from, Color(0.8, 0.8, 0.8))
			_drop(from)
			changed.emit()
		"s":
			if from == 0: return
			if not remotes.has(from):
				var rp := RemotePlayer.new()
				rp.id = from
				m.add_child(rp)
				remotes[from] = rp
				changed.emit()
			remotes[from].apply(o)
		"hit":
			_take_hit(from, clampf(float(o.get("dmg", 0.0)), 0.0, 250.0), str(o.get("k", "")))
		"kill":
			Game.reward(KILL_PAY, "PLAYER %d WASTED" % from, Color(1, 0.4, 0.9))

func _drop(id) -> void:
	if remotes.has(id):
		remotes[id].queue_free()
		remotes.erase(id)

## Another player hit us: we apply it to ourselves.
func _take_hit(from: int, dmg: float, kind: String) -> void:
	if m.player.dying or m.god: return
	if dbg: print("NETDBG hit from %d dmg %.0f hp %.0f" % [from, dmg, m.player.health])
	last_hitter = from; last_hit_t = Game.clock
	if m.player_car and kind != "run":
		m.player_car.take_damage(dmg * (1.0 if kind == "blast" else 0.6))   # a wrecked car kills its driver
	elif not m.player_car:
		m.player.hurt(dmg, Vector3.ZERO)

# ---------------------------------------------------------------- PvP hooks (called by weapons / main)
## Nearest remote player hit by a ray (origin, dir) within max_t: [RemotePlayer, t] or [].
func ray_hit(o: Vector3, d: Vector3, max_t: float) -> Array:
	var best := []
	var bt := max_t
	for rp in remotes.values():
		if rp.dead: continue
		var p: Vector3 = rp.global_position
		var rel := Vector3(p.x - o.x, 0, p.z - o.z)
		var t := rel.dot(d)
		if t < 0.0 or t > bt: continue
		if (rel - d * t).length() > (1.7 if rp.car_type != "" else 0.8): continue
		bt = t; best = [rp, t]
	return best

func send_hit(rp, dmg: float, kind := "shot") -> void:
	send({"t": "hit", "to": rp.id, "dmg": snappedf(dmg, 0.1), "k": kind})

func blast(pos: Vector3, blame: bool) -> void:
	if not blame: return
	for rp in remotes.values():
		if not rp.dead and rp.global_position.distance_to(pos) < 7.0: send_hit(rp, 200.0, "blast")

func _run_over_check() -> void:
	var car: Car = m.player_car
	if car == null or car.speed() < 6.0: return
	var fwd := car.forward(); var rt := car.global_transform.basis.x
	for rp in remotes.values():
		if rp.dead or rp.car_type != "": continue
		var d: Vector3 = rp.global_position - car.global_position; d.y = 0
		if absf(d.dot(fwd)) < 2.6 and absf(d.dot(rt)) < 1.4 and Game.clock - run_cd.get(rp.id, -INF) > 0.4:
			run_cd[rp.id] = Game.clock
			send_hit(rp, car.speed() * 3.0, "run")

func status_text() -> String:
	match status:
		"connecting": return "CONNECTING · ROOM " + room
		"online": return "ONLINE · ROOM %s · %d PLAYER%s" % [room, remotes.size() + 1, "" if remotes.size() == 0 else "S"]
		"offline": return "OFFLINE · ROOM " + room
	return ""


## Another player's avatar: on foot (ped visual + magenta ring + name) or in a car (local proxy car).
class RemotePlayer extends Node3D:
	var id := 0
	var car_type := ""
	var dead := false
	var target := Vector3.ZERO
	var yaw := 0.0
	var foot: Node3D
	var car: Car
	var tag: Label3D
	var info := {}

	func _ready() -> void:
		add_to_group("remote_players")
		foot = Node3D.new()
		add_child(foot)
		Ped.make_visual(foot, Color(0.95, 0.25, 0.85), Color(0.85, 0.65, 0.5), Color(0.1, 0.05, 0.05), Color(0.15, 0.1, 0.2))
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 0.9; tm.outer_radius = 1.05
		ring.mesh = tm; ring.material_override = Tex.mat_col(Color(1.0, 0.3, 0.9), true)
		ring.position = Vector3(0, 0.25, 0)
		foot.add_child(ring)
		tag = Label3D.new()
		tag.text = "P%d" % id
		tag.font_size = 48; tag.outline_size = 14; tag.pixel_size = 0.014
		tag.modulate = Color(1.0, 0.5, 0.95)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.no_depth_test = true
		tag.position = Vector3(0, 3.4, 0)
		add_child(tag)

	func apply(o: Dictionary) -> void:
		info = o
		target = Vector3(float(o.get("x", 0.0)), 0.0, float(o.get("z", 0.0)))
		yaw = float(o.get("r", 0.0))
		dead = bool(o.get("d", false))
		var ct := str(o.get("c", ""))
		if ct != car_type: _set_car(ct)
		if car: car.dmg_overlay.albedo_color.a = clampf((100.0 - float(o.get("ch", 100))) / 100.0, 0.0, 1.0) * 0.6
		var w := int(o.get("w", 0))
		tag.text = "P%d%s" % [id, ("  " + "★".repeat(w)) if w > 0 else ""]
		if global_position.distance_to(target) > 25.0: global_position = target   # teleport (respawn)

	func _set_car(ct: String) -> void:
		car_type = ct if Car.TYPES.has(ct) else ""
		if car: car.queue_free(); car = null
		foot.visible = car_type == ""
		if car_type != "":
			car = Car.new()
			car.setup(Color.WHITE, car_type == "police", car_type)
			car.remove_from_group("cars")       # not stealable / not part of the local traffic sim
			car.set_physics_process(false)
			car.top_level = true
			add_child(car)

	func _process(dt: float) -> void:
		var k := 1.0 - exp(-12.0 * dt)
		global_position = global_position.lerp(target, k)
		rotation.y = lerp_angle(rotation.y, yaw, k)
		foot.rotation.x = PI / 2 if dead and car_type == "" else 0.0
		if car:
			car.global_position = global_position
			car.rotation.y = rotation.y
