@tool
class_name GodecoUiTooltip
extends GodecoUiFloating

## Headless tooltip component.
## Add as a child of any Control node to make that node a tooltip trigger.
## On hover the tooltip opens after [member open_delay] seconds; on unhover it
## closes after [member close_delay] seconds.
##
## Connect to [signal opened] and [signal closed] to drive custom visibility or
## animations. Without a connection, the tooltip shows or hides immediately.
##
## Consumer usage example:
## [codeblock]
##   func _ready() -> void:
##       $Button/GodecoUiTooltip.opened.connect(_on_tooltip_opened)
##       $Button/GodecoUiTooltip.closed.connect(_on_tooltip_closed)
##
##   func _on_tooltip_opened() -> void:
##       $Panel.modulate.a = 0.0
##       create_tween().tween_property($Panel, "modulate:a", 1.0, 0.15)
##
##   func _on_tooltip_closed() -> void:
##       var t := create_tween()
##       t.tween_property($Panel, "modulate:a", 0.0, 0.1)
##       t.tween_callback($Panel.hide)
## [/codeblock]


# ── Signals ───────────────────────────────────────────────────────────────────

## Fired on opening and when the active trigger changes while open.
## On opening, emits before [signal open_changed], [signal opened], and the default show.
signal opened_by(trigger: Control)

## Fire before the tooltip is visible.
signal before_open()

## Fired when the tooltip is fully open. Drive enter animations from here.
signal opened()

## Fired when the tooltip is going to close.
signal before_close()

## Fired when the tooltip fully closes.
signal closed()

## Fired whenever the resolved open state changes.
signal open_changed(value: bool)

## Fired when a different registered trigger becomes active.
signal active_trigger_changed(previous: Control, current: Control)


# ── Enums ─────────────────────────────────────────────────────────────────────

enum State {
	CLOSED,
	OPENING_DELAY,
	OPEN,
	CLOSING_DELAY,
}

const PATH_REGISTRATION_SOURCE: StringName = &"trigger_node_paths"


# ── Exports ───────────────────────────────────────────────────────────────────

@export_group("Triggers")

## Trigger nodes that can open this tooltip. Defaults to parent ("..") path.
var _triggers: Array[Control] = []
@export var trigger_node_paths: Array[NodePath] = [NodePath("..")]:
	set(value):
		trigger_node_paths = value

		if is_node_ready():
			_refresh_path_triggers()

## Containers whose direct Control children are automatically used as triggers.
@export var trigger_container_paths: Array[NodePath] = []:
	set(value):
		trigger_container_paths = value

		if is_node_ready():
			_refresh_trigger_containers()

## Index of the currently active trigger in [member trigger_nodes] (or registered triggers).
## -1 means no active trigger.
@export var current_trigger_index: int = -1:
	get:
		return _requested_trigger_index
	set(value):
		_requested_trigger_index = maxi(-1, value)
		if is_node_ready():
			_apply_requested_trigger_index()

## Optional Control used for positioning instead of the active trigger.
## Triggers still control opening, closing, and hover behavior.
## When null or removed from the tree, positioning uses the active trigger.
@export var position_node: Control = null:
	set(value):
		_disconnect_position_node()
		position_node = value
		if is_node_ready():
			_connect_position_node()
			_reposition_from_position_node()
			_update_process_mode()

@export_group("Behavior")

## Programmatically open or close the tooltip.
## At runtime, reads the resolved open state, including hover and focus opening.
## False during the opening delay; true until the closing delay finishes.
## Closing animations may remain visible after this becomes false.
## Setting this in the editor also previews the tooltip position at design time.
## Editor preview state is reset at runtime; open the tooltip after it is ready.
@export var open: bool = true:
	get:
		return _requested_open if Engine.is_editor_hint() else _opened
	set(value):
		_requested_open = value
		if not is_node_ready():
			return

		if value:
			popup()
		else:
			dismiss()

## Dismiss the tooltip when a trigger receives any mouse button press.
@export var close_on_click: bool = false

## Prevent the tooltip from opening and close it immediately when enabled.
@export var disabled: bool = false:
	set(value):
		disabled = value
		if disabled and is_node_ready():
			dismiss(0.0)

## Seconds to wait after the cursor enters a trigger before the tooltip opens.
## Set to 0.0 for instant display.
@export_range(0.0, 1.0, 0.05, "suffix:s") var open_delay: float = 0.0

## Seconds to wait after the cursor exits a trigger before the tooltip closes.
## Set to 0.0 for instant hide.
@export_range(0.0, 1.0, 0.05, "suffix:s") var close_delay: float = 0.0

## Keep tooltip open while crossing the gap between trigger and tooltip.
@export var hover_bridge: bool = true:
	set(value):
		hover_bridge = value
		if not value:
			debug_hover_bridge = false
		notify_property_list_changed()
		queue_redraw()

## Seconds the cursor must remain still over another trigger in this tooltip's
## bridge before that trigger takes over. Defaults to 0.05 seconds.
@export_range(0.0, 1.0, 0.01, "suffix:s") var hover_bridge_handoff_delay: float = 0.05

## Draw the internal hover bridge polygon for debugging.
@export var debug_hover_bridge: bool = false:
	set(value):
		debug_hover_bridge = value
		queue_redraw()


# ── Private state ─────────────────────────────────────────────────────────────

static var _open_tooltips: Array[GodecoUiTooltip] = []

var _opened: bool:
	get:
		return _state in [State.OPEN, State.CLOSING_DELAY]
var _requested_open: bool = true
var _requested_trigger_index: int = -1
var _state: State = State.CLOSED
var _transition_time_left: float = 0.0
var _registration_sources: Dictionary[Control, Array] = {}
var _container_registration_sources: Dictionary[Control, Array] = {}
var _path_triggers: Array[Control] = []
var _trigger_containers: Array[Control] = []
var _explicit_triggers: Array[Control] = []
var _explicit_containers: Array[Control] = []
var _keyboard_focused_trigger: Control
var _transition_generation: int = 0
var _notifying_before_open: bool = false
var _notifying_before_close: bool = false
var _hover_handoff_generation: int = 0
var _bridge_handoff_trigger: Control
var _bridge_handoff_owner: GodecoUiTooltip
var _bridge_handoff_position: Vector2
var _bridge_handoff_elapsed: float = 0.0


# ── Lifecycle ─────────────────────────────────────────────────────────────────

func _init() -> void:
	if not Engine.is_editor_hint():
		open = false
		visible = false

func _ready() -> void:
	if not Engine.is_editor_hint():
		_requested_open = false
		hide()
	super._ready()
	_connect_position_node()

	mouse_filter = MOUSE_FILTER_PASS

	if not position_changed.is_connected(_on_position_changed):
		position_changed.connect(_on_position_changed)

	_bind_tooltip_control_signals(self)

	if not child_entered_tree.is_connected(_on_tooltip_child_entered):
		child_entered_tree.connect(_on_tooltip_child_entered)
	if not child_exiting_tree.is_connected(_on_tooltip_child_exiting):
		child_exiting_tree.connect(_on_tooltip_child_exiting)

	_refresh_path_triggers()
	_refresh_trigger_containers()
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
	_apply_requested_trigger_index()

	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(Engine.is_editor_hint())

	set_process_input(false)
	call_deferred("_apply_requested_open")


func _apply_requested_open() -> void:
	if not is_inside_tree():
		return
	if _requested_open:
		popup()
	else:
		_do_close()

func _process(delta: float) -> void:
	super._process(delta)

	if _bridge_handoff_trigger != null:
		_update_bridge_handoff(delta, get_global_mouse_position())

	if _state not in [State.OPENING_DELAY, State.CLOSING_DELAY]:
		return

	_transition_time_left -= delta
	if _transition_time_left > 0.0:
		return

	var transition: State = _state
	_cancel_pending_transition()

	match transition:
		State.OPENING_DELAY:
			_do_open()
		State.CLOSING_DELAY:
			_do_close()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (_opened or _state == State.OPENING_DELAY):
		dismiss(0.0)
		return

	if not event is InputEventMouseMotion:
		return

	if _bridge_handoff_trigger != null:
		_bridge_handoff_elapsed = 0.0
		_bridge_handoff_position = get_global_mouse_position()
		if _is_pending_bridge_handoff_valid(_bridge_handoff_position):
			return
		var owner: GodecoUiTooltip = _bridge_handoff_owner
		_cancel_bridge_handoff()
		if is_instance_valid(owner) and owner._is_point_in_trigger_or_content(_bridge_handoff_position):
			return

	if _is_effectively_hovered():
		return

	var hovered_trigger: Control = _find_trigger_at_position(get_global_mouse_position())
	if hovered_trigger != null:
		_on_trigger_hovered(hovered_trigger)
		return

	_request_close(-1.0, false)


func _exit_tree() -> void:
	var preview_index: int = _requested_trigger_index
	_transition_generation += 1
	_open_tooltips.erase(self)
	_cancel_bridge_handoff()
	_cancel_hover_handoff()
	_cancel_pending_transition()
	_disconnect_position_node()
	_unbind_tooltip_control_signals(self)
	_keyboard_focused_trigger = null
	_state = State.CLOSED
	set_process_input(false)
	hide()
	request_ready()
	for container in _trigger_containers.duplicate():
		_untrack_trigger_container(container)
	for trigger in _triggers.duplicate():
		_unbind_trigger(trigger)
	_triggers.clear()
	_registration_sources.clear()
	_path_triggers.clear()
	_trigger_containers.clear()
	_container_registration_sources.clear()
	super._exit_tree()
	if Engine.is_editor_hint():
		_requested_trigger_index = preview_index


func _validate_property(property: Dictionary) -> void:
	if property.name in ["debug_hover_bridge", "hover_bridge_handoff_delay"] and not hover_bridge:
		property.usage = PROPERTY_USAGE_NO_EDITOR


# ── Public API ────────────────────────────────────────────────────────────────

## Register a runtime trigger, including after it re-enters the tree. Returns true when newly sourced.
func register_trigger(trigger: Control) -> bool:
	if not _add_trigger_source(trigger, self):
		return false
	for previous in _explicit_triggers.duplicate():
		if not is_instance_valid(previous):
			_explicit_triggers.erase(previous)
	if not _explicit_triggers.has(trigger):
		_explicit_triggers.append(trigger)
	if not trigger.tree_entered.is_connected(_on_explicit_trigger_entered):
		trigger.tree_entered.connect(_on_explicit_trigger_entered.bind(trigger))
	return true


## Remove an explicitly registered runtime trigger node.
func unregister_trigger(trigger: Control) -> bool:
	var registered: bool = _explicit_triggers.has(trigger)
	_explicit_triggers.erase(trigger)
	if is_instance_valid(trigger) and trigger.tree_entered.is_connected(_on_explicit_trigger_entered):
		trigger.tree_entered.disconnect(_on_explicit_trigger_entered)
	return _remove_trigger_source(trigger, self) or registered


## Track the existing and future direct Control children of a container, including after re-entry.
func register_trigger_container(container: Control) -> bool:
	if not _add_container_source(container, self):
		return false
	for previous in _explicit_containers.duplicate():
		if not is_instance_valid(previous):
			_explicit_containers.erase(previous)
	if not _explicit_containers.has(container):
		_explicit_containers.append(container)
	if not container.tree_entered.is_connected(_on_explicit_container_entered):
		container.tree_entered.connect(_on_explicit_container_entered.bind(container))
	return true


## Stop explicitly tracking a trigger container.
func unregister_trigger_container(container: Control) -> bool:
	var registered: bool = _explicit_containers.has(container)
	_explicit_containers.erase(container)
	if is_instance_valid(container) and container.tree_entered.is_connected(_on_explicit_container_entered):
		container.tree_entered.disconnect(_on_explicit_container_entered)
	return _remove_container_source(container, self) or registered


func _on_explicit_trigger_entered(trigger: Control) -> void:
	if is_inside_tree() and is_node_ready():
		_add_trigger_source(trigger, self)


func _on_explicit_container_entered(container: Control) -> void:
	if is_inside_tree() and is_node_ready():
		_add_container_source(container, self)


func _add_container_source(container: Control, source: Variant) -> bool:
	if container == null or not is_instance_valid(container):
		push_warning("GodecoUiTooltip: trigger container is null or invalid. Ignoring...")
		return false

	var sources: Array = _container_registration_sources.get(container, [])
	if sources.has(source):
		return false
	sources.append(source)
	_container_registration_sources[container] = sources

	if not _trigger_containers.has(container):
		_track_trigger_container(container)
	return true


func _remove_container_source(container: Control, source: Variant) -> bool:
	if not _container_registration_sources.has(container):
		return false

	var sources: Array = _container_registration_sources[container]
	if not sources.has(source):
		return false
	sources.erase(source)
	if not sources.is_empty():
		_container_registration_sources[container] = sources
		return true

	_container_registration_sources.erase(container)
	_untrack_trigger_container(container)
	return true


func _track_trigger_container(container: Control) -> void:
	_trigger_containers.append(container)
	container.child_entered_tree.connect(_on_container_child_entered.bind(container))
	container.child_exiting_tree.connect(_on_container_child_exiting.bind(container))
	container.tree_exiting.connect(_on_trigger_container_exiting.bind(container))

	for child in container.get_children():
		if child is Control:
			_add_trigger_source(child as Control, container)


func _untrack_trigger_container(container: Control) -> void:
	if is_instance_valid(container):
		if container.child_entered_tree.is_connected(_on_container_child_entered):
			container.child_entered_tree.disconnect(_on_container_child_entered)
		if container.child_exiting_tree.is_connected(_on_container_child_exiting):
			container.child_exiting_tree.disconnect(_on_container_child_exiting)
		if container.tree_exiting.is_connected(_on_trigger_container_exiting):
			container.tree_exiting.disconnect(_on_trigger_container_exiting)

	_trigger_containers.erase(container)
	for trigger in _triggers.duplicate():
		_remove_trigger_source(trigger, container)


func get_active_trigger() -> Control:
	return _active_trigger if is_instance_valid(_active_trigger) else null


# ── Private ───────────────────────────────────────────────────────────────────

func _resolve_position_anchor(anchor: Control) -> Control:
	if is_instance_valid(position_node):
		return position_node
	return anchor


func _connect_position_node() -> void:
	if not is_instance_valid(position_node):
		return
	if not position_node.item_rect_changed.is_connected(_reposition_from_position_node):
		position_node.item_rect_changed.connect(_reposition_from_position_node)
	if not position_node.resized.is_connected(_reposition_from_position_node):
		position_node.resized.connect(_reposition_from_position_node)
	if not position_node.tree_exiting.is_connected(_on_position_node_exiting):
		position_node.tree_exiting.connect(_on_position_node_exiting)


func _disconnect_position_node() -> void:
	if not is_instance_valid(position_node):
		return
	if position_node.item_rect_changed.is_connected(_reposition_from_position_node):
		position_node.item_rect_changed.disconnect(_reposition_from_position_node)
	if position_node.resized.is_connected(_reposition_from_position_node):
		position_node.resized.disconnect(_reposition_from_position_node)
	if position_node.tree_exiting.is_connected(_on_position_node_exiting):
		position_node.tree_exiting.disconnect(_on_position_node_exiting)


func _on_position_node_exiting() -> void:
	position_node = null


func _reposition_from_position_node() -> void:
	var anchor: Control = _get_effective_anchor()
	if anchor != null:
		update_position(anchor)
	if hover_bridge and debug_hover_bridge:
		queue_redraw()


func _add_trigger_source(trigger: Control, source: Variant) -> bool:
	if trigger == null or is_instance_valid(trigger) == false:
		push_warning("GodecoUiTooltip: trigger is null or invalid. Ignoring...")
		return false

	var sources: Array = _registration_sources.get(trigger, [])
	if sources.has(source):
		return false
	sources.append(source)
	_registration_sources[trigger] = sources

	if not _triggers.has(trigger):
		_triggers.append(trigger)
		_bind_trigger(trigger)
	return true


func _remove_trigger_source(trigger: Control, source: Variant) -> bool:
	if not _registration_sources.has(trigger):
		return false

	var sources: Array = _registration_sources[trigger]
	if not sources.has(source):
		return false
	sources.erase(source)
	if not sources.is_empty():
		_registration_sources[trigger] = sources
		return true

	_registration_sources.erase(trigger)
	_remove_trigger(trigger)
	return true


func _bind_trigger(trigger: Control) -> void:
	trigger.mouse_entered.connect(_on_trigger_hovered.bind(trigger))
	trigger.mouse_exited.connect(_on_trigger_unhovered.bind(trigger))
	trigger.gui_input.connect(_on_trigger_gui_input.bind(trigger))
	trigger.focus_entered.connect(_on_trigger_focused.bind(trigger))
	trigger.focus_exited.connect(_on_trigger_unfocused.bind(trigger))
	trigger.tree_exiting.connect(_on_trigger_tree_exiting.bind(trigger))


func _unbind_trigger(trigger: Control) -> void:
	if not is_instance_valid(trigger):
		return
	if trigger.mouse_entered.is_connected(_on_trigger_hovered):
		trigger.mouse_entered.disconnect(_on_trigger_hovered)
	if trigger.mouse_exited.is_connected(_on_trigger_unhovered):
		trigger.mouse_exited.disconnect(_on_trigger_unhovered)
	if trigger.gui_input.is_connected(_on_trigger_gui_input):
		trigger.gui_input.disconnect(_on_trigger_gui_input)
	if trigger.focus_entered.is_connected(_on_trigger_focused):
		trigger.focus_entered.disconnect(_on_trigger_focused)
	if trigger.focus_exited.is_connected(_on_trigger_unfocused):
		trigger.focus_exited.disconnect(_on_trigger_unfocused)
	if trigger.tree_exiting.is_connected(_on_trigger_tree_exiting):
		trigger.tree_exiting.disconnect(_on_trigger_tree_exiting)


func _remove_trigger(trigger: Control) -> void:
	var was_active: bool = _active_trigger == trigger
	_unbind_trigger(trigger)
	_triggers.erase(trigger)
	_path_triggers.erase(trigger)

	if was_active:
		if Engine.is_editor_hint():
			_request_close(0.0, false)
		else:
			dismiss(0.0)
		_set_active_trigger(null)
	elif _active_trigger != null:
		_requested_trigger_index = _triggers.find(_active_trigger)


func _refresh_path_triggers() -> void:
	var next_triggers: Array[Control] = []
	for trigger_node_path in trigger_node_paths:
		var node: Node = get_node_or_null(trigger_node_path)
		if not node is Control:
			push_warning("GodecoUiTooltip: trigger path '%s' does not resolve to a Control. Ignoring..." % trigger_node_path)
			continue
		var trigger: Control = node as Control
		if not next_triggers.has(trigger):
			next_triggers.append(trigger)

	for trigger in _path_triggers.duplicate():
		if not next_triggers.has(trigger):
			_remove_trigger_source(trigger, PATH_REGISTRATION_SOURCE)
	for trigger in next_triggers:
		_add_trigger_source(trigger, PATH_REGISTRATION_SOURCE)
	_path_triggers = next_triggers


func _refresh_trigger_containers() -> void:
	var next_containers: Array[Control] = []
	for container_path in trigger_container_paths:
		var node: Node = get_node_or_null(container_path)
		if not node is Control:
			push_warning("GodecoUiTooltip: trigger container path '%s' does not resolve to a Control. Ignoring..." % container_path)
			continue
		var container: Control = node as Control
		if not next_containers.has(container):
			next_containers.append(container)
	for container in _container_registration_sources.keys():
		if not next_containers.has(container):
			_remove_container_source(container, PATH_REGISTRATION_SOURCE)
	for container in next_containers:
		_add_container_source(container, PATH_REGISTRATION_SOURCE)

func popup(delay_seconds: float = -1.0) -> void:
	_request_open(delay_seconds, true)


func _request_open(delay_seconds: float, persist_request: bool) -> void:
	if _notifying_before_open:
		return
	_transition_generation += 1
	_cancel_hover_handoff()
	if persist_request:
		_requested_open = true
	if disabled:
		return
	if delay_seconds < 0.0:
		delay_seconds = open_delay
	if delay_seconds > 0.0 and not _opened and _state == State.OPENING_DELAY:
		return
	_cancel_pending_transition()

	set_process_input(true)

	if delay_seconds > 0.0 and not _opened:
		_schedule_transition(State.OPENING_DELAY, delay_seconds)
		return

	_do_open()

func dismiss(delay_seconds: float = -1.0) -> void:
	_request_close(delay_seconds, true)


func _request_close(delay_seconds: float, persist_request: bool) -> void:
	if _notifying_before_close:
		return
	_transition_generation += 1
	_cancel_bridge_handoff()
	_cancel_hover_handoff()
	if persist_request:
		_requested_open = false
	if delay_seconds < 0.0:
		delay_seconds = close_delay
	if delay_seconds > 0.0 and _opened and _state == State.CLOSING_DELAY:
		return
	_cancel_pending_transition()

	if delay_seconds > 0.0 and _opened:
		_schedule_transition(State.CLOSING_DELAY, delay_seconds)
		return

	_do_close()


# ── Private ───────────────────────────────────────────────────────────────────

func _schedule_transition(transition: State, delay_seconds: float) -> void:
	_state = transition
	_transition_time_left = delay_seconds
	set_process(true)


func _cancel_pending_transition() -> void:
	_state = State.OPEN if _opened else State.CLOSED
	_transition_time_left = 0.0
	_update_process_mode()


func _update_process_mode() -> void:
	set_process(
		Engine.is_editor_hint()
		or _state in [State.OPENING_DELAY, State.CLOSING_DELAY]
		or _opened
		or is_instance_valid(_bridge_handoff_trigger)
	)


func _on_trigger_hovered(trigger: Control) -> void:
	if disabled or not _is_trigger_eligible(trigger):
		return
	if _try_defer_trigger_hover(trigger, get_global_mouse_position()):
		return
	_cancel_bridge_handoff()
	_activate_hovered_trigger(trigger)


func _try_defer_trigger_hover(trigger: Control, point: Vector2) -> bool:
	var blocker: GodecoUiTooltip = _find_bridge_owner(trigger, point)
	if blocker != null:
		if _bridge_handoff_trigger != trigger or _bridge_handoff_owner != blocker:
			_bridge_handoff_trigger = trigger
			_bridge_handoff_owner = blocker
			_bridge_handoff_position = point
			_bridge_handoff_elapsed = 0.0
			set_process_input(true)
			_update_process_mode()
		return true
	return false


func _activate_hovered_trigger(trigger: Control) -> void:
	_cancel_hover_handoff()

	var trigger_changed: bool = _set_active_trigger(trigger)
	if _opened:
		_cancel_pending_transition()
		set_process_input(true)
		if trigger_changed:
			opened_by.emit(trigger)
		return

	if hover_bridge and debug_hover_bridge:
		queue_redraw()

	if trigger_changed and _state == State.OPENING_DELAY:
		_cancel_pending_transition()
	_request_open(-1.0, false)


func _on_trigger_unhovered(_trigger: Control) -> void:
	if _bridge_handoff_trigger == _trigger:
		_cancel_bridge_handoff()
	_schedule_hover_handoff()
	if hover_bridge and debug_hover_bridge:
		queue_redraw()


func _on_trigger_focused(trigger: Control) -> void:
	if disabled or not _is_trigger_eligible(trigger):
		return
	_keyboard_focused_trigger = trigger
	_cancel_bridge_handoff()
	_activate_hovered_trigger(trigger)


func _on_trigger_unfocused(_trigger: Control) -> void:
	if _keyboard_focused_trigger == _trigger:
		_keyboard_focused_trigger = null
	if not _is_effectively_hovered():
		_request_close(-1.0, false)


func _on_trigger_gui_input(event: InputEvent, trigger: Control) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if not mouse_event.pressed:
		return
	# Mouse clicks retain button focus, but must not pin the tooltip open.
	_keyboard_focused_trigger = null
	_set_active_trigger(trigger)
	if close_on_click and _opened:
		_cancel_pending_transition()
		dismiss(0.0)


func _on_trigger_tree_exiting(trigger: Control) -> void:
	if _keyboard_focused_trigger == trigger:
		_keyboard_focused_trigger = null
	_registration_sources.erase(trigger)
	_remove_trigger(trigger)


func _on_container_child_entered(node: Node, container: Control) -> void:
	if node is Control:
		_add_trigger_source(node as Control, container)


func _on_container_child_exiting(node: Node, container: Control) -> void:
	if node is Control:
		_remove_trigger_source(node as Control, container)


func _on_trigger_container_exiting(container: Control) -> void:
	_container_registration_sources.erase(container)
	_untrack_trigger_container(container)


func _on_position_changed() -> void:
	if hover_bridge and debug_hover_bridge:
		queue_redraw()


func _on_tooltip_child_entered(node: Node) -> void:
	_bind_tooltip_control_signals(node)


func _on_tooltip_child_exiting(node: Node) -> void:
	_unbind_tooltip_control_signals(node)


func _bind_tooltip_control_signals(root: Node) -> void:
	if root is Control:
		var control := root as Control
		if not control.mouse_entered.is_connected(_on_tooltip_hovered):
			control.mouse_entered.connect(_on_tooltip_hovered)
		if not control.mouse_exited.is_connected(_on_tooltip_unhovered):
			control.mouse_exited.connect(_on_tooltip_unhovered)
		if not control.resized.is_connected(_on_tooltip_layout_changed):
			control.resized.connect(_on_tooltip_layout_changed)
	for child: Node in root.get_children():
		_bind_tooltip_control_signals(child)


func _unbind_tooltip_control_signals(root: Node) -> void:
	if root is Control:
		var control := root as Control
		if control.mouse_entered.is_connected(_on_tooltip_hovered):
			control.mouse_entered.disconnect(_on_tooltip_hovered)
		if control.mouse_exited.is_connected(_on_tooltip_unhovered):
			control.mouse_exited.disconnect(_on_tooltip_unhovered)
		if control.resized.is_connected(_on_tooltip_layout_changed):
			control.resized.disconnect(_on_tooltip_layout_changed)
	for child: Node in root.get_children():
		_unbind_tooltip_control_signals(child)


func _on_tooltip_layout_changed() -> void:
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		return
	if _opened or Engine.is_editor_hint():
		update_position(_active_trigger)
	queue_redraw()


func _on_tooltip_hovered() -> void:
	_cancel_hover_handoff()
	_cancel_pending_transition()
	if hover_bridge and debug_hover_bridge:
		queue_redraw()


func _on_tooltip_unhovered() -> void:
	if _opened and not _is_effectively_hovered():
		_request_close(-1.0, false)
	if hover_bridge and debug_hover_bridge:
		queue_redraw()


func _draw() -> void:
	super._draw()
	if not hover_bridge:
		return
	if not debug_hover_bridge:
		return
	if not _opened:
		return
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		return
	if _primary_child == null or not is_instance_valid(_primary_child):
		return
	var trigger_rect: Rect2 = _active_trigger.get_global_rect()
	var tooltip_rect: Rect2 = _primary_child.get_global_rect()
	var poly_global: Array[Vector2] = _get_hover_bridge_polygon(trigger_rect, tooltip_rect)
	if poly_global.size() < 3:
		return

	var poly_local: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in poly_global:
		poly_local.append(p - global_position)
	draw_colored_polygon(poly_local, Color(0.2, 0.8, 1.0, 0.18))
	var outline: PackedVector2Array = PackedVector2Array(poly_local)
	outline.append(poly_local[0])
	draw_polyline(outline, Color(0.2, 0.8, 1.0, 0.95), 1.0)


func _is_effectively_hovered() -> bool:
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		return _is_any_nested_tooltip_hovered()
	var trigger_eligible: bool = _is_trigger_eligible(_active_trigger)
	if trigger_eligible and _active_trigger == _keyboard_focused_trigger and _active_trigger.has_focus():
		return true

	var mouse_pos: Vector2 = get_global_mouse_position()

	var trigger_rect: Rect2 = _active_trigger.get_global_rect()
	if trigger_eligible and trigger_rect.has_point(mouse_pos):
		return true

	if _primary_child != null and is_instance_valid(_primary_child):
		var tooltip_rect: Rect2 = _primary_child.get_global_rect()
		if tooltip_rect.has_point(mouse_pos):
			return true

		if trigger_eligible and hover_bridge and _is_mouse_in_hover_bridge(mouse_pos, trigger_rect, tooltip_rect):
			return true

	return _is_any_nested_tooltip_hovered()


func _is_any_nested_tooltip_hovered() -> bool:
	for child: Node in get_children():
		if _is_tooltip_node_hovered_recursive(child):
			return true
	return false


func _is_tooltip_node_hovered_recursive(node: Node) -> bool:
	if node is GodecoUiTooltip:
		var nested_tooltip: GodecoUiTooltip = node as GodecoUiTooltip
		if nested_tooltip != self and nested_tooltip._is_effectively_hovered():
			return true
	for child: Node in node.get_children():
		if _is_tooltip_node_hovered_recursive(child):
			return true
	return false


func _is_mouse_in_hover_bridge(point: Vector2, trigger_rect: Rect2, tooltip_rect: Rect2) -> bool:
	var poly: Array[Vector2] = _get_hover_bridge_polygon(trigger_rect, tooltip_rect)
	if poly.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(point, PackedVector2Array(poly))


func _get_hover_bridge_polygon(trigger_rect: Rect2, tooltip_rect: Rect2) -> Array[Vector2]:
	var points := PackedVector2Array()
	for rect: Rect2 in [trigger_rect, tooltip_rect]:
		points.append(rect.position)
		points.append(Vector2(rect.end.x, rect.position.y))
		points.append(rect.end)
		points.append(Vector2(rect.position.x, rect.end.y))
	var hull: PackedVector2Array = Geometry2D.convex_hull(points)
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	var polygon: Array[Vector2] = []
	polygon.assign(hull)
	return polygon


func _find_bridge_owner(trigger: Control, point: Vector2) -> GodecoUiTooltip:
	for index: int in range(_open_tooltips.size() - 1, -1, -1):
		var tooltip: GodecoUiTooltip = _open_tooltips[index]
		if not is_instance_valid(tooltip) or tooltip.get_viewport() != get_viewport():
			continue
		if tooltip._active_trigger == trigger or tooltip.is_ancestor_of(trigger):
			continue
		if tooltip._is_point_in_bridge_only(point):
			return tooltip
	return null


func _is_point_in_bridge_only(point: Vector2) -> bool:
	if not _opened or not hover_bridge or not is_instance_valid(_active_trigger):
		return false
	if not _is_trigger_eligible(_active_trigger) or not is_instance_valid(_primary_child):
		return false
	var trigger_rect: Rect2 = _active_trigger.get_global_rect()
	var tooltip_rect: Rect2 = _primary_child.get_global_rect()
	return (
		not trigger_rect.has_point(point)
		and not tooltip_rect.has_point(point)
		and _is_mouse_in_hover_bridge(point, trigger_rect, tooltip_rect)
	)


func _is_point_in_trigger_or_content(point: Vector2) -> bool:
	if not _opened:
		return false
	return (
		(is_instance_valid(_active_trigger) and _active_trigger.get_global_rect().has_point(point))
		or (is_instance_valid(_primary_child) and _primary_child.get_global_rect().has_point(point))
	)


func _is_pending_bridge_handoff_valid(point: Vector2) -> bool:
	return (
		not disabled
		and is_instance_valid(_bridge_handoff_trigger)
		and _is_trigger_eligible(_bridge_handoff_trigger)
		and _triggers.has(_bridge_handoff_trigger)
		and _bridge_handoff_trigger.get_global_rect().has_point(point)
		and is_instance_valid(_bridge_handoff_owner)
		and _bridge_handoff_owner.get_viewport() == get_viewport()
		and _bridge_handoff_owner._is_point_in_bridge_only(point)
	)


func _update_bridge_handoff(delta: float, point: Vector2) -> void:
	if not _is_pending_bridge_handoff_valid(point):
		var trigger: Control = _bridge_handoff_trigger
		var owner: GodecoUiTooltip = _bridge_handoff_owner
		var should_activate: bool = (
			not disabled
			and is_instance_valid(trigger)
			and _triggers.has(trigger)
			and _is_trigger_eligible(trigger)
			and trigger.get_global_rect().has_point(point)
			and (not is_instance_valid(owner) or not owner._is_point_in_trigger_or_content(point))
		)
		_cancel_bridge_handoff()
		if should_activate and not _try_defer_trigger_hover(trigger, point):
			if is_instance_valid(owner) and owner != self and owner._opened:
				owner._request_close(0.0, false)
			_activate_hovered_trigger(trigger)
		return
	if point != _bridge_handoff_position:
		_bridge_handoff_position = point
		_bridge_handoff_elapsed = 0.0
		return
	_bridge_handoff_elapsed += delta
	if _bridge_handoff_elapsed < _bridge_handoff_owner.hover_bridge_handoff_delay:
		return
	var trigger: Control = _bridge_handoff_trigger
	var owner: GodecoUiTooltip = _bridge_handoff_owner
	_cancel_bridge_handoff()
	if owner != self:
		owner._request_close(0.0, false)
	_activate_hovered_trigger(trigger)


func _cancel_bridge_handoff() -> void:
	if _bridge_handoff_trigger == null:
		return
	_bridge_handoff_trigger = null
	_bridge_handoff_owner = null
	_bridge_handoff_elapsed = 0.0
	if not _opened and _state != State.OPENING_DELAY:
		set_process_input(false)
	_update_process_mode()


func _do_open() -> void:
	if disabled or _active_trigger == null or not is_instance_valid(_active_trigger):
		_cancel_pending_transition()
		set_process_input(false)
		return
	if _opened:
		_state = State.OPEN
		return

	update_position(_active_trigger)
	var generation: int = _transition_generation
	_notifying_before_open = true
	before_open.emit()
	_notifying_before_open = false
	if generation != _transition_generation or disabled or not is_inside_tree() or not is_instance_valid(_active_trigger):
		return

	_open_tooltips.append(self)
	_state = State.OPEN
	_update_process_mode()

	opened_by.emit(_active_trigger)
	if not _opened:
		return
	open_changed.emit(true)
	if not _opened:
		return
	if not opened.get_connections().is_empty():
		opened.emit()
	else:
		show()
	queue_redraw()


func _do_close() -> void:
	if not _opened:
		_open_tooltips.erase(self)
		set_process_input(false)
		queue_redraw()
		_state = State.CLOSED
		return

	var generation: int = _transition_generation
	_notifying_before_close = true
	before_close.emit()
	_notifying_before_close = false
	if generation != _transition_generation or not is_inside_tree() or not _opened:
		return

	_open_tooltips.erase(self)
	set_process_input(false)
	queue_redraw()
	_state = State.CLOSED
	_update_process_mode()
	if closed.get_connections().is_empty():
		hide()
	open_changed.emit(false)
	if _opened:
		return
	if not closed.get_connections().is_empty():
		closed.emit()


func _set_active_trigger(trigger: Control) -> bool:
	var previous: Control = _active_trigger
	if previous == trigger:
		if trigger != null:
			_requested_trigger_index = _triggers.find(trigger)
			update_position(trigger)
		return false

	if trigger == null:
		_disconnect_active_trigger()
		_requested_trigger_index = -1
	else:
		update_position(trigger)
		_requested_trigger_index = _triggers.find(trigger)
	active_trigger_changed.emit(previous, trigger)
	return true


func _schedule_hover_handoff() -> void:
	# Godot emits exit before enter when crossing adjacent Controls. Resolve on
	# the next event turn so another registered trigger can claim the tooltip.
	_hover_handoff_generation += 1
	var generation: int = _hover_handoff_generation
	call_deferred("_resolve_hover_handoff", generation)


func _cancel_hover_handoff() -> void:
	_hover_handoff_generation += 1


func _resolve_hover_handoff(generation: int) -> void:
	if generation != _hover_handoff_generation or not is_inside_tree():
		return

	var hovered_trigger: Control = _find_trigger_at_position(get_global_mouse_position())
	if hovered_trigger != null:
		_on_trigger_hovered(hovered_trigger)
		return

	if not _is_effectively_hovered():
		_request_close(-1.0, false)


func _find_trigger_at_position(global_point: Vector2) -> Control:
	for trigger in _triggers:
		if not _is_trigger_eligible(trigger):
			continue
		if trigger.get_global_rect().has_point(global_point):
			return trigger
	return null


func _is_trigger_eligible(trigger: Control) -> bool:
	return (
		is_instance_valid(trigger)
		and trigger.is_visible_in_tree()
		and trigger.mouse_filter != Control.MOUSE_FILTER_IGNORE
	)


func _apply_requested_trigger_index() -> void:
	if _triggers.is_empty() or _requested_trigger_index < 0:
		_set_active_trigger(null)
		return

	_requested_trigger_index = mini(_requested_trigger_index, _triggers.size() - 1)
	_set_active_trigger(_triggers[_requested_trigger_index])
