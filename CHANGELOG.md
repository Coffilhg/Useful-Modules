# v0.1.0

- **Breaking:** `isBrPreserved` is the last argument now, everything new goes before it. Old calls don't error, `true` just lands in `startTransparency` and gets ignored!
    ```luau
    RichGradient:Apply(text, startColor, endColor, true) -- before
    RichGradient:Apply(text, startColor, endColor, nil, nil, nil, nil, true) -- after
    ---
    RawAPI.ApplyRichGradient(text, startColor, endColor, true) -- before
    RawAPI.ApplyRichGradient(text, "font", startColor, endColor, nil, nil, nil, nil, true) -- after
    ```
    Same for the `RawAPI`, `SplitRichTextSections` also has a new 2nd argument - `tag` (old calls error because of it)
    ```luau
    RawAPI.SplitRichTextSections(text, true) -- before
    RawAPI.SplitRichTextSections(text, nil, true) -- after
    ```
- **Breaking:** broken RichText is fixed by default now (see `:Doctor` below)
- **Start-End** argument pairs for Color and Transparency now support a corresponding Sequence (first fit of two is picked) or a single value of a corresponding type, i.e. `:Apply("hi", color)` and `:Apply("hi", nil, color)` are the same
- Added `:Mark` and `:Stroke`, same as `:Apply` but for the highlight (`<mark>`) and the outline (`<stroke>`). `:Mark` has no `attributes` argument, because `<mark>` only has a color and a transparency
- Added transparency with `startTransparency` and `endTransparency`. `endTransparency` can be left empty, you can just send a `NumberSequence`!
    > `:Mark` clamps it to 0-1, because Roblox shows the whole label as raw markup otherwise. `:Apply` and `:Stroke` take any number for transparency
- Added `attributes`, so more of `<font>` and `<stroke>` can change along the text: `size`, `weight`, `face`, `family` in `:Apply` and `thickness`, `joins`, `sizing` in `:Stroke`
    ```luau
    RichGradient:Apply("Hello", nil, nil, nil, nil, {
        size = NumberSequence.new(12, 40),
        weight = Enum.FontWeight.Bold,
        face = {{Value = Enum.Font.Arcade}, {Time = 0.5, Value = "Michroma"}}, -- names switch at Time, they don't blend
    })
    ```
    - Numbers take a number, a `NumberSequence` or keypoints. Names take a string, an `EnumItem` or keypoints. `weight` takes all of them. A value Roblox doesn't accept is skipped with a warning
    - `Time` can be left out in the first (0) and the last (1) keypoint, and outside 0-1 it is used as it is. A list of names writes nothing before its first `Time`, a list of numbers holds its first value
- Added `:Doctor(richText, options)`, which fixes broken RichText without applying a gradient. `:Apply`, `:Mark` and `:Stroke` do it too and take the same `doctorOptions` table. There are five switches in `DoctorOptions`, all on by default except `isHangingClosingRemoved`:
    - `isAutoClosedAtEnd` - a tag that's never closed gets closed at the end, `false` shows it as text
    - `isHangingClosingRemoved` - a closing tag that was never opened is shown as text, `true` removes it (off by default)
    - `isWrongOrderFixed` - `<b>1<i>2</b>3</i>` becomes `<b>1<i>2</i></b><i>3</i>`, `false` leaves it broken as is
    - `isUnknownTagShownAsText` - tags Roblox doesn't support, like `<Player1>`, are shown as text, `false` leaves them
    - `isBrokenAttributeFixed` - one unreadable attribute makes the whole label show as raw markup. Missing quotes get added, what's still broken gets removed. `false` shows the tag and its closing one as text
    ```luau
    RichGradient:Doctor("Hi <b>bold") -- Hi <b>bold</b>
    RichGradient:Doctor("<font color=#ff0000>Hi</font>") -- <font color="#ff0000">Hi</font>
    ```
- Added escaping for special characters, so they don't break the label. `SplitRichTextSections` does it once, so its `Graphemes` are ready for RichText.
    - Already escaped ones (`&lt;`, `&#60;`, `&#x3c;`) are kept and count as one grapheme. Numeric ones only work up to 127, because Roblox turns the rest into broken characters, and `&#0;` cuts off the text after it
- Added `GetSequenceKeypointsAt` to `RawAPI`
- More types are now exported: `RichGradient` (the module itself), `GradientTag`, `DoctorOptions`, `FontAttributes`, `StrokeAttributes`, `NumberAttribute`, `NameAttribute` and `AttributeKeypoint`
- `startColor` is optional now, and `endColor` can be a `ColorSequence`/`Color3` too. With no color at all only the other attributes get written. A wrong type used to warn and return the text unchanged, now it's ignored like `nil`
- Text that isn't a string now errors with the actual value and its type
- Improved `\br` detection! `BreaksIndex` constant added; While working on v0.1.0 Roblox has fixed `\br` so it doesn't break anything now. `isBrPreserved` is now a toggle to preserve line breaks instead of showing all breaks as text (set it to `true` to get line breaks)
- Fixed closing tags that were never opened losing their `<`: `Hello</b>` showed as `Hello/b>`
- Fixed comments with a `>` inside being cut at it: `<!-- x > y -->`. They're read up to `-->` now, an unclosed one is shown as text
- Fixed `Color3`s with a `nan` throwing `Unable to convert color to valid hex code`, the color is skipped with a warning now
- Fixed a combining character (e.g. an accent) right after a tag getting lost
- Fixed lots of `<` in a row being very slow: for each one the whole rest of the text was searched with `%b<>`

# v0.0.0

- Added `isBrPreserved` argument, `false` by default - treats all `<br>` and like tags as usual text to apply gradient to, effectively saving you from it breaking the RichText formatting by Roblox. If you want to keep it however, pass `true` and enjoy seeing the plain text full of `<font color=...>` tags for every character!
- Stack will search nearest instead of oldest tag to be closed.
- Cases with multiple keypoints at the same time (especially at `0` producing NaN) are now handled.
- Added RawAPI for access to the Raw API - only use it if you know what you're doing (and made some of the types exported to comply with this addition)
- Minor changes like unified logic for grapheme pushing, all variables declared as `local`/`const`, etc.

# pre-publish

- first ever publicly revealed at https://github.com/Coffilhg/Useful-Modules/blob/ServerMessages/src/ServerMessages.luau
- later rescripted to use `utf8.graphemes` and easier to understand + minor ai assistance to prevent edge cases appears at https://github.com/Coffilhg/CoffeeMixer/blob/main/src/Main/RichGradient.luau