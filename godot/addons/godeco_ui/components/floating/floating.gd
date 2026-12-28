@tool
@abstract
class_name GodecoUiFloating
extends Control

## Abstract base class for all anchored floating elements (Tooltip, Popover, etc.).
##
## Owns positioning math: side placement, cross-axis alignment, offset, and
## viewport-aware collision avoidance (boundary clamping).
## All visual work (tweens, animations) belongs in consumer scripts
## connected to the emitted signals.


# ── Enums ─────────────────────────────────────────────────────────────────────

## Alignment along the cross axis (perpendicular to [member side]).
## For TOP/BOTTOM sides this is the horizontal axis.
## For LEFT/RIGHT sides this is the vertical axis.
enum ALIGN {
	## Align the floating element to the start edge of the anchor.
	START,
	## Center the floating element along the anchor's cross axis.
	CENTER,
	## Align the floating element to the end edge of the anchor.
	END,
}

## The side of the anchor node the floating element appears on.
enum SIDE {
	TOP,
	BOTTOM,
	LEFT,
	RIGHT,
}


# ── Exports ───────────────────────────────────────────────────────────────────

@export_group("Positioning")

## Which side of the anchor the floating element appears on.
@export var side: SIDE = SIDE.BOTTOM:
	set(value):
		side = value
		if is_node_ready():
			_notify_position_changed()

## Gap in pixels between the anchor edge and this element.
@export_range(0.0, 32.0, 1.0, "or_less", "or_greater", "suffix:px") var side_offset: float = 4.0:
	set(value):
		side_offset = value
		if is_node_ready():
			_notify_position_changed()

## Alignment of this element along the cross axis of the anchor.
@export var align: ALIGN = ALIGN.CENTER:
	set(value):
		align = value
		if is_node_ready():
			_notify_position_changed()

## Additional pixel offset applied after alignment along the cross axis.
@export_range(-32.0, 32.0, 1.0, "or_less", "or_greater", "suffix:px") var align_offset: float = 0.0:
	set(value):
		align_offset = value
		if is_node_ready():
			_notify_position_changed()


@export_group("Collision")

## Bounds used for collision avoidance. Defaults to the viewport when null.
@export var collision_boundary: Control = null:
	set(value):
		collision_boundary = value
		if is_node_ready():
			_notify_position_changed()

## Inset padding (pixels) applied inside the collision boundary.
## Prevents the floating element from touching the boundary edge.
## Example: a 300x300 viewport with padding 8 produces an effective
## collision area from (8, 8) to (292, 292).
@export var collision_padding: float = 8.0:
	set(value):
		collision_padding = value
		if is_node_ready():
			_notify_position_changed()


# ── Signals ───────────────────────────────────────────────────────────────────

## Emitted whenever any positioning property changes.
## Emitted after the position has been updated.
signal position_changed()


# ── Internal state ───────────────────────────────────────────────────────────

var _active_trigger: Control = null
@onready var _primary_child: Control = _get_primary_child_control()
var _updating_primary_child_layout: bool = false
var _last_anchor_rect: Rect2
var _last_boundary_rect: Rect2


func _init() -> void:
	if not child_entered_tree.is_connected(_on_floating_child_entered):
		child_entered_tree.connect(_on_floating_child_entered)
	if not child_order_changed.is_connected(_on_floating_child_order_changed):
		child_order_changed.connect(_on_floating_child_order_changed)


func _ready() -> void:
	# Floating nodes must not participate in parent Container layout.
	top_level = true
	_collapse_root_rect()
	_refresh_primary_child()
	_apply_child_anchor_for_side()
	_bind_primary_child_layout_signals()
	set_process(Engine.is_editor_hint())
	update_configuration_warnings()
	_refresh_anchor_tracking()
	if is_instance_valid(_active_trigger):
		update_position(_active_trigger)


func _on_floating_child_order_changed() -> void:
	_refresh_primary_child()
	update_configuration_warnings()
	_refresh_anchor_tracking()
	_call_deferred_reposition()


func _exit_tree() -> void:
	_disconnect_primary_child_layout_signals()
	_disconnect_active_trigger()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_collapse_root_rect()
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		return
	var anchor: Control = _resolve_position_anchor(_active_trigger)
	var anchor_rect := Rect2(anchor.global_position, anchor.size)
	if Engine.is_editor_hint() or anchor_rect != _last_anchor_rect or _get_boundary_rect() != _last_boundary_rect:
		update_position(_active_trigger)


# ── Public API ────────────────────────────────────────────────────────────────

## Compute and return the global position this element should occupy when
## anchored to [param anchor]. Collision avoidance is applied automatically.
## Safe to call from the editor.
func compute_position(anchor: Control) -> Vector2:
	var anchor_rect: Rect2 = Rect2(anchor.global_position, anchor.size)
	var floating_size: Vector2 = _get_floating_size()
	var boundary: Rect2 = _get_padded_boundary_rect(_get_boundary_rect())
	var offsets: Vector2 = _get_effective_offsets(anchor_rect, floating_size, boundary, false)
	var pos: Vector2 = _compute_raw_position(anchor_rect, offsets.x, offsets.y)
	return _apply_collision(pos, floating_size, boundary)


## Move this node to the computed position relative to [param anchor].
## Call this after any layout change or whenever the anchor moves.
func update_position(anchor: Control) -> void:
	if anchor == null or not is_instance_valid(anchor):
		return
	_refresh_anchor_tracking(anchor)
	var position_anchor: Control = _resolve_position_anchor(anchor)
	global_position = compute_position(position_anchor)
	_last_anchor_rect = Rect2(position_anchor.global_position, position_anchor.size)
	_last_boundary_rect = _get_boundary_rect()
	if Engine.is_editor_hint():
		queue_redraw()


func _resolve_position_anchor(anchor: Control) -> Control:
	return anchor


func _notify_position_changed() -> void:
	_bind_primary_child_layout_signals()
	_apply_child_anchor_for_side()
	_refresh_anchor_tracking()
	var anchor: Control = _get_effective_anchor()
	if anchor != null:
		_log_invalid_offsets(_resolve_position_anchor(anchor))
		update_position(anchor)
	position_changed.emit()
	if Engine.is_editor_hint():
		queue_redraw()


# ── Private helpers ───────────────────────────────────────────────────────────

func _collapse_root_rect() -> void:
	custom_minimum_size = Vector2.ZERO
	if not size.is_zero_approx():
		size = Vector2.ZERO


func _get_boundary_rect() -> Rect2:
	if collision_boundary != null and is_instance_valid(collision_boundary):
		return Rect2(collision_boundary.global_position, collision_boundary.size)
	if Engine.is_editor_hint():
		return _get_project_viewport_rect()
	var vp: Viewport = get_viewport()
	if vp == null:
		return _get_project_viewport_rect()
	return vp.get_visible_rect()


func _get_project_viewport_rect() -> Rect2:
	var viewport_width: int = int(ProjectSettings.get_setting("display/window/size/viewport_width"))
	var viewport_height: int = int(ProjectSettings.get_setting("display/window/size/viewport_height"))
	return Rect2(Vector2.ZERO, Vector2(viewport_width, viewport_height))


func _get_padded_boundary_rect(boundary: Rect2) -> Rect2:
	return Rect2(
		boundary.position.x + collision_padding,
		boundary.position.y + collision_padding,
		maxf(0.0, boundary.size.x - collision_padding * 2.0),
		maxf(0.0, boundary.size.y - collision_padding * 2.0),
	)


func _get_floating_rect() -> Rect2:
	return Rect2(Vector2.ZERO, _get_floating_size())


func _get_floating_size() -> Vector2:
	if _primary_child != null and is_instance_valid(_primary_child):
		return Vector2(maxf(0.0, _primary_child.size.x), maxf(0.0, _primary_child.size.y))
	var max_x: float = maxf(0.0, size.x)
	var max_y: float = maxf(0.0, size.y)
	for child: Node in get_children():
		if not child is Control:
			continue
		var control: Control = child as Control
		max_x = maxf(max_x, control.position.x + control.size.x)
		max_y = maxf(max_y, control.position.y + control.size.y)
	return Vector2(max_x, max_y)


func _on_floating_child_entered(_node: Node) -> void:
	_refresh_primary_child()
	update_configuration_warnings()
	_bind_primary_child_layout_signals()
	_apply_child_anchor_for_side()
	_refresh_anchor_tracking()
	_call_deferred_reposition()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	var control_count: int = 0
	for child: Node in get_children():
		if child is Control:
			control_count += 1
	if control_count == 0:
		warnings.append("This node requires a Control child to display content. Add a Control node (e.g. PanelContainer or Label) as a child.")
	elif control_count > 1:
		warnings.append("This node only supports a single Control child. It is recommended to wrap any additional Control nodes inside a single Control so that this node can properly position and size them.")
	return warnings


func _get_primary_child_control() -> Control:
	for child: Node in get_children():
		if child is Control:
			return child as Control
	return null


func _bind_primary_child_layout_signals() -> void:
	if _primary_child == null or not is_instance_valid(_primary_child):
		return
	if not _primary_child.resized.is_connected(_on_primary_child_layout_changed):
		_primary_child.resized.connect(_on_primary_child_layout_changed)
	if not _primary_child.item_rect_changed.is_connected(_on_primary_child_layout_changed):
		_primary_child.item_rect_changed.connect(_on_primary_child_layout_changed)


func _disconnect_primary_child_layout_signals() -> void:
	if _primary_child == null or not is_instance_valid(_primary_child):
		return
	if _primary_child.resized.is_connected(_on_primary_child_layout_changed):
		_primary_child.resized.disconnect(_on_primary_child_layout_changed)
	if _primary_child.item_rect_changed.is_connected(_on_primary_child_layout_changed):
		_primary_child.item_rect_changed.disconnect(_on_primary_child_layout_changed)


func _refresh_primary_child() -> void:
	if not is_node_ready():
		return
	var next_primary_child: Control = _get_primary_child_control()
	if next_primary_child == _primary_child:
		return
	_disconnect_primary_child_layout_signals()
	_primary_child = next_primary_child
	_bind_primary_child_layout_signals()


func _apply_child_anchor_for_side() -> void:
	if _updating_primary_child_layout:
		return
	if _primary_child == null or not is_instance_valid(_primary_child):
		return
	_updating_primary_child_layout = true
	var preset_mode: int = Control.PRESET_MODE_KEEP_SIZE
	var preset: int = Control.PRESET_CENTER
	match side:
		SIDE.BOTTOM:
			match align:
				ALIGN.START:
					preset = Control.PRESET_TOP_LEFT
				ALIGN.CENTER:
					preset = Control.PRESET_CENTER_TOP
				ALIGN.END:
					preset = Control.PRESET_TOP_RIGHT
		SIDE.RIGHT:
			match align:
				ALIGN.START:
					preset = Control.PRESET_TOP_LEFT
				ALIGN.CENTER:
					preset = Control.PRESET_CENTER_LEFT
				ALIGN.END:
					preset = Control.PRESET_BOTTOM_LEFT
		SIDE.TOP:
			match align:
				ALIGN.START:
					preset = Control.PRESET_BOTTOM_LEFT
				ALIGN.CENTER:
					preset = Control.PRESET_CENTER_BOTTOM
				ALIGN.END:
					preset = Control.PRESET_BOTTOM_RIGHT
		SIDE.LEFT:
			match align:
				ALIGN.START:
					preset = Control.PRESET_TOP_RIGHT
				ALIGN.CENTER:
					preset = Control.PRESET_CENTER_RIGHT
				ALIGN.END:
					preset = Control.PRESET_BOTTOM_RIGHT
	_primary_child.set_anchors_and_offsets_preset(preset, preset_mode)
	_updating_primary_child_layout = false


func _on_primary_child_layout_changed() -> void:
	if _updating_primary_child_layout:
		return
	# Re-apply side preset after size/layout changes so center presets use
	# up-to-date child dimensions (important in editor + container flows).
	_apply_child_anchor_for_side()
	var anchor: Control = _get_effective_anchor()
	if anchor != null:
		update_position(anchor)


func _call_deferred_reposition() -> void:
	call_deferred("_deferred_reposition")


func _deferred_reposition() -> void:
	_refresh_anchor_tracking()
	var anchor: Control = _get_effective_anchor()
	if anchor != null:
		update_position(anchor)


func _get_effective_anchor() -> Control:
	if _active_trigger != null and is_instance_valid(_active_trigger):
		return _active_trigger
	var parent: Node = get_parent()
	if parent is Control:
		return parent as Control
	return null


func _refresh_anchor_tracking(anchor: Control = null) -> void:
	var next_anchor: Control = anchor
	if next_anchor == null:
		next_anchor = _get_effective_anchor()
	if _active_trigger == next_anchor:
		return
	_disconnect_active_trigger()
	_active_trigger = next_anchor
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		return
	if not _active_trigger.item_rect_changed.is_connected(_on_active_trigger_layout_changed):
		_active_trigger.item_rect_changed.connect(_on_active_trigger_layout_changed)
	if not _active_trigger.resized.is_connected(_on_active_trigger_layout_changed):
		_active_trigger.resized.connect(_on_active_trigger_layout_changed)


func _disconnect_active_trigger() -> void:
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		_active_trigger = null
		return
	if _active_trigger.item_rect_changed.is_connected(_on_active_trigger_layout_changed):
		_active_trigger.item_rect_changed.disconnect(_on_active_trigger_layout_changed)
	if _active_trigger.resized.is_connected(_on_active_trigger_layout_changed):
		_active_trigger.resized.disconnect(_on_active_trigger_layout_changed)
	_active_trigger = null


func _on_active_trigger_layout_changed() -> void:
	if _active_trigger == null or not is_instance_valid(_active_trigger):
		return
	update_position(_active_trigger)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var p: Vector2 = pivot_offset
	var arm: float = 8.0
	var color: Color = Color(1.0, 0.35, 0.2, 0.95)
	draw_line(p + Vector2(-arm, 0.0), p + Vector2(arm, 0.0), color, 1.5)
	draw_line(p + Vector2(0.0, -arm), p + Vector2(0.0, arm), color, 1.5)
	draw_circle(p, 2.5, color)


func _get_effective_offsets(anchor_rect: Rect2, floating_size: Vector2, boundary: Rect2, log_errors: bool) -> Vector2:
	var effective_side_offset: float = _get_clamped_side_offset(anchor_rect, floating_size, boundary)
	var effective_align_offset: float = _get_clamped_align_offset(anchor_rect, floating_size, boundary)

	if log_errors and not is_equal_approx(effective_side_offset, side_offset):
		push_warning("GodecoUiFloating: side_offset pushes the floating element outside the collision boundary. Clamping to the nearest valid value.")

	if log_errors and not is_equal_approx(effective_align_offset, align_offset):
		push_warning("GodecoUiFloating: align_offset pushes the floating element outside the collision boundary. Clamping to the nearest valid value.")

	return Vector2(effective_side_offset, effective_align_offset)


func _log_invalid_offsets(anchor: Control) -> void:
	var floating_rect: Rect2 = _get_floating_rect()
	var anchor_rect: Rect2 = Rect2(anchor.global_position, anchor.size)
	var boundary: Rect2 = _get_padded_boundary_rect(_get_boundary_rect())
	_get_effective_offsets(anchor_rect, floating_rect.size, boundary, true)


func _get_clamped_side_offset(anchor_rect: Rect2, floating_size: Vector2, boundary: Rect2) -> float:
	var local_rect: Rect2 = _get_content_local_rect(floating_size)
	var boundary_end: Vector2 = boundary.position + boundary.size
	var min_side_offset: float = 0.0
	var max_side_offset: float = 0.0
	match side:
		SIDE.TOP:
			# root y = anchor_top - side_offset, content y = root y + local_rect.position.y
			min_side_offset = anchor_rect.position.y + local_rect.position.y + local_rect.size.y - boundary_end.y
			max_side_offset = anchor_rect.position.y + local_rect.position.y - boundary.position.y
		SIDE.BOTTOM:
			# root y = anchor_bottom + side_offset, content y = root y + local_rect.position.y
			min_side_offset = boundary.position.y - (anchor_rect.position.y + anchor_rect.size.y + local_rect.position.y)
			max_side_offset = boundary_end.y - (anchor_rect.position.y + anchor_rect.size.y + local_rect.position.y + local_rect.size.y)
		SIDE.LEFT:
			# root x = anchor_left - side_offset, content x = root x + local_rect.position.x
			min_side_offset = anchor_rect.position.x + local_rect.position.x + local_rect.size.x - boundary_end.x
			max_side_offset = anchor_rect.position.x + local_rect.position.x - boundary.position.x
		SIDE.RIGHT:
			# root x = anchor_right + side_offset, content x = root x + local_rect.position.x
			min_side_offset = boundary.position.x - (anchor_rect.position.x + anchor_rect.size.x + local_rect.position.x)
			max_side_offset = boundary_end.x - (anchor_rect.position.x + anchor_rect.size.x + local_rect.position.x + local_rect.size.x)
	if max_side_offset < min_side_offset:
		max_side_offset = min_side_offset
	return clampf(side_offset, min_side_offset, max_side_offset)


func _get_clamped_align_offset(anchor_rect: Rect2, floating_size: Vector2, boundary: Rect2) -> float:
	var local_rect: Rect2 = _get_content_local_rect(floating_size)
	var boundary_end: Vector2 = boundary.position + boundary.size
	match side:
		SIDE.TOP, SIDE.BOTTOM:
			var base_x: float = _cross_axis(anchor_rect.position.x, anchor_rect.size.x, 0.0)
			var content_base_x: float = base_x + local_rect.position.x
			var min_offset_x: float = boundary.position.x - content_base_x
			var max_offset_x: float = boundary_end.x - (content_base_x + local_rect.size.x)
			return clampf(align_offset, min_offset_x, max_offset_x)
		SIDE.LEFT, SIDE.RIGHT:
			var base_y: float = _cross_axis(anchor_rect.position.y, anchor_rect.size.y, 0.0)
			var content_base_y: float = base_y + local_rect.position.y
			var min_offset_y: float = boundary.position.y - content_base_y
			var max_offset_y: float = boundary_end.y - (content_base_y + local_rect.size.y)
			return clampf(align_offset, min_offset_y, max_offset_y)
	return align_offset


func _compute_raw_position(anchor_rect: Rect2, side_offset_value: float, align_offset_value: float) -> Vector2:
	var pos: Vector2 = Vector2.ZERO
	match side:
		SIDE.BOTTOM:
			pos.y = anchor_rect.position.y + anchor_rect.size.y + side_offset_value
			pos.x = _cross_axis(anchor_rect.position.x, anchor_rect.size.x, align_offset_value)
		SIDE.TOP:
			pos.y = anchor_rect.position.y - side_offset_value
			pos.x = _cross_axis(anchor_rect.position.x, anchor_rect.size.x, align_offset_value)
		SIDE.RIGHT:
			pos.x = anchor_rect.position.x + anchor_rect.size.x + side_offset_value
			pos.y = _cross_axis(anchor_rect.position.y, anchor_rect.size.y, align_offset_value)
		SIDE.LEFT:
			pos.x = anchor_rect.position.x - side_offset_value
			pos.y = _cross_axis(anchor_rect.position.y, anchor_rect.size.y, align_offset_value)
	return pos


func _cross_axis(anchor_origin: float, anchor_extent: float, align_offset_value: float) -> float:
	match align:
		ALIGN.START:
			return anchor_origin + align_offset_value
		ALIGN.CENTER:
			return anchor_origin + anchor_extent * 0.5 + align_offset_value
		ALIGN.END:
			return anchor_origin + anchor_extent + align_offset_value
	return anchor_origin


func _apply_collision(pos: Vector2, floating_size: Vector2, boundary: Rect2) -> Vector2:
	var result: Vector2 = pos
	var boundary_end: Vector2 = boundary.position + boundary.size
	var content_rect: Rect2 = _get_content_rect_from_root(result, floating_size)

	if content_rect.position.x < boundary.position.x:
		result.x += boundary.position.x - content_rect.position.x
	elif content_rect.position.x + content_rect.size.x > boundary_end.x:
		result.x -= (content_rect.position.x + content_rect.size.x) - boundary_end.x

	content_rect = _get_content_rect_from_root(result, floating_size)
	if content_rect.position.y < boundary.position.y:
		result.y += boundary.position.y - content_rect.position.y
	elif content_rect.position.y + content_rect.size.y > boundary_end.y:
		result.y -= (content_rect.position.y + content_rect.size.y) - boundary_end.y

	return result


func _get_content_rect_from_root(root_pos: Vector2, floating_size: Vector2) -> Rect2:
	var local_rect: Rect2 = _get_content_local_rect(floating_size)
	return Rect2(root_pos + local_rect.position, local_rect.size)


func _get_content_local_rect(floating_size: Vector2) -> Rect2:
	if _primary_child != null:
		return Rect2(_primary_child.position, _primary_child.size)
	return Rect2(_get_content_local_origin(floating_size), floating_size)


func _get_content_local_origin(floating_size: Vector2) -> Vector2:
	match side:
		SIDE.BOTTOM:
			match align:
				ALIGN.START:
					return Vector2(0.0, 0.0)
				ALIGN.CENTER:
					return Vector2(-floating_size.x * 0.5, 0.0)
				ALIGN.END:
					return Vector2(-floating_size.x, 0.0)
		SIDE.TOP:
			match align:
				ALIGN.START:
					return Vector2(0.0, -floating_size.y)
				ALIGN.CENTER:
					return Vector2(-floating_size.x * 0.5, -floating_size.y)
				ALIGN.END:
					return Vector2(-floating_size.x, -floating_size.y)
		SIDE.RIGHT:
			match align:
				ALIGN.START:
					return Vector2(0.0, 0.0)
				ALIGN.CENTER:
					return Vector2(0.0, -floating_size.y * 0.5)
				ALIGN.END:
					return Vector2(0.0, -floating_size.y)
		SIDE.LEFT:
			match align:
				ALIGN.START:
					return Vector2(-floating_size.x, 0.0)
				ALIGN.CENTER:
					return Vector2(-floating_size.x, -floating_size.y * 0.5)
				ALIGN.END:
					return Vector2(-floating_size.x, -floating_size.y)
	return Vector2.ZERO
