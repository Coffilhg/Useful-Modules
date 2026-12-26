--!strict
--!optimize 2

-- What a custom value of every font/stroke attribute can be: numbers, names or both.

export type AttributeValue = {
	First: number | string, -- of the first keypoint, and of a single value
	Last: number | string, -- of the second keypoint
	Names: {string}?, -- every name there is to choose from; nil when it takes only numbers
	-- the value of a typed text; nil while it isn't one Roblox accepts (e.g. a half-typed name)
	Parse: (text: string) -> (number | string)?,
}

const function ParseNumber(text: string, minimum: number, maximum: number): number?
	const n = tonumber(text)
	return if n and n >= minimum and n <= maximum then n else nil -- nan is neither
end

-- any letter case, returned the way it's written in `names`
const function FindName(names: {string}, text: string): string?
	const lowered = string.lower(text)
	for _, name in names do
		if string.lower(name) == lowered then
			return name
		end
	end
	return nil
end

const function FromNames(names: {string}, first: string, last: string): AttributeValue
	return {
		First = first,
		Last = last,
		Names = names,
		Parse = function(text: string)
			return FindName(names, text)
		end,
	}
end

const Weights: {string} = {}
const weightItems = Enum.FontWeight:GetEnumItems()
table.sort(weightItems, function(a: Enum.FontWeight, b: Enum.FontWeight)
	return a.Value < b.Value
end)
for _, weight in weightItems do
	table.insert(Weights, weight.Name)
end

const Faces: {string} = {}
const Families: {string} = {}
for _, face in Enum.Font:GetEnumItems() do
	if face == Enum.Font.Unknown then
		continue
	end
	table.insert(Faces, face.Name)
	const family = Font.fromEnum(face).Family
	if not table.find(Families, family) then -- e.g. Arial and ArialBold share one
		table.insert(Families, family)
	end
end
table.sort(Faces)
table.sort(Families)

const AttributeValues: {[string]: AttributeValue} = {
	size = {
		First = 12,
		Last = 40,
		Parse = function(text: string)
			return ParseNumber(text, -2 ^ 31, 2 ^ 31 - 1)
		end,
	},
	weight = {
		First = 100,
		Last = 900,
		Names = Weights,
		Parse = function(text: string)
			return ParseNumber(text, 100, 900) or FindName(Weights, text)
		end,
	},
	face = FromNames(Faces, `Arcade`, `Michroma`),
	family = {
		First = `rbxasset://fonts/families/LuckiestGuy.json`,
		Last = `rbxasset://fonts/families/Michroma.json`,
		Names = Families,
		Parse = function(text: string)
			-- the file's name is enough for Roblox's fonts, any other one needs its asset id
			return FindName(Families, text)
				or FindName(Families, `rbxasset://fonts/families/{text}.json`)
				or string.match(text, `^rbxassetid://%d+$`)
		end,
	},
	thickness = {
		First = 1, -- 0 would draw nothing
		Last = 4,
		Parse = function(text: string)
			return ParseNumber(text, -1e6, 1e6)
		end,
	},
	joins = FromNames({`round`, `bevel`, `miter`}, `round`, `miter`),
	sizing = FromNames({`fixed`, `scaled`}, `fixed`, `scaled`),
}

return table.freeze(AttributeValues)
