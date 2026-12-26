--!strict
--!optimize 2

-- A virtual list: a ScrollingFrame (Y only) that shows the options of whatever
-- is being picked. CanvasSize and every row's position are calculated here, no AutomaticSize
-- and no UIListLayout. Only the rows on screen exist: a small pool of rows is recycled, and
-- list index i always goes into pool slot (i - 1) % poolSize + 1, so scrolling by one row
-- refills just one of them.

const CreateInstanceReaction = require(`../../DevPackages/CreateInstanceReaction`)
const C = CreateInstanceReaction:Unpack()
const Reaction = require(`../../DevPackages/Reaction`)
const V, O, Copy = Reaction.V, Reaction.O, Reaction.C

const Style = require(`../Style`)
const Colors, TextColors, Font = Style.Colors, Style.TextColors, Style.Font
const Preview = require(`../Util/Preview`)

const RowHeight = 44
-- the space between two options; their 3 px border strokes sit inside it, so 6 px stay visible
const Gap = 12
const RowSize = RowHeight + Gap
const Padding = 9

const White = ColorSequence.new(Color3.new(1, 1, 1))
const Opaque = NumberSequence.new(0)

export type Item = {
	Label: string | () -> string, -- a function is called inside a Copy, so it may read Reaction values
	-- a ColorSequence turns the row into a gradient preview, a NumberSequence adds a transparency swatch;
	-- called inside a Copy too, so custom values preview live
	Preview: (() -> (ColorSequence?, NumberSequence?))?,
	[any]: any, -- whatever the owner of the list needs (the value, an action, ...)
}

export type Props = {
	Items: Reaction.V<{Item}>,
	IsSelected: (Item) -> boolean, -- called inside a Copy: read Reaction values to keep it live
	OnPick: (Item) -> (),
	Header: GuiObject, -- shown above the rows; it's resized to the list's width and HeaderHeight
	HeaderHeight: Reaction.V<number>,
	Size: Reaction.V<UDim2>,
	Position: Reaction.V<UDim2>,
}

type Row = {
	Index: Reaction.V<number>,
	Item: Reaction.V<Item?>,
}

const function ReadLabel(item: Item): string
	const label = item.Label
	return if type(label) == `function` then label() else label
end

return function(props: Props): ScrollingFrame
	local items: {Item} = props.Items()
	const itemCount = V(#items)
	const pool: {Row} = {}

	const function rowTop(index: number): number
		return Padding + props.HeaderHeight() + (index - 1) * RowSize
	end

	const List = C "ScrollingFrame" {
		Name = `OptionList`,
		Position = props.Position,
		Size = props.Size,
		BackgroundColor3 = Colors.Div,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		VerticalScrollBarInset = Enum.ScrollBarInset.Always,
		ScrollBarThickness = 9,
		CanvasSize = Copy(function()
			const count = itemCount()
			const rows = if count > 0 then count * RowSize - Gap else 0
			return UDim2.fromOffset(0, Padding + props.HeaderHeight() + rows + Padding)
		end),
	}

	const header = props.Header
	const function ResizeHeader(height: number)
		header.Size = UDim2.new(1, -2 * Padding, 0, height)
	end
	O(props.HeaderHeight, ResizeHeader)
	ResizeHeader(props.HeaderHeight())
	header.Position = UDim2.fromOffset(Padding, Padding)
	header.Parent = List

	const function AddRow()
		const row: Row = {
			Index = V(-#pool - 1), -- an index that's never on screen: the row starts unused
			Item = V(nil :: Item?),
		}
		table.insert(pool, row)

		const isHovered = V(false)
		const preview = Copy(function(): any
			const item = row.Item()
			if item and item.Preview then
				const colorSequence, transparencySequence = item.Preview()
				return {Color = colorSequence, Transparency = transparencySequence}
			end
			return {}
		end)
		const isSelected = Copy(function()
			const item = row.Item()
			return item ~= nil and props.IsSelected(item)
		end)
		const hasColor = Copy(function()
			return preview().Color ~= nil
		end)
		const hasTransparency = Copy(function()
			return preview().Transparency ~= nil
		end)

		const button = C "TextButton" {
			Name = `Option{#pool}`,
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = Copy(function()
				return UDim2.new(0.5, 0, 0, rowTop(row.Index()))
			end),
			Size = UDim2.new(1, -2 * Padding, 0, RowHeight),
			Visible = Copy(function()
				return row.Item() ~= nil
			end),
			Text = ``,
			-- a gradient row is white, tinted by its UIGradient
			BackgroundColor3 = Copy(function()
				if hasColor() then
					return Color3.new(1, 1, 1)
				end
				return if isHovered() then Colors.Hover() else Colors.Button()
			end),
			BorderSizePixel = 0,
			C "UICorner" {
				CornerRadius = UDim.new(0, 12),
			},
			C "UIStroke" {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Thickness = 3,
				Color = Copy(function()
					return if isSelected() then Colors.Active() else Colors.Hover()
				end),
				Transparency = Copy(function()
					return if isSelected() or hasColor() then 0 else 1
				end),
			},
			C "UIGradient" {
				Enabled = hasColor,
				Color = Copy(function()
					return preview().Color or White
				end),
			},
			C "TextLabel" {
				Name = `Label`,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(12, 0),
				Size = Copy(function()
					-- leaves room for the transparency swatch
					return if hasTransparency() then UDim2.new(0.6, -12, 1, 0) else UDim2.new(1, -24, 1, 0)
				end),
				FontFace = Font.Main,
				TextSize = 16,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				RichText = false, -- the samples are shown as markup, so you see what goes in
				Text = Copy(function()
					const item = row.Item()
					return if item then ReadLabel(item) else ``
				end),
				TextColor3 = Copy(function()
					if hasColor() then
						return Color3.new(1, 1, 1) -- tinted by the contrast gradient below
					end
					return if isHovered() then TextColors.Hover() else TextColors.Button()
				end),
				C "UIGradient" {
					Enabled = hasColor,
					Color = Copy(function()
						const color = preview().Color
						return if color then Preview.ContrastSequence(color) else White
					end),
				},
			},
			C "Frame" {
				Name = `TransparencySwatch`,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.new(0.4, -8, 1, -14),
				Visible = hasTransparency,
				BackgroundColor3 = Colors.Div,
				BorderSizePixel = 0,
				C "UICorner" {
					CornerRadius = UDim.new(0, 8),
				},
				C "Frame" {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = TextColors.Primary,
					BorderSizePixel = 0,
					C "UICorner" {
						CornerRadius = UDim.new(0, 8),
					},
					C "UIGradient" {
						Transparency = Copy(function()
							const transparency = preview().Transparency
							return if transparency then Preview.DisplayTransparency(transparency) else Opaque
						end),
					},
				},
			},
		}

		button.MouseEnter:Connect(function()
			isHovered(true)
		end)
		button.MouseLeave:Connect(function()
			isHovered(false)
		end)
		button.Activated:Connect(function()
			const item = row.Item()
			if item then
				props.OnPick(item)
			end
		end)

		button.Parent = List
	end

	-- puts the right items into the rows that cover the visible part of the list
	const function Refresh()
		const poolSize = #pool
		const scrolled = List.CanvasPosition.Y - Padding - props.HeaderHeight()
		const first = math.max(1, math.floor(scrolled / RowSize) + 1)
		for index = first, first + poolSize - 1 do
			const row = pool[(index - 1) % poolSize + 1]
			if row.Index() ~= index then
				row.Index(index)
			end
			const item = items[index]
			if row.Item() ~= item then
				row.Item(item)
			end
		end
	end

	-- enough rows to cover the window, +1 for the partially visible one at each end
	const function GrowPool()
		const required = math.ceil(List.AbsoluteWindowSize.Y / RowSize) + 2
		if required <= #pool then
			return
		end
		while #pool < required do
			AddRow()
		end
		-- the slots depend on the pool's size: everything is reassigned
		for _, row in pool do
			row.Index(-1)
		end
		Refresh()
	end

	List:GetPropertyChangedSignal(`CanvasPosition`):Connect(Refresh)
	List:GetPropertyChangedSignal(`AbsoluteWindowSize`):Connect(GrowPool)
	O(props.HeaderHeight, Refresh)
	O(props.Items, function(newItems: {Item})
		items = newItems
		itemCount(#newItems)
		Refresh()
	end)

	GrowPool()

	return List
end
