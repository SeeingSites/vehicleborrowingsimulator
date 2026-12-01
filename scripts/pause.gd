extends CanvasLayer
## Esc / P pauses the game (runs while the tree is paused).
var lbl: Label
var dim: ColorRect

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.5); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	lbl = Label.new()
	lbl.text = "PAUSED\nEsc / P / tap to resume"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 56)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 12)
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lbl)
	newb = Label.new()
	newb.text = "NEW GAME (N / Select)"
	newb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	newb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	newb.add_theme_font_size_override("font_size", 32)
	newb.add_theme_color_override("font_color", Color(1, 0.5, 0.4))
	newb.add_theme_color_override("font_outline_color", Color.BLACK)
	newb.add_theme_constant_override("outline_size", 10)
	add_child(newb)
	hostb = _btn("HOST ONLINE (H)", Color(0.5, 1.0, 0.8))
	joinb = _btn("JOIN ROOM (J)", Color(0.5, 0.8, 1.0))
	code_in = LineEdit.new()
	code_in.placeholder_text = "ROOM CODE + Enter"
	code_in.max_length = 8
	code_in.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_in.add_theme_font_size_override("font_size", 28)
	code_in.visible = false
	code_in.text_submitted.connect(func(t): code_in.visible = false; if t != "" and Game.main and Game.main.net: Game.main.net.join(t); toggle())
	add_child(code_in)
	visible = false

var newb: Label
var hostb: Label
var joinb: Label
var code_in: LineEdit

func _btn(text: String, col: Color) -> Label:
	var b := Label.new()
	b.text = text
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 10)
	add_child(b)
	return b

## HOST: new room code. JOIN: ask for a code (browser prompt on web, text box on desktop).
func host() -> void:
	var net = Game.main.net if Game.main else null
	if net == null: return
	if net.room != "" and net.status != "": net.leave(); return
	net.join(net.new_code())
	toggle()

func join_prompt() -> void:
	var net = Game.main.net if Game.main else null
	if net == null: return
	if OS.has_feature("web"):
		var code = JavaScriptBridge.eval("window.prompt('Room code', '') || ''", true)
		if str(code) != "": net.join(str(code)); toggle()
	else:
		code_in.visible = true
		code_in.text = ""
		code_in.grab_focus()

func _process(_dt: float) -> void:
	if not visible: return
	var vs := get_viewport().get_visible_rect().size
	newb.size = Vector2(360, 70)
	newb.position = Vector2(vs.x * 0.5 - 180, vs.y * 0.5 + 110)
	var net = Game.main.net if Game.main else null
	hostb.text = "LEAVE ROOM %s (H)" % net.room if net and net.status != "" else "HOST ONLINE (H)"
	hostb.size = Vector2(360, 56); hostb.position = Vector2(vs.x * 0.5 - 370, vs.y * 0.5 + 180)
	joinb.size = Vector2(360, 56); joinb.position = Vector2(vs.x * 0.5 + 10, vs.y * 0.5 + 180)
	code_in.size = Vector2(300, 50); code_in.position = Vector2(vs.x * 0.5 - 150, vs.y * 0.5 + 250)

## Touch / click while paused: NEW GAME button or resume.
func _input(ev: InputEvent) -> void:
	if not visible: return
	var at = null
	if ev is InputEventScreenTouch and ev.pressed: at = ev.position
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: at = ev.position
	if at == null: return
	if code_in.visible and Rect2(code_in.position, code_in.size).has_point(at): return   # let the text box have it
	get_viewport().set_input_as_handled()
	if Rect2(newb.position, newb.size).has_point(at): new_game()
	elif Rect2(hostb.position, hostb.size).has_point(at): host()
	elif Rect2(joinb.position, joinb.size).has_point(at): join_prompt()
	else: toggle()

## Wipe the save and restart the city.
func new_game(reload := true) -> void:
	if Game.main and Game.main.save and Game.main.save.enabled: Game.main.save.reset()
	Game.cash = 0; Game.mult = 1; Game.respect = [0, 0, 0]
	Game.set_wanted(0)
	Engine.time_scale = 1.0
	get_tree().paused = false
	visible = false
	if reload: get_tree().reload_current_scene()

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pause") and not ev.is_echo():
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and not code_in.visible and ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_H:
		host(); get_viewport().set_input_as_handled()
	elif visible and not code_in.visible and ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_J:
		join_prompt(); get_viewport().set_input_as_handled()
	elif visible and ((ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_N) or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_BACK)):
		new_game()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	visible = p
	if code_in: code_in.visible = false
	if p and Game.main and Game.main.save and Game.main.save.enabled: Game.main.save.save_game()
