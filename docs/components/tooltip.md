---
title: Tooltip
description: Configure tooltip triggers, visibility behavior, and positioning.
---

`GodecoUiTooltip` is a headless floating Control. Add it beneath a trigger Control and add your own Control content beneath the tooltip. The default trigger path is the parent (`..`). The tooltip supplies interaction and positioning, not a built-in visual panel.

## Triggers

By default, hovering or focusing the trigger opens the tooltip; leaving or unfocusing it closes the tooltip. Use `trigger_node_paths` to set the trigger Controls explicitly. `trigger_container_paths` registers each direct Control child of the listed containers.

For Controls created at runtime, use `register_trigger()` and `unregister_trigger()`. Use `register_trigger_container()` and `unregister_trigger_container()` to track a container's existing and future direct Control children. Explicit registrations persist when the tooltip or trigger re-enters the scene tree.

`current_trigger_index` selects the active registered trigger; `-1` means no active trigger. `get_active_trigger()` returns the active Control. Set `position_node` to use a different Control as the position anchor; triggers continue to govern opening and closing. If the position node is unset or leaves the scene tree, positioning falls back to the active trigger.

## Behavior settings

| Setting | Default | Behavior |
| --- | --- | --- |
| `open` | `true` in the editor | At runtime, reads the resolved open state and can be set to request opening or closing. Editor preview state resets at runtime. |
| `disabled` | `false` | Prevents opening and immediately closes an open tooltip when enabled. |
| `open_delay` | `0` seconds | Wait after a trigger is entered or focused before opening. |
| `close_delay` | `0` seconds | Wait after the trigger is left or unfocused before closing. |
| `close_on_click` | `false` | Closes an open tooltip when a trigger receives a mouse-button press. |
| `hover_bridge` | `true` | Keeps the tooltip open while the pointer crosses the gap between its trigger and content. |
| `hover_bridge_handoff_delay` | `0.05` seconds | Delay before another trigger can take over while the pointer is in an existing tooltip's bridge. |
| `debug_hover_bridge` | `false` | Draws the internal hover-bridge polygon for debugging. |

`popup()` and `dismiss()` request opening or closing. An active registered trigger is required for `popup()` to open the tooltip. An optional delay argument overrides the corresponding configured delay; when omitted, `open_delay` or `close_delay` is used. At runtime, `open` is false during the opening delay and remains true through the closing delay.

## Signals and visibility

The tooltip emits `before_open` and `before_close` before the corresponding transition. `opened_by(trigger)` reports the trigger that opened it or became active while it was open. `active_trigger_changed(previous, current)` reports a change of active trigger, and `open_changed(value)` reports a resolved state change.

Without an `opened` listener, the tooltip shows itself when open; without a `closed` listener, it hides itself when closed. Connect `opened` or `closed` when taking responsibility for showing, hiding, or animating your own content. Those signals are emitted when connected. The inherited `position_changed` signal is emitted after a positioning update.

For side, alignment, offset, and collision settings shared with popovers, see [Floating positioning](../positioning/floating-positioning.md).
