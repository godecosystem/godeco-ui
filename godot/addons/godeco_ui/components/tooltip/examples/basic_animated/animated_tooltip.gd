@tool
class_name GodecoUiAnimatedTooltip
extends GodecoUiTooltip

## Example animated tooltip behavior built on top of GodecoUiTooltip.
## Uses tooltip lifecycle signals and tweens scale + opacity.
##
## Open animation:
## - scale: scale_initial -> scale_end
## - alpha: alpha_initial -> alpha_end
##
## Close animation:
## - scale: current -> scale_initial
## - alpha: current -> alpha_initial
## Then calls hide() when tween completes.

@export_group("Animation")

@export_range(0.01, 2.0, 0.01) var scale_initial: float = 0.9
@export_range(0.01, 2.0, 0.01) var scale_end: float = 1.0
@export_range(0.0, 1.0, 0.01) var alpha_initial: float = 0.0
@export_range(0.0, 1.0, 0.01) var alpha_end: float = 1.0
@export_range(0.01, 1.0, 0.01, "suffix:s") var animation_duration: float = 0.10

var _animation_tween: Tween = null

func _ready() -> void:
	super._ready()

	if not opened.is_connected(_on_opened_animate):
		opened.connect(_on_opened_animate)

	if not closed.is_connected(_on_closed_animate):
		closed.connect(_on_closed_animate)

func _on_opened_animate() -> void:
	_kill_animation_tween()

	# Begin from a collapsed visual state.
	scale = Vector2(scale_initial, scale_initial)
	modulate.a = alpha_initial
	show()

	_animation_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT)
	_animation_tween.tween_property(self, "scale", Vector2(scale_end, scale_end), animation_duration)
	_animation_tween.tween_property(self, "modulate:a", alpha_end, animation_duration)


func _on_closed_animate() -> void:
	_kill_animation_tween()

	_animation_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT)
	_animation_tween.tween_property(self, "scale", Vector2(scale_initial, scale_initial), animation_duration)
	_animation_tween.tween_property(self, "modulate:a", alpha_initial, animation_duration)
	_animation_tween.chain().tween_callback(hide)


func _kill_animation_tween() -> void:
	if _animation_tween != null and _animation_tween.is_running():
		_animation_tween.kill()
