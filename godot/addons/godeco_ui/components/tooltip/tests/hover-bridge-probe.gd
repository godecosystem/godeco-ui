extends SceneTree

var _failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var scene := Control.new()
	root.add_child(scene)
	var first := Control.new()
	first.position = Vector2(200, 100)
	first.size = Vector2(40, 40)
	scene.add_child(first)
	var second := Control.new()
	second.size = Vector2(20, 20)
	scene.add_child(second)

	var owner := _make_tooltip(first)
	var other := _make_tooltip(second)
	await process_frame
	owner._activate_hovered_trigger(first)

	var trigger_rect := Rect2(100, 100, 20, 20)
	var content_rect := Rect2(200, 200, 20, 20)
	for direction: GodecoUiFloating.SIDE in [
		GodecoUiFloating.SIDE.TOP, GodecoUiFloating.SIDE.BOTTOM,
		GodecoUiFloating.SIDE.LEFT, GodecoUiFloating.SIDE.RIGHT,
	]:
		owner.side = direction
		_check(owner._is_mouse_in_hover_bridge(Vector2(160, 150), trigger_rect, content_rect),
			"Bridge should include diagonal paths for every side.")
	_check(not owner._is_mouse_in_hover_bridge(Vector2(100, 200), trigger_rect, content_rect),
		"Bridge should not include points outside the convex hull.")

	owner.side = GodecoUiFloating.SIDE.BOTTOM
	owner.side_offset = 100.0
	var first_rect := first.get_global_rect()
	var tooltip_rect := owner._primary_child.get_global_rect()
	var bridge_point := (first_rect.get_center() + tooltip_rect.get_center()) / 2.0
	second.global_position = bridge_point - second.size / 2.0
	_check(owner._is_point_in_bridge_only(bridge_point), "Test trigger should lie in the bridge.")
	_check(is_equal_approx(owner.hover_bridge_handoff_delay, 0.05), "Default handoff delay should be 50 ms.")
	_check(_property_shown(owner, "hover_bridge_handoff_delay"), "Handoff delay should be shown when the bridge is enabled.")
	owner.hover_bridge = false
	_check(not _property_shown(owner, "hover_bridge_handoff_delay"), "Handoff delay should be hidden when the bridge is disabled.")
	_check(not other._try_defer_trigger_hover(second, bridge_point), "A disabled bridge should not defer another trigger.")
	owner.hover_bridge = true

	_check(other._try_defer_trigger_hover(second, bridge_point), "Another tooltip must defer its trigger.")
	other._update_bridge_handoff(0.049, bridge_point)
	_check(owner.open and not other.open, "Neither tooltip should switch before the delay.")
	other._update_bridge_handoff(0.001, bridge_point + Vector2(1, 0))
	other._update_bridge_handoff(0.049, bridge_point + Vector2(1, 0))
	_check(owner.open and not other.open, "Movement must reset the handoff timer.")
	other._update_bridge_handoff(0.002, bridge_point + Vector2(1, 0))
	_check(not owner.open and other.open, "A stationary cursor should hand off to another tooltip.")
	_check(other.get_active_trigger() == second, "Handoff should activate the hovered trigger.")

	other.dismiss(0.0)
	owner._activate_hovered_trigger(first)
	owner.register_trigger(second)
	_check(owner._try_defer_trigger_hover(second, bridge_point), "A shared tooltip must defer another trigger.")
	owner._update_bridge_handoff(0.051, bridge_point)
	_check(owner.open and owner.get_active_trigger() == second, "Shared tooltip should switch after the delay.")

	owner._activate_hovered_trigger(first)
	_check(other._try_defer_trigger_hover(second, bridge_point), "Handoff should start again.")
	other._update_bridge_handoff(0.1, tooltip_rect.get_center())
	_check(owner.open and not other.open and other._bridge_handoff_trigger == null,
		"Entering the original content should cancel the handoff.")

	_check(other._try_defer_trigger_hover(second, bridge_point), "Handoff should restart after entering content.")
	owner.hover_bridge = false
	other._update_bridge_handoff(0.01, bridge_point)
	_check(not owner.open and other.open, "Disabling the bridge should release the hovered trigger.")
	other.dismiss(0.0)
	owner.hover_bridge = true
	owner._activate_hovered_trigger(first)

	_check(other._try_defer_trigger_hover(second, bridge_point), "Handoff should restart after cancellation.")
	owner.dismiss(0.0)
	other._update_bridge_handoff(0.1, bridge_point)
	_check(other.open and other._bridge_handoff_trigger == null,
		"Closing the bridge owner should release the hovered trigger.")

	scene.queue_free()
	if _failures.is_empty():
		print("Tooltip hover bridge probe passed.")
		quit()
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _make_tooltip(trigger: Control) -> GodecoUiTooltip:
	var tooltip := GodecoUiTooltip.new()
	var content := Control.new()
	content.custom_minimum_size = Vector2(80, 40)
	content.size = Vector2(80, 40)
	tooltip.add_child(content)
	trigger.add_child(tooltip)
	return tooltip


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _property_shown(object: Object, property_name: String) -> bool:
	for property: Dictionary in object.get_property_list():
		if property.name == property_name:
			return bool(property.usage & PROPERTY_USAGE_EDITOR)
	return false
