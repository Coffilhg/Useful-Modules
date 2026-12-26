const CreateInstanceReaction = require(`./DevPackages/CreateInstanceReaction`)
const C = CreateInstanceReaction:Unpack()
const Reaction = require(`./DevPackages/Reaction`)
const V, O, Copy = Reaction.V, Reaction.O, Reaction.C

const Style = require(`@self/Style`)
const Colors, TextColors, Font = Style.Colors, Style.TextColors, Style.Font
const OptionList = require(`@self/Components/OptionList`)
const SequenceEditor = require(`@self/Components/SequenceEditor`)
const Warning = require(`@self/Components/Warning`)
const AttributeValue = require(`@self/Util/AttributeValue`)
const CallCode = require(`@self/Util/CallCode`)
const CustomValue = require(`@self/Util/CustomValue`)
const Redundancy = require(`@self/Util/Redundancy`)
const WarningText = require(`@self/Util/WarningText`)
const WinColorPick = require(`@self/Util/WinColorPick`)

const RichGradient = require(`./Packages/RichGradient`)
const GUICompatibility = require(`./DevPackages/GUICompatibility`)

const UIS = game:GetService(`UserInputService`)

type Item = OptionList.Item
type CallArgument = CallCode.CallArgument



--- Layout ---
-- Mobile: the result (and the editor) on the left, the options on the right.
-- Everything else: swapped, the options on the left and the result on the right.
const IsMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
const CallBarHeight = if IsMobile then 0.2 else 0.1 -- taller on mobile, so the arguments stay readable
const EditorHeight = 0.3
const ListWidth, ResultWidth = 0.6, 0.4
const ListX = if IsMobile then ResultWidth else 0
const ResultX = if IsMobile then 0 else ListWidth

-- The ScreenGui covers the whole screen (the background must), so the content is moved out of
-- the top bar's way and, on devices with them, out of the unsafe areas (notches, home bar).
const Main = C "ScreenGui" {
	Name = `RichGradientExample`,
	ResetOnSpawn = false,
	-- no insets at all, so the background really fills the entire screen; Content compensates instead
	ScreenInsets = Enum.ScreenInsets.None,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	C "Frame" {
		Name = `Background`,
		BackgroundColor3 = Colors.Div,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	},
}
Main.Parent = game:GetService(`Players`).LocalPlayer.PlayerGui
-- from the screen's corner to the safe area's one, below the top bar (that's where 0, 0 of an InputObject is)
const SafeCorner = GUICompatibility:TrackInputOffsetUDim2(Main)
const TopInset = GUICompatibility:GetGuiInsetSize()
const SafeInsets = GUICompatibility:GetSafeInsetsSize() -- the total unsafe size on each axis



--- Suggested test values, per kind of argument ---
-- (the "Add Custom" values made in the UI are NOT saved: rejoining loses them)

const TextSamples: {string} = {
	"<b>Hello Rich Coffee</b>",
	"B<br/>e careful with breaks! color <br> them </br> all",
	"<i>Larp <b>333</b></i>",
	`Whats so cool about this? <font size="27"><b>Everything</b>!</font> The gradient is by length, not rotation and direction.`,
	`<font face="Michroma">Multiple</font>\nFonts\n<font family="rbxasset://fonts/families/LuckiestGuy.json">here</font>`,
	`ASCII Character Ramp\n$@B%8&WM#*oahkbdpqwmZO0QLCJUYXzcvunxrjft/\|()1\{}[]?-_+~&lt;>i!lI;:,"^`.."`'. ",
	`<uc>pov</uc>: <sc>only now I realise I could've added transparency support and also make <u>ApplyStroke</u> and <u>ApplyMark</u> methods and escape some forbidden characters...</sc>`,
	"Never closed: <b>bold <i>and italic",
	"Wrong order: <b>bold <i>both</b> italic</i>",
	"Never opened: Hello</b> world",
	"Unknown: <foo>Hi</foo> <Player1>",
	`Broken attributes: <b &lt;>bold</b> <font color=#ff7800 size="20">no quotes</font> <font color="red">not a color</font>`,
	`Breaking example: 0<br>1</br>2<br/>3<\br>4<\\br>5<br\>6`,
}

const ColorSamples: {Color3 | ColorSequence} = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(0, 0, 0),
	Color3.fromRGB(255, 120, 0), -- the docs' orange
	Color3.fromRGB(0, 162, 255), -- the docs' stroke blue
	Color3.fromRGB(0, 153, 102), -- the docs' mark green
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 255)),
		ColorSequenceKeypoint.new(0.334, Color3.fromRGB(160, 60, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 112, 255)),
	}),
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 112, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 255, 223)),
	}),
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
		ColorSequenceKeypoint.new(0.428, Color3.fromRGB(255, 158, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(67, 255, 60)),
	}),
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 255, 223)),
		ColorSequenceKeypoint.new(0.435, Color3.fromRGB(60, 180, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 60, 255)),
	}),
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 100, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 60, 40)),
	}), -- red one
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(160, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 150, 255)),
	}), -- premium one
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 255, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 255, 125)),
	}), -- green one
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(245, 245, 245)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 120, 120)),
	}), -- b&w
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 255, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 229, 60)),
	}), -- yellowish?
}

const TransparencySamples: {number | NumberSequence} = {
	0,
	0.25,
	0.5,
	0.75,
	1,
	-0.5, -- out of range on purpose: only Mark clamps
	1.5,
	NumberSequence.new(0, 1),
	NumberSequence.new(1, 0),
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 0),
	}),
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2, 0.1),
		NumberSequenceKeypoint.new(1, 0.8, 0.1),
	}), -- with an envelope (RichGradient ignores it)
}



--- The public API's arguments ---
-- Arguments with a Table are the fields of one argument, a table (it's nil when all of them are nil).
-- Apis: the only APIs that take the argument, nil = all of them.
type ArgumentKind = "Text" | "Color" | "Transparency" | "Boolean" | "Attribute"
type ArgumentTable = "FontAttributes" | "StrokeAttributes" | "DoctorOptions"
type Apis = {[string]: true}
type Argument = {
	Name: string,
	Kind: ArgumentKind,
	Types: string,
	Table: ArgumentTable?,
	Apis: Apis?,
	Samples: {any}?, -- for "Attribute": its own suggested values
}
const GradientApis: Apis = {Apply = true, Mark = true, Stroke = true}
const ApplyOnly: Apis = {Apply = true}
const StrokeOnly: Apis = {Stroke = true}

const NumberTypes = `number | NumberSequence | \{\{Time: number?, Value: number}} | nil`
const Arguments: {Argument} = {
	{Name = `richText`, Kind = "Text", Types = `string`},
	{Name = `startColor`, Kind = "Color", Types = `Color3 | ColorSequence | nil`, Apis = GradientApis},
	{Name = `endColor`, Kind = "Color", Types = `Color3 | ColorSequence | boolean | nil`, Apis = GradientApis},
	{Name = `startTransparency`, Kind = "Transparency", Types = `number | NumberSequence | nil`, Apis = GradientApis},
	{Name = `endTransparency`, Kind = "Transparency", Types = `number | NumberSequence | boolean | nil`, Apis = GradientApis},

	{Name = `size`, Kind = "Attribute", Types = NumberTypes, Table = "FontAttributes", Apis = ApplyOnly, Samples = {
		24,
		NumberSequence.new(12, 40),
		{{Time = 0, Value = 12}, {Time = 0.5, Value = 40}, {Time = 1, Value = 12}},
		{{Time = -1, Value = 10}, {Time = 2, Value = 60}}, -- times out of 0-1 are used as they are
	}},
	{Name = `weight`, Kind = "Attribute", Types = `number | string | Enum.FontWeight | NumberSequence | \{\{Time: number?, Value: any}} | nil`, Table = "FontAttributes", Apis = ApplyOnly, Samples = {
		Enum.FontWeight.Bold,
		NumberSequence.new(100, 900),
		{{Value = "Thin"}, {Time = 0.5, Value = "Heavy"}},
	}},
	{Name = `face`, Kind = "Attribute", Types = `string | Enum.Font | \{\{Time: number?, Value: any}} | nil`, Table = "FontAttributes", Apis = ApplyOnly, Samples = {
		"Michroma",
		{{Value = Enum.Font.Arcade}, {Time = 0.5, Value = Enum.Font.Michroma}},
		{{Time = 0.5, Value = Enum.Font.Michroma}}, -- nothing before 0.5
		"Nope", -- wrong on purpose: skipped with a warning
	}},
	{Name = `family`, Kind = "Attribute", Types = `string | \{\{Time: number?, Value: string}} | nil`, Table = "FontAttributes", Apis = ApplyOnly, Samples = {
		"rbxasset://fonts/families/LuckiestGuy.json",
		{{Value = "rbxasset://fonts/families/LuckiestGuy.json"}, {Time = 0.5, Value = "rbxasset://fonts/families/Michroma.json"}},
	}},

	{Name = `thickness`, Kind = "Attribute", Types = NumberTypes, Table = "StrokeAttributes", Apis = StrokeOnly, Samples = {
		2,
		NumberSequence.new(0, 4),
	}},
	{Name = `joins`, Kind = "Attribute", Types = `string | Enum.LineJoinMode | \{\{Time: number?, Value: any}} | nil`, Table = "StrokeAttributes", Apis = StrokeOnly, Samples = {
		Enum.LineJoinMode.Miter,
		{{Value = "round"}, {Time = 0.5, Value = "miter"}},
	}},
	{Name = `sizing`, Kind = "Attribute", Types = `string | Enum.StrokeSizingMode | \{\{Time: number?, Value: any}} | nil`, Table = "StrokeAttributes", Apis = StrokeOnly, Samples = {
		"fixed",
		Enum.StrokeSizingMode.ScaledSize,
	}},

	{Name = `isAutoClosedAtEnd`, Kind = "Boolean", Types = `boolean | nil (nil = true; false: shown as text)`, Table = "DoctorOptions"},
	{Name = `isHangingClosingRemoved`, Kind = "Boolean", Types = `boolean | nil (nil = false: shown as text)`, Table = "DoctorOptions"},
	{Name = `isWrongOrderFixed`, Kind = "Boolean", Types = `boolean | nil (nil = true)`, Table = "DoctorOptions"},
	{Name = `isUnknownTagShownAsText`, Kind = "Boolean", Types = `boolean | nil (nil = true)`, Table = "DoctorOptions"},
	{Name = `isBrokenAttributeFixed`, Kind = "Boolean", Types = `boolean | nil (nil = true; false: shown as text)`, Table = "DoctorOptions"},

	{Name = `isBrPreserved`, Kind = "Boolean", Types = `boolean | nil`, Apis = GradientApis},
}

-- collected from what the module returns: every function in it is a public API
const ApiItems: {Item} = {}
for name, member in RichGradient :: any do
	if type(member) == `function` then
		table.insert(ApiItems, {Label = `RichGradient:{name}(…)`, Api = name})
	end
end
table.sort(ApiItems, function(a: Item, b: Item)
	return a.Api < b.Api
end)



--- Describing values ---
const function Shorten(text: string, maxLength: number): string
	text = (string.gsub(text, `\n`, `\\n`))
	if (utf8.len(text) or #text) <= maxLength then
		return text
	end
	const cut = utf8.offset(text, maxLength) or maxLength
	return string.sub(text, 1, cut - 1) .. `…`
end

const function Describe(value: any): string
	const valueType = typeof(value)
	if value == nil then
		return `nil`
	elseif valueType == `string` then
		return `"{Shorten(value, 16)}"`
	elseif valueType == `Color3` then
		return `#{value:ToHex()}`
	elseif valueType == `ColorSequence` then
		return `ColorSequence[{#value.Keypoints}]`
	elseif valueType == `NumberSequence` then
		const keypoints = value.Keypoints
		if #keypoints > 3 then
			return `NumberSequence[{#keypoints}]`
		end
		const values = {}
		for _, keypoint in keypoints do
			table.insert(values, tostring(keypoint.Value))
		end
		return `NumberSequence {table.concat(values, ` → `)}`
	elseif valueType == `EnumItem` then
		return value.Name
	elseif valueType == `table` then
		return `\{{#value} keypoints}`
	end
	return tostring(value)
end

-- every keypoint of an attribute's list, unlike Describe
const function DescribeKeypoints(keypoints: {{Time: number?, Value: any}}): string
	const parts: {string} = {}
	for _, keypoint in keypoints do
		const value = if typeof(keypoint.Value) == `EnumItem` then keypoint.Value.Name else tostring(keypoint.Value)
		table.insert(parts, `{keypoint.Time or `(no Time)`}: {value}`)
	end
	return table.concat(parts, `  →  `)
end

-- a NumberSequence for previewing a single number; nil when Roblox can't make one (e.g. nan)
const function SafeNumberSequence(n: number): NumberSequence?
	const ok, sequence = pcall(NumberSequence.new, n)
	return if ok then sequence else nil
end



--- Option items ---
const NilItem: Item = {Label = `nil`, IsNil = true}

const function ColorPreview(value: Color3 | ColorSequence): (ColorSequence?, NumberSequence?)
	if typeof(value) == `Color3` then
		return ColorSequence.new(value), nil
	end
	return value :: ColorSequence, nil
end
const function TransparencyPreview(value: number | NumberSequence): (ColorSequence?, NumberSequence?)
	if typeof(value) == `number` then
		return nil, SafeNumberSequence(value)
	end
	return nil, value :: NumberSequence
end

const SampleItems: {[ArgumentKind]: {Item}} = {
	Text = {},
	Color = {},
	Transparency = {},
	Boolean = {{Label = `false`, Value = false}, {Label = `true`, Value = true}},
	Attribute = {}, -- every attribute has its own, see AttributeItems
}
for _, text in TextSamples do
	table.insert(SampleItems.Text, {Label = Shorten(text, 400), Value = text})
end
for _, color in ColorSamples do
	table.insert(SampleItems.Color, {
		Label = if typeof(color) == `Color3` then `Color3 #{color:ToHex()}` else `ColorSequence · {#color.Keypoints} keypoints`,
		Value = color,
		Preview = function()
			return ColorPreview(color)
		end,
	})
end
for _, transparency in TransparencySamples do
	table.insert(SampleItems.Transparency, {
		Label = Describe(transparency),
		Value = transparency,
		Preview = function()
			return TransparencyPreview(transparency)
		end,
	})
end

const AttributeItems: {[Argument]: {Item}} = {}
for _, argument in Arguments do
	if not argument.Samples then
		continue
	end
	const items: {Item} = {}
	for _, sample in argument.Samples do
		local label: string
		if type(sample) == `table` then
			label = DescribeKeypoints(sample)
		elseif type(sample) == `string` or typeof(sample) == `EnumItem` then
			label = tostring(sample) -- in full, unlike Describe
		else
			label = Describe(sample)
		end
		table.insert(items, {Label = label, Value = sample})
	end
	AttributeItems[argument] = items
end

-- "Add Custom" and the custom values, per kind (shared by both arguments of a kind);
-- every attribute has its own, a size is no use to a face
const AddCustomItem: Item = {Label = `+ Add Custom  (not saved: rejoining loses every custom value)`}
const Customs: {[string]: Reaction.V<{Item}>} = {
	Color = V({}),
	Transparency = V({}),
}
for name in AttributeValue do
	Customs[name] = V({})
end
const function CustomsOf(argument: Argument): Reaction.V<{Item}>?
	return Customs[if argument.Kind == "Attribute" then argument.Name else argument.Kind]
end
local customCount = 0

const function CustomItem(entry: CustomValue.Entry): Item
	return {
		Label = function()
			const mode = if entry.IsGradient() then `gradient` else `single`
			const value = entry.Value()
			const description = if type(value) == `table` then DescribeKeypoints(value)
				elseif type(value) == `string` then value
				else Describe(value)
			return `Custom #{entry.Id} · {mode}: {description}`
		end,
		Preview = if entry.Kind == "Attribute" then nil else function()
			const value = entry.Value()
			if entry.Kind == "Color" then
				return ColorPreview(value)
			end
			return TransparencyPreview(value)
		end,
		Entry = entry,
	}
end

const function ItemValue(item: Item): any
	if item.Entry then
		return item.Entry.Value()
	end
	return item.Value
end



--- State ---
const SelectedApi = V(`Apply`)
const Selections: {Reaction.V<Item>} = {}
for index, argument in Arguments do
	Selections[index] = V(
		if argument.Kind == "Text" then SampleItems.Text[1]
		-- same as the defaults: {false, true} -> only isHangingClosingRemoved is false
		elseif argument.Table == "DoctorOptions" then SampleItems.Boolean[if argument.Name == `isHangingClosingRemoved` then 1 else 2]
		else NilItem
	)
end
Selections[2](SampleItems.Color[6]) -- startColor: the first gradient

const OpenList = V(0) -- 0 = the API list, i = the options of Arguments[i]
const Editing = V(nil :: CustomValue.Entry?) -- the custom value in the editor



--- The call ---
-- what the module does with an option that's left out
const DoctorDefaults: {[string]: boolean} = {
	isAutoClosedAtEnd = true,
	isHangingClosingRemoved = false,
	isWrongOrderFixed = true,
	isUnknownTagShownAsText = true,
	isBrokenAttributeFixed = true,
}
const TableNames: {[ArgumentTable]: string} = {
	FontAttributes = `attributes`,
	StrokeAttributes = `attributes`,
	DoctorOptions = `doctorOptions`,
}

-- The selected API and the arguments it gets; the fields that wouldn't change anything are left out.
-- Both in one value: read separately, a new API would run once with the previous one's arguments.
const Call = Copy(function(): {Api: string, Arguments: {CallArgument}}
	const apiName = SelectedApi()
	const arguments: {CallArgument} = {}
	local lastTable: ArgumentTable? = nil
	for index, argument in Arguments do
		if argument.Apis and not argument.Apis[apiName] then
			continue
		end
		const value = ItemValue(Selections[index]())
		if not argument.Table then
			table.insert(arguments, {Name = argument.Name, Value = value})
		else
			if argument.Table ~= lastTable then
				table.insert(arguments, {Name = TableNames[argument.Table]})
			end
			if value ~= nil and value ~= DoctorDefaults[argument.Name] then
				const tableArgument = arguments[#arguments]
				const fields = tableArgument.Fields or {}
				table.insert(fields, {Name = argument.Name, Value = value})
				tableArgument.Fields = fields
			end
		end
		lastTable = argument.Table
	end
	return {Api = apiName, Arguments = arguments}
end)

type CallResult = {Ok: boolean, Text: string, Call: {Api: string, Arguments: {CallArgument}}}

-- @param withoutName A field of a table to leave out
const function RunCall(call: {Api: string, Arguments: {CallArgument}}, withoutName: string?): CallResult
	const arguments = call.Arguments
	const values = {}
	for i, argument in arguments do
		if argument.Fields then
			const fields = {}
			for _, field in argument.Fields do
				if field.Name ~= withoutName then
					fields[field.Name] = field.Value
				end
			end
			values[i] = fields
		else
			values[i] = argument.Value
		end
	end
	const api = (RichGradient :: any)[call.Api]
	const ok, result = pcall(api, RichGradient, table.unpack(values, 1, #arguments))
	return {Ok = ok, Text = tostring(result), Call = call}
end

-- runs the call on every change
const Result = Copy(function(): CallResult
	return RunCall(Call())
end)

-- @param isMeasured Whether the text says how much shorter the markup gets; that runs the call once more
const function FindWarning(result: CallResult, name: string, isMeasured: boolean): Redundancy.Warning?
	return Redundancy({
		Name = name,
		Api = result.Call.Api,
		ValueOf = function(valueName: string): any
			for _, argument in result.Call.Arguments do
				if argument.Name == valueName then
					return argument.Value
				end
				for _, field in argument.Fields or {} do
					if field.Name == valueName then
						return field.Value
					end
				end
			end
			return nil
		end,
		MarkupLength = function(withoutName: string?): number?
			if not isMeasured then
				return nil
			end
			const measured = if withoutName then RunCall(result.Call, withoutName) else result
			return if measured.Ok then #measured.Text else nil
		end,
	})
end

-- about the argument whose options are open
const CurrentWarning = Copy(function(): Redundancy.Warning?
	const result, open = Result(), OpenList()
	return if open > 0 then FindWarning(result, Arguments[open].Name, true) else nil
end)



--- The options list ---
const isTextList = Copy(function()
	const open = OpenList()
	return open > 0 and Arguments[open].Kind == "Text"
end)
const CustomTextTop = 34 -- right below the header's title
const CustomTextMinHeight = 90
const CustomText = C "TextBox" {
	Name = `CustomText`,
	AutomaticSize = Enum.AutomaticSize.Y, -- grows with the text, Size.Y is the minimum
	BackgroundColor3 = Colors.Button,
	BorderSizePixel = 0,
	ClearTextOnFocus = false,
	FontFace = Font.Main,
	MultiLine = true,
	PlaceholderColor3 = TextColors.Placeholder,
	PlaceholderText = `Type your own text here (not saved)`,
	Position = UDim2.fromOffset(0, CustomTextTop),
	Size = UDim2.new(1, 0, 0, CustomTextMinHeight),
	Text = TextSamples[1],
	TextColor3 = TextColors.Primary,
	TextSize = 15,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Visible = isTextList,
	C "UICorner" {
		CornerRadius = UDim.new(0, 12),
	},
	WinColorPick.UIPadding({6}),
}
-- the options are positioned below the header, so they move along with the TextBox's real height
const CustomTextHeight = V(CustomTextMinHeight)
CustomText:GetPropertyChangedSignal(`AbsoluteSize`):Connect(function()
	CustomTextHeight(math.max(CustomTextMinHeight, math.ceil(CustomText.AbsoluteSize.Y)))
end)
CustomText:GetPropertyChangedSignal(`Text`):Connect(function()
	-- only typing makes a custom text; picking a sample writes the TextBox too
	if CustomText:IsFocused() and isTextList() then
		Selections[OpenList()]({Label = CustomText.Text, Value = CustomText.Text})
	end
end)

-- above the list instead of in it, so it can't be scrolled away
const WarningFrame, WarningHeight = Warning({
	Warning = CurrentWarning,
	OnSetToNil = function(name: string)
		for index, argument in Arguments do
			if argument.Name == name then
				if Editing() == Selections[index]().Entry then
					Editing(nil) -- the edited value isn't used anymore
				end
				Selections[index](NilItem)
			end
		end
	end,
	Position = UDim2.fromScale(ListX, CallBarHeight),
	Width = ListWidth,
})

const ListHeader = C "Frame" {
	Name = `Header`,
	-- a TextBox can't auto-size past its parent's fixed height, and this height follows CustomText's:
	-- without AutomaticSize here too, both would stay at the minimum
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	C "TextLabel" {
		Name = `Title`,
		BackgroundTransparency = 1,
		FontFace = Font.Main,
		Size = UDim2.new(1, 0, 0, 28),
		Text = Copy(function()
			const open = OpenList()
			if open == 0 then
				return `Public APIs (every function RichGradient returns)`
			end
			const argument = Arguments[open]
			return `{argument.Name}: {argument.Types}`
		end),
		TextColor3 = TextColors.Primary,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	},
	CustomText,
}

const ListItems = Copy(function(): {Item}
	const open = OpenList()
	if open == 0 then
		return ApiItems
	end
	const argument = Arguments[open]
	const items: {Item} = {}
	if argument.Kind ~= "Text" then -- only the text is required
		table.insert(items, NilItem)
	end
	const customs = CustomsOf(argument)
	if customs then
		table.insert(items, AddCustomItem)
		for _, item in customs() do
			table.insert(items, item)
		end
	end
	for _, item in AttributeItems[argument] or SampleItems[argument.Kind] do
		table.insert(items, item)
	end
	return items
end)

const function Pick(item: Item)
	const open = OpenList()
	if open == 0 then
		SelectedApi(item.Api)
		return
	end
	const argument = Arguments[open]

	const customsV = CustomsOf(argument)
	if item == AddCustomItem and customsV then
		customCount += 1
		const entry = CustomValue.new(argument.Kind :: CustomValue.Kind, customCount, AttributeValue[argument.Name])
		const customItem = CustomItem(entry)
		const customs = table.clone(customsV())
		table.insert(customs, 1, customItem) -- newest first, right under "Add Custom"
		customsV(customs)
		Selections[open](customItem)
		Editing(entry)
		return
	end

	Selections[open](item)
	Editing(item.Entry) -- a custom value opens the editor, anything else closes it
	if argument.Kind == "Text" then
		CustomText.Text = item.Value
	end
end

const List = OptionList({
	Items = ListItems,
	IsSelected = function(item: Item): boolean
		const open = OpenList()
		if open == 0 then
			return SelectedApi() == item.Api
		end
		return Selections[open]() == item
	end,
	OnPick = Pick,
	Header = ListHeader,
	HeaderHeight = Copy(function()
		return if isTextList() then CustomTextTop + CustomTextHeight() + 6 else 28 + 6
	end),
	-- the warning takes the top of this side
	Position = Copy(function()
		return UDim2.new(ListX, 0, CallBarHeight, WarningHeight())
	end),
	Size = Copy(function()
		return UDim2.new(ListWidth, 0, 1 - CallBarHeight, -WarningHeight())
	end),
})
O(OpenList, function()
	List.CanvasPosition = Vector2.zero
end)



--- The call bar: RichGradient:Api( arg, arg, ... ) ---
type BarElement = {
	Instance: GuiObject,
	Text: Reaction.V<string>,
	IsLabel: boolean,
	Apis: Apis?, -- hidden while any other API is selected
}
const BarElements: {BarElement} = {}

const function BarLabel(text: string, apis: Apis?)
	const textV = V(text)
	table.insert(BarElements, {
		Instance = C "TextLabel" {
			BackgroundTransparency = 1,
			FontFace = Font.Main,
			Text = textV,
			TextColor3 = TextColors.Primary,
			TextScaled = true,
			C "UITextSizeConstraint" {
				MaxTextSize = 22,
			},
		},
		Text = textV,
		IsLabel = true,
		Apis = apis,
	})
end

-- @param warningKey The text is a warning while it's not nil
const function BarButton(text: Reaction.V<string>, listIndex: number, apis: Apis?, warningKey: Reaction.V<string?>?)
	const isHovered = V(false)
	const isOpen = Copy(function()
		return OpenList() == listIndex
	end)
	const button = C "TextButton" {
		AutoButtonColor = false,
		BackgroundColor3 = Copy(function()
			return if isOpen() or isHovered() then Colors.Hover() else Colors.Button()
		end),
		BorderSizePixel = 0,
		FontFace = Font.Main,
		TextColor3 = Copy(function()
			return if isOpen() or isHovered() then TextColors.Hover() else TextColors.Button()
		end),
		TextScaled = true,
		C "UITextSizeConstraint" {
			MaxTextSize = 22,
		},
		C "UICorner" {
			CornerRadius = UDim.new(0, 8),
		},
		C "UIStroke" {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Thickness = 2,
			Color = Colors.Active,
			Transparency = Copy(function()
				return if isOpen() then 0 else 1
			end),
		},
		WinColorPick.UIPadding({4, 6}),
	}
	const showText = WarningText.Attach(button)
	const function Show()
		showText(text(), if warningKey then warningKey() else nil)
	end
	O(text, Show)
	if warningKey then
		O(warningKey, Show :: any) -- any: the type solver can't infer an optional T
	end
	Show()
	button.MouseEnter:Connect(function()
		isHovered(true)
	end)
	button.MouseLeave:Connect(function()
		isHovered(false)
	end)
	button.Activated:Connect(function()
		OpenList(listIndex)
	end)
	table.insert(BarElements, {Instance = button, Text = text, IsLabel = false, Apis = apis})
end

BarButton(Copy(function()
	return `RichGradient:{SelectedApi()}`
end), 0)
BarLabel(`(`)
for index, argument in Arguments do
	const previous, following = Arguments[index - 1], Arguments[index + 1]
	if previous then
		const isTableStart = argument.Table and argument.Table ~= previous.Table
		BarLabel(if isTableStart then `,\{` else `, `, argument.Apis) -- no space: it would wrap
	end
	BarButton(Copy(function()
		return Describe(ItemValue(Selections[index]()))
	end), index, argument.Apis, Copy(function(): string?
		const warning = FindWarning(Result(), argument.Name, false)
		return if warning then warning.Key else nil
	end))
	if argument.Table and not (following and following.Table == argument.Table) then
		BarLabel(`}`, argument.Apis)
	end
end
BarLabel(`)`)

-- every element gets a share of the wrapper's width by its text length; together they fill it
const BarWeights = Copy(function(): {number}
	const weights: {number} = {}
	local total = 0
	const api = SelectedApi()
	for index, element in BarElements do
		if element.Apis and not element.Apis[api] then
			weights[index] = 0
			continue
		end
		const length = utf8.len(element.Text()) or 1
		const weight = if element.IsLabel then length * 0.6 + 0.4 else math.max(length, 5) + 2
		weights[index] = weight
		total += weight
	end
	for index, weight in weights do
		weights[index] = weight / total
	end
	return weights
end)
const function ApplyBarWeights(weights: {number})
	for index, element in BarElements do
		element.Instance.Size = UDim2.fromScale(weights[index], 1)
		element.Instance.Visible = weights[index] > 0
	end
end
O(BarWeights, ApplyBarWeights)

const CallWrapper = C "Frame" {
	Name = `CallWrapper`,
	BackgroundColor3 = Colors.Div,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	C "UICorner" {
		CornerRadius = UDim.new(0, 12),
	},
	WinColorPick.UIPadding({6}),
	C "UIListLayout" {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	},
}
for index, element in BarElements do
	element.Instance.LayoutOrder = index
	element.Instance.Parent = CallWrapper
end
ApplyBarWeights(BarWeights())

const CallBar = C "Frame" {
	Name = `CallBar`,
	BackgroundColor3 = Colors.Header,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, CallBarHeight),
	C "UICorner" {
		-- round only when there's a gap above and on both sides, otherwise it's flush with the screen's edges
		CornerRadius = Copy(function()
			const left, top = SafeCorner().X.Offset, SafeCorner().Y.Offset
			const right = SafeInsets().X - left
			const isTouchingEdge = math.min(left, top, right) <= 0
			return UDim.new(0, if isTouchingEdge then 0 else 21) -- CallWrapper's 12 + the 9 of padding
		end),
	},
	WinColorPick.UIPadding({9}),
	CallWrapper,
}



--- The result display ---
-- read-only, but its text can still be selected and copied
const function ResultText(placeholder: string, layoutOrder: number, isRichText: boolean): TextBox
	return C "TextBox" {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		FontFace = Font.Main,
		LayoutOrder = layoutOrder,
		PlaceholderColor3 = TextColors.Placeholder,
		PlaceholderText = placeholder,
		RichText = isRichText,
		Size = UDim2.new(1, 0, 0, 60),
		Text = ``,
		TextColor3 = TextColors.Primary,
		TextEditable = false,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		WinColorPick.UIPadding({6}),
	}
end
const Rendered = ResultText(`The rendered result`, 1, true)
const Code = ResultText(`The code of the call`, 3, false)
const Markup = ResultText(`The generated RichText markup`, 5, false)

const function ResultTitle(text: string, layoutOrder: number): TextLabel
	return C "TextLabel" {
		BackgroundTransparency = 1,
		FontFace = Font.Main,
		LayoutOrder = layoutOrder,
		Size = UDim2.new(1, 0, 0, 16),
		Text = text,
		TextColor3 = TextColors.Placeholder,
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
end

-- A game can't write to the clipboard, so a click selects everything and Ctrl+C does the rest.
for _, box in {Code, Markup} do
	box.Focused:Connect(function()
		-- releasing the mouse moves the cursor once more, so everything is selected after that
		while UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
			UIS.InputEnded:Wait()
		end
		task.wait()
		-- a part selected by dragging stays as it is
		const hasSelection = box.SelectionStart ~= -1 and box.SelectionStart ~= box.CursorPosition
		if box:IsFocused() and not hasSelection then
			box.CursorPosition = #box.Text + 1
			box.SelectionStart = 1
		end
	end)
end

const ResultDisplay = C "ScrollingFrame" {
	Name = `ResultDisplay`,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = Colors.Div,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	Position = UDim2.fromScale(ResultX, CallBarHeight),
	ScrollBarThickness = 9,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	-- the editor takes the bottom of this side while a custom value is being edited
	Size = Copy(function()
		const height = 1 - CallBarHeight - (if Editing() then EditorHeight else 0)
		return UDim2.fromScale(ResultWidth, height)
	end),
	VerticalScrollBarInset = Enum.ScrollBarInset.Always,
	C "UIListLayout" {
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
	},
	WinColorPick.UIPadding({9}),
	Rendered,
	ResultTitle(`Code · click, then {if IsMobile then `copy` else `Ctrl+C`}`, 2),
	Code,
	ResultTitle(`Markup · click, then {if IsMobile then `copy` else `Ctrl+C`}`, 4),
	Markup,
}

const function ShowResult(result: CallResult)
	Rendered.Text = if result.Ok then result.Text else ``
	Markup.Text = if result.Ok then result.Text else `error: {result.Text}`
	Markup.TextColor3 = if result.Ok then TextColors.Primary() else Colors.Red()
end
O(Result, ShowResult)
ShowResult(Result())

const CodeText = Copy(function()
	const call = Call()
	return CallCode(call.Api, call.Arguments)
end)
const function ShowCode(text: string)
	Code.Text = text
end
O(CodeText, ShowCode)
ShowCode(CodeText())



--- The screen ---
-- Everything but the background and the ColorPicker: below the top bar's inset and inside the
-- device's safe area on every side.
const Content = C "Frame" {
	Name = `Content`,
	BackgroundTransparency = 1,
	Position = SafeCorner,
	Size = Copy(function()
		const safe = SafeInsets()
		return UDim2.new(1, -safe.X, 1, -(TopInset() + safe.Y))
	end),
	CallBar,
	ResultDisplay,
	WarningFrame,
	List,
	SequenceEditor({
		Entry = Editing,
		OnClose = function()
			Editing(nil)
		end,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(ResultX, 1),
		Size = UDim2.fromScale(ResultWidth, EditorHeight),
	}),
}

Content.Parent = Main
WinColorPick.Picker.Get().Parent = Main
