--!strict

const Players = game:GetService(`Players`)
const GuiS = game:GetService(`GuiService`)
const UIS = game:GetService(`UserInputService`)

const GreatUIDrag = require(`./Packages/GreatUIDrag`)
const CreateInstanceReaction = require(`./DevPackages/CreateInstanceReaction`)
const Reaction = require(`./DevPackages/Reaction`)

const CR = CreateInstanceReaction.Create
const V, _, C = Reaction:Unpack()

const PlayerGui = (Players.LocalPlayer :: Player):WaitForChild(`PlayerGui`)



--- GUI ---
-- toggled on every click of the TextButton below
const IgnoreInset = V(true)

const ScreenGui = CR(`ScreenGui`)({
	Name = `GreatUIDragTestGui`,
	IgnoreGuiInset = IgnoreInset, -- while true, the bar below covers the TopBar
	-- the device's safe area: nothing is drawn under a notch or rounded corners, where ClipToDeviceSafeArea would cut it
	-- (press E to cycle through the other ScreenInsets)
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	ResetOnSpawn = false,
	Parent = PlayerGui,
})

-- TopBar inset (number) -> V the bar's Size and Text follow; re-read whenever the ScreenGui's size changes (device switch, resize)
const function GetInset(): number
	return GuiS:GetGuiInset().Y
end
const Inset = V(GetInset())
ScreenGui:GetPropertyChangedSignal(`AbsoluteSize`):Connect(function()
	Inset(GetInset())
end)

CR(`TextLabel`)({
	Name = `InsetBar`,
	BackgroundColor3 = Color3.fromRGB(255, 170, 0),
	BackgroundTransparency = 0.6,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0.5,
	Size = C(function()
		return UDim2.new(1, 0, 0, Inset())
	end),
	Text = C(function()
		return `GuiInset: {Inset()}px`
	end),
	Parent = ScreenGui,
})



--- The subject: one drag element, every option of it adjustable in the panel on the left ---
const PosX = V(0)
const PosY = V(0)

const Subject = CR(`TextButton`)({
	Name = `Subject`,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.55, 0.45),
	Size = UDim2.fromOffset(160, 60),
	BackgroundColor3 = Color3.fromRGB(40, 40, 60),
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	Text = C(function()
		return `Drag me\nX: {math.round(PosX())}, Y: {math.round(PosY())}`
	end),
	Parent = ScreenGui,
}) :: TextButton

-- initial position, before the first drag
PosX(Subject.AbsolutePosition.X + Subject.AbsoluteSize.X * Subject.AnchorPoint.X)
PosY(Subject.AbsolutePosition.Y + Subject.AbsoluteSize.Y * Subject.AnchorPoint.Y)

const Drag = GreatUIDrag(Subject, Subject, nil, nil, 30)
Drag.OnPositionChanged:Connect(function(x, y)
	PosX(x)
	PosY(y)
end)



--- Bounds targets (see the "bounds" row of the panel) ---
-- The grey area is a drag element too: drag its bar (above it) to move it, click the bar to resize it
const AreaSmall = V(true)
const Area = CR(`Frame`)({
	Name = `BoundsArea`,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.8, 0.35), -- initial position, before the first drag
	Size = C(function()
		return if AreaSmall() then UDim2.fromScale(0.2, 0.4) else UDim2.fromScale(0.3, 0.55)
	end),
	BackgroundColor3 = Color3.fromRGB(90, 90, 90),
	BackgroundTransparency = 0.5,
	Parent = ScreenGui,
})
const MoveArea = CR(`TextButton`)({
	Name = `MoveArea`,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 0), -- above the area, so nothing bound to it can cover it
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundColor3 = Color3.fromRGB(60, 60, 60),
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	Text = `Drag me, click to resize`,
	Parent = Area,
}) :: TextButton
-- padding: the bar sits above the area, so the top keeps 30 px more room
const AreaDrag = GreatUIDrag(Area, MoveArea, nil, nil, {38, 8, 8, 8})
-- a press that never turned into a drag (shorter than dragStartDelay) is a click
AreaDrag.OnDragReleased:Connect(function(_, wasDragged)
	if not wasDragged then
		AreaSmall(not AreaSmall())
	end
end)

-- its canvas is three times its height: scroll it
const Scroller = CR(`ScrollingFrame`)({
	Name = `BoundsScroller`,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.8, 0.82),
	Size = UDim2.fromScale(0.2, 0.3),
	CanvasSize = UDim2.fromScale(0, 3),
	BackgroundColor3 = Color3.fromRGB(50, 50, 70),
	Parent = ScreenGui,
}) :: ScrollingFrame



--- Options panel ---
-- Every option of the subject, through its setters. Values are read back from the DragElement's fields after every
-- change (Refresh), so the panel shows what the setter really stored (e.g. the default after an invalid input)
const Panel = CR(`Frame`)({
	Name = `OptionsPanel`,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromScale(0, 0.55), -- initial position, the padding brings it in on the first drag
	Size = UDim2.fromScale(0.34, 0.85),
	BackgroundColor3 = Color3.fromRGB(20, 20, 28),
	BackgroundTransparency = 0.15,
	Parent = ScreenGui,
}) :: Frame
const PanelBar = CR(`TextButton`)({
	Name = `Bar`,
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundColor3 = Color3.fromRGB(45, 45, 60),
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	Text = `Options of "Drag me" (drag me)`,
	Parent = Panel,
}) :: TextButton
const PanelList = CR(`ScrollingFrame`)({
	Name = `List`,
	Position = UDim2.fromOffset(0, 26),
	Size = UDim2.new(1, 0, 1, -26),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	BackgroundTransparency = 1,
	Parent = Panel,
}) :: ScrollingFrame
CR(`UIListLayout`)({
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 2),
	Parent = PanelList,
})
const PanelDrag = GreatUIDrag(Panel, PanelBar, nil, nil, 8)

const D = Drag :: any -- reads the stored values back (private fields, fine for a test)

local RowOrder = 0
const Refreshers: {() -> ()} = {}
const function Refresh()
	for _, refresh in Refreshers do
		refresh()
	end
end

const RowHeight = 26
const LabelWidth = 0.44

const function Row(name: string): Frame
	RowOrder += 1
	const row = CR(`Frame`)({
		Name = name,
		LayoutOrder = RowOrder,
		Size = UDim2.new(1, -8, 0, RowHeight),
		BackgroundTransparency = 1,
		Parent = PanelList,
	}) :: Frame
	CR(`TextLabel`)({
		Size = UDim2.fromScale(LabelWidth, 1),
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = name,
		Parent = row,
	})
	return row
end

const function Heading(text: string)
	RowOrder += 1
	CR(`TextLabel`)({
		LayoutOrder = RowOrder,
		Size = UDim2.new(1, -8, 0, 18),
		BackgroundTransparency = 1,
		TextColor3 = Color3.fromRGB(255, 200, 90),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		Parent = PanelList,
	})
end

-- a button inside a row, x and width in Scale of the row
const function RowButton(row: Frame, x: number, width: number, text: string, onClick: () -> ()): TextButton
	const button = CR(`TextButton`)({
		Position = UDim2.fromScale(x, 0),
		Size = UDim2.new(width, -2, 1, 0),
		BackgroundColor3 = Color3.fromRGB(60, 60, 80),
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Text = text,
		Parent = row,
	}) :: TextButton
	button.Activated:Connect(function()
		onClick()
		Refresh()
	end)
	return button
end

const function Format(value: number): string
	return tostring(math.round(value * 1000) / 1000)
end

-- boolean: one button showing the value, a click flips it
const function Toggle(name: string, read: () -> boolean, write: (boolean) -> ())
	const row = Row(name)
	const button = RowButton(row, LabelWidth, 1 - LabelWidth, ``, function()
		write(not read())
	end)
	table.insert(Refreshers, function()
		const value = read()
		button.Text = tostring(value)
		button.BackgroundColor3 = if value then Color3.fromRGB(40, 140, 70) else Color3.fromRGB(140, 50, 50)
	end)
end

-- number: - / TextBox / + / default. The TextBox passes what's typed to the setter as is (so the setter's own
-- validation is what's tested); - and + step from the shown value, - never below minimum.
-- read returns nil when the stored value is "the default" (slideTime), effective then gives the number it stands for
const function Number(
	name: string,
	read: () -> number?,
	write: (number?) -> (),
	step: number,
	minimum: number?,
	effective: (() -> number)?
)
	const row = Row(name)
	const x = LabelWidth
	RowButton(row, x, 0.1, `-`, function()
		const value = read() or (effective :: () -> number)()
		const nextValue = value - step
		write(if minimum then math.max(nextValue, minimum) else nextValue)
	end)
	const box = CR(`TextBox`)({
		Position = UDim2.fromScale(x + 0.1, 0),
		Size = UDim2.new(0.2, -2, 1, 0),
		BackgroundColor3 = Color3.fromRGB(235, 235, 235),
		TextColor3 = Color3.new(0, 0, 0),
		TextScaled = true,
		ClearTextOnFocus = false,
		Text = ``,
		Parent = row,
	}) :: TextBox
	box.FocusLost:Connect(function()
		const typed = tonumber(box.Text)
		if typed then
			write(typed)
		end
		Refresh()
	end)
	RowButton(row, x + 0.3, 0.1, `+`, function()
		write((read() or (effective :: () -> number)()) + step)
	end)
	RowButton(row, x + 0.4, 1 - x - 0.4, `default`, function()
		write(nil)
	end)
	table.insert(Refreshers, function()
		const value = read()
		box.Text = if value then Format(value) else `auto {Format((effective :: () -> number)())}`
	end)
end

-- several fixed choices: one button showing the current one, a click goes to the next
type Choice = {label: string, isCurrent: () -> boolean, apply: () -> ()}
const function Cycle(name: string, choices: {Choice})
	const row = Row(name)
	const button: TextButton = RowButton(row, LabelWidth, 1 - LabelWidth, ``, function()
		local current = 0
		for index, choice in choices do
			if choice.isCurrent() then
				current = index
				break
			end
		end
		choices[current % #choices + 1].apply()
	end)
	table.insert(Refreshers, function()
		button.Text = `?`
		for _, choice in choices do
			if choice.isCurrent() then
				button.Text = choice.label
				break
			end
		end
	end)
end

-- padding: a section like Studio's Padding properties, collapsed by default.
-- Collapsed, its TextBox takes the constructor's order (top right bottom left, 1 to 4 values, CSS-like);
-- a value is pixels ("8") or scale,offset ("0.04,8").
-- Expanded, a row per side takes "scale, offset" (or just pixels), and the top TextBox is greyed out, only showing what
-- the sides form together (as short as CSS allows)
const function UDimText(value: UDim): string
	return if value.Scale == 0 then Format(value.Offset) else `{Format(value.Scale)},{Format(value.Offset)}`
end
-- "0.04, 8", "0.04,8" or "8" (pixels); nil if it's neither
const function ParseUDim(text: string): UDim?
	const scale, offset = string.match(text, `^%s*([^,%s]+)%s*,%s*([^,%s]+)%s*$`)
	if scale and offset then
		const s, o = tonumber(scale), tonumber(offset)
		return if s and o then UDim.new(s, o) else nil
	end
	const pixels = tonumber((string.gsub(text, `%s`, ``)))
	return if pixels then UDim.new(0, pixels) else nil
end
const PaddingSides = {`top`, `right`, `bottom`, `left`} -- the constructor's order

const function PaddingSection()
	local isExpanded = false

	RowOrder += 1
	const row = CR(`Frame`)({
		Name = `paddingOptions`,
		LayoutOrder = RowOrder,
		Size = UDim2.new(1, -8, 0, RowHeight),
		BackgroundTransparency = 1,
		Parent = PanelList,
	}) :: Frame
	const arrow = CR(`TextButton`)({
		Name = `Expand`,
		Size = UDim2.fromScale(0.07, 1),
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Text = `▶`,
		Parent = row,
	}) :: TextButton
	CR(`TextLabel`)({
		Position = UDim2.fromScale(0.07, 0),
		Size = UDim2.fromScale(LabelWidth - 0.07, 1),
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = `paddingOptions`,
		Parent = row,
	})
	const box = CR(`TextBox`)({
		Position = UDim2.fromScale(LabelWidth, 0),
		Size = UDim2.new(1 - LabelWidth, 0, 1, 0),
		TextScaled = true,
		ClearTextOnFocus = false,
		Text = ``,
		Parent = row,
	}) :: TextBox
	box.FocusLost:Connect(function()
		if isExpanded then
			-- greyed out, only shows what the sides form together
			Refresh()
			return
		end
		const values: {UDim} = {}
		for token in string.gmatch(box.Text, `[^%s]+`) do
			const value = ParseUDim(token)
			if value then
				table.insert(values, value)
			end
		end
		-- nothing valid typed: the setter's default
		Drag:SetPadding(if #values == 0 then nil elseif #values == 1 then values[1] else values)
		Refresh()
	end)

	-- a row per side, in the order of Studio's Padding properties (see the image), hidden while collapsed
	const sideRows: {Frame} = {}
	const sideBoxes: {[string]: TextBox} = {}
	for _, side in {`bottom`, `left`, `right`, `top`} do
		RowOrder += 1
		const sideRow = CR(`Frame`)({
			Name = `Padding{string.upper(string.sub(side, 1, 1))}{string.sub(side, 2)}`,
			LayoutOrder = RowOrder,
			Size = UDim2.new(1, -8, 0, RowHeight),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = PanelList,
		}) :: Frame
		CR(`TextLabel`)({
			Position = UDim2.fromScale(0.1, 0),
			Size = UDim2.fromScale(LabelWidth - 0.1, 1),
			BackgroundTransparency = 1,
			TextColor3 = Color3.fromRGB(200, 200, 200),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = sideRow.Name,
			Parent = sideRow,
		})
		const sideBox = CR(`TextBox`)({
			Position = UDim2.fromScale(LabelWidth, 0),
			Size = UDim2.new(1 - LabelWidth, 0, 1, 0),
			BackgroundColor3 = Color3.fromRGB(235, 235, 235),
			TextColor3 = Color3.new(0, 0, 0),
			TextScaled = true,
			ClearTextOnFocus = false,
			Text = ``,
			Parent = sideRow,
		}) :: TextBox
		sideBox.FocusLost:Connect(function()
			const value = ParseUDim(sideBox.Text)
			if value then
				-- the other three sides stay as they are
				const padding = D._rawPadding
				const values: {UDim} = {}
				for index, name in PaddingSides do
					values[index] = if name == side then value else padding[name]
				end
				Drag:SetPadding(values)
			end
			Refresh()
		end)
		table.insert(sideRows, sideRow)
		sideBoxes[side] = sideBox
	end

	arrow.Activated:Connect(function()
		isExpanded = not isExpanded
		Refresh()
	end)

	table.insert(Refreshers, function()
		const padding = D._rawPadding
		const top, right, bottom, left = UDimText(padding.top), UDimText(padding.right), UDimText(padding.bottom), UDimText(padding.left)
		-- as short as CSS allows: 4 values, 3 (left = right), 2 (and top = bottom), 1 (all the same)
		box.Text = if left ~= right then `{top} {right} {bottom} {left}`
			elseif top ~= bottom then `{top} {right} {bottom}`
			elseif top ~= right then `{top} {right}`
			else top
		for side, sideBox in sideBoxes do
			const value = padding[side] :: UDim
			sideBox.Text = `{Format(value.Scale)}, {Format(value.Offset)}`
		end

		arrow.Text = if isExpanded then `▼` else `▶`
		for _, sideRow in sideRows do
			sideRow.Visible = isExpanded
		end
		-- expanded: the sides are edited below, the top box only shows what they form together
		box.TextEditable = not isExpanded
		box.BackgroundColor3 = if isExpanded then Color3.fromRGB(110, 110, 110) else Color3.fromRGB(235, 235, 235)
		box.TextColor3 = if isExpanded then Color3.fromRGB(200, 200, 200) else Color3.new(0, 0, 0)
	end)
end

-- moves the subject to another parent without moving it on the screen
const function Reparent(parent: GuiBase2d)
	if Subject.Parent == parent then
		return
	end
	const anchor = Subject.AbsolutePosition + Subject.AbsoluteSize * Subject.AnchorPoint
	Subject.Parent = parent
	local origin = parent.AbsolutePosition
	if parent:IsA(`ScrollingFrame`) then
		origin -= (parent :: ScrollingFrame).CanvasPosition
	end
	Drag:SetPosition(UDim2.fromOffset(anchor.X - origin.X, anchor.Y - origin.Y))
end

Heading(`Modes`)
Toggle(`isSlidingModeEnabled`, function() return D._isSlidingModeEnabled end, function(v) Drag:SetIsSlidingModeEnabled(v) end)
Toggle(`isSlideClampedToBounds`, function() return D._isSlideClampedToBounds end, function(v) Drag:SetIsSlideClampedToBounds(v) end)
Toggle(`isBounceOutOfBoundsEnabled`, function() return D._isBounceOutOfBoundsEnabled end, function(v) Drag:SetIsBounceOutOfBoundsEnabled(v) end)
Toggle(`isDragOutOfBoundsEnabled`, function() return D._isDragOutOfBoundsEnabled end, function(v) Drag:SetIsDragOutOfBoundsEnabled(v) end)

Heading(`Spring & input`)
Number(`damping`, function() return D._damping end, function(v) Drag:SetDamping(v) end, 0.1, 0.1)
Number(`speed`, function() return D._speed end, function(v) Drag:SetSpeed(v) end, 1, 1)
Number(`sensibilityMultiplier`, function() return D._sensibility end, function(v) Drag:SetSensibilityMultiplier(v) end, 0.25)
Number(`dragStartDelay`, function() return D._delay end, function(v) Drag:SetDragStartDelay(v) end, 0.05, 0)

Heading(`Sliding`)
Number(`slideTime`, function() return D._slideTime end, function(v) Drag:SetSlideTime(v) end, 0.025, 0.025, function()
	-- what nil stands for (see SetSlideTime)
	return if D._isSlideClampedToBounds then 1 / (4.2 * 1.9) else 0.3
end)
Number(`slideDistanceMultiplier`, function() return D._slideDistanceMultiplier end, function(v) Drag:SetSlideDistanceMultiplier(v) end, 0.5)
Number(`slideBounceSpeed`, function() return D._slideBounceSpeed end, function(v) Drag:SetSlideBounceSpeed(v) end, 2, 2)

Heading(`Bounds`)
PaddingSection()
Cycle(`bounds`, {
	{
		label = `nil (ScreenGui)`,
		isCurrent = function() return D._bounds == nil end,
		apply = function()
			Reparent(ScreenGui)
			Drag:SetBounds(nil)
		end,
	},
	{
		label = `true (Parent: area)`,
		isCurrent = function() return D._bounds == true and Subject.Parent == Area end,
		apply = function()
			Reparent(Area)
			Drag:SetBounds(true)
		end,
	},
	{
		label = `SetBounds(area)`,
		isCurrent = function() return D._bounds == Area end,
		apply = function()
			Reparent(ScreenGui)
			Drag:SetBounds(Area)
		end,
	},
	{
		label = `true (Parent: canvas)`,
		isCurrent = function() return D._bounds == true and Subject.Parent == Scroller end,
		apply = function()
			Reparent(Scroller)
			Drag:SetBounds(true)
		end,
	},
})

Heading(`Presets & actions`)
do
	const row = Row(`ApplyPreset`)
	RowButton(row, LabelWidth, (1 - LabelWidth) / 2, `Legacy`, function()
		Drag:ApplyPreset(`Legacy`)
	end)
	RowButton(row, LabelWidth + (1 - LabelWidth) / 2, (1 - LabelWidth) / 2, `PictureInPicture`, function()
		Drag:ApplyPreset(`PictureInPicture`)
	end)
end
do
	const row = Row(`SetPosition`)
	RowButton(row, LabelWidth, 1 - LabelWidth, `center of its parent`, function()
		Drag:SetPosition(UDim2.fromScale(0.5, 0.5))
	end)
end

Refresh()
--- /E Options panel ---

--- Touch event log (for testing on a real phone) ---
-- Checks the claim: MouseButton1Down fires for touches too, while TouchTap fires only AFTER the finger is lifted.
-- Every new press clears the log; times are milliseconds since the first event of the press.
-- (MouseButton1Down fires BEFORE UIS.InputBegan, so whichever comes first starts the press)
const LogGui = Instance.new(`ScreenGui`)
LogGui.Name = `TouchEventLog`
LogGui.ResetOnSpawn = false
LogGui.DisplayOrder = 10
LogGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
LogGui.Parent = PlayerGui

-- a picture-in-picture window: drag it by its bar (it goes to a side), sized by Scale so it fits phones too
const LogWindow = Instance.new(`Frame`)
LogWindow.Name = `LogWindow`
LogWindow.AnchorPoint = Vector2.new(0.5, 1)
LogWindow.Position = UDim2.fromScale(0.55, 1) -- initial position, below the subject; the padding brings it in on the first drag
LogWindow.Size = UDim2.fromScale(0.32, 0.45)
LogWindow.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
LogWindow.BackgroundTransparency = 0.25
LogWindow.Parent = LogGui

const LogHandle = Instance.new(`TextButton`)
LogHandle.Name = `Handle`
LogHandle.Size = UDim2.fromScale(1, 0.08)
LogHandle.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
LogHandle.TextColor3 = Color3.new(1, 1, 1)
LogHandle.TextScaled = true
LogHandle.Text = `Touch event log (drag me)`
LogHandle.Parent = LogWindow

const LogLabel = Instance.new(`TextLabel`)
LogLabel.Name = `Log`
LogLabel.Position = UDim2.fromScale(0, 0.08)
LogLabel.Size = UDim2.fromScale(1, 0.92)
LogLabel.BackgroundTransparency = 1
LogLabel.TextColor3 = Color3.new(1, 1, 1)
LogLabel.Font = Enum.Font.Code
LogLabel.TextScaled = true -- shrinks with the window; never bigger than on desktop (see the constraint)
LogLabel.TextXAlignment = Enum.TextXAlignment.Left
LogLabel.TextYAlignment = Enum.TextYAlignment.Top
LogLabel.TextWrapped = true
LogLabel.RichText = true
LogLabel.Interactable = false -- never takes input from the buttons below it
LogLabel.Parent = LogWindow
const LogTextSize = Instance.new(`UITextSizeConstraint`)
LogTextSize.MaxTextSize = 13
LogTextSize.Parent = LogLabel

const LogDrag = GreatUIDrag(LogWindow, LogHandle, nil, nil, 8):ApplyPreset(`PictureInPicture`)

local PressStart = os.clock()
local PressOpen = false
local Entries: {string} = {}
local Times: {[string]: number} = {}

const function Verdict(): string
	const lines = {}
	const touch = Times[`UIS.InputBegan Touch`]
	const down = Times[`MouseButton1Down`]
	const ended = Times[`UIS.InputEnded Touch`] or Times[`UIS.InputEnded MouseButton1`]
	const tap = Times[`TouchTap`]
	if touch then
		table.insert(lines, if down then `<font color="#5f5">MouseButton1Down fired for the touch</font>` else `<font color="#f55">MouseButton1Down did NOT fire for the touch</font>`)
	end
	if tap and ended then
		table.insert(lines, if tap >= ended
			then `<font color="#5f5">TouchTap came {math.round((tap - ended) * 1000)} ms AFTER the finger lifted</font>`
			else `<font color="#fa5">TouchTap came {math.round((ended - tap) * 1000)} ms BEFORE the finger lifted</font>`)
	elseif touch and ended and not tap then
		table.insert(lines, `TouchTap didn't fire (a drag, or a long press)`)
	end
	table.insert(lines, `drag active: {if (Drag :: any)._isActive then `<font color="#ff5">yes</font>` else `no`}`)
	return table.concat(lines, `\n`)
end

const function Render()
	LogLabel.Text = `{Verdict()}\n\n{table.concat(Entries, `\n`)}`
end

const function Log(name: string, detail: string?)
	const t = os.clock()
	Times[name] = Times[name] or t
	if #Entries >= 25 then
		return
	end
	table.insert(Entries, `+{string.format(`%4d`, math.round((t - PressStart) * 1000))} ms  {name}{if detail then ` {detail}` else ``}`)
	Render()
end

-- the first event of a press clears the log, the press stays open until UIS.InputEnded
const function BeginPress()
	if PressOpen then
		return
	end
	PressOpen = true
	PressStart = os.clock()
	table.clear(Entries)
	table.clear(Times)
end

-- presses on the log's own bar (moving the log) are left out, so moving it doesn't clear it
local IsLogPress = false
const function IsOnLogHandle(position: Vector3): boolean
	const p, size = LogHandle.AbsolutePosition, LogHandle.AbsoluteSize
	return position.X >= p.X and position.X <= p.X + size.X and position.Y >= p.Y and position.Y <= p.Y + size.Y
end

UIS.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
	const inputType = input.UserInputType
	if inputType == Enum.UserInputType.Touch or inputType == Enum.UserInputType.MouseButton1 then
		if IsOnLogHandle(input.Position) then
			IsLogPress = true
			return
		end
		BeginPress()
		Log(`UIS.InputBegan {inputType.Name}`, `processed={isProcessed}`)
	end
end)
UIS.InputEnded:Connect(function(input: InputObject)
	const inputType = input.UserInputType
	if inputType == Enum.UserInputType.Touch or inputType == Enum.UserInputType.MouseButton1 then
		if IsLogPress then
			IsLogPress = false
			return
		end
		Log(`UIS.InputEnded {inputType.Name}`)
		PressOpen = false
	end
end)
Subject.MouseButton1Down:Connect(function()
	BeginPress()
	Log(`MouseButton1Down`)
end)
Subject.MouseButton1Up:Connect(function() Log(`MouseButton1Up`) end)
Subject.Activated:Connect(function() Log(`Activated`) end)
Subject.TouchTap:Connect(function() Log(`TouchTap`) end)
Subject.TouchLongPress:Connect(function(_, state: Enum.UserInputState) Log(`TouchLongPress`, state.Name) end)
-- not a press start: a TouchTap after the finger lifted also fires OnDragContact (InitDrag)
Drag.OnDragContact:Connect(function() Log(`OnDragContact`) end)
Drag.OnDragStarted:Connect(function() Log(`OnDragStarted`) end)
Drag.OnDragReleased:Connect(function(_, wasDragged) Log(`OnDragReleased`, `wasDragged={wasDragged}`) end)
Drag.OnDragCompleted:Connect(function() Log(`OnDragCompleted`) end)
-- the release velocity decides how far it slides (Sliding mode), and how far it really went
do
	local releasedAt = os.clock()
	local releasedPosition = Subject.AbsolutePosition
	Drag.OnDragReleased:Connect(function(_, wasDragged)
		releasedAt = os.clock()
		releasedPosition = Subject.AbsolutePosition
		const velocity = D._velocity :: Vector2
		Log(`released`, `wasDragged={wasDragged} v={math.round(velocity.X)},{math.round(velocity.Y)} px/s`)
	end)
	Drag.OnDragCompleted:Connect(function()
		-- how far it moved after the release (an edge may have stopped it early)
		const moved = Subject.AbsolutePosition - releasedPosition
		Log(`completed`, `{math.round((os.clock() - releasedAt) * 100) / 100}s after release, moved {math.round(moved.X)},{math.round(moved.Y)} px`)
	end)
end
-- keeps "drag active" live; with the old TouchTap handle it would stay "yes" after the finger lifted
game:GetService(`RunService`).Heartbeat:Connect(Render)
Render()

--- /E Touch event log (for testing on a real phone) ---

UIS.InputEnded:Connect(function(inputObject: InputObject, isProcessed: boolean)
	if inputObject.KeyCode ~= Enum.KeyCode.E then
		return
	end
	ScreenGui.ScreenInsets = Enum.ScreenInsets.None
	task.wait(0.3)
	ScreenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	task.wait(0.3)
	ScreenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
end)

--- SENSIBILITY TEST ---
-- UIS.InputChanged:Connect(function(inputObject: InputObject, isProcessed: boolean)
-- 	if inputObject.UserInputType == Enum.UserInputType.MouseWheel then
-- 		Drag:SetSensibilityMultiplier(Drag._sensibility + inputObject.Position.Z)
-- 	end
-- end)
--- /E SENSIBILITY TEST ---

-- CR(`Frame`)({
-- 	AnchorPoint = Vector2.new(0.5, 0.5),
-- 	Position = UDim2.fromScale(0.5, 0.5),
-- 	Size = UDim2.fromScale(0.5, 0.5),
-- 	BackgroundTransparency = 0.6,
-- 	Parent = ScreenGui,
-- 	Button2,
-- })

-- a press only counts as a click if it never turned into a real drag
-- local IsDragged = false
-- Drag.OnDragContact:Connect(function()
-- 	IsDragged = false
-- end)
-- Drag.OnDragStarted:Connect(function()
-- 	IsDragged = true
-- end)

-- Button.Activated:Connect(function()
-- 	if IsDragged then
-- 		return
-- 	end
-- 	IgnoreInset(not IgnoreInset())
-- end)
