---
title: Tooltip
description: Show hover and focus hints beside any Control with GodecoUiTooltip.
---

<!-- godeco:example -->
[Basic tooltip](../../godot/addons/godeco_ui/components/tooltip/examples/basic)

## Why use a tooltip

Use a tooltip to explain a button, icon, or setting without taking up screen space until the player hovers over it or selects it with a keyboard or gamepad.

`GodecoUiTooltip` handles when the tooltip opens, when it closes, and how it stays inside the screen. It does not draw a panel or box—you add your own `Control` nodes underneath it for the visuals.

## Set up a tooltip

<!-- godeco:steps -->

1. **Add `GodecoUiTooltip` under your trigger**

   Add a `GodecoUiTooltip` node as a child of the `Button` or other `Control` that should open it. By default, the tooltip uses its parent (`..`) as its trigger.

2. **Add your tooltip visuals as a child**

   Add a `Control` node—such as a `PanelContainer` with a `Label` inside—as a direct child of `GodecoUiTooltip`. That first direct `Control` child sets the tooltip's size.

3. **Preview and adjust placement**

   In the editor, `open` starts as `true` so you can see where the tooltip appears while designing your UI. Adjust `side`, `side_offset`, and alignment in the Inspector. When the game runs, the tooltip automatically starts closed.

## Set up triggers

By default, moving the mouse over the trigger or focusing it with the keyboard or gamepad opens the tooltip, and moving away or unfocusing closes it. You can also share one tooltip across multiple triggers:

- **Scene nodes:** Add triggers to `trigger_node_paths` in the Inspector.
- **Containers of triggers:** Add a container (like an `HBoxContainer` toolbar) to `trigger_container_paths` so every direct `Control` child inside it becomes a trigger.
- **Nodes created at runtime:** Call `register_trigger()` and `unregister_trigger()` for individual Controls, or `register_trigger_container()` and `unregister_trigger_container()` to automatically track a container's current and future direct `Control` children. Explicitly registered triggers stay registered even if the tooltip or trigger leaves and re-enters the scene tree.

Clicking a trigger does not keep its tooltip open after the mouse moves away, even if the button still has focus. Keyboard or gamepad focus keeps the tooltip open until the trigger loses focus.

Use `current_trigger_index` to pick which registered trigger is active (`-1` means none), or call `get_active_trigger()` from code to see which `Control` opened the tooltip.

If you want the tooltip to appear next to a different `Control` than the one the player hovered over, assign that node to `position_node`. Your registered triggers still control when the tooltip opens and closes. If `position_node` is empty or removed from the scene tree, the tooltip falls back to the active trigger.

## Configure tooltip behavior

| Setting | Default | What it does |
| --- | --- | --- |
| `open` | `true` in editor | Previews the tooltip in the editor. At runtime, it starts closed, reports whether the tooltip is currently open, and can be set to open or close it. |
| `disabled` | `false` | Stops the tooltip from opening. Turning this on closes the tooltip right away if it is open. |
| `open_delay` | `0` s | Waits this many seconds after the player hovers over or focuses a trigger before opening. |
| `close_delay` | `0` s | Waits this many seconds after the player leaves or unfocuses a trigger before closing. |
| `close_on_click` | `false` | Closes an open tooltip when the player clicks a trigger with the mouse. |
| `hover_bridge` | `true` | Keeps the tooltip open while the player moves the mouse across the small gap between the trigger and the tooltip content. |
| `hover_bridge_handoff_delay` | `0.05` s | Brief pause before a nearby trigger can take over while the mouse is crossing the gap toward an open tooltip. |
| `debug_hover_bridge` | `false` | Draws the invisible hover-bridge area on screen so you can inspect mouse movement while debugging. |

## Open and close from code

Call `popup()` to open the tooltip and `dismiss()` to close it. The tooltip must have an active registered trigger for `popup()` to open it.

You can pass a custom delay in seconds—such as `popup(0.2)` or `dismiss(0.0)`—to override `open_delay` or `close_delay` for that call. At runtime, `open` stays `false` while waiting out `open_delay` and stays `true` until `close_delay` finishes.

## Signals and animations

| Signal | When it fires |
| --- | --- |
| `before_open` | Right before the tooltip starts opening. |
| `opened` | When the tooltip opens. Use this to play an enter animation. |
| `opened_by(trigger)` | When a trigger opens the tooltip, or when another trigger takes over while it is already open. |
| `before_close` | Right before the tooltip starts closing. |
| `closed` | When the tooltip finishes closing. Use this to play an exit animation. |
| `open_changed(value)` | Whenever the tooltip's open state changes (`true` or `false`). |
| `active_trigger_changed(previous, current)` | Whenever a different registered trigger becomes active. |
| `position_changed` | Inherited from floating positioning; fires after the tooltip updates its screen position. |

> [!IMPORTANT]
> By default, the tooltip shows and hides itself automatically. As soon as you connect a function to `opened`, **your script** is responsible for calling `show()`. Likewise, if you connect a function to `closed`, **your script** is responsible for calling `hide()`.

This example fades a tooltip in and out using named functions connected to `opened` and `closed`:

```gdscript
extends Control

@onready var tooltip: GodecoUiTooltip = $Button/GodecoUiTooltip
var _tween: Tween


func _ready() -> void:
	tooltip.opened.connect(_on_tooltip_opened)
	tooltip.closed.connect(_on_tooltip_closed)


func _on_tooltip_opened() -> void:
	_stop_tween()
	tooltip.modulate.a = 0.0
	tooltip.show()
	_tween = create_tween()
	_tween.tween_property(tooltip, "modulate:a", 1.0, 0.12)


func _on_tooltip_closed() -> void:
	_stop_tween()
	_tween = create_tween()
	_tween.tween_property(tooltip, "modulate:a", 0.0, 0.10)
	_tween.tween_callback(tooltip.hide)


func _stop_tween() -> void:
	if _tween != null and _tween.is_running():
		_tween.kill()
```

For settings that control which side the tooltip appears on, how it aligns, and how it stays inside the screen, see [Floating positioning](../positioning/floating-positioning.md).
