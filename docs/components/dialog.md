---
title: Dialog
description: Build confirmation prompts, pause menus, and alerts that block background UI input with GodecoUiDialog.
---

<!-- godeco:example -->
[Basic dialog](../../godot/addons/godeco_ui/components/dialog/examples/basic)

## Why use a dialog

Use a dialog when the player needs to confirm an action, read an important message, or interact with a menu before returning to the UI behind it.

While open, `GodecoUiDialog` blocks clicks, taps, and key presses from reaching the UI underneath, keeps keyboard focus inside the dialog, and closes on Escape or outside clicks. You supply the panel, text, and buttons using normal Godot `Control` nodes.

## Set up a dialog

<!-- godeco:steps -->

1. **Add `GodecoUiDialog` to your scene**

   Add a `GodecoUiDialog` node where you want it in your UI, then set its size, anchors, and position just like any other `Control` (for example, centered on screen).

2. **Add your dialog visuals as children**

   Add your own `Control` nodes—such as a `PanelContainer`, message `Label`, and **Confirm** / **Cancel** `Button` nodes—inside the `GodecoUiDialog`.

3. **Choose how to open and close it**

   Either assign a button to `trigger_node_paths` in the Inspector, or open it from a script with `popup()`. Call `dismiss()` when the player presses your **Cancel** or **Close** button.

## Set up triggers

Unlike tooltips and popovers, a dialog does not automatically use its parent as a trigger. You can open it in three ways:

- **Scene triggers:** Add one or more `Control` nodes to `trigger_node_paths` in the Inspector.
- **Runtime triggers:** Call `register_trigger()` and `unregister_trigger()` for buttons or Controls created while the game runs.
- **From code:** Call `popup()` to open the dialog without a trigger, and `dismiss()` to close it.

A `Button` (or any `BaseButton`) opens the dialog when pressed. Any other `Control` opens it on a left click or when activated with `ui_accept` (Enter, Space, or gamepad confirm).

> [!IMPORTANT]
> If you use a plain `Control` (not a `Button`) as a trigger, make sure its **Mouse > Filter** is not set to **Ignore** so it can receive clicks. Set **Focus > Mode** to **All** (or **Click**) if keyboard and gamepad players should be able to activate it too.

## Configure dialog behavior

| Setting | Default | What it does |
| --- | --- | --- |
| `open` | `true` in editor | Previews the dialog in the editor while you design it. When the game runs, the dialog always starts closed; setting `open` at runtime opens or closes it. |
| `disabled` | `false` | Stops the dialog from opening. Turning this on closes the dialog if it is currently open. |
| `close_on_outside_click` | `true` | Closes the dialog when the player clicks or taps outside it (while still blocking that click from hitting UI behind the dialog). |
| `close_on_escape` | `true` | Closes the dialog when the player triggers `ui_cancel` (Escape by default). |
| `trap_focus` | `true` | Keeps keyboard and gamepad focus inside the dialog and restores focus when the dialog closes. |

## Focus and nested dialogs

When the dialog opens, focus moves to its first child `Control` that can receive focus. With `trap_focus` enabled, pressing `Tab` or `Shift+Tab` cycles through the dialog's controls without letting focus escape to buttons behind it.

When the dialog closes, focus returns to the trigger that opened it (if it is still in the scene and focusable). If the dialog was opened from code without a trigger, focus returns to whichever `Control` had focus before the dialog opened.

You can open a second dialog (such as a "Are you sure?" confirmation) or a popover on top of an open dialog. Nested dialogs and popovers close from the top down—so pressing Escape closes the top one first, and closing a parent dialog closes any nested ones inside it.

Use Godot's normal Scene Tree order and `CanvasLayer` nodes to draw a dialog above the UI it covers (and a nested dialog above its parent). Godeco UI does not create or manage `CanvasLayer` nodes for you.

## Signals and animations

| Signal | When it fires |
| --- | --- |
| `before_open` | Right before the dialog starts opening. |
| `opened` | When the dialog opens. Use this to play an enter animation. |
| `opened_by(trigger)` | Reports which trigger `Control` opened the dialog. |
| `before_close` | Right before the dialog starts closing. |
| `closed` | When the dialog closes. Use this to play an exit animation. |
| `open_changed(value)` | Whenever the open state changes (`true` or `false`). |

> [!IMPORTANT]
> By default, the dialog shows and hides itself automatically. If you connect a function to `opened` or `closed` (for example, to play a fade or scale tween), **your script** takes over calling `show()` or `hide()`.

See [Tooltip signals and animations](./tooltip.md#signals-and-animations) for a complete fade-tween script you can adapt for dialogs.

## Add a backdrop

> [!NOTE]
> `GodecoUiDialog` does not draw a dimmed backdrop behind itself. Add your own `ColorRect` or panel in the scene and toggle its visibility with `open_changed`.

Here is a simple script that keeps a `ColorRect` backdrop in sync with a `GodecoUiDialog`:

```gdscript
extends Control

@onready var backdrop: ColorRect = $Backdrop
@onready var dialog: GodecoUiDialog = $Dialog


func _ready() -> void:
	backdrop.visible = dialog.open
	dialog.open_changed.connect(_on_dialog_open_changed)


func _on_dialog_open_changed(is_open: bool) -> void:
	backdrop.visible = is_open
```

## Input limits

> [!WARNING]
> Opening a dialog does **not** pause gameplay (`get_tree().paused`). The dialog blocks outside UI input during Godot's `_input` stage, but it cannot undo input that an earlier `_input` script has already marked as handled.
