---
title: Floating Positioning
description: Understand the shared side, alignment, and collision settings for tooltips and popovers.
---

Tooltips and popovers use the shared floating-positioning behavior to place their Control content relative to an active trigger or optional `position_node`. Their root Control is positioned independently of its parent layout; the first direct Control child provides the primary content size and position used for placement. Give that content an appropriate size.

## Placement settings

| Setting | Default | Behavior |
| --- | --- | --- |
| `side` | `BOTTOM` | Places the content on `TOP`, `BOTTOM`, `LEFT`, or `RIGHT` of its anchor. |
| `side_offset` | `4` pixels | Sets the gap between the anchor edge and the floating content. |
| `align` | `CENTER` | Aligns the content to `START`, `CENTER`, or `END` along the axis perpendicular to `side`. |
| `align_offset` | `0` pixels | Adds an offset along that perpendicular axis after alignment. |

For `TOP` and `BOTTOM`, alignment and `align_offset` affect horizontal placement. For `LEFT` and `RIGHT`, they affect vertical placement.

## Collision settings

| Setting | Default | Behavior |
| --- | --- | --- |
| `collision_boundary` | `null` | A Control whose rectangle bounds placement. When unset, the visible viewport is used. |
| `collision_padding` | `8` pixels | Insets the collision area so content is kept away from its boundary edges. |

If the preferred position would extend beyond the collision area, the component adjusts offsets and clamps the content inside the boundary. It does not automatically switch to another `side`.

The component updates placement when the anchor, content layout, or collision settings change. The inherited `position_changed` signal is emitted after a position update.
