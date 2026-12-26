--!strict
--!optimize 2

-- Finds the arguments of a call that change nothing in its result.

export type Warning = {
	Key: string, -- the same while only the numbers in Text change (e.g. a keypoint is being dragged)
	Text: string,
	Names: {string}, -- the arguments it's about: it's shown in the options of each one
	SetToNil: {string}, -- the arguments with a "Set … to nil" button, the best fix first
}
	
export type Props = {
	Name: string, -- the argument to check
	Api: string,
	ValueOf: (name: string) -> any, -- nil when the API doesn't take the argument
	-- the markup's length, optionally without one of the attributes; nil when the call errors
	MarkupLength: (withoutName: string?) -> number?,
}

type Pair = {Start: string, End: string, SequenceType: string, ValueType: string, Plural: string}
const Pairs: {Pair} = {
	{Start = `startColor`, End = `endColor`, SequenceType = `ColorSequence`, ValueType = `Color3`, Plural = `Color3 values`},
	{Start = `startTransparency`, End = `endTransparency`, SequenceType = `NumberSequence`, ValueType = `number`, Plural = `numbers`},
}

const DefaultLabel = Instance.new(`TextLabel`) -- never shown, only for the defaults of its properties
-- there are two defaults: Studio changes the color of the ones it inserts
const DefaultTextColors: {[string]: string} = {
	[DefaultLabel.TextColor3:ToHex()] = `made with Instance.new`,
	[`000000`] = `inserted in Studio`,
}

-- @param value The only one of its pair
-- @return Why the text looks the same without it, nil when it doesn't
const function FindDefault(value: any, api: string): string?
	if value == 0 then
		-- <mark> and <stroke> don't depend on TextTransparency, only <font> does
		return if api == `Apply`
			then `is the default TextTransparency ({DefaultLabel.TextTransparency}): it's only needed if your text has a different TextTransparency.`
			else `changes nothing: without it the transparency is 0 too.`
	elseif api == `Apply` and typeof(value) == `Color3` then
		const hex: string = (value :: Color3):ToHex()
		const origin: string? = DefaultTextColors[hex]
		if origin then
			return `is the default TextColor3 of labels {origin} (#{hex}): it's only needed if your text has a different TextColor3.`
		end
	end
	return nil
end

const function CheckPair(pair: Pair, props: Props): Warning?
	const startValue, endValue = props.ValueOf(pair.Start), props.ValueOf(pair.End)
	const sequence: string = pair.SequenceType

	local ignored: string? = nil
	local text: string
	if startValue ~= nil and endValue ~= nil then
		if typeof(startValue) == sequence then
			ignored = pair.End
			text = if typeof(endValue) == sequence
				then `{pair.End} is ignored: of two {sequence}s only the first one is used.`
				else `{pair.End} is ignored: {pair.Start} is a {sequence}, it takes priority over a {pair.ValueType}.`
		elseif typeof(endValue) == sequence then
			ignored = pair.Start
			text = `{pair.Start} is ignored: {pair.End} is a {sequence}, it takes priority over a {pair.ValueType}.`
		elseif startValue == endValue then
			return {
				Key = `{pair.End} same`,
				Text = `{pair.End} is the same as {pair.Start}: one of them is enough.`,
				Names = {pair.Start, pair.End},
				SetToNil = {pair.End},
			}
		end
	elseif startValue ~= nil or endValue ~= nil then
		const name: string = if startValue ~= nil then pair.Start else pair.End
		const reason = FindDefault(if startValue ~= nil then startValue else endValue, props.Api)
		if not reason then
			return nil
		end
		return {
			Key = `{name} default`,
			Text = `{name} {reason}`,
			Names = {name},
			SetToNil = {name},
		}
	end

	if not ignored then
		return nil
	end
	return {
		Key = `{ignored} ignored`,
		Text = `{text}\nPriority: first of two {sequence}s > either {sequence} > one or both {pair.Plural}`,
		Names = {pair.Start, pair.End},
		SetToNil = {ignored},
	}
end

-- @return Whether the family is written for the whole text: before its first keypoint nothing is
const function IsFamilyEverywhere(family: any): boolean
	if type(family) ~= `table` then
		return family ~= nil
	end
	for i, keypoint in family do
		if (keypoint.Time or (if i == 1 then 0 else 1)) <= 0 then
			return true
		end
	end
	return false
end

-- Roblox takes the weight and the style of a face even when the family replaces the rest of it.
-- @return The name of the first such face, nil when there are none
const function FindStyledFace(face: any): string?
	const values: {any} = {}
	if type(face) == `table` then
		for _, keypoint in face do
			table.insert(values, keypoint.Value)
		end
	else
		table.insert(values, face)
	end
	for _, value in values do
		const item: Enum.Font? = if type(value) == `string` then (Enum.Font :: any):FromName(value) else value
		if not item or item == Enum.Font.Unknown then
			continue -- RichGradient skips it
		end
		const font = Font.fromEnum(item)
		if font.Weight ~= Enum.FontWeight.Regular or font.Style ~= Enum.FontStyle.Normal then
			return item.Name
		end
	end
	return nil
end

const function CheckFamily(props: Props): Warning?
	const face, family = props.ValueOf(`face`), props.ValueOf(`family`)
	if face == nil or not IsFamilyEverywhere(family) then
		return nil
	end

	const names: {string} = {`face`, `family`}
	const priority: string = `In Roblox' RichText, family takes priority over face.`
	const styledFace = FindStyledFace(face)
	if styledFace then
		return {
			Key = `face styled`,
			Text = `{priority} Only the weight and the style of {styledFace} are still used.`,
			Names = names,
			SetToNil = {`family`, `face`},
		}
	end

	const current, without = props.MarkupLength(), props.MarkupLength(`face`)
	local saving: string = ``
	if current and without and without < current then
		const percent: number = math.round((1 - without / current) * 100)
		saving = ` Set face to nil: it looks the same and the markup gets {percent}% shorter (from {current} to {without} bytes).`
	end
	return {
		Key = `face ignored`,
		Text = priority .. saving,
		Names = names,
		SetToNil = {`face`, `family`},
	}
end

-- @return What to warn about in the options of the given argument, nil when it's fine
return function(props: Props): Warning?
	const name: string = props.Name
	if name == `face` or name == `family` then
		return CheckFamily(props)
	end
	for _, pair in Pairs do
		if name == pair.Start or name == pair.End then
			const warning = CheckPair(pair, props)
			return if warning and table.find(warning.Names, name) then warning else nil
		end
	end
	return nil
end
