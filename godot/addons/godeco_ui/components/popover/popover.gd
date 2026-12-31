@tool
class_name GodecoUiPopover
extends GodecoUiFloating

## Headless click-triggered floating content. Add one Control child for content.
## Triggers default to the parent; [member position_node] can override the anchor.

signal opened_by(trigger: Control)
signal before_open()
signal opened()
signal before_close()
signal closed()
signal open_changed(value: bool)
signal active_trigger_changed(previous: Control, current: Control)

const PATH_SOURCE: StringName = &"paths"
const OverlayStack = preload("res://addons/godeco_ui/components/overlay_stack.gd")

@export_group("Triggers")
@export var trigger_node_paths: Array[NodePath] = [NodePath("..")]:
	set(value):
		trigger_node_paths = value
		if is_node_ready():
			_refresh_paths()

@export var trigger_container_paths: Array[NodePath] = []:
	set(value):
		trigger_container_paths = value
		if is_node_ready():
			_refresh_containers()

@export var current_trigger_index: int = -1:
	get:
		return _requested_trigger_index
	set(value):
		_requested_trigger_index = maxi(-1, value)
		if is_node_ready():
			_apply_trigger_index()

## Optional position anchor; triggers continue to control the open state.
@export var position_node: Control = null:
	set(value):
		_disconnect_position_node()
		position_node = value
		if is_node_ready():
			_connect_position_node()
			_reposition()

@export_group("Behavior")
## In the editor this previews the popover; runtime instances start closed.
@export var open: bool = false:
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
@export var cycle_open_trigger: bool = true
@export var close_on_escape: bool = true

static var _open_popovers: Array[GodecoUiPopover] = []
static var _outside_event: InputEvent
static var _outside_event_frame: int = -1
static var _outside_event_viewport: int = 0

var _opened: bool = false
var _requested_open: bool = false
var _requested_trigger_index: int = -1
var _triggers: Array[Control] = []
var _trigger_sources: Dictionary[Control, Array] = {}
var _container_sources: Dictionary[Control, Array] = {}
var _path_triggers: Array[Control] = []
var _explicit_triggers: Array[Control] = []
var _explicit_containers: Array[Control] = []
var _pressed_trigger: BaseButton
var _parent_popover: GodecoUiPopover
var _transition_generation: int = 0
var _before_open_emitting: bool = false
var _before_close_emitting: bool = false
var _closing_for_parent_exit: bool = false


func _init() -> void:
	if not Engine.is_editor_hint():
		visible = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		_requested_open = false
		hide()
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_PASS
	_connect_position_node()
	_refresh_paths()
	_refresh_containers()
	for container in _explicit_containers.duplicate():
		if is_instance_valid(container):
			_add_container_source(container, self)
		else:
			_explicit_containers.erase(container)
	for trigger in _explicit_triggers.duplicate():
		if is_instance_valid(trigger):
			_add_trigger_source(trigger, self)
		else:
			_explicit_triggers.erase(trigger)
	_apply_trigger_index()
	if not visibility_changed.is_connected(_on_visibility_changed):
		visibility_changed.connect(_on_visibility_changed)
	var viewport: Viewport = get_viewport()
	if not viewport.gui_focus_changed.is_connected(_on_focus_changed):
		viewport.gui_focus_changed.connect(_on_focus_changed)
	set_process(Engine.is_editor_hint())
	set_process_input(false)
	if Engine.is_editor_hint() and _requested_open:
		call_deferred("popup")


func _exit_tree() -> void:
	var preview_index: int = _requested_trigger_index
	_transition_generation += 1
	_close_nested(true)
	OverlayStack.remove(self)
	_open_popovers.erase(self)
	_opened = false
	_pressed_trigger = null
	_parent_popover = null
	set_process_input(false)
	hide()
	_disconnect_position_node()
	var viewport: Viewport = get_viewport()
	if viewport != null and viewport.gui_focus_changed.is_connected(_on_focus_changed):
		viewport.gui_focus_changed.disconnect(_on_focus_changed)
	for container in _container_sources.keys():
		_untrack_container(container)
	for trigger in _triggers.duplicate():
		_unbind_trigger(trigger)
	_triggers.clear()
	_trigger_sources.clear()
	_container_sources.clear()
	_path_triggers.clear()
	request_ready()
	super._exit_tree()
	if Engine.is_editor_hint():
		_requested_trigger_index = preview_index


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not _opened or OverlayStack.top_for_event(get_viewport(), event) != self:
		return
	if event.is_action_pressed("ui_cancel"):
		if close_on_escape:
			dismiss()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(OverlayStack.modal(get_viewport())):
			get_viewport().set_input_as_handled()
		return
	if trap_focus and (event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev")):
		if _cycle_focus(-1 if event.is_action_pressed("ui_focus_prev") else 1) or is_instance_valid(OverlayStack.modal(get_viewport())):
			get_viewport().set_input_as_handled()
		return
	var modal: Control = OverlayStack.modal(get_viewport())
	if is_instance_valid(modal) and (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		var focused: Control = get_viewport().gui_get_focus_owner()
		if not is_instance_valid(focused) or (focused != self and not is_ancestor_of(focused) and focused != modal and not modal.is_ancestor_of(focused)):
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(modal) and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseMotion):
		var viewport_point: Vector2
		if event is InputEventScreenTouch:
			viewport_point = (event as InputEventScreenTouch).position
		elif event is InputEventScreenDrag:
			viewport_point = (event as InputEventScreenDrag).position
		else:
			viewport_point = (event as InputEventMouseMotion).position
		var canvas_point: Vector2 = get_canvas_transform().affine_inverse() * viewport_point
		var outside_popover: bool = not _contains_point(canvas_point)
		if not OverlayStack.contains_point(modal, viewport_point) and outside_popover:
			get_viewport().set_input_as_handled()
		if outside_popover and event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and close_on_outside_click:
			dismiss()
		return
	if not event is InputEventMouseButton:
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	var point: Vector2 = get_canvas_transform().affine_inverse() * mouse_event.position
	var within_popover: bool = _contains_point(point)
	var block_outside: bool = is_instance_valid(modal) and not within_popover and not OverlayStack.contains_point(modal, mouse_event.position)
	if block_outside:
		get_viewport().set_input_as_handled()
	if not close_on_outside_click or not mouse_event.pressed or mouse_event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return
	if _outside_event == event and _outside_event_frame == Engine.get_process_frames() and _outside_event_viewport == get_viewport().get_instance_id():
		return
	if within_popover:
		return
	_outside_event = event
	_outside_event_frame = Engine.get_process_frames()
	_outside_event_viewport = get_viewport().get_instance_id()
	dismiss()


## Opens using the active trigger, the first registered trigger, or [member position_node].
func popup() -> void:
	if _before_open_emitting or _closing_for_parent_exit:
		return
	if disabled:
		_requested_open = false
		return
	if _before_close_emitting and _triggers.is_empty() and not is_instance_valid(position_node):
		return
	_transition_generation += 1
	var generation: int = _transition_generation
	_requested_open = true
	if not is_inside_tree():
		return
	if not _triggers.has(_active_trigger):
		_set_active_trigger(_triggers[0] if not _triggers.is_empty() else null)
	if generation != _transition_generation or disabled or not is_inside_tree():
		return
	var anchor: Control = _active_trigger
	if not is_instance_valid(anchor):
		anchor = position_node
	if not is_instance_valid(anchor):
		push_warning("GodecoUiPopover: an active trigger or position node is required to open.")
		return
	if _opened:
		update_position(anchor)
		return
	update_position(anchor)
	_before_open_emitting = true
	before_open.emit()
	_before_open_emitting = false
	if generation != _transition_generation or disabled or not is_inside_tree() or not is_instance_valid(anchor):
		return
	_opened = true
	if not Engine.is_editor_hint():
		_parent_popover = _find_parent_popover()
		_open_popovers.append(self)
		OverlayStack.add(self, _active_trigger, false)
		set_process_input(true)
	set_process(true)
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
	if not Engine.is_editor_hint():
		_focus_first()


## Closes the popover and any nested popovers.
func dismiss() -> void:
	if _before_close_emitting:
		return
	_transition_generation += 1
	_requested_open = false
	if not _opened:
		return
	var generation: int = _transition_generation
	_before_close_emitting = true
	before_close.emit()
	_before_close_emitting = false
	if generation != _transition_generation or not _opened or not is_inside_tree():
		return
	if not _close_nested():
		_requested_open = true
		return
	if generation != _transition_generation or not _opened or not is_inside_tree():
		return
	_open_popovers.erase(self)
	OverlayStack.remove(self)
	_opened = false
	_parent_popover = null
	set_process_input(false)
	set_process(Engine.is_editor_hint())
	if closed.get_connections().is_empty():
		hide()
	open_changed.emit(false)
	if _opened:
		return
	_restore_trigger_focus()
	if not closed.get_connections().is_empty():
		closed.emit()


func get_active_trigger() -> Control:
	return _active_trigger if is_instance_valid(_active_trigger) and _triggers.has(_active_trigger) else null


## Explicit registrations survive trigger and popover tree re-entry.
func register_trigger(trigger: Control) -> bool:
	if not _add_trigger_source(trigger, self):
		return false
	_prune_explicit(_explicit_triggers)
	if not _explicit_triggers.has(trigger):
		_explicit_triggers.append(trigger)
	if not trigger.tree_entered.is_connected(_on_explicit_trigger_entered):
		trigger.tree_entered.connect(_on_explicit_trigger_entered.bind(trigger))
	return true


func unregister_trigger(trigger: Control) -> bool:
	var registered: bool = _explicit_triggers.has(trigger)
	_explicit_triggers.erase(trigger)
	if is_instance_valid(trigger) and trigger.tree_entered.is_connected(_on_explicit_trigger_entered):
		trigger.tree_entered.disconnect(_on_explicit_trigger_entered)
	return _remove_trigger_source(trigger, self) or registered


## Tracks direct Control children, including children added later.
func register_trigger_container(container: Control) -> bool:
	if not _add_container_source(container, self):
		return false
	_prune_explicit(_explicit_containers)
	if not _explicit_containers.has(container):
		_explicit_containers.append(container)
	if not container.tree_entered.is_connected(_on_explicit_container_entered):
		container.tree_entered.connect(_on_explicit_container_entered.bind(container))
	return true


func unregister_trigger_container(container: Control) -> bool:
	var registered: bool = _explicit_containers.has(container)
	_explicit_containers.erase(container)
	if is_instance_valid(container) and container.tree_entered.is_connected(_on_explicit_container_entered):
		container.tree_entered.disconnect(_on_explicit_container_entered)
	return _remove_container_source(container, self) or registered


func _prune_explicit(nodes: Array[Control]) -> void:
	for node in nodes.duplicate():
		if not is_instance_valid(node):
			nodes.erase(node)


func _on_explicit_trigger_entered(trigger: Control) -> void:
	if is_inside_tree() and is_node_ready():
		_add_trigger_source(trigger, self)


func _on_explicit_container_entered(container: Control) -> void:
	if is_inside_tree() and is_node_ready():
		_add_container_source(container, self)


func _add_trigger_source(trigger: Control, source: Variant) -> bool:
	if not is_instance_valid(trigger):
		push_warning("GodecoUiPopover: trigger is null or invalid.")
		return false
	var sources: Array = _trigger_sources.get(trigger, [])
	if sources.has(source):
		return false
	sources.append(source)
	_trigger_sources[trigger] = sources
	if not _triggers.has(trigger):
		_triggers.append(trigger)
		if trigger is BaseButton:
			var button: BaseButton = trigger as BaseButton
			button.pressed.connect(_on_trigger_activated.bind(trigger))
			button.button_down.connect(_on_trigger_button_down.bind(button))
			button.button_up.connect(_on_trigger_button_up.bind(button))
		else:
			trigger.gui_input.connect(_on_trigger_input.bind(trigger))
		trigger.tree_exiting.connect(_on_trigger_exiting.bind(trigger))
	return true


func _remove_trigger_source(trigger: Control, source: Variant) -> bool:
	if not _trigger_sources.has(trigger):
		return false
	var sources: Array = _trigger_sources[trigger]
	if not sources.has(source):
		return false
	sources.erase(source)
	if sources.is_empty():
		_trigger_sources.erase(trigger)
		_remove_trigger(trigger)
	return true


func _unbind_trigger(trigger: Control) -> void:
	if not is_instance_valid(trigger):
		return
	if trigger is BaseButton:
		var button: BaseButton = trigger as BaseButton
		if button.pressed.is_connected(_on_trigger_activated):
			button.pressed.disconnect(_on_trigger_activated)
		if button.button_down.is_connected(_on_trigger_button_down):
			button.button_down.disconnect(_on_trigger_button_down)
		if button.button_up.is_connected(_on_trigger_button_up):
			button.button_up.disconnect(_on_trigger_button_up)
	elif trigger.gui_input.is_connected(_on_trigger_input):
		trigger.gui_input.disconnect(_on_trigger_input)
	if trigger.tree_exiting.is_connected(_on_trigger_exiting):
		trigger.tree_exiting.disconnect(_on_trigger_exiting)


func _remove_trigger(trigger: Control) -> void:
	var was_active: bool = _active_trigger == trigger
	if _pressed_trigger == trigger:
		_pressed_trigger = null
	_unbind_trigger(trigger)
	_triggers.erase(trigger)
	_path_triggers.erase(trigger)
	if was_active:
		dismiss()
		if _active_trigger == trigger:
			_set_active_trigger(null)
	elif is_instance_valid(_active_trigger):
		_requested_trigger_index = _triggers.find(_active_trigger)


func _on_trigger_exiting(trigger: Control) -> void:
	_trigger_sources.erase(trigger)
	_remove_trigger(trigger)


func _on_trigger_input(event: InputEvent, trigger: Control) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_on_trigger_activated(trigger)
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		_on_trigger_activated(trigger)


func _on_trigger_button_down(trigger: BaseButton) -> void:
	_pressed_trigger = trigger


func _on_trigger_button_up(trigger: BaseButton) -> void:
	if _pressed_trigger == trigger:
		_pressed_trigger = null
		call_deferred("_enforce_focus")


func _on_trigger_activated(trigger: Control) -> void:
	if Engine.is_editor_hint() or disabled or not is_instance_valid(trigger) or not trigger.is_visible_in_tree():
		return
	if trigger is BaseButton and (trigger as BaseButton).disabled:
		return
	if _opened and trigger == _active_trigger:
		if cycle_open_trigger:
			dismiss()
		return
	var generation: int = _transition_generation
	_set_active_trigger(trigger)
	if generation != _transition_generation or disabled or not is_inside_tree():
		return
	if _opened:
		_parent_popover = _find_parent_popover()
		OverlayStack.update_parent(self, trigger)
		opened_by.emit(trigger)
	else:
		popup()


func _set_active_trigger(trigger: Control) -> void:
	var previous: Control = _active_trigger
	_requested_trigger_index = _triggers.find(trigger) if is_instance_valid(trigger) else -1
	if trigger == null:
		_disconnect_active_trigger()
	else:
		update_position(trigger)
	if previous != trigger:
		active_trigger_changed.emit(previous, trigger)


func _apply_trigger_index() -> void:
	if _requested_trigger_index >= 0 and not _triggers.is_empty():
		_requested_trigger_index = mini(_requested_trigger_index, _triggers.size() - 1)
		_set_active_trigger(_triggers[_requested_trigger_index])
	else:
		_disconnect_active_trigger()


func _refresh_paths() -> void:
	var next: Array[Control] = []
	for path in trigger_node_paths:
		var node: Node = get_node_or_null(path)
		if not node is Control:
			push_warning("GodecoUiPopover: trigger path '%s' does not resolve to a Control." % path)
		elif not next.has(node):
			next.append(node as Control)
	for trigger in _path_triggers.duplicate():
		if not next.has(trigger):
			_remove_trigger_source(trigger, PATH_SOURCE)
	for trigger in next:
		_add_trigger_source(trigger, PATH_SOURCE)
	_path_triggers = next


func _add_container_source(container: Control, source: Variant) -> bool:
	if not is_instance_valid(container):
		push_warning("GodecoUiPopover: trigger container is null or invalid.")
		return false
	var sources: Array = _container_sources.get(container, [])
	if sources.has(source):
		return false
	sources.append(source)
	_container_sources[container] = sources
	if sources.size() == 1:
		container.child_entered_tree.connect(_on_container_child_entered.bind(container))
		container.child_exiting_tree.connect(_on_container_child_exiting.bind(container))
		container.tree_exiting.connect(_on_container_exiting.bind(container))
		for child in container.get_children():
			if child is Control:
				_add_trigger_source(child as Control, container)
	return true


func _remove_container_source(container: Control, source: Variant) -> bool:
	if not _container_sources.has(container):
		return false
	var sources: Array = _container_sources[container]
	if not sources.has(source):
		return false
	sources.erase(source)
	if sources.is_empty():
		_container_sources.erase(container)
		_untrack_container(container)
	return true


func _untrack_container(container: Control) -> void:
	if is_instance_valid(container):
		if container.child_entered_tree.is_connected(_on_container_child_entered):
			container.child_entered_tree.disconnect(_on_container_child_entered)
		if container.child_exiting_tree.is_connected(_on_container_child_exiting):
			container.child_exiting_tree.disconnect(_on_container_child_exiting)
		if container.tree_exiting.is_connected(_on_container_exiting):
			container.tree_exiting.disconnect(_on_container_exiting)
	for trigger in _triggers.duplicate():
		_remove_trigger_source(trigger, container)


func _on_container_child_entered(node: Node, container: Control) -> void:
	if node is Control:
		_add_trigger_source(node as Control, container)


func _on_container_child_exiting(node: Node, container: Control) -> void:
	if node is Control:
		_remove_trigger_source(node as Control, container)


func _on_container_exiting(container: Control) -> void:
	_container_sources.erase(container)
	_untrack_container(container)


func _refresh_containers() -> void:
	var next: Array[Control] = []
	for path in trigger_container_paths:
		var node: Node = get_node_or_null(path)
		if not node is Control:
			push_warning("GodecoUiPopover: container path '%s' does not resolve to a Control." % path)
		elif not next.has(node):
			next.append(node as Control)
	for container in _container_sources.keys():
		if not next.has(container):
			_remove_container_source(container, PATH_SOURCE)
	for container in next:
		_add_container_source(container, PATH_SOURCE)


func _resolve_position_anchor(anchor: Control) -> Control:
	return position_node if is_instance_valid(position_node) else anchor


func _connect_position_node() -> void:
	if is_instance_valid(position_node) and not position_node.tree_exiting.is_connected(_on_position_node_exiting):
		position_node.tree_exiting.connect(_on_position_node_exiting)


func _disconnect_position_node() -> void:
	if is_instance_valid(position_node) and position_node.tree_exiting.is_connected(_on_position_node_exiting):
		position_node.tree_exiting.disconnect(_on_position_node_exiting)


func _on_position_node_exiting() -> void:
	position_node = null
	if _opened and not is_instance_valid(get_active_trigger()):
		dismiss()


func _reposition() -> void:
	var anchor: Control = get_active_trigger()
	if not is_instance_valid(anchor):
		anchor = position_node
	if is_instance_valid(anchor):
		update_position(anchor)


func _topmost() -> GodecoUiPopover:
	return OverlayStack.top(get_viewport()) as GodecoUiPopover


func _close_nested(force: bool = false) -> bool:
	return OverlayStack.close_children(self, force)


func _force_close() -> void:
	_closing_for_parent_exit = true
	if not _before_close_emitting:
		_before_close_emitting = true
		before_close.emit()
		_before_close_emitting = false
	_close_nested(true)
	_transition_generation += 1
	_open_popovers.erase(self)
	OverlayStack.remove(self)
	_opened = false
	_requested_open = false
	_parent_popover = null
	set_process_input(false)
	set_process(Engine.is_editor_hint())
	hide()
	open_changed.emit(false)
	closed.emit()
	_closing_for_parent_exit = false


func _find_parent_popover() -> GodecoUiPopover:
	for index in range(_open_popovers.size() - 1, -1, -1):
		var candidate: GodecoUiPopover = _open_popovers[index]
		if not is_instance_valid(candidate) or candidate == self or candidate.get_viewport() != get_viewport() or candidate._is_nested_in(self):
			continue
		if candidate.is_ancestor_of(self) or (is_instance_valid(_active_trigger) and candidate.is_ancestor_of(_active_trigger)):
			return candidate
	return null


func _is_nested_in(ancestor: GodecoUiPopover) -> bool:
	var parent: GodecoUiPopover = _parent_popover
	while is_instance_valid(parent):
		if parent == ancestor:
			return true
		parent = parent._parent_popover
	return false


func _contains_point(point: Vector2) -> bool:
	if is_instance_valid(_primary_child) and _primary_child.get_global_rect().has_point(point):
		return true
	for trigger in _triggers:
		if is_instance_valid(trigger) and trigger.is_visible_in_tree() and trigger.get_global_rect().has_point(point):
			return true
	return false


func _focusable_controls() -> Array[Control]:
	var controls: Array[Control] = []
	if is_instance_valid(_primary_child):
		_collect_focusable(_primary_child, controls)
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


func _focus_first() -> void:
	if not _opened or Engine.is_editor_hint() or _topmost() != self:
		return
	var controls: Array[Control] = _focusable_controls()
	if not controls.is_empty():
		controls[0].grab_focus()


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
	if not _opened or not trap_focus or Engine.is_editor_hint() or _topmost() != self:
		return
	if is_instance_valid(_primary_child) and (control == _primary_child or _primary_child.is_ancestor_of(control)):
		return
	call_deferred("_enforce_focus")


func _enforce_focus() -> void:
	if not _opened or not trap_focus or not is_inside_tree() or _topmost() != self:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	# Moving focus before release cancels a BaseButton's pending activation.
	if is_instance_valid(_pressed_trigger) and focused == _pressed_trigger:
		return
	if is_instance_valid(focused) and is_instance_valid(_primary_child) and (focused == _primary_child or _primary_child.is_ancestor_of(focused)):
		return
	_focus_first()


func _on_visibility_changed() -> void:
	if _opened and is_visible_in_tree() and not Engine.is_editor_hint():
		_focus_first()


func _restore_trigger_focus() -> void:
	if Engine.is_editor_hint():
		return
	var trigger: Control = get_active_trigger()
	if not is_instance_valid(trigger) or not trigger.is_inside_tree() or not trigger.is_visible_in_tree():
		return
	if trigger.focus_mode == Control.FOCUS_NONE or (trigger is BaseButton and (trigger as BaseButton).disabled):
		return
	trigger.grab_focus()
