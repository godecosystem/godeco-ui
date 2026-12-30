---
title: Introduction
description: Understand Godeco UI components and how they fit into a Godot interface.
---

Godeco UI provides headless UI components for Godot 4.8: a tooltip, a popover, a dialog, and shared positioning behavior for floating content. This guide is for Godot developers assembling their own interface visuals and interaction.

“Headless” means the components handle interaction, state, focus, and (for floating content) placement, but do not supply a visual theme or ready-made panel. Add Control nodes for your own content and decide how that content looks.

## Components

- **Tooltip** opens from pointer hover or keyboard focus on registered triggers. It can delay opening and closing, keep open while the pointer crosses the gap to its content, and anchor to a different Control than the trigger.
- **Popover** opens from an activated trigger and presents interactive floating content. It can dismiss on outside input or Escape and manage focus while open.
- **Dialog** is an independently positioned modal Control. It can block outside UI input, dismiss on outside input or Escape, and manage focus. It does not draw a backdrop.

Tooltips and popovers share configurable side, alignment, offset, and collision handling. See [Floating positioning](../positioning/floating-positioning.md).

## Start here

1. Follow [Quick Start](installation.md) to add and enable the addon.
2. Read the page for the component you need: [Tooltip](../components/tooltip.md), [Popover](../components/popover.md), or [Dialog](../components/dialog.md).

The component pages describe trigger setup, behavior settings, signals, and runtime registration without prescribing a visual design.
