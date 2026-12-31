@tool
extends PanelContainer

@onready var _button_container : HBoxContainer = %ButtonContainer
@onready var _tooltip_label : Label = %Label

func _ready() -> void:
	%GodecoUiTooltip.register_trigger_container(_button_container)

	if not %GodecoUiTooltip.opened_by.is_connected(_on_tooltip_opened_by):
		%GodecoUiTooltip.opened_by.connect(_on_tooltip_opened_by)

func _on_tooltip_opened_by(trigger: Control) -> void:
	_tooltip_label.text = trigger.name
