# Godeco UI

Godeco UI provides headless Godot 4.8 UI components, including a tooltip, a popover, a dialog, and a floating-positioning base.

Copy `godot/addons/godeco_ui` into your project's `addons` directory and enable **Godeco UI** in Project Settings. Add a `GodecoUiTooltip` as a child of a trigger Control and add a Control beneath the tooltip for its content. The tooltip handles positioning and open state; use its signals for custom visuals and animations. Examples are in `godot/addons/godeco_ui/components/tooltip/examples`.

## Popover

Add a `GodecoUiPopover` beneath a trigger Control and add one Control child for its content. It opens on a button press or a Control's primary click or `ui_accept` input. A plain Control must receive mouse input and have a focus mode that permits keyboard focus for keyboard activation. Use `trigger_node_paths`, `trigger_container_paths`, or runtime registration for other triggers; `position_node` optionally anchors it to a different Control.

Outside clicks and Escape close the topmost popover by default. Outside clicks are passed through. Focus moves to the first focusable content Control on opening, is trapped while open, and returns to a focusable trigger on close. A popover with no focusable content does not trap focus. `close_on_outside_click`, `close_on_escape`, `trap_focus`, and `cycle_open_trigger` can be disabled independently. The [example](godot/addons/godeco_ui/components/popover/examples/basic/popover_basic_example.tscn) demonstrates the default setup.

When connected, the `opened` and `closed` signals take responsibility for showing and hiding the popover, respectively, so handlers can animate it. Otherwise, visibility is managed automatically.

## Dialog

Add a `GodecoUiDialog` Control and position and size it normally. Add your own Control children for the panel, buttons, and other content. Configure `trigger_node_paths`, call `register_trigger`, or open it from code with `popup()`; `dismiss()` closes it. A dialog starts closed at runtime, while `open` controls its editor preview.

The dialog blocks outside UI input while open. Outside clicks and Escape dismiss it by default, and focus is trapped inside and restored to the trigger on close. Configure these behaviors with `close_on_outside_click`, `close_on_escape`, and `trap_focus`. No backdrop is drawn automatically. As with the popover, connected `opened` and `closed` handlers manage visibility themselves.

Nested dialogs and popovers dismiss from the top down. A nested dialog can be a child of its parent dialog. Godot's normal scene and CanvasLayer ordering applies: arrange dialogs above the UI they cover, and place a nested dialog above its parent. You can use Godot's `CanvasLayer` for custom layering; it is not required or managed by the dialog. Modal UI handling does not automatically pause gameplay or block input already handled in `_input`.

Dialog examples:

- [Basic menu](godot/addons/godeco_ui/components/dialog/examples/basic/dialog_basic_example.tscn)
- [Nested confirmation](godot/addons/godeco_ui/components/dialog/examples/nested/dialog_nested_example.tscn)
- [Backdrop overlay](godot/addons/godeco_ui/components/dialog/examples/overlay/dialog_overlay_example.tscn)

## Testing

The GitHub Actions workflow runs the component probes and uploads a packaged addon.

Import the standalone project first, then run its component probes with Godot 4.8:

```powershell
godot --headless --path godot --editor --quit
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/hover-bridge-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/open-state-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/position-node-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/tooltip/tests/startup-visibility-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/popover/tests/popover-probe.gd
godot --headless --path godot --script res://addons/godeco_ui/components/dialog/tests/dialog-probe.gd
```

## Releases

Run **Prepare release** manually on `main` to test and create a draft release; review and publish it on GitHub.
The first release is `v1.0.0`; later versions follow Conventional Commits, with other changes defaulting to a patch.
The packaged plugin is stamped with the release version without changing the source.
Resolve existing drafts or conflicting tags before preparing another release.
