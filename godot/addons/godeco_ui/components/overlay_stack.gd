extends RefCounted

static var _items: Array[Control] = []
static var _parents: Dictionary[Control, Control] = {}
static var _modals: Array[Control] = []
static var _event: InputEvent
static var _event_frame: int = -1
static var _event_viewport: int = 0
static var _event_top: Control


static func add(item: Control, trigger: Control, modal: bool) -> void:
	update_parent(item, trigger)
	_items.append(item)
	if modal:
		_modals.append(item)


static func update_parent(item: Control, trigger: Control) -> void:
	_parents.erase(item)
	var parent: Control = null
	for index in range(_items.size() - 1, -1, -1):
		var candidate: Control = _items[index]
		if not is_instance_valid(candidate) or candidate == item or candidate.get_viewport() != item.get_viewport() or is_child_of(candidate, item):
			continue
		if candidate.is_ancestor_of(item) or (is_instance_valid(trigger) and (candidate == trigger or candidate.is_ancestor_of(trigger))):
			parent = candidate
			break
	if parent != null:
		_parents[item] = parent


static func remove(item: Control) -> void:
	_items.erase(item)
	_modals.erase(item)
	_parents.erase(item)


static func top(viewport: Viewport) -> Control:
	for index in range(_items.size() - 1, -1, -1):
		var item: Control = _items[index]
		if is_instance_valid(item) and item.is_inside_tree() and item.get_viewport() == viewport:
			return item
	return null


static func top_for_event(viewport: Viewport, event: InputEvent) -> Control:
	if _event != event or _event_frame != Engine.get_process_frames() or _event_viewport != viewport.get_instance_id():
		_event = event
		_event_frame = Engine.get_process_frames()
		_event_viewport = viewport.get_instance_id()
		_event_top = top(viewport)
	return _event_top


static func modal(viewport: Viewport) -> Control:
	for index in range(_modals.size() - 1, -1, -1):
		var item: Control = _modals[index]
		if is_instance_valid(item) and item.is_inside_tree() and item.get_viewport() == viewport:
			return item
	return null


static func contains_point(control: Control, viewport_point: Vector2) -> bool:
	var local_point: Vector2 = control.get_global_transform_with_canvas().affine_inverse() * viewport_point
	return Rect2(Vector2.ZERO, control.size).has_point(local_point)


static func close_children(parent: Control, force: bool = false) -> bool:
	var items: Array[Control] = _items.duplicate()
	items.reverse()
	for item in items:
		if not is_instance_valid(item) or not is_child_of(item, parent):
			continue
		if not item.has_method("dismiss") or not item.has_method("_force_close"):
			push_error("Godeco UI overlay is missing its close methods.")
			return false
		if force:
			item.call("_force_close")
		else:
			item.call("dismiss")
		if _items.has(item):
			return false
	return true


static func is_child_of(item: Control, parent: Control) -> bool:
	var current: Control = _parents.get(item)
	while is_instance_valid(current):
		if current == parent:
			return true
		current = _parents.get(current)
	return false
