extends SceneTree

const TOOLTIP_SCENE: PackedScene = preload("res://addons/godeco_ui/components/tooltip/tooltip.tscn")

var _failures: PackedStringArray = []
var _closed_count: int = 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var trigger := Control.new()
	trigger.size = Vector2(40, 20)
	var tooltip := _make_preview_tooltip()
	trigger.add_child(tooltip)
	root.add_child(trigger)
	tooltip.disabled = true
	_check(not tooltip.visible, "Disabling at parent ready must leave the tooltip hidden.")
	await process_frame
	_check(not tooltip.visible, "Deferred startup must not show a disabled tooltip.")
	_check(not tooltip.open, "A disabled tooltip must not retain an open request.")
	trigger.mouse_entered.emit()
	_check(not tooltip.visible, "A disabled tooltip must not open on hover.")

	tooltip.disabled = false
	trigger.mouse_entered.emit()
	_check(tooltip.visible, "Re-enabling should allow the tooltip to open on hover.")
	tooltip.closed.connect(_on_closed)
	tooltip.disabled = true
	_check(_closed_count == 1, "Disabling an open tooltip must emit closed once.")
	_check(tooltip.visible, "A closed signal handler must retain control of the closing animation.")

	var preview_tooltip := _make_preview_tooltip()
	trigger.add_child(preview_tooltip)
	await process_frame
	_check(not preview_tooltip.visible, "Editor preview settings must not open a tooltip at runtime.")
	_check(not preview_tooltip.open, "Editor preview open state must reset at runtime.")

	var pre_disabled := _make_preview_tooltip()
	pre_disabled.disabled = true
	trigger.add_child(pre_disabled)
	await process_frame
	_check(not pre_disabled.visible, "A tooltip disabled before ready must start hidden.")
	pre_disabled.disabled = false
	pre_disabled.popup(0.0)
	_check(pre_disabled.visible, "A tooltip can be opened programmatically after ready.")

	await _check_registration_lifecycle()
	trigger.queue_free()
	if _failures.is_empty():
		print("Tooltip startup visibility probe passed.")
		quit()
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _make_preview_tooltip() -> GodecoUiTooltip:
	var tooltip: GodecoUiTooltip = TOOLTIP_SCENE.instantiate()
	tooltip.add_child(Control.new())
	tooltip.visible = true
	tooltip.open = true
	tooltip.current_trigger_index = 0
	return tooltip


func _on_closed() -> void:
	_closed_count += 1


func _check_registration_lifecycle() -> void:
	var parent := Control.new()
	var trigger := Control.new()
	parent.add_child(trigger)
	var extra := Control.new()
	parent.add_child(extra)
	var container := Control.new()
	var contained_trigger := Control.new()
	container.add_child(contained_trigger)
	parent.add_child(container)
	var tooltip := GodecoUiTooltip.new()
	tooltip.add_child(Control.new())
	trigger.add_child(tooltip)
	root.add_child(parent)
	tooltip.register_trigger(extra)
	tooltip.register_trigger_container(container)
	await process_frame
	extra.mouse_entered.emit()
	_check(tooltip.open and tooltip.current_trigger_index == 1, "The registered trigger should be active.")
	tooltip.trigger_node_paths = [NodePath("..")]
	_check(tooltip.open, "Refreshing unchanged paths must not close an open tooltip.")
	tooltip.trigger_node_paths = []
	_check(tooltip.open and tooltip.current_trigger_index == 0, "Removing an earlier trigger must update the active index.")
	tooltip.trigger_node_paths = [NodePath("..")]
	trigger.remove_child(tooltip)
	trigger.add_child(tooltip)
	await process_frame
	_check(not tooltip.open, "A re-entered tooltip must start closed.")
	extra.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == extra, "Explicit triggers must survive re-entry.")
	tooltip.dismiss(0.0)
	contained_trigger.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == contained_trigger, "Explicit trigger containers must survive re-entry.")
	tooltip.dismiss(0.0)
	trigger.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == trigger, "Path triggers must survive re-entry.")
	tooltip.trigger_node_paths = [NodePath("..")]
	_check(tooltip.open, "Refreshing the active trigger path must not close the tooltip.")
	tooltip.trigger_container_paths = [tooltip.get_path_to(container)]
	contained_trigger.mouse_entered.emit()
	tooltip.trigger_container_paths = [tooltip.get_path_to(container)]
	_check(tooltip.open and tooltip.get_active_trigger() == contained_trigger, "Refreshing an active trigger container must not close the tooltip.")
	_check(tooltip.unregister_trigger_container(container), "Explicit container registration should be removable.")
	_check(tooltip.open, "Removing an overlapping explicit source must preserve the path source.")
	_check(tooltip.register_trigger_container(container), "The container should be explicitly registerable again.")
	root.remove_child(parent)
	root.add_child(parent)
	await process_frame
	extra.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == extra, "Explicit triggers must survive ancestor re-entry.")
	tooltip.dismiss(0.0)
	contained_trigger.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == contained_trigger, "Explicit containers must survive ancestor re-entry.")
	tooltip.dismiss(0.0)
	parent.remove_child(extra)
	parent.add_child(extra)
	extra.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == extra, "An explicit trigger must work after its own re-entry.")
	tooltip.dismiss(0.0)
	parent.remove_child(container)
	parent.add_child(container)
	contained_trigger.mouse_entered.emit()
	_check(tooltip.open and tooltip.get_active_trigger() == contained_trigger, "An explicit container must work after its own re-entry.")
	parent.queue_free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
