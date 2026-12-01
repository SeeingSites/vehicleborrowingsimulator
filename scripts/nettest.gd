extends Node
## Two-client online check against a relay (see README "Online play"):
##   godot --headless --fixed-fps 60 --path . -- --room=NT01 --relay=ws://127.0.0.1:8787 --nettest=a
##   godot ... --nettest=b      (b walks up to a and shoots until a is wasted)
var m
var role := ""

func run(main_, r: String) -> void:
	m = main_; role = r
	m.add_child(self)
	_go.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout

func _out(ok: bool, info: Dictionary) -> void:
	info["ok"] = ok; info["role"] = role
	print("NETRESULT ", JSON.stringify(info))
	get_tree().quit(0 if ok else 1)

func _go() -> void:
	var net = m.net
	m.player.global_position = Vector3(3 * Game.P + 6.25, 0.2, 3 * Game.P + 12.0)
	var t := 0.0
	while t < 20.0 and (not net.online() or net.remotes.is_empty()):
		await _wait(0.2); t += 0.2
	if net.remotes.is_empty():
		_out(false, {"why": "never saw the other player", "status": net.status}); return
	var other = net.remotes.values()[0]
	var seen_id: int = other.id
	if role == "a":
		# stand still; report what we saw happen to us
		var hurt := false
		var died := false
		t = 0.0
		while t < 30.0 and not died:
			await _wait(0.2); t += 0.2
			if m.player.health < 100.0: hurt = true
			if m.player.dying: died = true
		await _wait(3.0)   # stay connected while the kill credit reaches b
		_out(hurt and died, {"saw": seen_id, "hurt": hurt, "died": died})
	else:
		await _wait(1.0)
		var a_pos: Vector3 = other.global_position
		m.player.global_position = a_pos + Vector3(0, 0.2, 10.0)
		m.player.rotation.y = 0.0   # face -Z, towards a
		m.weapons.give("smg", 300)
		var cash0 := Game.cash
		var saw_hurt := false
		var saw_dead := false
		var oid: int = other.id
		m.weapons.auto_fire = true
		t = 0.0
		while t < 25.0 and not saw_dead and is_instance_valid(other):
			await _wait(0.2); t += 0.2
			if not is_instance_valid(other): break
			if int(other.info.get("hp", 100)) < 100: saw_hurt = true
			if bool(other.info.get("d", false)): saw_dead = true
		m.weapons.auto_fire = false
		t = 0.0
		while t < 5.0 and Game.cash <= cash0:
			await _wait(0.2); t += 0.2
		_out(saw_hurt and saw_dead and Game.cash - cash0 >= net.KILL_PAY,
			{"saw": oid, "saw_hurt": saw_hurt, "other_dead": saw_dead, "kill_pay": Game.cash - cash0})
