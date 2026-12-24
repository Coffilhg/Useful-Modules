# GreatUIDrag

Draggable UIs made easy!
Supports desktop and mobile, GUI insets, anchor points, viewport resizing, and CSS-like padding limits. Console support is untested but should work for cursor-based input.



## Available Here!
- **[This repository](src/init.luau) ~ [src/init.luau](src/init.luau)**
- **[Wally](<https://wally.run/package/coffilhg/greatuidrag>)**

    ```toml
    GreatUIDrag = "coffilhg/greatuidrag@3.2.0"
    ```
- **[Rotriever](<https://github.com/Coffilhg/Useful-Modules/releases/tag/vGreatUIDrag/3.2.0>)**

    ```toml
    GreatUIDrag = "github.com/Coffilhg/Useful-Modules@GreatUIDrag/3.2.0"
    ```

<!-- **[Creator Store](<https://create.roblox.com/store/category/gameplay?creatorName=coffilhg>)** ~ **[GreatUIDrag](<https://create.roblox.com/store/asset/123456789/GreatUIDrag>)**-->

---

## Features
- Smooth spring interpolation (no Tween spam, thx to @crusherfire)
- CSS-like padding
- Optionally multiple drag handles
- Sensibility, speed and damping control
- Sticky or Sliding mode (keep sliding after being thrown, like Samsung's picture-in-picture video)
- Optionally bounce out of the bounds and back, and/or be dragged outside them
- Bounds: the whole ScreenGui, the element's Parent, or any other GuiObject
- Setters for every option, to change them at any time
- Automatically handles
    - Every `ScreenInsets` / `IgnoreGuiInset` / `SafeAreaCompatibility` combination, and changes to them
    - Elements nested in Frames and ScrollingFrames
    - AnchorPoint
    - Viewport resizing and device switches (Non-fullscreen players and mobile players rotating their screen)
- Events for contact, start, release, completion and position changes (Click vs drag detection)

---

## Usage

Place the module and its dependencies somewhere accessible (e.g. `ReplicatedStorage`):
> Here's how it looks when you run `rojo serve test.project.json` of this repository
> 
> (you must have rojo, wally, wally-package-types and previously download dependencies (e.g. with `wally install && rojo sourcemap test.project.json --output sourcemap.json && wally-package-types -s sourcemap.json Packages/`))
```
Packages
├── _Index
├── GreatUIDrag
│   └── _Spring
└── LemonSignal
```

Then require it:
```luau
local GreatUIDrag = require(path.To.GreatUIDrag)
```

---

## Quick Start

```luau
GreatUIDrag(
    Frame,          -- GuiObject to move
    Frame.Header    -- Drag handle (TextButton / ImageButton) -- Optional for V2.0.0+
)
```

or like Android's (and Samsung's) picture-in-picture video player (v3.1.0+)

```luau
GreatUIDrag(Frame, Frame.Header):ApplyPreset("PictureInPicture")
```

or more explicit

```luau
local drag = GreatUIDrag(
    Frame,                  -- GuiObject to move (the DragElement)
    Frame.Header,           -- Drag handle (TextButton / ImageButton)
    1,                      -- Damping (Less = more like jelly)
    27,                     -- Speed (More = faster interpolation)
    {UDim.new(0.04, 8)},    -- Padding (Top, Right, Bottom, Left)
    1,                      -- Sensibility (Useful for UI bigger than screen, or inverted drag: use     `-1`)
    0.24,                   -- Drag Start Delay (Useful to ignore simple clicks)
    false,                  -- Bounce out of bounds (true = bypasses edges while it moves, a spring brings it back)
    false,                  -- Drag out of bounds (true = follows the pointer outside the bounds, comes back in once let go)
    false,                  -- Sliding mode (true = keeps sliding after being let go)
    true,                   -- Slide clamped to bounds (true = the X picks the side it was closest to or it was flung towards hard enough; false = X movement (sliding) is just as free as on the Y axis)
    nil,                    -- Slide time (seconds; more = farther and longer; nil = 0.125 clamped / 0.3 free)
    1,                      -- Slide distance multiplier (throw speed × this; -1 = thrown the opposite way)
    nil                     -- Bounds (nil = the ScreenGui; true = DragElement's Parent; or any GuiObject)
)
```

---

## API

```luau
GreatUIDrag(
    dragElement: GuiObject,
    dragHandle: ( DragHandle | {DragHandle} )?,
    damping: number?,
    speed: number?,
    paddingOptions: ( number | UDim | {number | UDim} )?,
    sensibilityMultiplier: number?,
    dragStartDelay: number?,
    isBounceOutOfBoundsEnabled: boolean?,
    isDragOutOfBoundsEnabled: boolean?,
    isSlidingModeEnabled: boolean?,
    isSlideClampedToBounds: boolean?,
    slideTime: number?,
    slideDistanceMultiplier: number?,
    bounds: Bounds?
): DragElement
```

## Parameters

### `dragElement` (V1.0.0+)
> The UI object that will move.

### `dragHandle` (V1.0.0+, optional for V2.0.0+)
> A `TextButton` or `ImageButton`
>
> OR an array (table) of them
>
> More can be added using `:AddHandle` for V2.0.0+

### `damping` (optional, V1.0.0+)
> Spring damping factor
> Default = `1`
>
> Lower = bouncier
> Higher = stiffer

### `speed` (optional, V1.0.0+)
> Spring speed
>
> Default = `27`
>
> Before v3.0.0 the default was `27 / sensibilityMultiplier`

### `paddingOptions` (optional, V1.0.0+)
> CSS-like syntax:

| Input                      | Result                                                                       |
|----------------------------|------------------------------------------------------------------------------|
| Empty (`nil`) or `{}`      | Defaults to 30px padding on all sides                                        |
| `x` or `{x}`               | All sides have `x` padding                                                   |
| `{y, x}`                   | Horizontal (top+bottom) padding is `y`; Vertical (right+left) padding is `x` |
| `{y1, x, y2}`              | Top padding = `y1`, sides (right+left) padding = `x`, Bottom padding = `y2`  |
| `top, right, bottom, left` | full control                                                                 |

> Each value can be an UDim or a number, which will be converted into UDim.new(0, number) (pixels)

### `sensibilityMultiplier` (optional, V1.0.0+)
> Drag sensitivity
> 
> Default = `1`

### `dragStartDelay` (optional, V2.0.0+)
> Minimal Press & Hold time (Delay) for Drag to start
>
> `OnDragStarted` Fires once this time has passed, after the `OnDragContact`, which fires the instant the DragElement is Pressed
> 
> Default = `0.24`

### `isBounceOutOfBoundsEnabled` (optional, v3.1.0+)
> `true` = after being let go, the element may fly past the bounds while it's still moving (excited); a spring brings it back to the edge. A slide uses the spring of Android's (and Samsung's) picture-in-picture: critically damped, stiffness `700` (a speed of `√700 ≈ 26.5`), changeable with `:SetSlideBounceSpeed`
>
> A Sticky element simply isn't clamped until it rests (its own spring brings it back), so with a `damping` below `1` it swings out of the bounds and back (you could say it orbits freely)
>
> Default = `false`

### `isDragOutOfBoundsEnabled` (optional, v3.1.0+)
> `true` = the element follows the pointer outside the bounds too; once let go, it's brought back in (and never goes further out on the way)
>
> Default = `false`

### `isSlidingModeEnabled` (optional, v3.1.0+)
> `false` = **Sticky**: the goal is where the pointer was let go, the element springs (orbits) around it until it settles (rests)
>
> `true` = **Sliding**: while dragged, the element sticks to the pointer 1:1 (no spring); once let go, it keeps sliding in the direction it was thrown and slows down like friction, like Samsung's picture-in-picture video. Letting go after holding still, doesn't throw it
>
> Default = `false`

### `isSlideClampedToBounds` (optional, v3.1.0+)
> Only matters in the Sliding mode
>
> `true` = like Samsung's picture-in-picture video:
> - X is always brought to a side, even after holding still. Where the element's **center** would slide to decides, not the pointer: held still (or thrown too slowly), a center at `< 0.5` of the bounds goes left, while a flick throws it across to the other side. A throw towards the other side that doesn't reach the middle carries on a bit and springs back. Thrown hard enough to slide past its side, it slides into the edge at speed like Y does (and bounces off it with `isBounceOutOfBoundsEnabled`)
> - Y slides on (the release velocity × `0.125` or `slideTime` seconds) and eases into the edge instead of passing it
>
> `false` = both axes slide freely in the thrown direction (the release velocity × `0.3` or `slideTime` seconds); an edge stops the element where it hits it
>
> Either way it starts at the pointer's speed and slows down like friction, regardless of `damping` and `speed`
>
> Default = `true`

### `slideTime` (optional, v3.1.0+)
> Only matters in the Sliding mode
>
> The slide's time constant in seconds, like a friction: a throw covers the release velocity × this, so more = farther and longer. It always leaves at the pointer's speed. Also how fast X is brought to a side (`isSlideClampedToBounds`)
>
> Default (or anything that isn't a positive number) = `0.125` (with `isSlideClampedToBounds = true`, Android's picture-in-picture) or `0.3` otherwise
>
> Android's picture-in-picture describes it as a friction `f`: `slideTime = 1 / (4.2 × f)` (its `1.9` is the `0.125`)

### `slideDistanceMultiplier` (optional, v3.1.0+)
> Only matters in the Sliding mode
>
> Multiplies the throw's speed: a throw covers the release velocity × this × `slideTime`, in the same time
>
> `0` = not thrown at all; a negative one throws it the opposite way.
>
> Default = `1`

### `bounds` (optional, v3.2.0+)
> "`type Bounds = GuiObject | ScreenGui | boolean`"
>
> Where the element is kept. The padding applies inside that rectangle:
>
> - `nil` / `false` (default): DragElement' `ScreenGui`, like it always was pre 3.2.0
> - `true`: the `Parent`, dynamically updated when it's reparented. Updates are instant and apply in full. If parent isn't a `GuiObject` (e.g. a `Folder`), a `ScreenGui` Ancestor is used.
> - a `GuiObject` or `ScreenGui`: Instance' rectangle box is used and updates dynamically. Once the Instance destroyed, or becomes a descendant of DragElement (it warns and), the bounds are the `ScreenGui` again (bounds are set to `nil`, which defaults)
>
> A `ScrollingFrame`'s rectangle is its whole canvas, not just the visible window

## Returned Object (`DragElement`) Methods

```luau
local MyDragElement = GreatUIDrag(...)
```

### `MyDragElement:ApplyPreset(preset: "Legacy" | "PictureInPicture"): DragElement` (v3.1.0+)
> Sets a whole behaviour at once by chaining the setters below, and can be chained too. It sets the behaviour options (the modes, `slideTime`, `slideDistanceMultiplier`, the slide bounce speed and `dragStartDelay`), never `damping`, `speed`, padding, sensibility or bounds, at least with current presets
>
> - `"Legacy"`: the defaults, **Sticky**: it stays where it's let go, like it always did
> - `"PictureInPicture"`: like Android's (and Samsung's) picture-in-picture: Sliding, clamped to bounds (X goes to a side), bouncing out of bounds, draggable out of bounds, and a `dragStartDelay` of `0`
>
> ```luau
> GreatUIDrag(Frame, Frame.Header):ApplyPreset("PictureInPicture"):SetDragStartDelay(0.12)
> ```

### `MyDragElement:AddHandle(dragHandle: ( DragHandle | {DragHandle} )?)`
> "`type DragHandle = (TextButton | ImageButton | GuiButton)`"
>
> Adds a `TextButton` / `ImageButton` / `GuiButton`, or an array (table) of them, as additional drag handles (or the main one if none were added previously at creation).

### `MyDragElement:Destroy()`
> Cancels active drag on this `DragElement` and disconnects all signals involved (including all Event signals)
>
> It is silent, without `OnDragReleased` / `OnDragCompleted`
>
> Called automatically when the `dragElement` is destroyed (anything that triggers `dragElement.Destroying`)
>
> Does **not** destroy the `dragElement` or the handles themselves.
>
> (no arguments)

### `MyDragElement:InitDrag(triggerHandle: DragHandle)`
> Activates dragging (as if client started using one of the drag handles), if this `DragElement` isn't active already
> 
> `triggerHandle` is passed to the events

### `MyDragElement:IsDestroyed(): boolean`
> Returns a boolean on whether the `DragElement` is destroyed. If it is, it shall not be used and the reference shall be `nil`lified or overwritten
>
> (no arguments)

### `MyDragElement:Reposition()`
> Immediately repositions the element to the current spring state
>
> (no arguments)

### `MyDragElement:SetPosition(position: UDim2?)`
> Places the element immediately and resets the spring, without animating
> 
> If `typeof(position) ~= "UDim2"` (e.g. not given), it uses the mouse location

### `MyDragElement:SetDamping(damping: number?): DragElement`
### `MyDragElement:SetSpeed(speed: number?): DragElement`
### `MyDragElement:SetPadding(paddingOptions: ( number | UDim | {number | UDim} )?): DragElement`
### `MyDragElement:SetSensibilityMultiplier(sensibilityMultiplier: number?): DragElement`
### `MyDragElement:SetDragStartDelay(dragStartDelay: number?): DragElement`
### `MyDragElement:SetIsSlidingModeEnabled(isSlidingModeEnabled: boolean?): DragElement`
### `MyDragElement:SetIsSlideClampedToBounds(isSlideClampedToBounds: boolean?): DragElement`
### `MyDragElement:SetSlideTime(slideTime: number?): DragElement`
### `MyDragElement:SetSlideDistanceMultiplier(slideDistanceMultiplier: number?): DragElement`
### `MyDragElement:SetSlideBounceSpeed(slideBounceSpeed: number?): DragElement`
### `MyDragElement:SetIsBounceOutOfBoundsEnabled(isBounceOutOfBoundsEnabled: boolean?): DragElement`
### `MyDragElement:SetIsDragOutOfBoundsEnabled(isDragOutOfBoundsEnabled: boolean?): DragElement`
### `MyDragElement:SetBounds(bounds: Bounds?): DragElement`
> Change the options given on creation (see [Parameters](#parameters)), with the same defaults: if the value isn't a number/expected type (e.g. not given), the default is applied
>
> They return the `DragElement`, so they can be chained:
> ```luau
> MyDragElement:SetSpeed(40):SetPadding({10, 20})
> ```
>
> - `SetPadding` and `SetBounds` re-fit the element into the new bounds right away. With the default bounds (the `ScreenGui`), an element that was never dragged stays where it was put; with a `bounds` object or `true`, it's kept inside of them from the start
> - `SetBounds` warns and uses the `ScreenGui` when given something else than a `GuiObject`, `ScreenGui`, boolean or `nil`
> - `SetSensibilityMultiplier` can be called mid-drag, the element continues from where it is

### `MyDragElement:Stop()`
> Stops active dragging (client input signals) but allows spring to reach the latest goal
>
> (no arguments)

## Returned Object (`DragElement`) Events (V2.0.0+)
All of the events are **Signal** Objects instantiated via **LemonSignal**
> (a new dependency introduced in v2.0.0)

| Event                  | Arguments                                | Fires                                                                 |
|------------------------|------------------------------------------|-----------------------------------------------------------------------|
| `OnDragContact`        | `triggerHandle`                          | A handle was pressed; First contact with the dragElement made                                                                                                                            |
| `OnDragStarted`        | `triggerHandle`                          | The pointer moved after `dragStartDelay` (a real drag); Fires after OnDragContact and dragStartDelay if not OnDragReleased                                                               |
| `OnDragReleased`       | `finalGoal, wasDragged, triggerHandle`   | Released, or another element started dragging; the spring keeps going; Fires after dragElement gets released or another dragElement is starting, continues moving towards the final goal |
| `OnDragCompleted`      | `finalGoal, wasDragged, triggerHandle`   | The spring settled at the final goal; Fires after the final goal was reached                                                                                                             |
| `OnPositionChanged`    | `offsetX, offsetY`                       | The element was repositioned (the offsets written to `Position`, relative to the element's parent); Fires on Reposition / UIS.InputChanged while used                                       |

`wasDragged` is `true` if `OnDragStarted` fired, otherwise `nil`, so you can tell a click from a drag:
> `wasDragged` is an alias for `IsDragStartFiredBeforeReleased` (how it is commented in the source)

Example usage:
```luau
MyDragElement.OnDragReleased:Connect(function(finalGoal, wasDragged, handle)
    if not wasDragged then
        print("just a click on", handle)
    end
end)
```

---

## Notes
- Only one active drag is allowed at a time (intentional)
    - Pressing another element's handle stops this one (its `OnDragReleased` fires)
- Uses `RunService.Heartbeat` only while active or on-the-way to complete the latest goal
- Automatically updates bounds based on:
    - The ScreenGui's `AbsoluteSize` / `AbsolutePosition` changes (viewport resize, device switch, `IgnoreGuiInset` / `ScreenInsets` changes)
    - AnchorPoint change (`dragElement:GetPropertyChangedSignal("AnchorPoint")`)
- The element won't move unless it's inside a `ScreenGui`. This is re-checked when its ancestry changes
- The element is kept inside its ScreenGui's area (minus the padding), so with `ScreenInsets.None` it can be dragged under a phone's notch (given 0 padding)
- To react to a `DragElement` being destroyed, connect to the `dragElement`'s own `Destroying` event. Check `:IsDestroyed()` if you need to know later
- Setting `dragElement.Parent = nil` is not `dragElement:Destroy()`, therefore it does not automatically call `DragElement:Destroy()`
- The Sliding mode's physics (the `0.125` second slide time, the bounce spring's stiffness of `700`, how X picks a side) are modelled on the picture-in-picture of the [Android Open Source Project](<https://source.android.com>) (Apache-2.0) and measured on a Samsung phone; no AOSP code is included. Android is a trademark of Google LLC; Samsung and One UI are trademarks of Samsung Electronics Co., Ltd. GreatUIDrag isn't affiliated with or endorsed by either

---

## Dependencies
- [_Spring](https://create.roblox.com/store/asset/71132874095126/Spring-Module) (by @crusherfire | https://www.roblox.com/users/80102935/profile)
- [LemonSignal](<https://github.com/Data-Oriented-House/LemonSignal>)

## License & Attribution

This module is licensed under the **Mozilla Public License 2.0 (MPL-2.0)**.

#### What this means for Roblox Developers:
* **Use & Modify:** You can freely use this module in any public, private, or commercial Roblox game.
* **File-Level Copyleft:** If you modify the source code of this module itself, you must make your modified version of the module publicly available under the MPL 2.0.
* **No Viral Code Leakage:** Including this module in your game does **not** force you to open-source your other game scripts, UI layouts, or proprietary codebase. 

See the full terms in the [LICENSE](LICENSE) file.

Attribution to all dependencies is included in [Notice](NOTICE)

Copyright © 2026 @Coffilhg (Roblox UserId 517222346)