--!strict
--!optimize 2

-- Writes a RichGradient call as Luau code that gives exactly the same result when it's run.

export type CallArgument = {
	Name: string,
	Value: any,
	-- for a table argument, in the order they are written; Value is ignored
	Fields: {{Name: string, Value: any}}?,
}

const function NumberCode(n: number): string
	if n ~= n then
		return `0 / 0`
	elseif math.abs(n) == math.huge then
		return if n > 0 then `math.huge` else `-math.huge`
	end
	return tostring(n)
end

-- Color3s and sequences keep 32-bit floats: 0.1 comes back as 0.10000000149011612.
-- This is the shortest number that becomes the same float again.
const function FloatCode(n: number): string
	for precision = 6, 9 do
		const text = string.format(`%.{precision}g`, n)
		const parsed = tonumber(text)
		if parsed and string.unpack(`f`, string.pack(`f`, parsed)) == n then
			return text
		end
	end
	return NumberCode(n)
end

const function StringCode(text: string): string
	-- RichText is full of double quotes, single ones save escaping them
	const quote = if string.find(text, `"`, 1, true) and not string.find(text, `'`, 1, true) then `'` else `"`
	const escaped = string.gsub(text, `[%c\\{quote}]`, function(character: string): string
		if character == `\n` then
			return `\\n`
		elseif character == `\t` then
			return `\\t`
		elseif character == `\\` or character == quote then
			return `\\{character}`
		end
		return string.format(`\\%03d`, string.byte(character))
	end)
	return `{quote}{escaped}{quote}`
end

const function ColorCode(color: Color3): string
	const hex = color:ToHex()
	if Color3.fromHex(hex) == color then
		return `Color3.fromHex("#{hex}")`
	end
	return `Color3.new({FloatCode(color.R)}, {FloatCode(color.G)}, {FloatCode(color.B)})`
end

-- @param items The code of each item, one per line
const function Block(open: string, items: {string}, close: string, indent: string): string
	return `{open}\n{indent}\t{table.concat(items, `,\n{indent}\t`)},\n{indent}{close}`
end

const function ValueCode(value: any, indent: string): string
	const valueType = typeof(value)
	if valueType == `number` then
		return NumberCode(value)
	elseif valueType == `string` then
		return StringCode(value)
	elseif valueType == `Color3` then
		return ColorCode(value)
	elseif valueType == `ColorSequence` then
		const keypoints: {ColorSequenceKeypoint} = value.Keypoints
		if #keypoints == 2 then
			return `ColorSequence.new({ColorCode(keypoints[1].Value)}, {ColorCode(keypoints[2].Value)})`
		end
		const items: {string} = {}
		for _, keypoint in keypoints do
			table.insert(items, `ColorSequenceKeypoint.new({FloatCode(keypoint.Time)}, {ColorCode(keypoint.Value)})`)
		end
		return Block(`ColorSequence.new(\{`, items, `})`, indent)
	elseif valueType == `NumberSequence` then
		const keypoints: {NumberSequenceKeypoint} = value.Keypoints
		if #keypoints == 2 and keypoints[1].Envelope == 0 and keypoints[2].Envelope == 0 then
			return `NumberSequence.new({FloatCode(keypoints[1].Value)}, {FloatCode(keypoints[2].Value)})`
		end
		const items: {string} = {}
		for _, keypoint in keypoints do
			const envelope = if keypoint.Envelope == 0 then `` else `, {FloatCode(keypoint.Envelope)}`
			table.insert(items, `NumberSequenceKeypoint.new({FloatCode(keypoint.Time)}, {FloatCode(keypoint.Value)}{envelope})`)
		end
		return Block(`NumberSequence.new(\{`, items, `})`, indent)
	elseif valueType == `table` then
		-- an attribute's keypoints
		const items: {string} = {}
		for _, keypoint in value do
			const time = if keypoint.Time == nil then `` else `Time = {NumberCode(keypoint.Time)}, `
			table.insert(items, `\{{time}Value = {ValueCode(keypoint.Value, indent)}}`)
		end
		return Block(`\{`, items, `}`, indent)
	end
	return tostring(value) -- nil, booleans and EnumItems are written the same in code
end

return function(apiName: string, arguments: {CallArgument}): string
	-- nils at the end don't need to be written
	local count = #arguments
	while count > 1 and arguments[count].Value == nil and not arguments[count].Fields do
		count -= 1
	end
	if count == 1 then
		return `RichGradient:{apiName}({ValueCode(arguments[1].Value, ``)})`
	end

	const lines: {string} = {}
	for i = 1, count do
		const argument = arguments[i]
		local code: string
		if argument.Fields then
			const items: {string} = {}
			for _, field in argument.Fields do
				table.insert(items, `{field.Name} = {ValueCode(field.Value, `\t\t`)}`)
			end
			code = Block(`\{`, items, `}`, `\t`)
		else
			code = ValueCode(argument.Value, `\t`)
		end
		-- the names tell the many positional arguments apart, above all the nils
		table.insert(lines, `\t{code}{if i < count then `,` else ``} -- {argument.Name}`)
	end
	return `RichGradient:{apiName}(\n{table.concat(lines, `\n`)}\n)`
end
