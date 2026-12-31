extends SceneTree

var _failures: PackedStringArray = []
var _outside_presses: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(640, 480)
	await process_frame
	await _check_initial_collision()
	await _check_interactions()
	await _check_nested()
	await _check_changed_nested_trigger()
	await _check_registration()
	await _check_viewports()
	await _check_empty_content_and_signals()
	if _failures.is_empty():
		print("Popover probe passed.")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _make_scene() -> Control:
	var scene := Control.new()
	scene.size = Vector2(640, 480)
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scene)
	return scene


func _make_button(parent: Node, pos: Vector2, dimensions: Vector2 = Vector2(80, 30)) -> Button:
	var button := Button.new()
	button.position = pos
	button.size = dimensions
	button.text = "Button"
	parent.add_child(button)
	return button


func _make_popover(trigger: Control) -> GodecoUiPopover:
	var popover := GodecoUiPopover.new()
	var content := Control.new()
	content.size = Vector2(160, 110)
	_make_button(content, Vector2(10, 10))
	_make_button(content, Vector2(10, 55))
	popover.add_child(content)
	trigger.add_child(popover)
	return popover


func _check_initial_collision() -> void:
	var scene := _make_scene()
	var boundary := Control.new()
	boundary.position = Vector2(100, 100)
	boundary.size = Vector2(200, 200)
	scene.add_child(boundary)
	var trigger := _make_button(scene, Vector2.ZERO)
	var popover := GodecoUiPopover.new()
	popover.collision_boundary = boundary
	var content := Control.new()
	content.size = Vector2(60, 40)
	popover.add_child(content)
	trigger.add_child(popover)
	_check(content.get_global_rect().position.is_equal_approx(Vector2(108, 108)),
		"A popover must apply its collision boundary when ready, before it opens.")
	_check(not popover.open, "Initial positioning must not open the popover.")
	popover.popup()
	_check(content.get_global_rect().position.is_equal_approx(Vector2(108, 108)),
		"A popover must apply its collision boundary on its first opening.")
	var anchor := Control.new()
	anchor.position = Vector2(170, 170)
	anchor.size = Vector2(20, 20)
	scene.add_child(anchor)
	var anchored := GodecoUiPopover.new()
	anchored.position_node = anchor
	anchored.collision_boundary = boundary
	var anchored_content := Control.new()
	anchored_content.size = Vector2(60, 40)
	anchored.add_child(anchored_content)
	trigger.add_child(anchored)
	_check(anchored_content.get_global_rect().position.is_equal_approx(Vector2(150, 194)),
		"Initial positioning must use a custom position node rather than the parent trigger.")
	var viewport_popover := GodecoUiPopover.new()
	var viewport_content := Control.new()
	viewport_content.size = Vector2(60, 40)
	viewport_popover.add_child(viewport_content)
	var viewport_trigger := Control.new()
	viewport_trigger.size = Vector2(40, 20)
	scene.add_child(viewport_trigger)
	viewport_trigger.add_child(viewport_popover)
	_check(viewport_content.get_global_rect().position.is_equal_approx(Vector2(8, 24)),
		"A popover must use the viewport as its default collision boundary when ready.")
	scene.queue_free()
	await process_frame


func _check_interactions() -> void:
	var scene := _make_scene()
	var trigger := _make_button(scene, Vector2(40, 40))
	var outside := _make_button(scene, Vector2(420, 40))
	outside.pressed.connect(_on_outside_pressed)
	var popover := _make_popover(trigger)
	await process_frame
	_check(not popover.open, "The popover must start closed.")
	_check(popover.close_on_outside_click and popover.trap_focus and popover.cycle_open_trigger and popover.close_on_escape,
		"Default dismissal, focus, and cycling options should be enabled.")

	trigger.grab_focus()
	_press_action("ui_accept")
	_check(popover.open, "Keyboard activation of a button trigger must open the popover.")
	popover.dismiss()
	await _click_over_frames(trigger)
	var content: Control = popover.get_child(0) as Control
	var first: Button = content.get_child(0) as Button
	var second: Button = content.get_child(1) as Button
	_check(popover.open and popover.visible, "A trigger click must open the popover.")
	_check(root.gui_get_focus_owner() == first, "Opening must focus the first focusable control.")
	_action("ui_focus_next")
	_check(root.gui_get_focus_owner() == second, "Tab must move to the next content control.")
	_action("ui_focus_next")
	_check(root.gui_get_focus_owner() == first, "Tab must wrap within the popover.")
	_action("ui_focus_prev")
	_check(root.gui_get_focus_owner() == second, "Shift-Tab must wrap in reverse.")
	outside.grab_focus()
	await process_frame
	await process_frame
	_check(root.gui_get_focus_owner() == first, "Programmatic focus outside must be trapped.")

	await _click_over_frames(trigger)
	_check(not popover.open, "Clicking the active trigger across frames must close the popover with focus trapping enabled.")
	_check(root.gui_get_focus_owner() == trigger, "Closing must restore trigger focus.")
	popover.cycle_open_trigger = false
	_click(trigger)
	await _click_over_frames(trigger)
	_check(popover.open, "Disabling trigger cycling must keep the popover open on another click.")
	_check(root.gui_get_focus_owner() == first, "Focus must return inside after a trigger press that keeps the popover open.")
	popover.cycle_open_trigger = true
	_outside_presses = 0
	_click(outside)
	await process_frame
	_check(not popover.open and _outside_presses == 1, "An outside click must close and reach the clicked button.")
	_check(root.gui_get_focus_owner() == outside, "An outside click may move focus to its target.")

	_click(trigger)
	_click(outside, MOUSE_BUTTON_RIGHT)
	_check(not popover.open, "A right-click outside must dismiss the popover.")
	_click(trigger)
	popover.close_on_outside_click = false
	_click(outside)
	_check(popover.open, "Outside clicks must not close when the option is disabled.")
	popover.close_on_outside_click = true
	popover.close_on_escape = false
	_action("ui_cancel")
	_check(popover.open, "Escape must not close when the option is disabled.")
	popover.close_on_escape = true
	_action("ui_cancel")
	_check(not popover.open, "Escape must close when enabled.")
	_check(root.gui_get_focus_owner() == trigger, "Escape must restore trigger focus.")

	popover.trap_focus = false
	_click(trigger)
	outside.grab_focus()
	await process_frame
	await process_frame
	_check(root.gui_get_focus_owner() == outside, "Disabling focus trapping must allow outside focus.")
	popover.dismiss()
	popover.disabled = true
	_click(trigger)
	_check(not popover.open, "A disabled popover must not open.")
	scene.queue_free()
	await process_frame


func _check_nested() -> void:
	var scene := _make_scene()
	var trigger := _make_button(scene, Vector2(40, 40))
	var outside := _make_button(scene, Vector2(420, 40))
	outside.pressed.connect(_on_outside_pressed)
	var outer := _make_popover(trigger)
	var outer_content: Control = outer.get_child(0) as Control
	var nested_trigger: Button = outer_content.get_child(1) as Button
	var inner := _make_popover(nested_trigger)
	await process_frame
	_click(trigger)
	await process_frame
	_click(nested_trigger)
	await process_frame
	_check(outer.open and inner.open, "A nested trigger must open its child without closing its parent.")
	_action("ui_cancel")
	_check(outer.open and not inner.open, "Escape must dismiss only the topmost popover.")
	_check(root.gui_get_focus_owner() == nested_trigger, "Closing a nested popover must restore its trigger focus.")
	_click(nested_trigger)
	await process_frame
	_outside_presses = 0
	_click(outside)
	await process_frame
	_check(outer.open and not inner.open, "An outside click must dismiss only the topmost popover.")
	_check(_outside_presses == 1, "The outside click must still reach its target with nested popovers.")
	outer.dismiss()
	_check(not outer.open and root.gui_get_focus_owner() == trigger, "Closing the parent must restore its trigger focus.")
	_click(trigger)
	_click(nested_trigger)
	outer.dismiss()
	_check(not outer.open and not inner.open, "Closing a parent must also close its nested popovers.")
	inner.queue_free()
	await process_frame
	var detached := _make_popover(scene)
	detached.trigger_node_paths = []
	detached.register_trigger(nested_trigger)
	_click(trigger)
	_click(nested_trigger)
	_check(outer.open and detached.open, "A detached popover may be opened by a trigger inside its parent.")
	detached.before_close.connect(_keep_open.bind(detached), CONNECT_ONE_SHOT)
	outer.dismiss()
	_check(outer.open and detached.open, "A child that cancels dismissal must keep its parent open.")
	outer.dismiss()
	_check(not detached.open, "Closing a parent must also close a detached nested popover.")
	_click(trigger)
	_click(nested_trigger)
	detached.before_close.connect(_keep_open.bind(detached), CONNECT_ONE_SHOT)
	trigger.remove_child(outer)
	_check(not detached.open, "Removing a parent must close detached children even if they cancel dismissal.")
	trigger.add_child(outer)
	scene.queue_free()
	await process_frame


func _check_registration() -> void:
	var scene := _make_scene()
	var trigger := _make_button(scene, Vector2(40, 40))
	var second := _make_button(scene, Vector2(240, 40))
	var anchor := Control.new()
	anchor.position = Vector2(300, 180)
	anchor.size = Vector2(80, 30)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.add_child(anchor)
	var container := Control.new()
	container.position = Vector2(40, 300)
	container.size = Vector2(100, 50)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.add_child(container)
	var contained := _make_button(container, Vector2.ZERO)
	var popover := _make_popover(trigger)
	popover.position_node = anchor
	await process_frame
	_check(popover.register_trigger(second), "An additional trigger should register.")
	_check(popover.register_trigger_container(container), "A trigger container should register.")
	_click(trigger)
	await process_frame
	_check(popover.global_position.is_equal_approx(popover.compute_position(anchor)), "A custom anchor must position the popover.")
	var old_position: Vector2 = popover.global_position
	anchor.position += Vector2(20, 10)
	await process_frame
	await process_frame
	_check(popover.global_position.is_equal_approx(old_position + Vector2(20, 10)), "The popover must follow a moving custom anchor.")
	await _click_over_frames(second)
	_check(popover.open and popover.get_active_trigger() == second, "Another trigger should switch an open popover.")
	_check(popover.global_position.is_equal_approx(popover.compute_position(anchor)), "Switching triggers must retain the custom anchor.")
	popover.trigger_node_paths = [NodePath("..")]
	_check(popover.open, "Refreshing unchanged paths must not close the popover.")
	popover.dismiss()
	scene.remove_child(second)
	scene.add_child(second)
	_click(second)
	_check(popover.open and popover.get_active_trigger() == second, "A registered trigger must survive re-entry.")
	popover.dismiss()
	trigger.remove_child(popover)
	trigger.add_child(popover)
	await process_frame
	_click(contained)
	_check(popover.open and popover.get_active_trigger() == contained, "Explicit container registration must survive popover re-entry.")
	popover.dismiss()
	_check(popover.unregister_trigger(second), "An explicitly registered trigger should unregister.")
	_click(second)
	_check(not popover.open, "An unregistered trigger must not reopen the popover.")
	var control := Control.new()
	control.position = Vector2(400, 200)
	control.size = Vector2(80, 30)
	control.focus_mode = Control.FOCUS_ALL
	scene.add_child(control)
	popover.register_trigger(control)
	_click(control)
	_check(popover.open and popover.get_active_trigger() == control, "A plain Control must open on primary click.")
	popover.dismiss()
	control.grab_focus()
	_press_action("ui_accept")
	_check(popover.open and popover.get_active_trigger() == control, "A plain Control must open on keyboard activation.")
	scene.remove_child(anchor)
	await process_frame
	_check(popover.position_node == null and popover.global_position.is_equal_approx(popover.compute_position(control)),
		"Removing the custom anchor must fall back to the active trigger.")
	anchor.queue_free()
	scene.queue_free()
	await process_frame


func _check_changed_nested_trigger() -> void:
	var scene := _make_scene()
	var trigger := _make_button(scene, Vector2(40, 40))
	var other_trigger := _make_button(scene, Vector2(300, 40))
	var outer := _make_popover(trigger)
	var outer_content: Control = outer.get_child(0) as Control
	var nested_trigger: Button = outer_content.get_child(0) as Button
	var detached := _make_popover(scene)
	detached.trigger_node_paths = []
	detached.register_trigger(other_trigger)
	detached.register_trigger(nested_trigger)
	await process_frame
	trigger.pressed.emit()
	other_trigger.pressed.emit()
	nested_trigger.pressed.emit()
	_check(outer.open and detached.open and detached.get_active_trigger() == nested_trigger,
		"Switching an open popover to a nested trigger must update its active trigger.")
	outer.dismiss()
	_check(not detached.open, "Closing a parent must close a popover switched to its nested trigger.")
	scene.queue_free()
	await process_frame


func _check_viewports() -> void:
	var first_viewport := SubViewport.new()
	first_viewport.size = Vector2i(320, 240)
	var second_viewport := SubViewport.new()
	second_viewport.size = Vector2i(320, 240)
	root.add_child(first_viewport)
	root.add_child(second_viewport)
	var first_trigger := _make_button(first_viewport, Vector2(20, 20))
	var second_trigger := _make_button(second_viewport, Vector2(20, 20))
	var first := _make_popover(first_trigger)
	var second := _make_popover(second_trigger)
	await process_frame
	first.popup()
	second.popup()
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	first_viewport.push_input(escape, true)
	_check(not first.open and second.open, "Escape should affect only the topmost popover in its viewport.")
	first.popup()
	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	outside.position = Vector2(300, 200)
	outside.global_position = outside.position
	first_viewport.push_input(outside, true)
	second_viewport.push_input(outside, true)
	_check(not first.open and not second.open, "The same outside event should be handled independently per viewport.")
	first_viewport.queue_free()
	second_viewport.queue_free()
	await process_frame


func _check_empty_content_and_signals() -> void:
	var scene := _make_scene()
	var trigger := _make_button(scene, Vector2(40, 40))
	var outside := _make_button(scene, Vector2(400, 40))
	var popover := GodecoUiPopover.new()
	var content := Control.new()
	content.size = Vector2(100, 60)
	popover.add_child(content)
	trigger.add_child(popover)
	await process_frame
	popover.active_trigger_changed.connect(_dismiss_on_trigger_change.bind(popover), CONNECT_ONE_SHOT)
	popover.popup()
	_check(not popover.open, "An active_trigger_changed callback must be able to cancel popup.")
	popover.register_trigger(outside)
	popover.active_trigger_changed.connect(_dismiss_on_trigger_change.bind(popover), CONNECT_ONE_SHOT)
	outside.pressed.emit()
	_check(not popover.open, "An active_trigger_changed callback must be able to cancel trigger activation.")
	popover.before_open.connect(_cancel_open.bind(popover), CONNECT_ONE_SHOT)
	trigger.pressed.emit()
	_check(not popover.open, "A before_open callback must be able to cancel opening.")
	trigger.pressed.emit()
	_check(popover.open, "A popover with no focusable content must still open.")
	outside.grab_focus()
	await process_frame
	await process_frame
	_check(root.gui_get_focus_owner() == outside, "A popover with no focusable content must not trap focus.")
	popover.before_close.connect(_keep_open.bind(popover), CONNECT_ONE_SHOT)
	popover.dismiss()
	_check(popover.open, "A before_close callback must be able to cancel dismissal.")
	popover.before_close.connect(_keep_open.bind(popover), CONNECT_ONE_SHOT)
	popover.disabled = true
	_check(not popover.open, "Disabling must close an open popover even if a callback tries to reopen it.")
	popover.open = true
	_check(not popover.open, "A disabled popover must reject opening.")
	scene.queue_free()
	await process_frame


func _click(control: Control, button_index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button_index
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)


func _click_over_frames(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame
		await process_frame


func _action(action_name: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	root.push_input(event, true)


func _press_action(action_name: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action_name
		event.pressed = pressed
		root.push_input(event, true)


func _on_outside_pressed() -> void:
	_outside_presses += 1


func _keep_open(popover: GodecoUiPopover) -> void:
	popover.popup()


func _cancel_open(popover: GodecoUiPopover) -> void:
	popover.dismiss()


func _dismiss_on_trigger_change(_previous: Control, _current: Control, popover: GodecoUiPopover) -> void:
	popover.dismiss()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
