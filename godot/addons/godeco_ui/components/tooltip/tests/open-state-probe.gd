extends SceneTree

var _failures: PackedStringArray = []
var _changes: Array[bool] = []


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var trigger := Control.new()
	trigger.position = Vector2(100, 100)
	trigger.size = Vector2(40, 20)
	var tooltip := GodecoUiTooltip.new()
	tooltip.add_child(Control.new())
	trigger.add_child(tooltip)
	root.add_child(trigger)
	tooltip.open_changed.connect(_on_open_changed.bind(tooltip))
	await process_frame

	_check(not tooltip.open, "Runtime startup should report closed.")
	trigger.mouse_entered.emit()
	_check(tooltip.open, "Hover opening should report open.")
	tooltip.open = not tooltip.open
	_check(not tooltip.open, "Toggling a hover-open tooltip should close it.")
	tooltip.open = not tooltip.open
	_check(tooltip.open, "Toggling a closed tooltip should open it.")
	tooltip.dismiss(0.0)
	trigger.focus_entered.emit()
	_check(tooltip.open, "Focus opening should report open.")
	tooltip.disabled = true
	_check(not tooltip.open, "Disabling should report closed.")
	tooltip.open = true
	_check(not tooltip.open, "A rejected opening request should not report open.")
	tooltip.disabled = false

	tooltip.open_delay = 0.1
	tooltip.close_delay = 0.1
	tooltip.open = true
	_check(not tooltip.open, "Opening delay should report closed.")
	tooltip._process(0.2)
	_check(tooltip.open, "Completed opening delay should report open.")
	tooltip.open = false
	_check(tooltip.open, "Closing delay should still report open.")
	tooltip._process(0.2)
	_check(not tooltip.open, "Completed closing delay should report closed.")
	_check(_changes == [true, false, true, false, true, false, true, false], "Resolved state changes should be emitted once per transition.")
	tooltip.open_delay = 0.0
	tooltip.close_delay = 0.0
	tooltip.before_open.connect(_dismiss_before_open.bind(tooltip), CONNECT_ONE_SHOT)
	trigger.mouse_entered.emit()
	_check(not tooltip.open, "Dismissing in before_open must cancel opening.")
	tooltip.before_open.connect(_disable_before_open.bind(tooltip), CONNECT_ONE_SHOT)
	trigger.mouse_entered.emit()
	_check(tooltip.disabled and not tooltip.open, "Disabling in before_open must cancel opening.")
	tooltip.disabled = false
	tooltip.before_open.connect(_reopen_before_close.bind(tooltip), CONNECT_ONE_SHOT)
	trigger.mouse_entered.emit()
	_check(tooltip.open, "Requesting an open tooltip in before_open must not recurse or cancel opening.")
	tooltip.before_close.connect(_dismiss_before_open.bind(tooltip), CONNECT_ONE_SHOT)
	tooltip.dismiss(0.0)
	_check(not tooltip.open, "Requesting a close in before_close must not recurse.")
	trigger.mouse_entered.emit()
	tooltip.before_close.connect(_reopen_before_close.bind(tooltip), CONNECT_ONE_SHOT)
	tooltip.dismiss(0.0)
	_check(tooltip.open and tooltip.is_processing_input(), "Reopening in before_close must preserve the open tooltip.")
	tooltip.dismiss(0.0)
	trigger.queue_free()
	await _probe_mouse_focus()

	if _failures.is_empty():
		print("Tooltip open state probe passed.")
	else:
		for failure: String in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _probe_mouse_focus() -> void:
	root.size = Vector2i(640, 480)
	var trigger := Button.new()
	trigger.position = Vector2(100, 100)
	trigger.size = Vector2(80, 40)
	var tooltip := GodecoUiTooltip.new()
	var content := Control.new()
	content.custom_minimum_size = Vector2(80, 40)
	tooltip.add_child(content)
	trigger.add_child(tooltip)
	root.add_child(trigger)
	await process_frame

	_move_mouse(trigger.get_global_rect().get_center())
	var click := InputEventMouseButton.new()
	click.position = trigger.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	_check(trigger.has_focus() and tooltip.open, "Clicking should focus the trigger without dismissing by default.")
	_move_mouse(Vector2(500, 400))
	await process_frame
	_check(not tooltip.open, "Moving away after a click must close the tooltip despite retained focus.")
	_check(trigger.has_focus(), "Closing the tooltip must not remove button focus.")

	trigger.release_focus()
	trigger.grab_focus()
	_check(tooltip.open, "Keyboard or gamepad focus must still open the tooltip.")
	_move_mouse(Vector2(510, 400))
	await process_frame
	_check(tooltip.open, "Keyboard or gamepad focus must keep the tooltip open when the mouse moves away.")
	trigger.release_focus()
	_check(not tooltip.open, "Losing keyboard or gamepad focus must close an unhovered tooltip.")

	tooltip.close_on_click = true
	_move_mouse(trigger.get_global_rect().get_center())
	click.pressed = true
	root.push_input(click, true)
	_check(not tooltip.open, "close_on_click must still dismiss immediately.")
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	trigger.queue_free()
	await process_frame


func _move_mouse(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)


func _on_open_changed(value: bool, tooltip: GodecoUiTooltip) -> void:
	_changes.append(value)
	_check(tooltip.open == value, "open_changed should agree with the open getter.")


func _dismiss_before_open(tooltip: GodecoUiTooltip) -> void:
	tooltip.dismiss(0.0)


func _disable_before_open(tooltip: GodecoUiTooltip) -> void:
	tooltip.disabled = true


func _reopen_before_close(tooltip: GodecoUiTooltip) -> void:
	tooltip.popup(0.0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
