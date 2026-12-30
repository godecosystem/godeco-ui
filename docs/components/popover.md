---
title: Popover
description: Configure popover triggers, dismissal, focus, and positioning.
---

`GodecoUiPopover` is a headless floating Control for interactive content. Add it beneath a trigger Control and place your own Control content beneath it. The default trigger is its parent (`..`); the popover does not provide a built-in visual panel.

## Triggers

A `BaseButton` trigger opens the popover when pressed. Other Control triggers open on primary click or `ui_accept`; they must receive GUI input, and keyboard activation requires a focus mode that permits focus.

Use `trigger_node_paths` to configure trigger Controls and `trigger_container_paths` to use each listed container's direct Control children. For runtime-created Controls, use `register_trigger()` or `unregister_trigger()`. Use `register_trigger_container()` or `unregister_trigger_container()` to track existing and future direct Control children. Explicit registrations persist across scene-tree re-entry.

`current_trigger_index` selects the active trigger; `-1` means no active trigger. `get_active_trigger()` returns the active Control. An optional `position_node` changes the position anchor without changing which Controls activate the popover. If no trigger is available, a valid position node can serve as the anchor for `popup()`.

## Behavior settings

| Setting | Default | Behavior |
| --- | --- | --- |
| `open` | `false` | Previews the popover in the editor and opens or closes it at runtime; runtime instances start closed. |
| `disabled` | `false` | Prevents opening and closes an open popover when enabled. |
| `close_on_outside_click` | `true` | Dismisses on an outside mouse click or screen touch. |
| `close_on_escape` | `true` | Dismisses on `ui_cancel` (normally Escape). |
| `trap_focus` | `true` | Keeps keyboard focus within the open popover and returns focus to its trigger when it closes. |
| `cycle_open_trigger` | `true` | Activating the already-open trigger closes the popover. When disabled, that activation leaves it open. |

Activating a different registered trigger while the popover is open changes its active trigger and anchor without closing it. `popup()` and `dismiss()` open and close it programmatically. Dismissing a popover also closes nested popovers.

## Outside input and focus

The popover moves focus to its first focusable content Control when opened. When focus trapping is enabled, Tab and Shift+Tab cycle through focusable content; on close, focus returns to the active trigger if it is still available and focusable.

> [!NOTE]
> Outside clicks dismiss the popover by default and are passed through to the underlying UI. Disable `close_on_outside_click` to leave the popover open after outside clicks.

## Signals and visibility

`before_open` and `before_close` run before the corresponding transition. `opened_by(trigger)` reports the activating trigger, while `active_trigger_changed(previous, current)` and `open_changed(value)` report trigger and open-state changes.

Without an `opened` listener, the popover shows itself when open; without a `closed` listener, it hides itself when closed. Connect those signals when taking responsibility for visibility or animation. The inherited `position_changed` signal is emitted after a positioning update.

For side, alignment, offset, and collision settings, see [Floating positioning](../positioning/floating-positioning.md).
