---
title: Popover
description: Show interactive floating menus and quick settings beside a trigger with GodecoUiPopover.
---

<!-- godeco:example -->
[Basic popover](../../godot/addons/godeco_ui/components/popover/examples/basic)

## Why use a popover

Use a popover when you want a small menu, filter list, or set of quick controls to appear right next to a button without switching screens or blocking the whole game.

`GodecoUiPopover` handles opening, closing on Escape or outside clicks, keeping keyboard focus inside, and staying inside the screen. It does not draw a panel—you add your own `Control` nodes underneath it for the visuals and buttons.

## Set up a popover

<!-- godeco:steps -->

1. **Add `GodecoUiPopover` under your trigger**

   Add a `GodecoUiPopover` node as a child of the `Button` or other `Control` that should open it. By default, the popover uses its parent (`..`) as its trigger.

2. **Add your popover content as a child**

   Add a `Control` node—such as a `PanelContainer` holding buttons, sliders, or checkboxes—as a direct child of `GodecoUiPopover`. That first direct `Control` child sets the popover's size.

3. **Preview and adjust placement**

   Toggle `open` in the Inspector to preview where the popover appears in the editor, and adjust `side` and `side_offset` as needed. When the game runs, the popover always starts closed.

## Set up triggers

If the trigger is a `Button` (or any `BaseButton`), pressing it opens the popover. Any other `Control` opens the popover on a left click (primary mouse button) or when the player activates it with `ui_accept` (Enter, Space, or gamepad confirm).

> [!IMPORTANT]
> If you use a plain `Control` (not a `Button`) as a trigger, make sure its **Mouse > Filter** is not set to **Ignore** so it can receive clicks. To let keyboard and gamepad players open it too, set **Focus > Mode** to **All** (or **Click**).

You can also connect one popover to multiple triggers:

- **Scene nodes:** Add triggers to `trigger_node_paths` in the Inspector.
- **Containers of triggers:** Add a container to `trigger_container_paths` so all of its direct `Control` children act as triggers.
- **Nodes created at runtime:** Call `register_trigger()` and `unregister_trigger()` for individual Controls, or `register_trigger_container()` and `unregister_trigger_container()` to track a container's current and future direct `Control` children. Explicitly registered triggers stay registered when the popover leaves and re-enters the scene tree.

Use `current_trigger_index` to pick the active trigger (`-1` means none), or call `get_active_trigger()` from code. Set `position_node` if the popover should appear beside a different `Control` than its trigger. Even when no trigger is active, a valid `position_node` gives `popup()` a place to anchor the popover.

## Configure popover behavior

| Setting | Default | What it does |
| --- | --- | --- |
| `open` | `false` | Previews the popover in the editor and opens or closes it at runtime. Always starts closed when the game runs. |
| `disabled` | `false` | Stops the popover from opening. Turning this on closes the popover if it is currently open. |
| `close_on_outside_click` | `true` | Closes the popover when the player clicks or taps anywhere outside it. |
| `close_on_escape` | `true` | Closes the popover when the player triggers `ui_cancel` (Escape by default). |
| `trap_focus` | `true` | Keeps keyboard and gamepad focus inside the open popover and sends focus back to the trigger when it closes. |
| `cycle_open_trigger` | `true` | Clicking or activating the same trigger again closes the popover (acting like a toggle). Turn this off to keep the popover open when the same trigger is activated again. |

If the player activates a **different** registered trigger while the popover is already open, the popover moves to the new trigger without closing. You can also call `popup()` and `dismiss()` from code. Closing a popover automatically closes any nested popovers inside it.

> [!NOTE]
> By default, clicking outside a popover closes it **and still lets the click reach the UI underneath**. Turn off `close_on_outside_click` if you want the popover to stay open after outside clicks.

## How keyboard focus works

When a popover opens, focus automatically moves to the first child `Control` inside it that can receive focus (such as a `Button` or `LineEdit`).

With `trap_focus` turned on, pressing `Tab` or `Shift+Tab` cycles through the focusable controls inside the popover instead of jumping out to buttons behind it. If the popover has no focusable children, focus is not trapped. When the popover closes, focus returns to the trigger that opened it (as long as that trigger is still in the scene and can receive focus).

Clicking a trigger is still allowed while focus is trapped. If the popover stays open after the click, focus returns to its content when the button is released.

## Signals and animations

| Signal | When it fires |
| --- | --- |
| `before_open` | Right before the popover starts opening. |
| `opened` | When the popover opens. Use this to play an enter animation. |
| `opened_by(trigger)` | Reports which trigger `Control` opened the popover. |
| `before_close` | Right before the popover starts closing. |
| `closed` | When the popover closes. Use this to play an exit animation. |
| `open_changed(value)` | Whenever the open state changes (`true` or `false`). |
| `active_trigger_changed(previous, current)` | Whenever a different registered trigger becomes active. |
| `position_changed` | Inherited from floating positioning; fires after the popover updates its screen position. |

> [!IMPORTANT]
> By default, the popover shows and hides itself automatically. If you connect a function to `opened` or `closed` (for example, to play a tween), **your script** takes over calling `show()` or `hide()`.

See [Tooltip signals and animations](./tooltip.md#signals-and-animations) for a complete fade-tween script you can adapt for popovers. For settings that control which side the popover appears on, how it aligns, and how it stays inside the screen, see [Floating Positioning](../positioning/floating-positioning.md).
