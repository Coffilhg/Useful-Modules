--!strict
--!optimize 2

-- The text of a warning with its "Set … to nil" buttons.

const CreateInstanceReaction = require(`../../DevPackages/CreateInstanceReaction`)
const C = CreateInstanceReaction:Unpack()
const Reaction = require(`../../DevPackages/Reaction`)
const V, O, Copy = Reaction.V, Reaction.O, Reaction.C

const Redundancy = require(`../Util/Redundancy`)
const WarningText = require(`../Util/WarningText`)
const Style = require(`../Style`)
const Colors, Font = Style.Colors, Style.Font

const MaxButtons: number = 2
const ButtonHeight: number = 32
const Gap: number = 8
const Padding: number = 9 -- same as the options list's

type Warning = Redundancy.Warning

export type Props = {
	Warning: Reaction.V<Warning?>,
	OnSetToNil: (name: string) -> (),
	Position: UDim2,
	Width: number, -- scale
}

-- @return The warning and the height it needs, 0 when there's nothing to warn about
return function(props: Props): (Frame, Reaction.V<number>)
	const isShown = Copy(function()
		return props.Warning() ~= nil
	end)

	const label = C "TextLabel" {
		Name = `Text`,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = Font.Main,
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		TextSize = 16,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}

	const buttons = C "Frame" {
		Name = `Buttons`,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, ButtonHeight),
		C "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}
	for i = 1, MaxButtons do
		const isHovered = V(false)
		const name = Copy(function(): string?
			const warning = props.Warning()
			return if warning then warning.SetToNil[i] else nil
		end)
		const button = C "TextButton" {
			AutoButtonColor = false,
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Copy(function()
				return if isHovered() then Colors.Hover() else Colors.Button()
			end),
			BorderSizePixel = 0,
			FontFace = Font.Main,
			LayoutOrder = i,
			RichText = true,
			Size = UDim2.fromScale(0, 1),
			Text = Copy(function()
				const argumentName = name()
				return if argumentName then WarningText.Color(`Set {argumentName} to nil`) else ``
			end),
			TextSize = 16,
			Visible = Copy(function()
				return name() ~= nil
			end),
			C "UICorner" {
				CornerRadius = UDim.new(0, 8),
			},
			C "UIPadding" {
				PaddingLeft = UDim.new(0, 12),
				PaddingRight = UDim.new(0, 12),
			},
		}
		button.MouseEnter:Connect(function()
			isHovered(true)
		end)
		button.MouseLeave:Connect(function()
			isHovered(false)
		end)
		button.Activated:Connect(function()
			const argumentName = name()
			if argumentName then
				isHovered(false) -- the button is about to disappear, MouseLeave may never fire
				props.OnSetToNil(argumentName)
			end
		end)
		button.Parent = buttons
	end

	const frame = C "Frame" {
		Name = `Warning`,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Colors.Div,
		BorderSizePixel = 0,
		Position = props.Position,
		Size = UDim2.fromScale(props.Width, 0),
		Visible = isShown,
		C "UIListLayout" {
			Padding = UDim.new(0, Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
		C "UIPadding" {
			PaddingBottom = UDim.new(0, Padding),
			PaddingLeft = UDim.new(0, Padding),
			PaddingRight = UDim.new(0, Padding),
			PaddingTop = UDim.new(0, Padding),
		},
		label,
		buttons,
	}

	const showText = WarningText.Attach(label)
	const function Show(warning: Warning?)
		if warning then
			showText(warning.Text, warning.Key)
		else
			showText(``, nil)
		end
	end
	O(props.Warning, Show :: any) -- any: the type solver can't infer an optional T
	Show(props.Warning())

	const measured = V(0)
	frame:GetPropertyChangedSignal(`AbsoluteSize`):Connect(function()
		measured(math.ceil(frame.AbsoluteSize.Y))
	end)
	const height = Copy(function()
		const measuredHeight = measured()
		return if isShown() then measuredHeight else 0
	end)

	return frame, height
end
