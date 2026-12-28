@tool
extends PanelContainer

func _ready() -> void:
	%GodecoUiTooltip.register_trigger_container(%Container)

	# Explicit registration can safely overlap container tracking.
	var first_trigger: Control = %Container.get_child(0) as Control
	%GodecoUiTooltip.register_trigger(first_trigger)

	if not %GodecoUiTooltip.opened_by.is_connected(_on_tooltip_opened_by):
		%GodecoUiTooltip.opened_by.connect(_on_tooltip_opened_by)

func _on_tooltip_opened_by(trigger: Control) -> void:
	var label: Label = %GodecoUiTooltip.get_node("Label")
	label.text = trigger.name
