## Godeco UI

Every game eventually needs hover hints, small pop-up menus, or confirmation dialogs—and every time, you end up re-coding the same open/close rules, screen-edge positioning, Escape dismissal, and keyboard/gamepad focus trapping. **Godeco UI** handles those interaction rules for **Godot 4.8** while staying completely out of the way of your art style.

Each Godeco UI node is unstyled ("bring your own visuals"): it manages the behavior while you build the panels, text, and buttons using normal Godot `Control` nodes.

## What is included

| Component | Best for | Key behavior |
| --- | --- | --- |
| **Tooltip** (`GodecoUiTooltip`) | Short hints for buttons, icons, or stats | Opens on mouse hover or keyboard/gamepad focus, stays inside the screen, and closes on leave or unfocus. |
| **Popover** (`GodecoUiPopover`) | Small menus, filters, or quick settings beside a button | Opens on click or `ui_accept`, supports shared triggers, closes on Escape or outside click, and traps focus when focusable children exist. |
| **Dialog** (`GodecoUiDialog`) | Confirmation prompts, pause menus, or alerts | Opens from triggers or `popup()`, blocks clicks and key presses behind it, supports nested top-down dismissal, and traps focus until closed. |

## Install the addon

<!-- godeco:steps -->

1. **Copy the addon folder**

   Download a release ZIP or copy `godot/addons/godeco_ui` into your project's `addons` folder so the path is `res://addons/godeco_ui`.

2. **Enable the plugin in Godot 4.8**

   Open your project in Godot 4.8 and enable **Godeco UI** under **Project > Project Settings > Plugins**.

## Add a tooltip

Add a `GodecoUiTooltip` as a child of the `Control` that should trigger it, then add a `Control` underneath the tooltip for your content (such as a `PanelContainer` with a `Label`).

By default, hovering over or focusing the trigger opens the tooltip, and leaving or unfocusing closes it. The tooltip positions itself beside the trigger and stays inside the screen. See the [tooltip examples](godot/addons/godeco_ui/components/tooltip/examples).

## Add a popover

Add a `GodecoUiPopover` as a child of a trigger `Control`, then add a `Control` underneath it for your menu or quick settings. A `Button` opens it when pressed; other `Control` nodes open it on a left click or `ui_accept` (Enter, Space, or gamepad confirm).

> [!IMPORTANT]
> If you use a plain `Control` (not a `Button`) as a trigger, make sure **Mouse > Filter** is not set to **Ignore**, and set **Focus > Mode** to **All** (or **Click**) so keyboard and gamepad players can open it.

Use `trigger_node_paths`, `trigger_container_paths`, or runtime registration (`register_trigger()` / `register_trigger_container()`) to share one popover across multiple triggers. Set `position_node` if the popover should appear beside a different `Control`.

By default, clicking outside or pressing Escape closes the topmost popover, and outside clicks still reach the UI underneath. While open, keyboard focus moves inside the popover and stays there until it closes, then returns to the trigger. If the popover has no focusable children, focus is not trapped. Adjust these rules with `close_on_outside_click`, `close_on_escape`, `trap_focus`, and `cycle_open_trigger` (which lets clicking the same trigger again close the popover). See the [basic popover example](godot/addons/godeco_ui/components/popover/examples/basic/popover_basic_example.tscn).

> [!NOTE]
> By default, tooltips, popovers, and dialogs show and hide themselves automatically. If you connect the `opened` or `closed` signals (for example, to play an animation), your connected functions take over calling `show()` and `hide()`.

## Add a dialog

Add a `GodecoUiDialog` node, set its size and position like any other `Control`, and add your own child `Control` nodes for the panel, text, and buttons. Connect a trigger with `trigger_node_paths` or `register_trigger()`, or call `popup()` to open it from code and `dismiss()` to close it. The dialog always starts closed when the game runs; `open` only controls its preview in the editor.

While open, the dialog blocks clicks and key presses from reaching the UI behind it. By default, clicking outside or pressing Escape closes it, and keyboard focus stays inside the dialog until it closes. Adjust these rules with `close_on_outside_click`, `close_on_escape`, and `trap_focus`.

Nested dialogs and popovers close from the top down. Use Godot's normal Scene Tree and `CanvasLayer` order to draw a dialog above the UI it covers (and a nested dialog above its parent); Godeco UI does not create or manage `CanvasLayer` nodes.

> [!WARNING]
> Dialogs do not draw a dimmed backdrop (add your own `ColorRect` if you want one) and do not pause gameplay. They also cannot block input that an earlier `_input` script has already marked as handled.

Dialog examples:

- [Basic menu](godot/addons/godeco_ui/components/dialog/examples/basic/dialog_basic_example.tscn)
- [Nested confirmation](godot/addons/godeco_ui/components/dialog/examples/nested/dialog_nested_example.tscn)
- [Backdrop overlay](godot/addons/godeco_ui/components/dialog/examples/overlay/dialog_overlay_example.tscn)

## Documentation

Read the full guides on the [Godecosystem documentation site](https://godecosystem.github.io/godecosystem/docs/ui), or browse them in this repository:

- [Introduction](docs/getting-started/introduction.md) — understand how Godeco UI works and choose the right component.
- [Quick Start](docs/getting-started/installation.md) — install and enable the addon.
- [Tooltip](docs/components/tooltip.md), [Popover](docs/components/popover.md), [Dialog](docs/components/dialog.md), and [Floating positioning](docs/positioning/floating-positioning.md) — full component guides.

## Run the component checks

The GitHub Actions workflow runs the component checks and uploads a packaged addon. To run the checks yourself, first import the standalone project with Godot 4.8 from the repository root, then run:

```powershell
godot --headless --path godot --editor --quit
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/hover-bridge-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/open-state-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/position-node-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/startup-visibility-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/popover/tests/popover-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/dialog/tests/dialog-probe.gd
```

## Prepare a release

On the `main` branch, run **Prepare release** manually to test the addon and create a draft release. Review and publish the draft on GitHub.

The first release is `v1.0.0`. Later release versions follow Conventional Commits; changes that do not specify a release type default to a patch release. The release workflow adds the version to the packaged plugin without changing the source files. Resolve any existing draft release or conflicting tag before preparing another release.

## Part of Godecosystem

Godeco UI is part of the [Godecosystem](https://github.com/godecosystem) suite of Godot 4.8 addons: [Commands](https://github.com/godecosystem/godeco-commands), [Git Version](https://github.com/godecosystem/godeco-git-version), [Router](https://github.com/godecosystem/godeco-router), [Settings](https://github.com/godecosystem/godeco-settings), and [UI](https://github.com/godecosystem/godeco-ui).
