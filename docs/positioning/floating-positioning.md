---
title: Floating Positioning
description: Place tooltips and popovers beside a trigger and keep them inside the screen.
---

## How floating positioning works

When you attach a tooltip or popover to a button inside a `VBoxContainer` or `HBoxContainer`, you do not want it pushing neighboring buttons out of the way or getting cut off at the edge of the screen.

Both `GodecoUiTooltip` and `GodecoUiPopover` solve this by positioning themselves independently of their parent container's layout. They place themselves next to their active trigger—or next to an optional `position_node` if you want them anchored to a different `Control`.

> [!IMPORTANT]
> The floating node measures its **first direct `Control` child** to figure out how big the tooltip or popover is. Make sure that child (such as a `PanelContainer` with a `Label` inside, or a `Control` with a custom minimum size) has a real size.

## Choose a side and alignment

Use the **Positioning** settings in the Inspector to choose where the floating content appears relative to its anchor.

| Setting | Default | What it does |
| --- | --- | --- |
| `side` | `BOTTOM` | Places the content above (`TOP`), below (`BOTTOM`), to the left (`LEFT`), or to the right (`RIGHT`) of its anchor. |
| `side_offset` | `4` px | Adds space between the anchor edge and the floating content. |
| `align` | `CENTER` | Lines up the content at the `START`, `CENTER`, or `END` along the edge of the chosen side. |
| `align_offset` | `0` px | Nudges the content further along that same edge after alignment. |

For `TOP` and `BOTTOM`, `align` and `align_offset` move the content left or right (`START` is the left edge, `END` is the right edge). For `LEFT` and `RIGHT`, they move it up or down (`START` is the top edge, `END` is the bottom edge).

## Keep content inside a boundary

Use the **Collision** settings in the Inspector to stop tooltips and popovers from running off the edge of the game window or a specific UI panel.

| Setting | Default | What it does |
| --- | --- | --- |
| `collision_boundary` | `null` | A `Control` that defines the allowed area. When left empty, the visible game window is used. |
| `collision_padding` | `8` px | Keeps the floating content at least this many pixels away from the boundary edges. |

> [!NOTE]
> If the content would poke past the boundary, the component slides it back inside by adjusting its position. It does not automatically flip to a different `side` (for example, from `BOTTOM` to `TOP`).

Whenever the anchor moves, the content resizes, or a positioning setting changes, the component recalculates its position and emits the `position_changed` signal.
