extends SceneTree

var _failures: PackedStringArray = []
var _opened_by: Array[Control] = []


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var scene := Control.new()
	root.add_child(scene)

	var first := Control.new()
	first.position = Vector2(40, 40)
	first.size = Vector2(40, 20)
	scene.add_child(first)

	var second := Control.new()
	second.position = Vector2(120, 40)
	second.size = Vector2(40, 20)
	scene.add_child(second)

	var anchor_parent := Control.new()
	scene.add_child(anchor_parent)
	var anchor := Control.new()
	anchor.position = Vector2(240, 100)
	anchor.size = Vector2(60, 30)
	anchor_parent.add_child(anchor)

	var tooltip := GodecoUiTooltip.new()
	var content := Control.new()
	content.custom_minimum_size = Vector2(30, 20)
	content.size = Vector2(30, 20)
	tooltip.add_child(content)
	first.add_child(tooltip)
	tooltip.register_trigger(second)
	tooltip.opened_by.connect(_on_opened_by)
	await process_frame

	_check(tooltip.position_node == null, "Position node must default to null.")
	first.mouse_entered.emit()
	_check_position(tooltip, first, "Default placement should use the first trigger.")
	_check(tooltip.get_active_trigger() == first, "The first trigger should be active.")

	tooltip.position_node = anchor
	_check_position(tooltip, anchor, "Assigning a position node should reposition an open tooltip.")
	second.mouse_entered.emit()
	_check_position(tooltip, anchor, "Switching triggers should retain the position node.")
	_check(tooltip.get_active_trigger() == second, "The second trigger should remain active.")
	_check(_opened_by.size() == 2 and _opened_by.back() == second, "opened_by should report the real trigger.")

	anchor.position = Vector2(300, 120)
	_check_position(tooltip, anchor, "Moving the position node should reposition the tooltip.")
	anchor.size = Vector2(80, 40)
	_check_position(tooltip, anchor, "Resizing the position node should reposition the tooltip.")
	anchor_parent.position = Vector2(15, 10)
	await process_frame
	await process_frame
	_check_position(tooltip, anchor, "Moving the position node's parent should reposition the tooltip.")
	tooltip.side = GodecoUiFloating.SIDE.RIGHT
	_check_position(tooltip, anchor, "Changing positioning properties should retain the position node.")
	content.size = Vector2(50, 30)
	_check_position(tooltip, anchor, "Resizing tooltip content should retain the position node.")

	tooltip.dismiss(0.0)
	first.mouse_entered.emit()
	_check_position(tooltip, anchor, "Reopening should use the position node.")
	_check(tooltip.get_active_trigger() == first, "Reopening should use the actual trigger.")

	tooltip.position_node = null
	_check_position(tooltip, first, "Clearing the position node should restore trigger positioning.")
	_check(tooltip.is_processing(), "An open tooltip should track ancestor movement.")
	tooltip.position_node = anchor
	anchor.queue_free()
	await process_frame
	_check(tooltip.position_node == null, "Removing the position node should clear the reference.")
	_check_position(tooltip, first, "Removing the position node should restore trigger positioning.")

	tooltip.open_delay = 0.1
	tooltip.close_delay = 0.1
	tooltip.dismiss(0.0)
	first.mouse_entered.emit()
	_check(tooltip.is_processing(), "Delayed opening should still process without a position node.")
	tooltip._process(0.2)
	_check(tooltip.visible, "Delayed opening should still show the tooltip.")
	tooltip.dismiss()
	tooltip._process(0.2)
	_check(not tooltip.visible, "Delayed closing should still hide the tooltip.")
	_check(not tooltip.is_processing(), "Finished transitions should stop runtime processing.")

	_check_ready_collision(scene)
	await _check_initial_placement(scene)
	scene.queue_free()
	if _failures.is_empty():
		print("Tooltip position node probe passed.")
		quit()
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _on_opened_by(trigger: Control) -> void:
	_opened_by.append(trigger)


func _check_position(tooltip: GodecoUiTooltip, anchor: Control, message: String) -> void:
	_check(tooltip.global_position.is_equal_approx(tooltip.compute_position(anchor)), message)


func _check_initial_placement(scene: Control) -> void:
	var boundary := Control.new()
	boundary.size = Vector2(1000, 1000)
	scene.add_child(boundary)
	var parent := Control.new()
	parent.position = Vector2(100, 100)
	var trigger := Control.new()
	trigger.position = Vector2(100, 100)
	trigger.size = Vector2(40, 20)
	parent.add_child(trigger)
	var tooltip := GodecoUiTooltip.new()
	tooltip.side = GodecoUiFloating.SIDE.TOP
	tooltip.collision_boundary = boundary
	var content := Control.new()
	content.size = Vector2(30, 20)
	tooltip.add_child(content)
	trigger.add_child(tooltip)
	scene.add_child(parent)
	await process_frame
	trigger.mouse_entered.emit()
	_check(content.get_global_rect().position.is_equal_approx(Vector2(205, 176)),
		"Initial top-centered content should sit above and centered on the trigger.")
	parent.position += Vector2(50, 20)
	await process_frame
	await process_frame
	_check(content.get_global_rect().position.is_equal_approx(Vector2(255, 196)),
		"An open tooltip should follow its trigger's moving ancestor.")
	boundary.position = Vector2(260, 200)
	boundary.size = Vector2(100, 100)
	await process_frame
	await process_frame
	_check(content.get_global_rect().position.is_equal_approx(Vector2(268, 208)),
		"An open tooltip should follow a moving collision boundary.")
	tooltip.dismiss(0.0)
	_check(not tooltip.is_processing(), "A closed tooltip should stop tracking position.")
	parent.queue_free()
	boundary.position = Vector2.ZERO
	boundary.size = Vector2(1000, 1000)

	var positions: Array[Vector2] = [
		Vector2(200, 186), Vector2(205, 186), Vector2(210, 186),
		Vector2(200, 224), Vector2(205, 224), Vector2(210, 224),
		Vector2(166, 200), Vector2(166, 205), Vector2(166, 210),
		Vector2(244, 200), Vector2(244, 205), Vector2(244, 210),
	]
	var index: int = 0
	for side: GodecoUiFloating.SIDE in [
		GodecoUiFloating.SIDE.TOP, GodecoUiFloating.SIDE.BOTTOM,
		GodecoUiFloating.SIDE.LEFT, GodecoUiFloating.SIDE.RIGHT,
	]:
		for alignment: GodecoUiFloating.ALIGN in [
			GodecoUiFloating.ALIGN.START, GodecoUiFloating.ALIGN.CENTER, GodecoUiFloating.ALIGN.END,
		]:
			var other_trigger := Control.new()
			other_trigger.position = Vector2(200, 200)
			other_trigger.size = Vector2(40, 20)
			var other_tooltip := GodecoUiTooltip.new()
			other_tooltip.side = side
			other_tooltip.align = alignment
			other_tooltip.collision_boundary = boundary
			var other_content := Control.new()
			other_content.size = Vector2(30, 10)
			other_tooltip.add_child(other_content)
			other_trigger.add_child(other_tooltip)
			scene.add_child(other_trigger)
			await process_frame
			other_trigger.mouse_entered.emit()
			_check(other_content.get_global_rect().position.is_equal_approx(positions[index]),
				"Initial placement should respect side %s and alignment %s." % [side, alignment])
			index += 1
			other_trigger.queue_free()
	boundary.queue_free()


func _check_ready_collision(scene: Control) -> void:
	var boundary := Control.new()
	boundary.position = Vector2(100, 100)
	boundary.size = Vector2(200, 200)
	scene.add_child(boundary)
	var trigger := Control.new()
	trigger.size = Vector2(40, 20)
	scene.add_child(trigger)
	var tooltip := GodecoUiTooltip.new()
	tooltip.collision_boundary = boundary
	var content := Control.new()
	content.size = Vector2(60, 40)
	tooltip.add_child(content)
	trigger.add_child(tooltip)
	_check(content.get_global_rect().position.is_equal_approx(Vector2(108, 108)),
		"A tooltip must apply its collision boundary when ready, before it opens.")
	trigger.queue_free()
	boundary.queue_free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
