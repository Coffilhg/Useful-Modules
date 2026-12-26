--!strict
--!optimize 2

-- Edits one custom value (see Util/CustomValue): a single value, or a gradient whose keypoints
-- are handles on a preview bar with Inputs for the selected keypoint below it.

const UIS = game:GetService(`UserInputService`)

const CreateInstanceReaction = require(`../../DevPackages/CreateInstanceReaction`)
const C = CreateInstanceReaction:Unpack()
const Reaction = require(`../../DevPackages/Reaction`)
const V, O, Copy, rmV = Reaction.V, Reaction.O, Reaction.C, Reaction.rmV

const Style = require(`../Style`)
const Colors, TextColors, Font = Style.Colors, Style.TextColors, Style.Font
const Preview = require(`../Util/Preview`)
const CustomValue = require(`../Util/CustomValue`)

const WinColorPick = require(`../Util/WinColorPick`)
const ColorPicker = WinColorPick.Picker
const Input = WinColorPick.Input
const InputString = WinColorPick.InputString
const UIPadding = WinColorPick.UIPadding

type Entry = CustomValue.Entry
type Key = CustomValue.Key

const White = ColorSequence.new(Color3.new(1, 1, 1))
const Opaque = NumberSequence.new(0)

const RowHeight = 0.3 -- each of the three rows, as a share of the editor's height
const RowGap = (1 - 3 * RowHeight) / 2
const HandleWidth = 14
const HandleOverhang = 5 -- how far a handle sticks out above and below the bar
const LabelHeight = 14 -- the values above the handles
const LabelLift = HandleOverhang + 4 -- from the bar to a value; a selected handle has a 3 px outline too
const LabelGap = 6 -- the least space between two of them

export type Props = {
	Entry: Reaction.V<Entry?>,
	OnClose: () -> (),
	Size: UDim2,
	Position: UDim2,
	AnchorPoint: Vector2,
}

const ButtonCount = 5 -- in the header; their widths share it
const ButtonGap = 0.01
const ButtonWidth = (1 - (ButtonCount - 1) * ButtonGap) / ButtonCount

const function Button(text: string, isActive: Reaction.V<boolean>?, onClick: () -> ()): TextButton
	const isHovered = V(false)
	const button = C "TextButton" {
		AutoButtonColor = false,
		BackgroundColor3 = Copy(function()
			return if isHovered() or (isActive and isActive()) then Colors.Hover() else Colors.Button()
		end),
		BorderSizePixel = 0,
		FontFace = Font.Main,
		Size = UDim2.new(ButtonWidth, 0, 1, 0),
		Text = text,
		TextColor3 = Copy(function()
			return if isHovered() or (isActive and isActive()) then TextColors.Hover() else TextColors.Button()
		end),
		TextScaled = true,
		C "UITextSizeConstraint" {
			MaxTextSize = 18,
		},
		C "UICorner" {
			CornerRadius = UDim.new(0, 8),
		},
		C "UIStroke" {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Thickness = 2,
			Color = Colors.Active,
			Transparency = Copy(function()
				return if isActive and isActive() then 0 else 1
			end),
		},
		UIPadding({4, 6}),
	}
	button.MouseEnter:Connect(function()
		isHovered(true)
	end)
	button.MouseLeave:Connect(function()
		isHovered(false)
	end)
	button.Activated:Connect(function()
		onClick()
	end)
	return button
end

return function(props: Props): Frame
	const entry = props.Entry
	-- the selected keypoint itself, not its index: indices change when keys pass each other
	const selected = V(nil :: Key?)

	const isGradient = Copy(function()
		const e = entry()
		return e ~= nil and e.IsGradient()
	end)
	const kind = Copy(function(): CustomValue.Kind?
		const e = entry()
		return if e then e.Kind else nil
	end)
	-- the keypoint the Inputs edit; also reads IsGradient, so switching the mode reloads the Inputs
	const selectedKey = Copy(function(): Key?
		const e = entry()
		if not e then
			return nil
		end
		e.IsGradient()
		const keys = e.Keys()
		const key = selected()
		if key and table.find(keys, key) then
			return key
		end
		return keys[1]
	end)
	-- where the selected key is in the list right now
	const selectedIndex = Copy(function(): number
		const e = entry()
		const key = selectedKey()
		return if e and key then table.find(e.Keys(), key) or 1 else 1
	end)

	O(entry, function(e: Entry?)
		selected(if e then e.Keys()[1] else nil)
	end)



	--- Inputs (bridged to the selected keypoint, or to the single value) ---
	const timeValue = V(0)
	const valueText = V(``)
	const envelopeText = V(``)
	const minTime = Copy(function()
		const e = entry()
		if not e then
			return 0
		end
		const minimum = CustomValue.TimeLimits(e, selectedIndex())
		return minimum
	end)
	const maxTime = Copy(function()
		const e = entry()
		if not e then
			return 1
		end
		const _, maximum = CustomValue.TimeLimits(e, selectedIndex())
		return maximum
	end)

	local isLoading = false
	local unseeTime: (() -> ())? = nil
	const function Load()
		isLoading = true
		if unseeTime then
			unseeTime()
			unseeTime = nil
		end
		const e = entry()
		const key = selectedKey()
		if e and e.IsGradient() and key then
			timeValue(key.Time())
			valueText(tostring(key.Value()))
			envelopeText(tostring(key.Envelope()))
			-- a dragged handle moves the time shown in the Input
			unseeTime = O(key.Time, function(t: number)
				if timeValue() == t then
					return
				end
				isLoading = true
				timeValue(t)
				isLoading = false
			end)
		elseif e and e.Kind ~= "Color" then
			valueText(tostring(e.Single()))
		end
		isLoading = false
	end
	O(selectedKey, Load)

	-- every write back is guarded by an equality check: the values don't skip equal writes,
	-- so without it the Input and the keypoint would keep echoing each other
	O(timeValue, function(t: number)
		if isLoading then
			return
		end
		const e = entry()
		const key = selectedKey()
		if e and key and key.Time() ~= t then
			CustomValue.SetKeyTime(e, key, t)
		end
	end)
	-- a number is anything tonumber understands, NOT clamped; an attribute knows its own values
	O(valueText, function(text: string)
		if isLoading then
			return
		end
		const e = entry()
		if not e then
			return
		end
		const value: any = if e.Attribute then e.Attribute.Parse(text) else tonumber(text)
		if value == nil then
			return
		end
		if e.IsGradient() then
			const key = selectedKey()
			if key and key.Value() ~= value then
				key.Value(value)
			end
		elseif e.Single() ~= value then
			e.Single(value)
		end
	end)
	O(envelopeText, function(text: string)
		if isLoading then
			return
		end
		const n = tonumber(text)
		const key = selectedKey()
		if n and key and key.Envelope() ~= n then
			key.Envelope(n)
		end
	end)

	-- the Color3 value the swatch shows and the ColorPicker edits
	const colorTarget = Copy(function(): Reaction.V<Color3>?
		const e = entry()
		if not e or e.Kind ~= "Color" then
			return nil
		end
		if e.IsGradient() then
			const key = selectedKey()
			return if key then key.Color else nil
		end
		return e.Single
	end)
	const swatch = C "TextButton" {
		Name = `Swatch`,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.55, 1),
		BackgroundColor3 = Copy(function()
			const target = colorTarget()
			return if target then target() else Color3.new(1, 1, 1)
		end),
		BorderSizePixel = 0,
		Text = ``,
		C "UICorner" {
			CornerRadius = UDim.new(0, 6),
		},
		C "UIStroke" {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Colors.Outline,
			Thickness = 2,
		},
	}
	swatch.Activated:Connect(function()
		const target = colorTarget()
		if target then
			ColorPicker.Open(target) -- init.server.luau has already given it a parent
		end
	end)

	const inputsRow = C "Frame" {
		Name = `Inputs`,
		BackgroundTransparency = 1,
		Position = Copy(function()
			-- without the gradient bar, the Inputs move up into its row
			return UDim2.fromScale(0, if isGradient() then 2 * (RowHeight + RowGap) else RowHeight + RowGap)
		end),
		Size = UDim2.fromScale(1, RowHeight),
		C "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		},
	}
	const timeInput = Input({
		Value = timeValue,
		Min = minTime,
		Max = maxTime,
		Step = V(0.001),
		Label = `Time:`,
		Size = UDim2.fromScale(0.32, 1),
		LayoutOrder = 1,
	})
	const colorField = C "Frame" {
		Name = `Color`,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.fromScale(0.32, 1),
		C "TextLabel" {
			BackgroundTransparency = 1,
			FontFace = Font.Main,
			Size = UDim2.fromScale(0.42, 1),
			Text = `Color:`,
			TextColor3 = Colors.Active,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Right,
			UIPadding(3),
		},
		swatch,
		C "UIAspectRatioConstraint" {
			AspectRatio = 121 / 28,
		},
	}
	const valueInput = InputString({
		Value = valueText,
		Label = `Value:`,
		Size = UDim2.fromScale(0.32, 1),
		LayoutOrder = 3,
	})
	const envelopeInput = InputString({
		Value = envelopeText,
		Label = `Envelope:`,
		Size = UDim2.fromScale(0.32, 1),
		LayoutOrder = 4,
	})
	-- names are longer than numbers and there's a known list of them to step through
	const nameInput = InputString({
		Value = valueText,
		Label = `Value:`,
		Size = UDim2.fromScale(0.48, 1),
		AspectRatio = 6.5,
		BoxShare = 0.74,
		LayoutOrder = 3,
	})
	const function StepName(step: number)
		const e = entry()
		const names = if e and e.Attribute then e.Attribute.Names else nil
		if not e or not names then
			return
		end
		const key = selectedKey()
		const value = if e.IsGradient() and key then key.Value() else e.Single()
		const index = table.find(names, value)
		-- a value that isn't in the list (e.g. a weight's number) starts from the list's end
		const nextIndex = if index then (index - 1 + step) % #names + 1 elseif step > 0 then 1 else #names
		valueText(names[nextIndex])
	end
	const nameButtons = {
		Button(`<`, nil, function()
			StepName(-1)
		end),
		Button(`>`, nil, function()
			StepName(1)
		end),
	}

	const inputsState = Copy(function(): {any}
		const e = entry()
		return {kind(), isGradient(), e ~= nil and e.Attribute ~= nil and e.Attribute.Names ~= nil}
	end)
	const function ShowInputs(state: {any})
		const k, gradient, hasNames = state[1], state[2], state[3]
		timeInput.Visible = gradient
		colorField.Visible = k == "Color"
		valueInput.Visible = k ~= nil and k ~= "Color" and not hasNames
		nameInput.Visible = hasNames
		for _, button in nameButtons do
			button.Visible = hasNames
		end
		envelopeInput.Visible = k == "Transparency" and gradient
	end
	O(inputsState, ShowInputs)
	ShowInputs(inputsState())
	timeInput.Parent = inputsRow
	colorField.Parent = inputsRow
	valueInput.Parent = inputsRow
	envelopeInput.Parent = inputsRow
	nameInput.Parent = inputsRow
	for i, button in nameButtons do
		button.LayoutOrder = 3 + i
		button.Size = UDim2.fromScale(0.06, 0.7)
		button.Parent = inputsRow
	end



	--- Gradient bar with a handle per keypoint ---
	-- the bar's left edge is time 0 and its right edge time 1, half a handle in from the
	-- editor's sides, so the end handles don't stick out
	-- an attribute's bar is lower, to leave room for the values above the handles
	const labelRoom = Copy(function(): number
		return if kind() == "Attribute" then LabelHeight + 4 else 0
	end)
	const barPosition = Copy(function()
		return UDim2.new(0, HandleWidth / 2, RowHeight + RowGap, labelRoom())
	end)
	const barSize = Copy(function()
		return UDim2.new(1, -HandleWidth, RowHeight, -labelRoom())
	end)
	const bar = C "Frame" {
		Name = `GradientBar`,
		Position = barPosition,
		Size = barSize,
		Visible = isGradient,
		-- like the gradient previews: white tinted by a UIGradient; a transparency gradient is
		-- the text color fading over the editor's background
		BackgroundColor3 = Copy(function()
			return if kind() == "Transparency" then TextColors.Primary() else Color3.new(1, 1, 1)
		end),
		BorderSizePixel = 0,
		C "UICorner" {
			CornerRadius = UDim.new(0, 12),
		},
		C "UIStroke" {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Thickness = 3,
			Color = Colors.Hover,
		},
		C "UIGradient" {
			Color = Copy(function()
				const e = entry()
				if e and e.IsGradient() then
					const value = e.Value()
					if typeof(value) == `ColorSequence` then
						return value
					elseif type(value) == `table` then
						return Preview.AttributeSequence(value)
					end
				end
				return White
			end),
			Transparency = Copy(function()
				const e = entry()
				if e and e.Kind == "Transparency" and e.IsGradient() then
					const value = e.Value()
					if typeof(value) == `NumberSequence` then
						return Preview.DisplayTransparency(value)
					end
				end
				return Opaque
			end),
		},
	}
	-- the handles sit in a frame over the bar without its UIGradient, so they're never faded by it
	const handles = C "Frame" {
		Name = `Handles`,
		BackgroundTransparency = 1,
		Position = barPosition,
		Size = barSize,
		Visible = isGradient,
		ZIndex = 2,
	}
	const barWidth = V(handles.AbsoluteSize.X)
	handles:GetPropertyChangedSignal(`AbsoluteSize`):Connect(function()
		barWidth(handles.AbsoluteSize.X)
	end)

	-- The width of every key's label. Made when first asked for: a label also needs the next one's,
	-- which may not be built yet.
	const labelWidths: {[Key]: Reaction.V<number>} = {}
	const function LabelWidth(key: Key): Reaction.V<number>
		const width = labelWidths[key] or V(0)
		labelWidths[key] = width
		return width
	end
	-- @return The left edge of a key's label in pixels. The label is centered above its handle in the middle
	-- of the bar and lines up with the handle's outer edge at the ends, so it never leaves the editor.
	const function LabelLeft(key: Key): number
		const t: number = key.Time()
		return t * barWidth() + (t - 0.5) * HandleWidth - t * LabelWidth(key)()
	end

	-- One handle per key, kept while its key exists: when keys pass each other only their
	-- order changes, so the handle being dragged must survive that (rebuilding it would end the drag).
	type Handle = {
		Instance: Instance,
		Label: Instance?, -- attributes only
		Copies: {Reaction.V<any>},
	}
	local handlesEntry: Entry? = nil
	const handlesByKey: {[Key]: Handle} = {}
	const function DestroyHandle(key: Key)
		const handle = handlesByKey[key]
		if not handle then
			return
		end
		handlesByKey[key] = nil
		handle.Instance:Destroy()
		if handle.Label then
			handle.Label:Destroy()
		end
		for _, copy in handle.Copies do
			rmV(copy)
		end
		const width = labelWidths[key]
		if width then
			labelWidths[key] = nil
			rmV(width)
		end
	end

	const function BuildHandle(e: Entry, key: Key)
		local valueLabel: TextLabel? = nil
		const isSelected = Copy(function()
			return selectedKey() == key
		end)
		const position = Copy(function()
			return UDim2.fromScale(key.Time(), 0.5)
		end)
		const copies: {Reaction.V<any>} = {isSelected, position}
		if e.Attribute then
			-- the bar's colors don't tell the value, so it's written above the handle
			const labelPosition = Copy(function()
				return UDim2.fromOffset(LabelLeft(key), -LabelLift)
			end)
			-- hidden when it would run into the next one; the last one always stays
			const labelTransparency = Copy(function()
				const keys = e.Keys()
				const nextKey = keys[(table.find(keys, key) or #keys) + 1]
				if not nextKey then
					return 0
				end
				const right: number = LabelLeft(key) + LabelWidth(key)()
				return if right + LabelGap <= LabelLeft(nextKey) then 0 else 1
			end)
			const labelText = Copy(function()
				const text = tostring(key.Value())
				return string.match(text, `([^/]+)%.json$`) or text -- a family's path is too long
			end)
			for _, copy in {labelPosition, labelTransparency, labelText} :: {any} do
				table.insert(copies, copy)
			end
			const label = C "TextLabel" {
				Name = `Value`,
				AnchorPoint = Vector2.new(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				FontFace = Font.Main,
				Position = labelPosition,
				Size = UDim2.fromOffset(0, LabelHeight),
				Text = labelText,
				TextColor3 = TextColors.Hover,
				TextSize = 14,
				TextTransparency = labelTransparency, -- not Visible: a hidden label has to be measured too
			}
			label:GetPropertyChangedSignal(`AbsoluteSize`):Connect(function()
				LabelWidth(key)(label.AbsoluteSize.X)
			end)
			valueLabel = label
		end

		const handle = C "TextButton" {
			Name = `Handle`,
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = UDim2.new(0, HandleWidth, 1, 2 * HandleOverhang),
			BackgroundColor3 = if e.Kind == "Color" then key.Color else Colors.Active,
			BorderSizePixel = 0,
			Text = ``,
			-- 2 for every draggable; 1 for a key that arrived at an end where another one was
			ZIndex = key.ZIndex,
			C "UICorner" {
				CornerRadius = UDim.new(0, 5),
			},
			C "UIStroke" {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Copy(function()
					return if isSelected() then Colors.Active() else Colors.Outline()
				end),
				Thickness = Copy(function()
					return if isSelected() then 3 else 2
				end),
			},
		}

		-- a press selects (and, unless the key is
		-- locked at an end, starts dragging); the drag follows the pointer until that input ends
		local isDragging = false
		const function move(x: number)
			const size = handles.AbsoluteSize.X
			if size <= 0 then
				return
			end
			const raw = (x - handles.AbsolutePosition.X) / size
			-- SetKeyTime clamps and reorders the keys when they pass each other
			CustomValue.SetKeyTime(e, key, math.round(raw * 1000) / 1000)
		end

		handle.InputBegan:Connect(function(input: InputObject)
			const inputType = input.UserInputType
			if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
				return
			end
			const index = table.find(e.Keys(), key)
			if not index then
				return
			end
			selected(key)
			if isDragging or CustomValue.IsLocked(e, index) then
				return -- the only key at 0 (or 1) stays there
			end
			isDragging = true

			-- a touch only follows its own finger; a mouse follows its movement
			const function isOurs(other: InputObject): boolean
				if inputType == Enum.UserInputType.Touch then
					return other == input
				end
				return other.UserInputType == Enum.UserInputType.MouseMovement
					or other.UserInputType == Enum.UserInputType.MouseButton1
			end

			local changedConnection: RBXScriptConnection
			local endedConnection: RBXScriptConnection
			changedConnection = UIS.InputChanged:Connect(function(other: InputObject)
				if isOurs(other) then
					move(other.Position.X)
				end
			end)
			endedConnection = UIS.InputEnded:Connect(function(other: InputObject)
				if other.UserInputType ~= inputType or not isOurs(other) then
					return
				end
				move(other.Position.X)
				isDragging = false
				changedConnection:Disconnect()
				endedConnection:Disconnect()
			end)
			handle.Destroying:Once(function()
				changedConnection:Disconnect()
				endedConnection:Disconnect()
			end)
		end)

		handlesByKey[key] = {Instance = handle, Label = valueLabel, Copies = copies}
		if valueLabel then
			valueLabel.Parent = handles
		end
		handle.Parent = handles
	end

	O(Copy(function()
		const e = entry()
		if not e then
			return {}
		end
		return {Entry = e, Keys = e.Keys()}
	end), function(state: any)
		const e: Entry? = state.Entry
		if e ~= handlesEntry then
			-- another value: none of the old handles belong to it
			for key in handlesByKey do
				DestroyHandle(key)
			end
			handlesEntry = e
		end
		if not e then
			return
		end
		const current: {[Key]: true} = {}
		for _, key in state.Keys do
			current[key] = true
			if not handlesByKey[key] then
				BuildHandle(e, key)
			end
		end
		for key in handlesByKey do
			if not current[key] then
				DestroyHandle(key)
			end
		end
	end)



	--- Header: title and buttons ---
	const header = C "Frame" {
		Name = `Header`,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, RowHeight),
		C "TextLabel" {
			Name = `Title`,
			BackgroundTransparency = 1,
			FontFace = Font.Main,
			Size = UDim2.fromScale(0.3, 1),
			Text = Copy(function()
				const e = entry()
				if not e then
					return ``
				end
				const problem = e.Error()
				const title = `Custom #{e.Id}`
				return if problem and e.IsGradient() then `{title}: {problem}` else title
			end),
			TextColor3 = Copy(function()
				const e = entry()
				return if e and e.Error() and e.IsGradient() then Colors.Red() else TextColors.Primary()
			end),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			C "UITextSizeConstraint" {
				MaxTextSize = 20,
			},
		},
		C "Frame" {
			Name = `Buttons`,
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.7, 1),
			C "UIListLayout" {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(ButtonGap, 0),
			},
			Button(`Single`, Copy(function()
				return not isGradient()
			end), function()
				const e = entry()
				if e then
					e.IsGradient(false)
				end
			end),
			Button(`Gradient`, isGradient, function()
				const e = entry()
				if e then
					e.IsGradient(true)
				end
			end),
			Button(`+ Key`, nil, function()
				const e = entry()
				if not e then
					return
				end
				if not e.IsGradient() then
					e.IsGradient(true)
					return
				end
				const index = CustomValue.AddKey(e, selectedIndex())
				if index then
					selected(e.Keys()[index])
				end
			end),
			Button(`- Key`, nil, function()
				const e = entry()
				if not e or not e.IsGradient() then
					return
				end
				const index = selectedIndex()
				if CustomValue.RemoveKey(e, index) then
					selected(e.Keys()[math.max(1, index - 1)])
				end
			end),
			Button(`Close`, nil, props.OnClose),
		},
	}

	return C "Frame" {
		Name = `SequenceEditor`,
		AnchorPoint = props.AnchorPoint,
		Position = props.Position,
		Size = props.Size,
		Visible = Copy(function()
			return entry() ~= nil
		end),
		BackgroundColor3 = Colors.Div,
		BorderSizePixel = 0,
		C "Frame" {
			Name = `Content`,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			UIPadding({9}),
			header,
			bar,
			handles,
			inputsRow,
		},
	}
end
