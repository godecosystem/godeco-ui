---
title: Quick Start
description: Add and enable Godeco UI in a Godot project.
---

Godeco UI is an editor plugin for Godot 4.8. The plugin registers the Tooltip, Popover, and Dialog Control types in the editor.

## Install the addon

<!-- godeco:steps -->

1. **Copy the addon folder**

   From the Godeco UI repository, copy `godot/addons/godeco_ui` into your project's `addons` directory. The resulting path should be `res://addons/godeco_ui`.

2. **Open the project in Godot**

   Open or rescan your project in Godot 4.8 so the editor imports the addon files.

3. **Enable Godeco UI**

   Open **Project > Project Settings > Plugins** and enable **Godeco UI**.

4. **Confirm the component types**

   After enabling the plugin, the editor can create `GodecoUiTooltip`, `GodecoUiPopover`, and `GodecoUiDialog` nodes as custom Control types.

To remove the addon, disable **Godeco UI** in Project Settings, then remove `res://addons/godeco_ui` from the project.
