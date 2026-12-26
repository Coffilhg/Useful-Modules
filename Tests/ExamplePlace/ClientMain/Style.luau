--!strict
--!optimize 2

const Reaction = require(`../DevPackages/Reaction`)
const V = Reaction.V

-- the picker's own colors and font (the same Vs, so changing one updates the picker and the example)
const PickerStyle = require(`./Util/WinColorPick`).Style

return table.freeze({
	Colors = PickerStyle.Colors,
	Font = PickerStyle.Font,
	TextColors = table.freeze({
		Primary = V(Color3.fromRGB(218, 218, 220)),
		Placeholder = V(Color3.fromRGB(143, 143, 144)),
		Button = V(Color3.fromRGB(170, 170, 175)),
		Hover = V(Color3.fromRGB(247, 247, 247)),
	}),
})
