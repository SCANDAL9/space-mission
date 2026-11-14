extends SceneTree

## Integration test verifying PS3 / DualShock 3 InputMap bindings,
## analog/digital event handling, ControlVuelo propulsion, NaveJugador camera,
## and HUD hint rendering in Odisea Orbital.

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("PS3 TEST FAILED: %s" % msg)
		_failures += 1


func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script := load("res://autoload/GameState.gd") as GDScript
		gs = gs_script.new()
		gs.name = "GameState"
		root.add_child(gs)

	await process_frame
	_run_tests.call_deferred(gs)


func _has_joy_axis(action: StringName, axis: int, sign_dir: float) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm := ev as InputEventJoypadMotion
			if jm.axis == axis and signf(jm.axis_value) == signf(sign_dir):
				return true
	return false


func _has_joy_button(action: StringName, button_idx: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			var jb := ev as InputEventJoypadButton
			if jb.button_index == button_idx:
				return true
	return false


func _has_key_event(action: StringName) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return true
	return false


func _send_axis(axis: int, val: float) -> void:
	var jm := InputEventJoypadMotion.new()
	jm.device = 0
	jm.axis = axis
	jm.axis_value = val
	Input.parse_input_event(jm)
	Input.flush_buffered_events()


func _send_button(btn: int, pressed: bool) -> void:
	var jb := InputEventJoypadButton.new()
	jb.device = 0
	jb.button_index = btn
	jb.pressed = pressed
	Input.parse_input_event(jb)
	Input.flush_buffered_events()


func _run_tests(gs: Node) -> void:
	# 1. Verify InputMap retains keyboard bindings and includes PS3 bindings
	var all_actions: Array[StringName] = [
		&"thrust_main", &"thrust_reverse", &"rcs_left", &"rcs_right",
		&"rotate_left", &"rotate_right", &"toggle_fine_rcs",
		&"toggle_camera", &"action_primary"
	]
	for act in all_actions:
		_check(_has_key_event(act), "Action '%s' must preserve keyboard bindings" % act)

	_check(_has_joy_axis(&"thrust_main", JOY_AXIS_LEFT_Y, -1.0), "thrust_main needs Left Stick Up")
	_check(_has_joy_axis(&"thrust_main", JOY_AXIS_TRIGGER_RIGHT, 1.0), "thrust_main needs R2 Trigger")
	_check(_has_joy_button(&"thrust_main", JOY_BUTTON_DPAD_UP), "thrust_main needs D-Pad Up")

	_check(_has_joy_axis(&"thrust_reverse", JOY_AXIS_LEFT_Y, 1.0), "thrust_reverse needs Left Stick Down")
	_check(_has_joy_axis(&"thrust_reverse", JOY_AXIS_TRIGGER_LEFT, 1.0), "thrust_reverse needs L2 Trigger")
	_check(_has_joy_button(&"thrust_reverse", JOY_BUTTON_DPAD_DOWN), "thrust_reverse needs D-Pad Down")

	_check(_has_joy_axis(&"rcs_left", JOY_AXIS_LEFT_X, -1.0), "rcs_left needs Left Stick Left")
	_check(_has_joy_button(&"rcs_left", JOY_BUTTON_DPAD_LEFT), "rcs_left needs D-Pad Left")
	_check(_has_joy_axis(&"rcs_right", JOY_AXIS_LEFT_X, 1.0), "rcs_right needs Left Stick Right")
	_check(_has_joy_button(&"rcs_right", JOY_BUTTON_DPAD_RIGHT), "rcs_right needs D-Pad Right")

	_check(_has_joy_axis(&"rotate_left", JOY_AXIS_RIGHT_X, -1.0), "rotate_left needs Right Stick Left")
	_check(_has_joy_button(&"rotate_left", JOY_BUTTON_LEFT_SHOULDER), "rotate_left needs L1")
	_check(_has_joy_axis(&"rotate_right", JOY_AXIS_RIGHT_X, 1.0), "rotate_right needs Right Stick Right")
	_check(_has_joy_button(&"rotate_right", JOY_BUTTON_RIGHT_SHOULDER), "rotate_right needs R1")

	_check(_has_joy_button(&"toggle_fine_rcs", JOY_BUTTON_X), "toggle_fine_rcs needs Square")
	_check(_has_joy_button(&"toggle_camera", JOY_BUTTON_Y), "toggle_camera needs Triangle")
	_check(_has_joy_button(&"action_primary", JOY_BUTTON_A), "action_primary needs Cross")

	# 2. Verify live Input strengths via simulated PS3 events
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.8)
	_check(Input.get_action_strength(&"thrust_main") > 0.5, "R2 trigger should activate thrust_main")
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)

	_send_axis(JOY_AXIS_LEFT_X, -0.9)
	_check(Input.get_action_strength(&"rcs_left") > 0.5, "Left Stick Left should activate rcs_left")
	_send_axis(JOY_AXIS_LEFT_X, 0.0)

	_send_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	_check(Input.is_action_pressed(&"rotate_right"), "R1 should activate rotate_right")
	_send_button(JOY_BUTTON_RIGHT_SHOULDER, false)

	_send_button(JOY_BUTTON_A, true)
	_check(Input.is_action_pressed(&"action_primary"), "Cross should activate action_primary brake")
	_send_button(JOY_BUTTON_A, false)

	# 3. Verify MisionISS + ControlVuelo + NaveJugador + HUD respond to PS3 controls
	gs.configurar_mision("iss")
	gs.cargar_preset_iss()
	gs.preparar_vuelo()

	var mision_scene := load("res://scenes/misiones/MisionISS.tscn") as PackedScene
	var mision := mision_scene.instantiate()
	root.add_child(mision)
	await process_frame
	await physics_frame

	var nav := get_nodes_in_group("jugador")[0] as RigidBody3D
	var control_vuelo := nav.get_node_or_null("ControlVuelo")
	_check(control_vuelo != null, "NaveJugador must have ControlVuelo child")

	# Square button toggles fine RCS
	_send_button(JOY_BUTTON_X, true)
	await process_frame
	_send_button(JOY_BUTTON_X, false)
	_check(control_vuelo.modo_fino_activo == true, "Square button must toggle modo_fino_activo ON")

	# Triangle button toggles orbital camera
	_send_button(JOY_BUTTON_Y, true)
	await process_frame
	_send_button(JOY_BUTTON_Y, false)
	_check(nav.camara_orbital_activa == true, "Triangle button must toggle orbital camera ON")

	# R2 trigger produces forward velocity in 0G
	var y_vel_before := nav.linear_velocity.y
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	await physics_frame
	await physics_frame
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(nav.linear_velocity.y > y_vel_before, "R2 thrust_main must accelerate ship upward")

	# HUD hint reflects controller when connected
	if not Input.get_connected_joypads().is_empty():
		var hud_hint := mision.hud_instance.get_node_or_null("%ControlesHint") as Label
		_check(hud_hint != null and "Stick Izq" in hud_hint.text, "HUD hint must show PS3 controls when joypad is connected")

	mision.queue_free()
	await process_frame

	if _failures > 0:
		print("TEST_PS3_INPUT_FAILED: %d" % _failures)
		quit(1)
	else:
		print("TEST_PS3_INPUT_OK")
		quit(0)
