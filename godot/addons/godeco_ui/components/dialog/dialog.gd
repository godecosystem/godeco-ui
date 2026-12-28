@tool
class_name GodecoUiDialog
extends Control

## Independently positioned modal dialog. Add any Control children as content.
## Configure triggers explicitly, or open the dialog with [method popup].

signal opened_by(trigger: Control)
signal before_open()
signal opened()
signal before_close()
signal closed()
signal open_changed(value: bool)

const OverlayStack = preload("res://addons/godeco_ui/components/overlay_stack.gd")

@export_group("Triggers")
@export var trigger_node_paths: Array[NodePath] = []:
	set(value):
		trigger_node_paths = value
		if is_node_ready():
			_refresh_triggers()

@export_group("Behavior")
## Previews the dialog in the editor. Runtime instances start closed.
@export var open: bool = true:
	get:
		return _requested_open if Engine.is_editor_hint() else _opened
	set(value):
		_requested_open = value
		if is_node_ready():
			if value:
				popup()
			else:
				dismiss()

@export var disabled: bool = false:
	set(value):
		disabled = value
		if disabled and is_node_ready():
			dismiss()

@export var close_on_outside_click: bool = true
@export var trap_focus: bool = true
@export var close_on_escape: bool = true

var _opened: bool = false
var _requested_open: bool = true
var _triggers: Array[Control] = []
var _explicit_triggers: Array[Control] = []
var _active_trigger: Control
var _previous_focus: Control
var _generation: int = 0
var _before_open_emitting: bool = false
var _before_close_emitting: bool = false
var _forcing_close: bool = false


func _init() -> void:
	if not Engine.is_editor_hint():
		visible = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_triggers()
	var viewport: Viewport = get_viewport()
	if not viewport.gui_focus_changed.is_connected(_on_focus_changed):
		viewport.gui_focus_changed.connect(_on_focus_changed)
	if not visibility_changed.is_connected(_on_visibility_changed):
		visibility_changed.connect(_on_visibility_changed)
	set_process_input(false)
	if Engine.is_editor_hint():
		visible = _requested_open
	else:
		_requested_open = false
		hide()


func _exit_tree() -> void:
	_generation += 1
	OverlayStack.close_children(self, true)
	OverlayStack.remove(self)
	_opened = false
	_active_trigger = null
	_previous_focus = null
	set_process_input(false)
	var viewport: Viewport = get_viewport()
	if viewport != null and viewport.gui_focus_changed.is_connected(_on_focus_changed):
		viewport.gui_focus_changed.disconnect(_on_focus_changed)
	for trigger in _triggers:
		if is_instance_valid(trigger):
			_unbind_trigger(trigger)
	_triggers.clear()
	request_ready()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not _opened or OverlayStack.top_for_event(get_viewport(), event) != self:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if close_on_escape:
			dismiss()
		return
	if trap_focus and (event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev")):
		if _cycle_focus(-1 if event.is_action_pressed("ui_focus_prev") else 1):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if OverlayStack.contains_point(self, mouse_event.position):
			return
		get_viewport().set_input_as_handled()
		if close_on_outside_click and mouse_event.pressed and mouse_event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			dismiss()
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if not OverlayStack.contains_point(self, touch.position):
			get_viewport().set_input_as_handled()
			if close_on_outside_click and touch.pressed:
				dismiss()
	elif event is InputEventMouseMotion:
		if not OverlayStack.contains_point(self, (event as InputEventMouseMotion).position):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if not OverlayStack.contains_point(self, (event as InputEventScreenDrag).position):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var focused: Control = get_viewport().gui_get_focus_owner()
		if not is_instance_valid(focused) or (focused != self and not is_ancestor_of(focused)):
			get_viewport().set_input_as_handled()


## Opens the dialog without requiring a trigger.
func popup() -> void:
	if disabled or _before_open_emitting or _forcing_close:
		return
	_generation += 1
	_requested_open = true
	if not is_inside_tree() or _opened:
		return
	var generation: int = _generation
	_before_open_emitting = true
	before_open.emit()
	_before_open_emitting = false
	if generation != _generation or disabled or not is_inside_tree():
		return
	_opened = true
	if not Engine.is_editor_hint():
		_previous_focus = get_viewport().gui_get_focus_owner()
		var parent_trigger: Control = _active_trigger if is_instance_valid(_active_trigger) else _previous_focus
		OverlayStack.add(self, parent_trigger, true)
		set_process_input(true)
	if is_instance_valid(_active_trigger):
		opened_by.emit(_active_trigger)
	if not _opened:
		return
	open_changed.emit(true)
	if not _opened:
		return
	if opened.get_connections().is_empty():
		show()
	else:
		opened.emit()
	_focus_first()


## Closes this dialog and its nested dialogs and popovers.
func dismiss() -> void:
	if _before_close_emitting:
		return
	_generation += 1
	_requested_open = false
	if not _opened:
		_active_trigger = null
		if Engine.is_editor_hint():
			hide()
		return
	var generation: int = _generation
	_before_close_emitting = true
	before_close.emit()
	_before_close_emitting = false
	if generation != _generation or not _opened or not is_inside_tree():
		return
	if not OverlayStack.close_children(self, disabled):
		_requested_open = true
		return
	if generation != _generation or not _opened or not is_inside_tree():
		return
	_finish_close()


func _force_close() -> void:
	_forcing_close = true
	if not _before_close_emitting:
		_before_close_emitting = true
		before_close.emit()
		_before_close_emitting = false
	OverlayStack.close_children(self, true)
	_generation += 1
	_requested_open = false
	_finish_close()
	hide()
	_forcing_close = false


func _finish_close() -> void:
	OverlayStack.remove(self)
	_opened = false
	set_process_input(false)
	if closed.get_connections().is_empty():
		hide()
	open_changed.emit(false)
	if _opened:
		return
	_restore_focus()
	_active_trigger = null
	_previous_focus = null
	if not closed.get_connections().is_empty():
		closed.emit()


## Explicitly registered triggers are retained across dialog tree re-entry.
func register_trigger(trigger: Control) -> bool:
	if not is_instance_valid(trigger):
		push_warning("GodecoUiDialog: trigger is null or invalid.")
		return false
	if _explicit_triggers.has(trigger):
		return false
	_explicit_triggers.append(trigger)
	if is_node_ready():
		_refresh_triggers()
	return true


func unregister_trigger(trigger: Control) -> bool:
	if not _explicit_triggers.has(trigger):
		return false
	_explicit_triggers.erase(trigger)
	if is_node_ready():
		_refresh_triggers()
	return true


func _refresh_triggers() -> void:
	var next: Array[Control] = []
	for path in trigger_node_paths:
		var node: Node = get_node_or_null(path)
		if not node is Control:
			push_warning("GodecoUiDialog: trigger path '%s' does not resolve to a Control." % path)
		elif not next.has(node):
			next.append(node as Control)
	for trigger in _explicit_triggers.duplicate():
		if not is_instance_valid(trigger):
			_explicit_triggers.erase(trigger)
		elif not next.has(trigger):
			next.append(trigger)
	for trigger in _triggers:
		if is_instance_valid(trigger) and not next.has(trigger):
			_unbind_trigger(trigger)
	for trigger in next:
		if not _triggers.has(trigger):
			_bind_trigger(trigger)
	_triggers = next


func _bind_trigger(trigger: Control) -> void:
	if trigger is BaseButton:
		(trigger as BaseButton).pressed.connect(_on_trigger_activated.bind(trigger))
	else:
		trigger.gui_input.connect(_on_trigger_input.bind(trigger))


func _unbind_trigger(trigger: Control) -> void:
	if not is_instance_valid(trigger):
		return
	if trigger is BaseButton:
		if (trigger as BaseButton).pressed.is_connected(_on_trigger_activated):
			(trigger as BaseButton).pressed.disconnect(_on_trigger_activated)
	elif trigger.gui_input.is_connected(_on_trigger_input):
		trigger.gui_input.disconnect(_on_trigger_input)


func _on_trigger_input(event: InputEvent, trigger: Control) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_on_trigger_activated(trigger)
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		_on_trigger_activated(trigger)


func _on_trigger_activated(trigger: Control) -> void:
	if Engine.is_editor_hint() or disabled or _opened or _before_open_emitting or not is_instance_valid(trigger) or not trigger.is_visible_in_tree():
		return
	if trigger is BaseButton and (trigger as BaseButton).disabled:
		return
	_active_trigger = trigger
	popup()


func _focusable_controls() -> Array[Control]:
	var controls: Array[Control] = []
	_collect_focusable(self, controls)
	return controls


func _collect_focusable(node: Node, controls: Array[Control]) -> void:
	if node is Control:
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			return
		if control.focus_mode != Control.FOCUS_NONE and not (control is BaseButton and (control as BaseButton).disabled):
			controls.append(control)
	for child in node.get_children():
		_collect_focusable(child, controls)


func _focus_first(allow_child_overlay: bool = false) -> void:
	if Engine.is_editor_hint() or not _opened or not is_visible_in_tree() or (not allow_child_overlay and OverlayStack.top(get_viewport()) != self):
		return
	var controls: Array[Control] = _focusable_controls()
	if not controls.is_empty():
		controls[0].grab_focus()
	elif trap_focus:
		var focused: Control = get_viewport().gui_get_focus_owner()
		if is_instance_valid(focused):
			focused.release_focus()


func _cycle_focus(direction: int) -> bool:
	var controls: Array[Control] = _focusable_controls()
	if controls.is_empty():
		return false
	var index: int = controls.find(get_viewport().gui_get_focus_owner())
	if index < 0:
		index = 0 if direction > 0 else controls.size() - 1
	else:
		index = posmod(index + direction, controls.size())
	controls[index].grab_focus()
	return true


func _on_focus_changed(control: Control) -> void:
	if not _opened or not trap_focus or Engine.is_editor_hint():
		return
	var top: Control = OverlayStack.top(get_viewport())
	if top != self and (not is_instance_valid(top) or not OverlayStack.is_child_of(top, self)):
		return
	if is_instance_valid(control) and (control == self or is_ancestor_of(control) or control == top or top.is_ancestor_of(control)):
		return
	call_deferred("_enforce_focus")


func _enforce_focus() -> void:
	if not _opened or not trap_focus or not is_inside_tree():
		return
	var top: Control = OverlayStack.top(get_viewport())
	if top != self and (not is_instance_valid(top) or not OverlayStack.is_child_of(top, self)):
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and (focused == self or is_ancestor_of(focused) or focused == top or top.is_ancestor_of(focused)):
		return
	_focus_first(true)


func _on_visibility_changed() -> void:
	if _opened and is_visible_in_tree():
		_focus_first()


func _restore_focus() -> void:
	if Engine.is_editor_hint():
		return
	var target: Control = _active_trigger if is_instance_valid(_active_trigger) else _previous_focus
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.is_visible_in_tree():
		return
	if target.focus_mode == Control.FOCUS_NONE or (target is BaseButton and (target as BaseButton).disabled):
		return
	target.grab_focus()
