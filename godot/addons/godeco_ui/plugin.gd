@tool
extends EditorPlugin

const TOOLTIP_TYPE_NAME: String = "GodecoUiTooltip"
const TOOLTIP_BASE_TYPE: String = "Control"
const TOOLTIP_SCRIPT: Script = preload("res://addons/godeco_ui/components/tooltip/tooltip.gd")
const TOOLTIP_ICON: Texture2D = preload("res://addons/godeco_ui/components/tooltip/tooltip_icon.svg")
const POPOVER_SCRIPT: Script = preload("res://addons/godeco_ui/components/popover/popover.gd")
const POPOVER_ICON: Texture2D = preload("res://addons/godeco_ui/components/popover/popover_icon.svg")
const DIALOG_SCRIPT: Script = preload("res://addons/godeco_ui/components/dialog/dialog.gd")


func _enter_tree() -> void:
	add_custom_type(TOOLTIP_TYPE_NAME, TOOLTIP_BASE_TYPE, TOOLTIP_SCRIPT, TOOLTIP_ICON)
	add_custom_type("GodecoUiPopover", "Control", POPOVER_SCRIPT, POPOVER_ICON)
	add_custom_type("GodecoUiDialog", "Control", DIALOG_SCRIPT, POPOVER_ICON)


func _exit_tree() -> void:
	remove_custom_type(TOOLTIP_TYPE_NAME)
	remove_custom_type("GodecoUiPopover")
	remove_custom_type("GodecoUiDialog")
