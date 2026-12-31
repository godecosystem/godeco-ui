extends SceneTree

var _failures: PackedStringArray = []
var _outside_presses: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(640, 480)
	await process_frame
	await _check_modal_and_nested_dialogs()
	await _check_popover_in_dialog()
	await _check_dialog_in_popover()
	await _check_empty_popover_in_dialog()
	await _check_detached_child_cleanup()
	await _check_signals_and_reentry()
	await _check_scene_triggers_and_stacking()
	await _check_nested_control_positioning()
	await _check_viewports()
	await _check_basic_example()
	await _check_nested_example()
	await _check_overlay_example()
	if _failures.is_empty():
		print("Dialog probe passed.")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _scene() -> Control:
	var scene := Control.new()
	scene.size = Vector2(640, 480)
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scene)
	return scene


func _button(parent: Node, pos: Vector2) -> Button:
	var button := Button.new()
	button.position = pos
	button.size = Vector2(100, 30)
	button.text = "Button"
	parent.add_child(button)
	return button


func _dialog(parent: Node, pos: Vector2, dimensions: Vector2) -> GodecoUiDialog:
	var dialog := GodecoUiDialog.new()
	dialog.position = pos
	dialog.size = dimensions
	parent.add_child(dialog)
	return dialog


func _check_modal_and_nested_dialogs() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	var outside := _button(scene, Vector2(500, 20))
	outside.pressed.connect(_on_outside_pressed)
	var outer := _dialog(scene, Vector2(160, 100), Vector2(300, 240))
	var first := _button(outer, Vector2(20, 20))
	var quit_button := _button(outer, Vector2(20, 70))
	var inner := _dialog(outer, Vector2(80, 50), Vector2(160, 120))
	var confirm := _button(inner, Vector2(20, 20))
	outer.register_trigger(trigger)
	inner.register_trigger(quit_button)
	await process_frame
	_check(not outer.open and not inner.open, "Dialogs must start closed at runtime.")
	trigger.grab_focus()
	_click(trigger)
	_check(outer.open and outer.visible, "The configured trigger must open the dialog.")
	_check(outer.position.is_equal_approx(Vector2(160, 100)), "Opening must preserve the dialog position.")
	_check(root.gui_get_focus_owner() == first, "Opening must focus the first dialog control.")
	_action("ui_focus_prev")
	_check(root.gui_get_focus_owner() == quit_button, "Shift-Tab must wrap within the dialog.")
	outside.grab_focus()
	await process_frame
	await process_frame
	_check(root.gui_get_focus_owner() == first, "The dialog must trap focus.")
	_click(quit_button)
	_check(outer.open and inner.open, "A trigger inside the parent must open a nested dialog.")
	_check(root.gui_get_focus_owner() == confirm, "The nested dialog must receive focus.")
	_outside_presses = 0
	_click(outside)
	_check(outer.open and not inner.open, "An outside click must close only the top dialog.")
	_check(_outside_presses == 0, "A modal outside click must not reach underlying controls.")
	_check(root.gui_get_focus_owner() == quit_button, "Closing a child must restore focus to its trigger.")
	_click(quit_button)
	_action("ui_cancel")
	_check(outer.open and not inner.open, "Escape must close only the top dialog.")
	_click(quit_button)
	outer.dismiss()
	_check(not outer.open and not inner.open, "Closing a parent must close its child dialog.")
	_check(root.gui_get_focus_owner() == trigger, "Closing the parent must restore its trigger focus.")
	_click(trigger)
	outer.close_on_outside_click = false
	_outside_presses = 0
	_click(outside)
	_check(outer.open and _outside_presses == 0, "Disabled outside dismissal must still block outside clicks.")
	_click(trigger)
	_check(outer.open, "The outside trigger must remain blocked while the dialog is modal.")
	outer.close_on_escape = false
	_action("ui_cancel")
	_check(outer.open, "Escape must not dismiss when disabled.")
	outer.close_on_escape = true
	_action("ui_cancel")
	_check(not outer.open, "Escape must dismiss when enabled.")
	scene.queue_free()
	await process_frame


func _check_popover_in_dialog() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	var outside := _button(scene, Vector2(500, 20))
	outside.pressed.connect(_on_outside_pressed)
	var dialog := _dialog(scene, Vector2(150, 100), Vector2(280, 220))
	var popover_trigger := _button(dialog, Vector2(20, 20))
	var popover := GodecoUiPopover.new()
	var content := Control.new()
	content.size = Vector2(130, 80)
	var action := _button(content, Vector2(10, 10))
	var presses: Array[int] = [0]
	action.pressed.connect(func() -> void: presses[0] += 1)
	popover.add_child(content)
	popover_trigger.add_child(popover)
	dialog.register_trigger(trigger)
	await process_frame
	_click(trigger)
	_click(popover_trigger)
	await process_frame
	_check(dialog.open and popover.open, "A dialog must allow a nested popover.")
	_check(root.gui_get_focus_owner() == action, "A nested popover must receive focus without a competing dialog trap.")
	_click(action)
	_check(presses[0] == 1, "Nested popover content must receive clicks above its dialog.")
	popover.close_on_escape = false
	_action("ui_cancel")
	_check(dialog.open and popover.open, "Disabled popover Escape dismissal must not dismiss its parent dialog.")
	popover.close_on_escape = true
	_outside_presses = 0
	_click(outside)
	_check(dialog.open and not popover.open, "An outside click must dismiss the popover, not its parent dialog.")
	_check(_outside_presses == 0, "An outside click must remain blocked while a modal contains a popover.")
	_click(popover_trigger)
	_action("ui_cancel")
	_check(dialog.open and not popover.open, "Escape must dismiss the popover before its parent dialog.")
	_click(popover_trigger)
	dialog.dismiss()
	_check(not dialog.open and not popover.open, "Closing a dialog must close its nested popovers.")
	scene.queue_free()
	await process_frame


func _check_dialog_in_popover() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(30, 30))
	var popover := GodecoUiPopover.new()
	var content := Control.new()
	content.size = Vector2(220, 140)
	var dialog_trigger := _button(content, Vector2(20, 20))
	popover.add_child(content)
	trigger.add_child(popover)
	var dialog := _dialog(content, Vector2(50, 50), Vector2(130, 80))
	_button(dialog, Vector2(10, 10))
	dialog.register_trigger(dialog_trigger)
	await process_frame
	_click(trigger)
	_click(dialog_trigger)
	_check(popover.open and dialog.open, "A popover must be able to open a nested dialog.")
	_action("ui_cancel")
	_check(popover.open and not dialog.open, "Escape must close a nested dialog before its popover.")
	_click(dialog_trigger)
	popover.dismiss()
	_check(not popover.open and not dialog.open, "Closing a popover must close its nested dialog.")
	scene.queue_free()
	await process_frame


func _check_empty_popover_in_dialog() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	var outside := _button(scene, Vector2(500, 20))
	var dialog := _dialog(scene, Vector2(150, 100), Vector2(280, 220))
	var popover_trigger := _button(dialog, Vector2(20, 20))
	var popover := GodecoUiPopover.new()
	var content := Control.new()
	content.size = Vector2(100, 60)
	popover.add_child(content)
	popover_trigger.add_child(popover)
	dialog.register_trigger(trigger)
	await process_frame
	_click(trigger)
	_click(popover_trigger)
	outside.grab_focus()
	await process_frame
	await process_frame
	_check(dialog.open and popover.open and root.gui_get_focus_owner() == popover_trigger,
		"A modal must keep focus inside when its nested popover has no focusable content.")
	_action("ui_focus_next")
	_check(root.gui_get_focus_owner() == popover_trigger, "Tab must not escape through an empty nested popover.")
	scene.queue_free()
	await process_frame


func _check_detached_child_cleanup() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	var outer := _dialog(scene, Vector2(150, 100), Vector2(250, 200))
	var nested_trigger := _button(outer, Vector2(20, 20))
	var inner := _dialog(scene, Vector2(230, 150), Vector2(140, 100))
	_button(inner, Vector2(10, 10))
	outer.register_trigger(trigger)
	inner.register_trigger(nested_trigger)
	await process_frame
	_click(trigger)
	_click(nested_trigger)
	inner.before_close.connect(_keep_open.bind(inner), CONNECT_ONE_SHOT)
	outer.dismiss()
	_check(outer.open and inner.open, "A child that cancels dismissal must keep its parent open.")
	inner.before_close.connect(_keep_open.bind(inner), CONNECT_ONE_SHOT)
	outer.disabled = true
	_check(not outer.open and not inner.open, "Disabling a parent must forcibly close a child that cancels dismissal.")
	outer.disabled = false
	_click(trigger)
	_click(nested_trigger)
	inner.before_close.connect(_keep_open.bind(inner), CONNECT_ONE_SHOT)
	scene.remove_child(outer)
	_check(not inner.open and not inner.visible, "Removing a parent must forcibly close a detached child.")
	outer.queue_free()
	scene.queue_free()
	await process_frame


func _check_signals_and_reentry() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	var dialog := _dialog(scene, Vector2(160, 100), Vector2(200, 120))
	dialog.register_trigger(trigger)
	var opened_by_count: Array[int] = [0]
	dialog.opened_by.connect(func(_control: Control) -> void: opened_by_count[0] += 1)
	dialog.before_open.connect(_cancel_open.bind(dialog), CONNECT_ONE_SHOT)
	trigger.pressed.emit()
	_check(not dialog.open, "A before_open callback must be able to cancel opening.")
	dialog.popup()
	_check(dialog.open and opened_by_count[0] == 0, "A canceled trigger must not be reported when opening programmatically.")
	dialog.dismiss()
	trigger.pressed.emit()
	_check(dialog.open, "A dialog without focusable content must still open.")
	_check(root.gui_get_focus_owner() == null, "A modal with no focusable content must release outside focus.")
	dialog.before_close.connect(_keep_open.bind(dialog), CONNECT_ONE_SHOT)
	dialog.dismiss()
	_check(dialog.open, "A before_close callback must be able to cancel dismissal.")
	dialog.before_close.connect(_keep_open.bind(dialog), CONNECT_ONE_SHOT)
	dialog.disabled = true
	_check(not dialog.open, "Disabling must close the dialog even if a callback tries to reopen it.")
	dialog.disabled = false
	scene.remove_child(dialog)
	scene.add_child(dialog)
	await process_frame
	trigger.pressed.emit()
	_check(dialog.open, "Explicit trigger registration must survive dialog re-entry.")
	dialog.dismiss()
	_check(dialog.unregister_trigger(trigger), "An explicitly registered trigger must unregister.")
	trigger.pressed.emit()
	_check(not dialog.open, "An unregistered trigger must not open the dialog.")
	dialog.popup()
	_check(dialog.open, "A dialog must open without a trigger.")
	scene.queue_free()
	await process_frame


func _check_scene_triggers_and_stacking() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	trigger.name = "Trigger"
	var dialog := GodecoUiDialog.new()
	dialog.name = "Dialog"
	dialog.position = Vector2(160, 100)
	dialog.size = Vector2(200, 120)
	dialog.trigger_node_paths = [NodePath("../Trigger")]
	var button := _button(dialog, Vector2(20, 20))
	var presses: Array[int] = [0]
	button.pressed.connect(func() -> void: presses[0] += 1)
	scene.add_child(dialog)
	await process_frame
	_click(trigger)
	_check(dialog.open, "A NodePath trigger must open the dialog.")
	_click(button)
	_check(presses[0] == 1, "Dialog content must receive clicks.")
	scene.queue_free()
	await process_frame


func _check_nested_control_positioning() -> void:
	var scene := _scene()
	var trigger := _button(scene, Vector2(20, 20))
	var outer := _dialog(scene, Vector2(140, 90), Vector2(280, 220))
	var nested_trigger := _button(outer, Vector2(20, 20))
	var inner := _dialog(outer, Vector2(40, 40), Vector2(180, 120))
	var inner_action := _button(inner, Vector2(20, 20))
	var presses: Array[int] = [0]
	inner_action.pressed.connect(func() -> void: presses[0] += 1)
	outer.register_trigger(trigger)
	inner.register_trigger(nested_trigger)
	await process_frame
	_click(trigger)
	_click(nested_trigger)
	_click(inner_action)
	_check(inner.open and presses[0] == 1,
		"A nested dialog must receive input above its parent.")
	_check(inner.global_position.is_equal_approx(Vector2(180, 130)),
		"A nested dialog must preserve normal Control positioning relative to its parent.")
	scene.queue_free()
	await process_frame


func _check_viewports() -> void:
	var first_viewport := SubViewport.new()
	first_viewport.size = Vector2i(320, 240)
	var second_viewport := SubViewport.new()
	second_viewport.size = Vector2i(320, 240)
	root.add_child(first_viewport)
	root.add_child(second_viewport)
	var first := _dialog(first_viewport, Vector2(40, 40), Vector2(100, 100))
	var second := _dialog(second_viewport, Vector2(40, 40), Vector2(100, 100))
	first.popup()
	second.popup()
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	first_viewport.push_input(escape, true)
	_check(not first.open and second.open, "Dialogs in different viewports must handle input independently.")
	first_viewport.queue_free()
	second_viewport.queue_free()
	await process_frame


func _check_basic_example() -> void:
	var packed: PackedScene = load("res://addons/godeco_ui/components/dialog/examples/basic/dialog_basic_example.tscn")
	var scene: Control = packed.instantiate() as Control
	root.add_child(scene)
	await process_frame
	await process_frame
	var dialog: GodecoUiDialog = scene.get_node("Dialog") as GodecoUiDialog
	_check(not scene.has_node("Dialog/Confirmation"), "The basic example must have only one dialog.")
	_click(scene.get_node("OpenButton") as Control)
	_check(dialog.open, "The basic example's open button must open its dialog.")
	await process_frame
	await process_frame
	_click(scene.get_node("Dialog/PanelContainer/VBoxContainer/Resume") as Control)
	_check(not dialog.open, "The basic example's resume button must close its dialog.")
	scene.queue_free()
	await process_frame


func _check_nested_example() -> void:
	var packed: PackedScene = load("res://addons/godeco_ui/components/dialog/examples/nested/dialog_nested_example.tscn")
	var scene: Control = packed.instantiate() as Control
	root.add_child(scene)
	await process_frame
	await process_frame
	var dialog: GodecoUiDialog = scene.get_node("Dialog") as GodecoUiDialog
	var confirmation: GodecoUiDialog = scene.get_node("Dialog/Confirmation") as GodecoUiDialog
	_click(scene.get_node("OpenButton") as Control)
	_check(dialog.open, "The nested example's open button must open its dialog.")
	await process_frame
	await process_frame
	_click(scene.get_node("Dialog/PanelContainer/VBoxContainer/Quit") as Control)
	_check(confirmation.open, "The nested example's quit button must open the confirmation.")
	await process_frame
	await process_frame
	_click_at(Vector2(10, 10))
	_check(dialog.open and confirmation.open, "Clicking outside must not close the nested example when dismissal is disabled.")
	_action("ui_cancel")
	_check(dialog.open and confirmation.open, "Escape must not close the nested example when dismissal is disabled.")
	_click(scene.get_node("Dialog/Confirmation/PanelContainer/VBoxContainer/Cancel") as Control)
	_check(dialog.open and not confirmation.open, "The nested example's cancel button must close only the confirmation.")
	await process_frame
	_click_at(Vector2(10, 10))
	_check(dialog.open, "Clicking outside must not close the parent dialog when dismissal is disabled.")
	_click(scene.get_node("Dialog/PanelContainer/VBoxContainer/Resume") as Control)
	_check(not dialog.open, "The nested example's resume button must close the parent dialog.")
	scene.queue_free()
	await process_frame


func _check_overlay_example() -> void:
	var packed: PackedScene = load("res://addons/godeco_ui/components/dialog/examples/overlay/dialog_overlay_example.tscn")
	var scene: Control = packed.instantiate() as Control
	root.add_child(scene)
	await process_frame
	await process_frame
	var dialog: GodecoUiDialog = scene.get_node("Dialog") as GodecoUiDialog
	var backdrop: ColorRect = scene.get_node("Backdrop") as ColorRect
	var trigger: Control = scene.get_node("OpenButton") as Control
	_check(not dialog.open and not backdrop.visible, "The overlay example must start closed without a backdrop.")
	_check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The backdrop must not intercept mouse input.")
	_check(backdrop.get_global_rect().is_equal_approx(Rect2(Vector2.ZERO, Vector2(root.size))),
		"The backdrop must cover the viewport.")
	dialog.before_open.connect(_cancel_open.bind(dialog), CONNECT_ONE_SHOT)
	_click(trigger)
	_check(not dialog.open and not backdrop.visible, "A canceled opening must not show the backdrop.")
	_click(trigger)
	_check(dialog.open and backdrop.visible, "Opening the overlay example must show its backdrop.")
	_click_at(Vector2(10, 10))
	_check(not dialog.open and not backdrop.visible, "Clicking outside must close the dialog and hide its backdrop.")
	_click(trigger)
	await process_frame
	await process_frame
	_click(scene.get_node("Dialog/PanelContainer/VBoxContainer/Close") as Control)
	_check(not dialog.open and not backdrop.visible, "The close button must hide the dialog and backdrop.")
	_click(trigger)
	scene.remove_child(dialog)
	_check(not backdrop.visible, "Removing an open dialog must hide its backdrop.")
	dialog.queue_free()
	scene.queue_free()
	await process_frame


func _click(control: Control) -> void:
	_click_at(control.get_global_rect().get_center())


func _click_at(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)


func _action(action_name: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	root.push_input(event, true)


func _on_outside_pressed() -> void:
	_outside_presses += 1


func _cancel_open(dialog: GodecoUiDialog) -> void:
	dialog.dismiss()


func _keep_open(dialog: GodecoUiDialog) -> void:
	dialog.popup()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
