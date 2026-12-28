@tool
extends Control

@onready var backdrop: ColorRect = $Backdrop
@onready var dialog: GodecoUiDialog = $Dialog


func _ready() -> void:
	backdrop.visible = dialog.open
	dialog.open_changed.connect(_on_dialog_open_changed)
	dialog.tree_exiting.connect(backdrop.hide)
	if Engine.is_editor_hint():
		dialog.visibility_changed.connect(_sync_editor_preview)


func _on_dialog_open_changed(is_open: bool) -> void:
	backdrop.visible = is_open


func _sync_editor_preview() -> void:
	backdrop.visible = dialog.visible
