--[[--
    RichGradient V0.1.0
    Copyright © 2026 Coffilhg (Roblox UserId 517222346)

    This Source Code Form is subject to the terms of the Mozilla Public
    License, v. 2.0. If a copy of the MPL was not distributed with this
    file, You can obtain one at https://mozilla.org/MPL/2.0/.

    GitHub Repository/Branch with latest version, documentation, etc:
    https://github.com/Coffilhg/Useful-Modules/tree/RichGradient
    Stars are appreciated!
--]]--

--!strict
--!optimize 2

export type TextSection = {
	IsText: true,
	Graphemes: {string}, -- already escaped, e.g.: `<` is `&lt;`, ready to be written into RichText
}
export type TagSection = {
	IsText: false,
	TagText: string,
	IsCompleted: boolean,
}
export type RichTextSection = TextSection | TagSection

-- RichText tags that support both `color` and `transparency` attributes
export type GradientTag = "font" | "mark" | "stroke"

-- A value of an attribute at the given position in the text: 0 is the first grapheme, 1 is the last one.
-- Time can be left out in the first (0) and in the last (1) keypoint. Any other number is fine too, it's
-- used as is: a name at 1.5 is never reached, a number at 1.5 is still being blended to.
export type AttributeKeypoint<T> = {
	Time: number?,
	Value: T,
}
-- numbers are blended between the keypoints
export type NumberAttribute = number | NumberSequence | {AttributeKeypoint<number>}
-- names can't be blended: each one starts abruptly at its Time and lasts until the next one,
-- nothing is written before the first one
export type NameAttribute<T> = T | {AttributeKeypoint<T>}

-- Any letter case works, that's what `string` is for.
export type FontWeightName =
	"thin" | "extralight" | "light" | "regular" | "medium" | "semibold" | "bold" | "extrabold" | "heavy"
	| "Thin" | "ExtraLight" | "Light" | "Regular" | "Medium" | "SemiBold" | "Bold" | "ExtraBold" | "Heavy"
	| string
export type LineJoinName = "round" | "bevel" | "miter" | "Round" | "Bevel" | "Miter" | string
export type StrokeSizingName = "fixed" | "scaled" | "Fixed" | "Scaled" | string

-- The other attributes of <font>, for Apply
export type FontAttributes = {
	size: NumberAttribute?, -- rounded, Roblox accepts only integers
	-- numbers are rounded to hundreds
	-- (not a union with NumberAttribute: with two keypoint lists to choose from Studio doesn't autocomplete Value)
	weight: (NumberSequence | NameAttribute<number | FontWeightName | Enum.FontWeight>)?,
	face: NameAttribute<string | Enum.Font>?,
	family: NameAttribute<string>?,
}
-- The other attributes of <stroke>, for Stroke
export type StrokeAttributes = {
	thickness: NumberAttribute?,
	joins: NameAttribute<LineJoinName | Enum.LineJoinMode>?,
	sizing: NameAttribute<StrokeSizingName | Enum.StrokeSizingMode>?,
}

-- How to fix broken RichText. Five independent switches, all on by default except isHangingClosingRemoved.
export type DoctorOptions = {
	-- an opening tag that is never closed: true/nil = closed at the end of the text, false = shown as text
	isAutoClosedAtEnd: boolean?,
	-- a closing tag that was never opened: true = removed, false/nil = shown as text
	isHangingClosingRemoved: boolean?,
	-- `<b>1<i>2</b>3</i>`: true/nil = `<b>1<i>2</i></b><i>3</i>`, false = left as is
	isWrongOrderFixed: boolean?,
	-- tags Roblox doesn't support, like `<Player1>` (it hides them): true/nil = shown as text, false = left as is
	isUnknownTagShownAsText: boolean?,
	-- attributes Roblox can't read, like `<b &lt;>`, `<font color=#fff>` or `<font color="red">`:
	-- true/nil = missing quotes are added, what's still broken is removed; false = the tag and its closing one are shown as text
	isBrokenAttributeFixed: boolean?,
}

const DefaultDoctorOptions: DoctorOptions = table.freeze({}) :: any -- frozen = read-only for the type solver; what a left out option means is in DoctorOptions

-- An entry on the "currently open tags" stack.
type OpenTag = {
	TagName: string,
	Section: TagSection, -- the TagSection already sitting in `result`, mutated in place when closed
	ResultIndex: number, -- where that TagSection lives in `result`, used only to strip it out if never closed
	IsShownAsText: boolean, -- the opening tag became text, so its closing one has to as well
}

-- all strings considered a valid break by the Roblox RichText API
-- (as far as I could gather from empirical experience, there may be more)
const BreaksIndex = {
    ["br/"] = true,
    ["br"] = true,
    ["/br"] = true,
    ["\br"] = true,
    ["\\br"] = true,
}

-- Based on https://create.roblox.com/docs/ui/rich-text#escape-forms
const GraphemeEscapes: {[string]: string} = {
    [`<`] = `&lt;`,
    [`>`] = `&gt;`,
    [`"`] = `&quot;`,
    [`'`] = `&apos;`,
    [`&`] = `&amp;`,
}

-- the values of GraphemeEscapes
const EscapeForms: {[string]: true} = {}
for _, escapeForm in GraphemeEscapes do
	EscapeForms[escapeForm] = true
end

-- A grapheme can be longer than the character to escape: `<` with a combining accent is a single one
const function EscapeGrapheme(grapheme: string): string
	if #grapheme == 1 then
		return GraphemeEscapes[grapheme] or grapheme
	end
	return (string.gsub(grapheme, `[<>"'&]`, GraphemeEscapes))
end

-- @return The escape form (`&lt;`, `&#60;`, `&#x3c;`) that starts at the position, nil when there's none Roblox can read
const function ReadEscapeForm(str: string, position: number): string?
	const named = string.match(str, `^&%a+;`, position)
	if named then
		return if EscapeForms[named] then named else nil
	end
	const decimal, hex = string.match(str, `^&#(%d+);`, position), string.match(str, `^&#x(%x+);`, position)
	const code = if decimal then tonumber(decimal) elseif hex then tonumber(hex, 16) else nil
	-- Roblox keeps only the lowest byte of the code: anything past ASCII becomes a broken character,
	-- and a 0 cuts off the rest of the text
	if code and code >= 1 and code <= 127 then
		return string.match(str, `^&[^;]+;`, position)
	end
	return nil
end

-- Based on https://create.roblox.com/docs/ui/rich-text#supported-tags
-- Case-sensitive, because Roblox is too: `<BR/>` is hidden instead of breaking the line
const SupportedTags = {
	b = true,
	i = true,
	u = true,
	s = true,
	br = true,
	uppercase = true,
	uc = true,
	smallcaps = true,
	sc = true,
	font = true,
	mark = true,
	stroke = true,
}

--- Attribute values Roblox accepts; any other one makes it show the whole label as raw markup ---
-- (gathered by trying them out in Studio, attributes that aren't here are ignored by Roblox)
type IsValueValid = (value: string) -> boolean

const FontWeights = {
	thin = true,
	extralight = true,
	light = true,
	regular = true,
	medium = true,
	semibold = true,
	bold = true,
	extrabold = true,
	heavy = true,
}
const LineJoins = {round = true, bevel = true, miter = true}
const StrokeSizings = {fixed = true, scaled = true}

const MaxFloat: number = 3.4e38 -- numbers have to fit into a 32-bit float

const function IsColorValid(value: string): boolean
	if string.match(value, `^#%x%x%x$`) or string.match(value, `^#%x%x%x%x%x%x$`) then
		return true
	end
	const r, g, b = string.match(value, `^rgb%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*%)$`)
	return r ~= nil and math.max(tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number) <= 255
end
-- Roblox reads only the number at the start and ignores the rest: "0.5abc" is 0.5
const function ReadNumber(value: string): number?
	const mantissa = string.match(value, `^%s*([+-]?%d*%.?%d*)`) or ``
	const exponent = string.match(value, `^%s*[+-]?%d*%.?%d*([eE][+-]?%d+)`) or ``
	return tonumber(mantissa .. exponent)
end
const function IsNumberValid(value: string): boolean
	const number = ReadNumber(value)
	return number ~= nil and math.abs(number) < MaxFloat
end
const function IsMarkTransparencyValid(value: string): boolean
	const number = ReadNumber(value)
	return number ~= nil and number >= 0 and number <= 1
end
const function IsSizeValid(value: string): boolean
	const size = if string.match(value, `^%s*%-?%d+%s*$`) then tonumber(value) else nil
	return size ~= nil and size >= -2 ^ 31 and size < 2 ^ 31 -- a 32-bit integer
end
const function IsWeightValid(value: string): boolean
	if FontWeights[string.lower(value)] then
		return true
	end
	const weight = if string.match(value, `^%s*%+?%d+%.?0*%s*$`) then ReadNumber(value) else nil
	return weight ~= nil and weight >= 100 and weight <= 900 and weight % 100 == 0
end
const function IsFaceValid(value: string): boolean
	return value ~= `Unknown` and (Enum.Font :: any):FromName(value) ~= nil
end
const function IsFamilyValid(value: string): boolean
	return value ~= ``
end
const function IsLineJoinValid(value: string): boolean
	return LineJoins[string.lower(value)] == true
end
const function IsStrokeSizingValid(value: string): boolean
	return StrokeSizings[string.lower(value)] == true
end

const AttributeRules: {[string]: {[string]: IsValueValid}} = {
	font = {
		color = IsColorValid,
		size = IsSizeValid,
		face = IsFaceValid,
		family = IsFamilyValid,
		weight = IsWeightValid,
		transparency = IsNumberValid,
		tr = IsNumberValid,
	},
	stroke = {
		color = IsColorValid,
		thickness = IsNumberValid,
		th = IsNumberValid,
		transparency = IsNumberValid,
		tr = IsNumberValid,
		joins = IsLineJoinValid,
		sizing = IsStrokeSizingValid,
	},
	mark = {
		color = IsColorValid,
		transparency = IsMarkTransparencyValid,
	},
}

-- a valid name of a tag or an attribute, the \128-\255 bytes are any non-ASCII character
const NamePattern = `[%a_:\128-\255][%w_:%.%-\128-\255]*`
const TagNamePattern = `^{NamePattern}$`
const AttributeStart = `^({NamePattern})%s*=%s*`

const Precision: number = 1e4

const function DefaultTransparencyCallback()
    return 0
end

const function GetSequenceKeypointsAt(
	keypoints: {ColorSequenceKeypoint} | {NumberSequenceKeypoint},
	t: number
): (
	ColorSequenceKeypoint | NumberSequenceKeypoint,
	ColorSequenceKeypoint | NumberSequenceKeypoint,
	number | true -- true = end reached use value of either of the other two return values directly, otherwise alpha
)
	local idx = 1
	while idx < #keypoints and keypoints[idx + 1].Time < t do
		idx += 1
	end
	if idx == #keypoints then
		const kp1 = keypoints[idx]
		return kp1, kp1, true
	end

	const kp1, kp2 = keypoints[idx], keypoints[idx + 1]
	const timeDelta = kp2.Time - kp1.Time
	-- Roblox allows two {Color/Number}SequenceKeypoints to share the same Time
    -- so the timeDelta check is necessary here
	const alpha = if timeDelta == 0 then 1 else (t - kp1.Time) / timeDelta

	return kp1, kp2, alpha
end

--- The attributes argument ---
-- also the order they are written in
const AttributeNames: {[string]: {string}} = {
	font = {`face`, `family`, `weight`, `size`},
	stroke = {`thickness`, `joins`, `sizing`},
	mark = {},
}
-- only these can be numbers
const AttributeRounding: {[string]: (n: number) -> number} = {
	size = math.round,
	weight = function(n: number): number
		return math.round(n / 100) * 100
	end,
	thickness = function(n: number): number
		return math.round(n * Precision) / Precision
	end,
}
-- every other EnumItem is named the same in RichText
const StrokeSizingNames = {FixedSize = `fixed`, ScaledSize = `scaled`}

-- @return The value as it's written in RichText, nil when Roblox wouldn't accept it
const function ToAttributeValue(tag: string, name: string, value: any): string?
	local text: string
	if type(value) == `number` then
		const round = AttributeRounding[name]
		if not round then
			return nil
		end
		text = tostring(round(value))
	elseif typeof(value) == `EnumItem` then
		text = (StrokeSizingNames :: any)[value.Name] or value.Name
	elseif type(value) == `string` then
		text = value
	else
		return nil
	end
	-- these would end the attribute or the tag
	if string.find(text, `["<>]`) or not AttributeRules[tag][name](text) then
		return nil
	end
	return text
end

-- @param input See FontAttributes and StrokeAttributes.
-- @return A function that gives the whole attribute (` size="20"`) at t, or an empty string if there's nothing to write.
const function GetAttributeAt(tag: string, name: string, input: any): (t: number) -> string
	const written: {[any]: string} = {} -- also makes every bad value warn only once
	const function write(value: any): string
		const key = if value ~= value then `nan` else value
		if not written[key] then
			const text = ToAttributeValue(tag, name, value)
			if not text then
				warn(`RichGradient: "{value}" isn't a valid {name}, it was skipped`)
			end
			written[key] = if text then ` {name}="{text}"` else ``
		end
		return written[key]
	end

	local keypoints: {any}
	local isBlended: boolean = AttributeRounding[name] ~= nil
	if typeof(input) == `NumberSequence` and isBlended then
		keypoints = input.Keypoints
	elseif type(input) == `table` then
		keypoints = {}
		for i, keypoint in input do
			const isKeypoint: boolean = type(keypoint) == `table` and keypoint.Value ~= nil
			const time = if not isKeypoint then nil
				elseif keypoint.Time ~= nil then keypoint.Time
				elseif i == 1 then 0
				elseif i == #input then 1
				else nil
			if type(time) ~= `number` or time ~= time then
				warn(`RichGradient: keypoint {i} of {name} needs a Value and a Time, it was skipped`)
				continue
			end
			if type(keypoint.Value) ~= `number` then
				isBlended = false
			end
			table.insert(keypoints, {Time = time, Value = keypoint.Value, Index = i})
		end
		table.sort(keypoints, function(a: any, b: any): boolean
			if a.Time == b.Time then
				return a.Index < b.Index
			end
			return a.Time < b.Time
		end)
		if #keypoints == 0 then
			return function(): string
				return ``
			end
		end
	else
		const constant: string = write(input)
		return function(): string
			return constant
		end
	end

	if isBlended then
		return function(t: number): string
			if t <= keypoints[1].Time then
				return write(keypoints[1].Value)
			end
			const kp1, kp2, alpha = GetSequenceKeypointsAt(keypoints, t)
			if alpha == true then
				return write(kp1.Value)
			end
			return write((kp1 :: any).Value + ((kp2 :: any).Value - (kp1 :: any).Value) * alpha)
		end
	end
	return function(t: number): string
		local current: any = nil
		for _, keypoint in keypoints do
			if keypoint.Time > t then
				break
			end
			current = keypoint
		end
		return if current then write(current.Value) else ``
	end
end

-- @return the tag's name without `/`s and attributes, and whether the tag needs no closing one (`<br/>`, a comment)
const function ReadTag(tagText: string): (string, boolean)
	if string.sub(tagText, 1, 4) == `<!--` then
		return `!--`, true
	end
	return string.match(tagText, `^</?([^%s/>]*)`) or ``, string.sub(tagText, -2, -2) == `/`
end

-- Checks the attributes the way Roblox does.
-- @return The tag with missing quotes added and everything that's still broken removed, and whether anything was broken.
const function FixAttributes(tagText: string): (string, boolean)
	const slash, tagName, attributes = string.match(tagText, `^<(/?)([^%s/>]*)(.*)>$`)
	if not tagName or not attributes or tagName == `` or not string.find(attributes, `%S`) then
		return tagText, false
	elseif slash == `/` then
		return `</{tagName}>`, true -- a closing tag can't have any
	end

	const selfClosedAt, slashEnd = string.find(attributes, `/%s*$`)
	const isSelfClosed: boolean = selfClosedAt ~= nil
	local isBroken: boolean = isSelfClosed and slashEnd ~= selfClosedAt -- `<br/ >`
	const text: string = if selfClosedAt then string.sub(attributes, 1, selfClosedAt - 1) else attributes

	const rules = AttributeRules[tagName]
	const result: {string} = {}
	local position: number = 1
	while true do
		const start = string.find(text, `%S`, position)
		if not start then
			break
		end
		if start == position then
			isBroken = true -- no space before it: `a="1"b="2"`
		end

		local name, quote, value, nextPosition = string.match(text, `{AttributeStart}(["'])(.-)%2()`, start)
		if not name then
			-- quotes are missing: the value ends at a space, `rgb(...)` may have them inside
			isBroken = true
			quote = `"`
			name, value, nextPosition = string.match(text, `{AttributeStart}(rgb%b())()`, start)
			if not name then
				name, value, nextPosition = string.match(text, `{AttributeStart}([^%s"']+)()`, start)
			end
			if not name then
				-- only one quote: `a="1` or `a="1'`
				name, value, nextPosition = string.match(text, `{AttributeStart}["']([^"']*)["']?%s*()$`, start)
			end
		end

		if name then
			const isValid = rules and rules[name]
			if isValid and not isValid(value) then
				isBroken = true
			else
				table.insert(result, ` {name}={quote}{value}{quote}`)
			end
			position = nextPosition :: any
		else
			position = (string.find(text, `%s`, start) or #text + 1) :: number
		end
	end

	if not isBroken then
		return tagText, false
	end
	return `<{tagName}{table.concat(result, ``)}{if isSelfClosed then `/` else ``}>`, true
end

const function ToTextSection(text: string): TextSection
	const graphemes: {string} = {}
	for graphemeStart: number, graphemeEnd: number in utf8.graphemes(text) do
		const grapheme = string.sub(text, graphemeStart, graphemeEnd)
		table.insert(graphemes, EscapeGrapheme(grapheme))
	end
	return {
		IsText = true,
		Graphemes = graphemes,
	}
end

-- The last step of SplitRichTextSections: the DoctorOptions that need to know how all the tags
-- are paired (isAutoClosedAtEnd and isWrongOrderFixed). The other ones are applied while reading the tags.
-- @param sections, totalGraphemes What SplitRichTextSections found.
-- @return New sections and their count of graphemes; the given ones are not changed.
const function FixTagPairs(
	sections: {RichTextSection},
	totalGraphemes: number,
	options: DoctorOptions
): ({RichTextSection}, number)
	const isAutoClosedAtEnd: boolean = options.isAutoClosedAtEnd ~= false
	const isWrongOrderFixed: boolean = options.isWrongOrderFixed ~= false

	const result: {RichTextSection} = {}
	-- IsWritten = false: closed early because of the wrong order, waits to be reopened
	const openTags: {{TagName: string, TagText: string, IsWritten: boolean}} = {}
	local waitingTags: number = 0 -- how many of them are IsWritten = false

	const function pushTag(tagText: string)
		table.insert(result, {
			IsText = false,
			TagText = tagText,
			IsCompleted = true,
		} :: TagSection)
	end
	-- only called when there is something to put inside, so no empty `<i></i>` is ever made
	const function reopenTags()
		if waitingTags == 0 then
			return
		end
		waitingTags = 0
		for _, openTag in openTags do
			if not openTag.IsWritten then
				openTag.IsWritten = true
				pushTag(openTag.TagText)
			end
		end
	end

	for _, section in sections do
		if section.IsText then
			reopenTags()
			table.insert(result, section)
			continue
		end

		const tagText: string = (section :: TagSection).TagText
		const tagName, isSelfClosed = ReadTag(tagText)

		if isSelfClosed then
			reopenTags()
			table.insert(result, section)
			continue
		end

		if string.sub(tagText, 2, 2) ~= `/` then
			reopenTags()
			if not isAutoClosedAtEnd and not (section :: TagSection).IsCompleted then
				const textSection = ToTextSection(tagText)
				totalGraphemes += #textSection.Graphemes
				table.insert(result, textSection)
				continue
			end
			table.insert(result, section)
			table.insert(openTags, {TagName = tagName, TagText = tagText, IsWritten = true})
			continue
		end

		-- closing tag: the nearest open one with this name, same as in SplitRichTextSections
		local matchIndex: number = #openTags
		while matchIndex > 0 and openTags[matchIndex].TagName ~= tagName do
			matchIndex -= 1
		end
		if matchIndex == 0 then
			table.insert(result, section)
			continue
		end

		if isWrongOrderFixed then
			-- everything opened after it has to be closed first
			for i = #openTags, matchIndex + 1, -1 do
				const openTag = openTags[i]
				if openTag.IsWritten then
					openTag.IsWritten = false
					waitingTags += 1
					pushTag(`</{openTag.TagName}>`)
				end
			end
		end
		if openTags[matchIndex].IsWritten then
			table.insert(result, section)
		else
			waitingTags -= 1
		end
		table.remove(openTags, matchIndex)
	end

	if isAutoClosedAtEnd then
		for i = #openTags, 1, -1 do
			const openTag = openTags[i]
			if openTag.IsWritten then
				pushTag(`</{openTag.TagName}>`)
			end
		end
	end

	return result, totalGraphemes
end

-- Splits RichText into text and tags, already fixed and escaped: written back in order, they are valid RichText.
-- A character that would break RichText (`a < b & c`) is always escaped, an already escaped one (`&lt;`)
-- is kept and counts as a single grapheme. Not an option: there is no use for unescaped ones.
-- @param doctorOptions See DoctorOptions. nil = the defaults.
-- @param isBrPreserved false/nil = `br` tags are treated as text.
-- @return The sections and the count of graphemes in all text sections.
const function SplitRichTextSections(
	str: string,
	doctorOptions: DoctorOptions?,
	isBrPreserved: boolean?
): ({RichTextSection}, number)
	if type(str) ~= `string` then
		error(`RichGradient "richText" misinput: expected string, got {str} of type {type(str)}`)
	end
	local options: DoctorOptions = DefaultDoctorOptions
	if type(doctorOptions) == `table` then
		options = doctorOptions
	elseif doctorOptions ~= nil then
		warn(`RichGradient: doctorOptions must be a table, got {doctorOptions}; the defaults were used`)
	end
	const isHangingClosingRemoved: boolean = options.isHangingClosingRemoved == true
	const isUnknownTagShownAsText: boolean = options.isUnknownTagShownAsText ~= false
	const isBrokenAttributeFixed: boolean = options.isBrokenAttributeFixed ~= false

	const result: {RichTextSection} = {}
	const openStack: {OpenTag} = {}

	local totalGraphemes: number = 0 -- count of graphemes that are not part of a tag
	local currentText: TextSection? = nil -- the text run currently being appended to
	local bytesProcessed: number = 0 -- in fact it's the first byte that isn't processed yet
	local isCommentEndPossible: boolean = true -- false once there's no `-->` left, so it's not searched for again

    -- Ordinary text graphemes, a single `<` all go here
	-- (including cases of `<>` and `<{any single byte character}>`)
	-- and also if isBrPreserved == false, all `br` alike end up here
	const function pushTextGrapheme(grapheme: string, isEscaped: boolean?)
		totalGraphemes += 1
		if not currentText then
			local currentTextVariable: TextSection = {
				IsText = true,
				Graphemes = {},
			}
			currentText = currentTextVariable
			table.insert(result, currentTextVariable)
		end
		-- the only place where text gets escaped (and ToTextSection)
		table.insert((currentText :: TextSection).Graphemes, if isEscaped then grapheme else EscapeGrapheme(grapheme))
	end
	-- A tag that has to be visible: grapheme by grapheme, so the gradient
	-- still applies to it like any other text.
	const function pushTagAsText(tagText: string)
		for gs: number, ge: number in utf8.graphemes(tagText) do
			pushTextGrapheme(string.sub(tagText, gs, ge))
		end
	end

	for graphemeStart: number, graphemeEnd: number in utf8.graphemes(str) do
		if graphemeEnd < bytesProcessed then
			continue
		end

		-- a tag or an escape form can end in the middle of a grapheme: `<b>` with a combining accent
		-- right after it, that accent is still text
		const grapheme = string.sub(str, math.max(graphemeStart, bytesProcessed), graphemeEnd)

		if grapheme == `<` then
			if string.sub(str, graphemeStart, graphemeStart + 3) == `<!--` then
				local commentEnd: number? = nil
				if isCommentEndPossible then
					const _, foundEnd = string.find(str, `-->`, graphemeStart + 4, true)
					commentEnd = foundEnd
					isCommentEndPossible = foundEnd ~= nil
				end
				if commentEnd then
					-- anything can be inside of a comment, even `<` and `>`
					table.insert(result, {
						IsText = false,
						TagText = string.sub(str, graphemeStart, commentEnd),
						IsCompleted = true,
					} :: TagSection)
					currentText = nil
					bytesProcessed = commentEnd + 1
				else
					-- never closed, Roblox can't read it
					pushTextGrapheme(grapheme)
				end
				continue
			end

			-- up to the nearest `>` without another `<` on the way: in `<b <i>x</i>>` only the inner ones can be real.
			-- Not `%b<>`, it read the whole rest of the text for every single `<`
			const match = string.match(str, `^<[^<>]*>`, graphemeStart)

			if match == nil then
				-- not a valid tag starting here: the '<' itself is
				-- SAVED as ordinary text, and whatever follows falls through and is picked
				-- up as ordinary text by later iterations (same as before)
				pushTextGrapheme(grapheme)
				continue
			end

			local tagText: string = match
			const tagEnd: number = graphemeStart + #tagText - 1
			const matchDelta: number = tagEnd - graphemeStart

			if matchDelta < 2 then
				-- literally "<>", empty, ignore
				pushTextGrapheme(grapheme)
				continue
			end

			const isEnclosing: boolean = string.sub(tagText, 2, 2) == `/`
			if matchDelta == 2 and isEnclosing then
				-- "</>", nothing to do with this
				pushTextGrapheme(grapheme)
				continue
			end

			local tagName: string = string.match(string.sub(tagText, isEnclosing and 3 or 2, -2), `^%S*`) or ``
			const readName = ReadTag(tagText)

			if not isBrPreserved and (BreaksIndex[string.lower(tagName)] or string.lower(readName) == `br`) then
				-- "br" is documented but shouldn't have been used: Roblox's RichText
				-- renderer choked on it and dumped the whole label as raw markup back when this was added.
				-- Disable it by treating the entire tag (open or close spelling)
				-- as plain text.
				pushTagAsText(tagText)
				bytesProcessed = tagEnd + 1
				continue
			end

			-- `<1>`, `< b >`, `<b">` aren't even unknown tags
			const isTag: boolean = string.find(readName, TagNamePattern) ~= nil
			if not isTag or (isUnknownTagShownAsText and not SupportedTags[readName]) then
				pushTagAsText(tagText)
				bytesProcessed = tagEnd + 1
				continue
			end

			const fixedTagText, isBroken = FixAttributes(tagText)
			if isBroken and isBrokenAttributeFixed then
				tagText = fixedTagText
			end
			const isShownAsText: boolean = isBroken and not isBrokenAttributeFixed

			local isSelfClosed: boolean
			tagName, isSelfClosed = ReadTag(tagText)
			if isSelfClosed and not isEnclosing then
				if isShownAsText then
					pushTagAsText(tagText)
				else
					table.insert(result, {
						IsText = false,
						TagText = tagText,
						IsCompleted = true,
					} :: TagSection)
					currentText = nil
				end
				bytesProcessed = tagEnd + 1
				continue
			end

			if isShownAsText and isEnclosing then
				pushTagAsText(tagText)
				bytesProcessed = tagEnd + 1
				continue
			end

			if isEnclosing then
				-- try the top of the stack first (the common, well-nested case),
				-- then fall back to scanning the *currently open* stack for the
				-- nearest (most recently opened) match instead of the oldest one,
				-- so overlapping/interleaved tags close the innermost candidate
				-- first - never the full history of every tag ever seen.
				local matchIndex: number? = nil

				if #openStack > 0 and openStack[#openStack].TagName == tagName then
					matchIndex = #openStack
				else
					for i = #openStack - 1, 1, -1 do
						if openStack[i].TagName == tagName then
							matchIndex = i
							break
						end
					end
				end

				if matchIndex and openStack[matchIndex].IsShownAsText then
					pushTagAsText(tagText)
					table.remove(openStack, matchIndex)
				elseif matchIndex then
					const openEntry = openStack[matchIndex]
					openEntry.Section.IsCompleted = true
					
					const tagSection: TagSection = {
						IsText = false,
						TagText = tagText,
						IsCompleted = true,
					}
					
					table.insert(result, tagSection)

					table.remove(openStack, matchIndex)
					currentText = nil
				elseif not isHangingClosingRemoved then
					-- no match found: this closing tag is literal text
					pushTagAsText(tagText)
				end
				bytesProcessed = tagEnd + 1
				continue
			end

			-- opening tag
			const tagSection: TagSection = {
				IsText = false,
				TagText = tagText,
				IsCompleted = false,
			}
			if isShownAsText then
				pushTagAsText(tagText)
			else
				table.insert(result, tagSection)
				currentText = nil
			end
			table.insert(openStack, {
				TagName = tagName,
				Section = tagSection,
				ResultIndex = #result,
				IsShownAsText = isShownAsText,
			} :: OpenTag)
			bytesProcessed = tagEnd + 1
			continue
		end

		if string.byte(grapheme) == 38 then -- `&`
			const escapeForm = ReadEscapeForm(str, graphemeStart)
			if escapeForm then
				pushTextGrapheme(escapeForm, true)
				bytesProcessed = graphemeStart + #escapeForm
				continue
			end
		end

		-- actual text grapheme
		pushTextGrapheme(grapheme)
	end

-- actually nah, preserve all malformed tags!
	-- Any tag still on the stack was never closed: invalidate it. Its
	-- TagSection entry is stripped from the output, but the text that was
	-- typed inside it is left in place as plain text (same semantics as
	-- the original's `sections[i] = nil` invalidation).
	--if #openStack > 0 then
	--	const removeIndex: {[number]: boolean} = {}
	--	for _, entry in openStack do
	--		removeIndex[entry.ResultIndex] = true
	--	end

	--	const filtered: {RichTextSection} = table.create(#result - #openStack)
	--	for i, item in result do
	--		if not removeIndex[i] then
	--			table.insert(filtered, item)
	--		end
	--	end
	--	result = filtered
	--end
	
	--print(result, totalGraphemes)

	return FixTagPairs(result, totalGraphemes, options)
end

-- Applies a Gradient to the given text in RichText format.
-- @param str The text to apply the gradient to.
-- @param tag The RichText tag wrapping every grapheme: "font" (text color/transparency), "mark" (highlight color/transparency) or "stroke" (outline color/transparency).
-- @param startColor The start Color3 of the gradient |OR| a ColorSequence |OR| nil.
-- @param endColorOrMarker The end Color3 of the gradient |OR| a ColorSequence |OR| nil/boolean (ignored).
-- A ColorSequence in either color argument wins, then two Color3 values (gradient), then a single Color3 in either argument (solid); with none, no color is written.
-- @param startTransparency The start transparency of the gradient |OR| a NumberSequence |OR| nil.
-- @param endTransparencyOrMarker The end transparency of the gradient |OR| a NumberSequence |OR| nil/boolean (ignored).
-- A NumberSequence in either transparency argument wins, then two numbers (gradient), then a single number in either argument (constant); with none, no transparency is written.
-- @param attributes The other attributes of the tag, see FontAttributes and StrokeAttributes. A bad value is skipped with a warning.
-- @param doctorOptions See DoctorOptions. Defaults to nil (broken RichText is fixed with the default options).
-- @param isBrPreserved See SplitRichTextSections. Defaults to false (br neutralized).
-- @return RichText String of the given str with given gradient applied to it.
const function ApplyRichGradient(
    str: string,
    tag: GradientTag,
    startColor: (Color3 | ColorSequence)?,
    endColorOrMarker: (Color3 | ColorSequence | boolean)?,
    startTransparency: (number | NumberSequence)?,
    endTransparencyOrMarker: (number | NumberSequence | boolean)?,
    attributes: (FontAttributes | StrokeAttributes)?,
    doctorOptions: DoctorOptions?,
    isBrPreserved: boolean?
): string
	if not AttributeNames[tag] then
		error(`ApplyRichGradient "tag" misinput: expected "font", "mark" or "stroke", got {tag} of type {typeof(tag)}`)
	end
	const sections, totalGraphemes = SplitRichTextSections(str, doctorOptions, isBrPreserved)

	-- With a single grapheme there's no meaningful "position" along the
	-- gradient to interpolate to, anchor it at the very start (t = 0)
	-- rather than dividing by zero or never reaching 1
	const lastIndex: number = math.max(totalGraphemes - 1, 1)

	local isColorAtConfigured: boolean = false
	local colorAt: (t: number) -> (Color3)

	local colorSequence: ColorSequence
	if typeof(startColor) == "ColorSequence" then
		colorSequence = startColor
	elseif typeof(endColorOrMarker) == "ColorSequence" then
		colorSequence = endColorOrMarker
	end

	if colorSequence then
		isColorAtConfigured = true
		const keypoints = colorSequence.Keypoints
		colorAt = function(t: number): Color3
			const kp1, kp2, alpha = GetSequenceKeypointsAt(keypoints, t)

			if alpha == true then
				return (kp1 :: ColorSequenceKeypoint).Value
			end

			const v1, v2 = (kp1 :: ColorSequenceKeypoint).Value, (kp2 :: ColorSequenceKeypoint).Value
			const v1R, v1G, v1B = v1.R, v1.G, v1.B

			return Color3.new(
				v1R + (v2.R - v1R) * (alpha :: number),
				v1G + (v2.G - v1G) * (alpha :: number),
				v1B + (v2.B - v1B) * (alpha :: number)
			)
		end
	else
		const isStartColorAColor3, isEndColorAColor3 = typeof(startColor) == "Color3", typeof(endColorOrMarker) == "Color3"
		if isStartColorAColor3 and isEndColorAColor3 then
			isColorAtConfigured = true
			-- Color3 values are not mutable, so it's ok to cache;
			const startColorR, startColorG, startColorB = (startColor :: Color3).R, (startColor :: Color3).G, (startColor :: Color3).B
			-- const endColorR, endColorG, endColorB = (endColorOrMarker :: Color3).R, (endColorOrMarker :: Color3).G, (endColorOrMarker :: Color3).B
			-- their delta can be pre-computed too!
			const deltaR, deltaG, deltaB = (endColorOrMarker :: Color3).R - startColorR, (endColorOrMarker :: Color3).G - startColorG, (endColorOrMarker :: Color3).B - startColorB
			colorAt = function(t: number): Color3
				return Color3.new(
					startColorR + deltaR * t,
					startColorG + deltaG * t,
					startColorB + deltaB * t	
				)
			end
		elseif isStartColorAColor3 then
			isColorAtConfigured = true
			colorAt = function(t: number): Color3
				return startColor :: Color3
			end
		elseif isEndColorAColor3 then
			isColorAtConfigured = true
			colorAt = function(t: number): Color3
				return endColorOrMarker :: Color3
			end
		end
	end

	-- A valid transparency input is a NumberSequence in either argument, two numbers,
	-- or a single number in either argument (constant transparency).
	-- Anything else falls back to DefaultTransparencyCallback.
	-- Values are intentionally NOT clamped to the 0-1 range, except for `mark`:
	-- Roblox shows the whole label as raw markup when a mark's transparency is out of it.
	const isTransparencyClamped: boolean = tag == `mark`
	local transparencyAt: (t: number) -> number = DefaultTransparencyCallback

	local transparencySequence: NumberSequence
	if typeof(startTransparency) == "NumberSequence" then
		transparencySequence = startTransparency
	elseif typeof(endTransparencyOrMarker) == "NumberSequence" then
		transparencySequence = endTransparencyOrMarker
	end

	if transparencySequence then
		-- Envelope is ignored, only Value is interpolated
		const keypoints = transparencySequence.Keypoints
		transparencyAt = function(t: number): number
			const kp1, kp2, alpha = GetSequenceKeypointsAt(keypoints, t)

			if alpha == true then
				return (kp1 :: NumberSequenceKeypoint).Value
			end

			const v1 = (kp1 :: NumberSequenceKeypoint).Value
			return v1 + ((kp2 :: NumberSequenceKeypoint).Value - v1) * (alpha :: number)
		end
	else
		const isStartTransparencyANumber, isEndTransparencyANumber = typeof(startTransparency) == "number", typeof(endTransparencyOrMarker) == "number"
		if isStartTransparencyANumber and isEndTransparencyANumber then
			const startValue: number = startTransparency :: number
			-- pre-computed delta, same as for colors
			const delta: number = (endTransparencyOrMarker :: number) - startValue
			transparencyAt = function(t: number): number
				return startValue + delta * t
			end
		elseif isStartTransparencyANumber then
			transparencyAt = function(t: number): number
				return startTransparency :: number
			end
		elseif isEndTransparencyANumber then
			transparencyAt = function(t: number): number
				return endTransparencyOrMarker :: number
			end
		end
	end

	-- <font transparency="0"> overrides the label's TextTransparency, so a given 0 has to be written;
	-- <mark> and <stroke> are at 0 anyway
	const isZeroWritten: boolean = tag == `font` and transparencyAt ~= DefaultTransparencyCallback

	const attributesAt: {(t: number) -> string} = {}
	if attributes ~= nil and type(attributes) ~= `table` then
		warn(`RichGradient: attributes must be a table, got {attributes}; they were skipped`)
	elseif attributes then
		for _, name in AttributeNames[tag] do
			const input = (attributes :: any)[name]
			if input ~= nil then
				table.insert(attributesAt, GetAttributeAt(tag, name, input))
			end
		end
		for name in attributes :: any do
			if not table.find(AttributeNames[tag], name) then
				warn(`RichGradient: <{tag}> has no "{name}" in its attributes, it was skipped`)
			end
		end
	end

	-- nan and inf, Roblox shows the whole label as raw markup because of them; each warns only once
	local isColorWarned: boolean = false
	local isTransparencyWarned: boolean = false

	const result: {string} = {}
	local t: number = 0

	for _, section: TagSection | TextSection in sections do
		if section.IsText == false then
			table.insert(result, section.TagText)
			continue
		end

		for _, grapheme in section.Graphemes do
			const alpha: number = t / lastIndex
			-- rounded to 4 decimals so float noise (e.g. 0.30000000000000004)
			-- and scientific notation (e.g. 1e-05) never end up in the markup
			local transparency: number = math.round(transparencyAt(alpha) * Precision) / Precision
			if isTransparencyClamped then
				transparency = math.clamp(transparency, 0, 1)
			end
			local isTransparencyWritten: boolean = isZeroWritten or transparency ~= 0
			if transparency == 0 then
				transparency = 0 -- -0 would be written as `-0`
			end
			if transparency ~= transparency or math.abs(transparency) >= MaxFloat then
				if not isTransparencyWarned then
					isTransparencyWarned = true
					warn(`RichGradient: "{transparency}" isn't a valid transparency, it was skipped`)
				end
				isTransparencyWritten = false
			end

			-- Attributes
			local colorAttribute: string = ``
			if isColorAtConfigured then
				const color = colorAt(alpha)
				const colorR, colorG, colorB = color.R, color.G, color.B
				if colorR == colorR and colorG == colorG and colorB == colorB then
					colorAttribute = ` color="#{color:ToHex()}"`
				elseif not isColorWarned then
					-- ToHex errors on nan
					isColorWarned = true
					warn(`RichGradient: "{color}" isn't a valid color, it was skipped`)
				end
			end
			const transparencyAttribute: string = if isTransparencyWritten then ` transparency="{transparency}"` else ``

			local otherAttributes: string = ``
			for _, attributeAt in attributesAt do
				otherAttributes ..= attributeAt(alpha)
			end

			if colorAttribute ~= `` or isTransparencyWritten or otherAttributes ~= `` then
				table.insert(result, `<{tag}{colorAttribute}{transparencyAttribute}{otherAttributes}>{grapheme}</{tag}>`)
			else
				-- a tag without attributes changes nothing, so the grapheme is written bare
				-- prevents useless `<{tag}>{grapheme}</{tag}>`
				table.insert(result, grapheme)
			end
			t += 1
		end
	end

	return table.concat(result, ``)
end



const RichGradient = {
	RawAPI = table.freeze({
		SplitRichTextSections = SplitRichTextSections,
		ApplyRichGradient = ApplyRichGradient,
		GetSequenceKeypointsAt = GetSequenceKeypointsAt,
	})
}

function RichGradient.Apply(
	self: RichGradient,
	richText: string,
	startColor: (Color3 | ColorSequence)?,
	endColor: (Color3 | ColorSequence | boolean)?,
    startTransparency: (number | NumberSequence)?,
    endTransparency: (number | NumberSequence | boolean)?,
	attributes: FontAttributes?,
	doctorOptions: DoctorOptions?,
	isBrPreserved: boolean?
): string
	-- there are really no requirements anymore huh?
	return ApplyRichGradient(richText, `font`, startColor, endColor, startTransparency, endTransparency, attributes, doctorOptions, isBrPreserved)
end

-- Same as Apply, but the gradient is applied to the highlight (<mark>) instead of the text itself.
-- There are no attributes: <mark> has only a color and a transparency.
function RichGradient.Mark(
	self: RichGradient,
	richText: string,
	startColor: (Color3 | ColorSequence)?,
	endColor: (Color3 | ColorSequence | boolean)?,
    startTransparency: (number | NumberSequence)?,
    endTransparency: (number | NumberSequence | boolean)?,
	doctorOptions: DoctorOptions?,
	isBrPreserved: boolean?
): string
	return ApplyRichGradient(richText, `mark`, startColor, endColor, startTransparency, endTransparency, nil, doctorOptions, isBrPreserved)
end

-- Same as Apply, but the gradient is applied to the outline (<stroke>) instead of the text itself.
function RichGradient.Stroke(
	self: RichGradient,
	richText: string,
	startColor: (Color3 | ColorSequence)?,
	endColor: (Color3 | ColorSequence | boolean)?,
    startTransparency: (number | NumberSequence)?,
    endTransparency: (number | NumberSequence | boolean)?,
	attributes: StrokeAttributes?,
	doctorOptions: DoctorOptions?,
	isBrPreserved: boolean?
): string
	return ApplyRichGradient(richText, `stroke`, startColor, endColor, startTransparency, endTransparency, attributes, doctorOptions, isBrPreserved)
end

-- Fixes and escapes broken RichText without applying a gradient, `br` tags are kept.
-- Apply, Mark and Stroke do the same on their own, there's no need to call Doctor before them.
-- @param options See DoctorOptions. nil = the defaults.
function RichGradient.Doctor(
	self: RichGradient,
	richText: string,
	options: DoctorOptions?
): string
	const result: {string} = {}
	for _, section: TagSection | TextSection in (SplitRichTextSections(richText, options, true)) do
		table.insert(result, if section.IsText == false then section.TagText else table.concat(section.Graphemes, ``))
	end
	return table.concat(result, ``)
end

table.freeze(RichGradient)
export type RichGradient = typeof(RichGradient)

return RichGradient