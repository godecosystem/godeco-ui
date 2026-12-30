---
title: Introduction
description: Understand what Godeco UI does and which component fits your Godot interface.
---

## Why use Godeco UI

Every game eventually needs hover hints, small pop-up menus, or confirmation prompts. Coding the rules for when they open, when they close, where they appear on screen, and how keyboard focus behaves takes time away from your actual game.

Godeco UI handles those interaction rules for you while staying completely out of the way of your art style.

## Bring your own visuals

You may hear UI libraries like this called "headless" or "unstyled." In plain terms, it means each Godeco UI node handles the logic—opening, closing, keyboard focus, and staying inside the screen—without drawing a panel or forcing a theme.

You design the visuals yourself by adding standard Godot `Control` nodes (like a `PanelContainer`, `Label`, or `Button`) as children of the component.

## Choose a component

| Component | Best for | How it opens |
| --- | --- | --- |
| [Tooltip](../components/tooltip.md) (`GodecoUiTooltip`) | Short hints that explain a button, icon, or stat without cluttering the screen. | Opens when the player hovers over a trigger with the mouse or focuses it with the keyboard or gamepad. |
| [Popover](../components/popover.md) (`GodecoUiPopover`) | Small interactive menus, filters, or quick settings that appear right next to a button. | Opens when the player clicks or activates a trigger. Closes on Escape or outside clicks, and can keep keyboard focus inside while open. |
| [Dialog](../components/dialog.md) (`GodecoUiDialog`) | Confirmation prompts, pause menus, or alerts that need the player's attention before returning to the UI behind them. | Opens from a trigger or from code with `popup()`. Blocks clicks and key presses from reaching the UI behind it, closes on Escape or outside clicks, and keeps keyboard focus inside. |

> [!NOTE]
> `GodecoUiDialog` does not draw a dimmed backdrop behind itself. If you want a dark overlay behind your dialog, add your own `ColorRect` or panel as part of your scene.

Tooltips and popovers share the same settings for choosing which side of a button they appear on, how they line up, and how they stay inside the screen. See [Floating positioning](../positioning/floating-positioning.md) for details.

## Get started

<!-- godeco:steps -->

1. **Install and enable Godeco UI**

   Follow the [Quick Start](installation.md) to copy the addon into your project and turn it on in **Project Settings**.

2. **Set up your first component**

   Open the guide for the node you need: [Tooltip](../components/tooltip.md), [Popover](../components/popover.md), or [Dialog](../components/dialog.md). Each page walks through scene setup, Inspector settings, signals, and optional animations.
