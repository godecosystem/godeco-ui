---
title: Dialog
description: Configure modal dialog triggers, dismissal, focus, and input handling.
---

`GodecoUiDialog` is a headless modal Control. Position and size the dialog Control normally, then add your own Controls for its panel and content. It does not require a trigger: call `popup()` to open it and `dismiss()` to close it.

## Triggers

Set `trigger_node_paths` to activate the dialog from scene Controls, or use `register_trigger()` and `unregister_trigger()` for runtime-created Controls. A trigger `BaseButton` opens when pressed; other Controls open on primary click or `ui_accept`. Other Controls must receive GUI input for these activations.

## Behavior settings

| Setting | Default | Behavior |
| --- | --- | --- |
| `open` | `true` in the editor | Previews the dialog in the editor. Runtime instances start closed; setting it at runtime requests opening or closing. |
| `disabled` | `false` | Prevents opening and dismisses the dialog when enabled. |
| `close_on_outside_click` | `true` | Dismisses on outside mouse clicks or screen touches. |
| `close_on_escape` | `true` | Dismisses on `ui_cancel` (normally Escape). |
| `trap_focus` | `true` | Keeps keyboard focus in the dialog and restores focus on close. |

On open, focus moves to the first focusable Control in the dialog. With `trap_focus` enabled, Tab and Shift+Tab cycle through focusable dialog content. When it closes, focus returns to the active trigger if available and focusable, or to the previously focused Control.

Nested dialogs and popovers close from the top down when their parent is dismissed. Use Godot's normal scene and CanvasLayer ordering to place dialogs above the UI they cover; Godeco UI does not manage canvas layers.

## Signals and visibility

`before_open` and `before_close` run before their transitions. `opened_by(trigger)` identifies the trigger that opened the dialog. `open_changed(value)` reports open-state changes.

Without an `opened` listener, the dialog shows itself when open; without a `closed` listener, it hides itself when closed. Connect those signals when taking responsibility for visibility or animation.

> [!NOTE]
> A dialog does not draw a backdrop. Supply any backdrop visuals as part of your own UI.

> [!WARNING]
> A dialog does not pause gameplay. It handles relevant outside input during Godot's `_input` stage, but cannot undo input that an earlier `_input` handler has already marked as handled.
