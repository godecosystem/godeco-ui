---
title: Quick Start
description: Install Godeco UI and add your first tooltip in a Godot 4.8 project.
---

## Requirements

- A Godot 4.8 project.
- The `addons/godeco_ui` folder from the Godeco UI addon release (or `godot/addons/godeco_ui` in the repository).

## Install the addon

<!-- godeco:steps -->

1. **Copy the addon folder**

   Copy `addons/godeco_ui` into your project's `addons` folder so the final path is `res://addons/godeco_ui`.

2. **Open your project in Godot**

   Open or rescan your project in Godot 4.8 and wait for the editor to finish importing the addon files.

3. **Enable the plugin**

   Open **Project > Project Settings > Plugins**, find **Godeco UI**, and check **Enable**.

4. **Verify the new nodes appear**

   Click the **Add Child Node** button in any scene and search for `GodecoUi`. You should see `GodecoUiTooltip`, `GodecoUiPopover`, and `GodecoUiDialog` ready to add.

## Add your first tooltip

<!-- godeco:steps -->

1. **Add `GodecoUiTooltip` under a `Button`**

   In any UI scene, add a `GodecoUiTooltip` node as a child of a `Button`. By default, it uses its parent button as its trigger.

2. **Add your visuals inside it**

   Add a `PanelContainer` as a direct child of `GodecoUiTooltip`. Add a `Label` inside the panel and give it some text.

3. **Run the scene**

   Press Play and hover over the button (or focus it with the keyboard). Your tooltip opens beside the button and stays inside the screen automatically.

## Next steps

Explore [Tooltip](../components/tooltip.md), [Popover](../components/popover.md), or [Dialog](../components/dialog.md).
