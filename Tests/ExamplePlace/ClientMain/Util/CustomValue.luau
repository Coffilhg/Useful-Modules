--!strict
--!optimize 2

-- A user-made argument value (via "Add Custom"): a single value or a gradient of keypoints.
-- Everything lives in Reaction values, so the editor, the option row's preview and the
-- output all follow every edit live. NOTHING is saved: rejoining loses all of these.

const Reaction = require(`../../DevPackages/Reaction`)
const V, Copy = Reaction.V, Reaction.C

const AttributeValue = require(`./AttributeValue`)
type AttributeValue = AttributeValue.AttributeValue

const MaxKeypoints = 20 -- Roblox's limit for Color/NumberSequences
-- attributes have no limit, but the editor's bar is a ColorSequence and needs up to two
-- keypoints for each of these, plus the start and the end
const MaxAttributeKeypoints = 9

export type Kind = "Color" | "Transparency" | "Attribute"

export type Key = {
	Time: Reaction.V<number>,
	Color: Reaction.V<Color3>, -- Kind "Color" only
	Value: Reaction.V<any>, -- number (Transparency) | number or string (Attribute)
	Envelope: Reaction.V<number>, -- Kind "Transparency" only
	-- the handle's ZIndex: 2 for every draggable; a key that arrives at 0 or 1 where another
	-- key already sits goes under it (1), so the one that was there is the one you grab
	ZIndex: Reaction.V<number>,
}

export type Entry = {
	Id: number,
	Kind: Kind,
	IsGradient: Reaction.V<boolean>,
	Attribute: AttributeValue?, -- Kind "Attribute" only
	Single: Reaction.V<any>, -- Color3 (Color) | number (Transparency) | number or string (Attribute)
	Keys: Reaction.V<{Key}>, -- always sorted by Time; sequences have the first at 0 and the last at 1
	-- the argument value: Color3 | ColorSequence (Color), number | NumberSequence (Transparency),
	-- number | string | {{Time: number, Value: number | string}} (Attribute)
	Value: Reaction.V<any>,
	-- why the last sequence couldn't be built (e.g. a value Roblox rejects); nil when fine
	Error: Reaction.V<string?>,
}

const CustomValue = {}

const function NewKey(time: number, color: Color3, value: any, envelope: number): Key
	return {
		Time = V(time),
		Color = V(color),
		Value = V(value),
		Envelope = V(envelope),
		ZIndex = V(2),
	}
end

-- The keys ordered by Time, keeping the list's order for equal times (a stable insertion
-- sort, at most 20 keys). Keys passing each other update Time and the list one after the
-- other, so the sequence is built from this order and is valid in between too.
const function SortedByTime(keys: {Key}): {Key}
	const sorted: {Key} = {}
	for _, key in keys do
		const t = key.Time()
		local position = #sorted + 1
		while position > 1 and sorted[position - 1].Time() > t do
			position -= 1
		end
		table.insert(sorted, position, key)
	end
	return sorted
end

-- builds the sequence from the keys; reading every V here makes the Copy follow all of them
const function BuildSequence(kind: Kind, unsortedKeys: {Key}): any
	const keys = SortedByTime(unsortedKeys)
	if kind == "Color" then
		const keypoints: {ColorSequenceKeypoint} = {}
		for _, key in keys do
			table.insert(keypoints, ColorSequenceKeypoint.new(key.Time(), key.Color()))
		end
		return ColorSequence.new(keypoints)
	elseif kind == "Attribute" then
		const keypoints: {{Time: number, Value: any}} = {}
		for _, key in keys do
			table.insert(keypoints, {Time = key.Time(), Value = key.Value()})
		end
		return keypoints
	end

	const keypoints: {NumberSequenceKeypoint} = {}
	for _, key in keys do
		-- NOT clamped: any value/envelope the user typed goes through as is
		table.insert(keypoints, NumberSequenceKeypoint.new(key.Time(), key.Value(), key.Envelope()))
	end
	return NumberSequence.new(keypoints)
end

-- @param attribute Which values it takes, only for the kind "Attribute"
function CustomValue.new(kind: Kind, id: number, attribute: AttributeValue?): Entry
	local keys: {Key}
	local firstSingle: any
	if attribute then
		firstSingle = attribute.First
		keys = {
			NewKey(0, Color3.new(1, 1, 1), attribute.First, 0),
			-- names aren't blended: one at 1 would change nothing but the last character
			NewKey(if type(attribute.Last) == `number` then 1 else 0.5, Color3.new(1, 1, 1), attribute.Last, 0),
		}
	elseif kind == "Color" then
		firstSingle = Color3.new(1, 1, 1)
		keys = {
			NewKey(0, Color3.fromRGB(255, 60, 60), 0, 0),
			NewKey(1, Color3.fromRGB(60, 112, 255), 0, 0),
		}
	else
		firstSingle = 0.5
		keys = {
			NewKey(0, Color3.new(1, 1, 1), 0, 0),
			NewKey(1, Color3.new(1, 1, 1), 1, 0),
		}
	end

	const isGradient = V(false)
	const single = V(firstSingle)
	const keysV = V(keys)
	const errorV = V(nil :: string?)

	local lastGood: any = single()
	local lastError: string? = nil
	const value = Copy(function(): any
		if not isGradient() then
			return single()
		end

		const ok, result = pcall(BuildSequence, kind, keysV())
		-- Writing errorV right here would make it a dependency of this Copy (and loop),
		-- so it's written from a fresh thread instead.
		const newError: string? = if ok then nil else tostring(result)
		if newError ~= lastError then
			lastError = newError
			task.defer(errorV, newError)
		end
		if ok then
			lastGood = result
		end
		return lastGood
	end)

	return {
		Id = id,
		Kind = kind,
		Attribute = attribute,
		IsGradient = isGradient,
		Single = single,
		Keys = keysV,
		Value = value,
		Error = errorV,
	}
end

-- Adds a keypoint halfway between keys[index] and the next one (the previous one for the last key).
-- An only key gets the new one halfway to the end that's farther away.
-- Returns the new key's index, or nil when the limit is reached.
function CustomValue.AddKey(entry: Entry, index: number): number?
	const keys = table.clone(entry.Keys())
	if #keys >= (if entry.Attribute then MaxAttributeKeypoints else MaxKeypoints) then
		return nil
	end
	if #keys == 1 then
		const only = keys[1]
		const isBefore = only.Time() > 0.5
		const t = (only.Time() + (if isBefore then 0 else 1)) / 2
		const newIndex = if isBefore then 1 else 2
		table.insert(keys, newIndex, NewKey(math.round(t * 1000) / 1000, only.Color(), only.Value(), only.Envelope()))
		entry.Keys(keys)
		return newIndex
	end
	const left = math.clamp(index, 1, #keys - 1)
	const a, b = keys[left], keys[left + 1]
	const t = (a.Time() + b.Time()) / 2
	const aValue, bValue = a.Value(), b.Value()
	const key = NewKey(
		math.round(t * 1000) / 1000,
		a.Color():Lerp(b.Color(), 0.5),
		if type(aValue) == `number` and type(bValue) == `number` then (aValue + bValue) / 2 else aValue,
		(a.Envelope() + b.Envelope()) / 2
	)
	table.insert(keys, left + 1, key)
	entry.Keys(keys)
	return left + 1
end

-- Whether keys[index] is the only key at the start (0) or the end (1): that one is locked
-- there, a sequence always needs a keypoint at 0 and at 1. With more than one key at an
-- end, every one of them is free to move. An attribute's keys always are: it's a list, not a sequence.
function CustomValue.IsLocked(entry: Entry, index: number): boolean
	if entry.Attribute then
		return false
	end
	const keys = entry.Keys()
	const count = #keys
	if index == 1 then
		return count < 2 or keys[2].Time() > 0
	end
	if index == count then
		return keys[count - 1].Time() < 1
	end
	return false
end

-- Removes keys[index] unless it's locked (the only key at 0 or 1) or the last one left.
-- Returns whether it was removed.
function CustomValue.RemoveKey(entry: Entry, index: number): boolean
	const keys = table.clone(entry.Keys())
	if #keys <= (if entry.Attribute then 1 else 2) or not keys[index] or CustomValue.IsLocked(entry, index) then
		return false
	end
	table.remove(keys, index)
	entry.Keys(keys)
	return true
end

-- The times keys[index] may take. A locked key stays where it is (0 or 1).
-- Any other goes anywhere from 0 to 1, passing keys swaps their order.
function CustomValue.TimeLimits(entry: Entry, index: number): (number, number)
	if CustomValue.IsLocked(entry, index) then
		const t = if index == 1 then 0 else 1
		return t, t
	end
	return 0, 1
end

-- Moves `key` to time `t` (clamped by TimeLimits), keeping entry.Keys ordered by time.
-- A key arriving at 0 or 1 where another key already is gets ZIndex 1 and the ones that were
-- there get 2, so the next grab picks the previous start/end; a key leaving 0 or 1 gets 2 back.
function CustomValue.SetKeyTime(entry: Entry, key: Key, t: number)
	const keys = entry.Keys()
	const index = table.find(keys, key)
	if not index then
		return
	end
	const minimum, maximum = CustomValue.TimeLimits(entry, index)
	t = math.clamp(t, minimum, maximum)
	const old = key.Time()
	if old == t then
		return
	end
	key.Time(t)

	-- its place among the others: moving left it goes before the first key at or after t,
	-- moving right after the last key at or before t (so it lands first at 0, last at 1)
	const others = table.clone(keys)
	table.remove(others, index)
	local newIndex: number
	if t < old then
		newIndex = #others + 1
		for i, other in others do
			if other.Time() >= t then
				newIndex = i
				break
			end
		end
	else
		newIndex = 1
		for i = #others, 1, -1 do
			if others[i].Time() <= t then
				newIndex = i + 1
				break
			end
		end
	end

	if t == 0 or t == 1 then
		local hasCompany = false
		for _, other in others do
			if other.Time() == t then
				hasCompany = true
				if other.ZIndex() ~= 2 then
					other.ZIndex(2)
				end
			end
		end
		if hasCompany and key.ZIndex() ~= 1 then
			key.ZIndex(1)
		end
	elseif old == 0 or old == 1 then
		if key.ZIndex() ~= 2 then
			key.ZIndex(2)
		end
		-- the keys still at that end are on their own now: back to 2 as well
		for _, other in others do
			if other.Time() == old and other.ZIndex() ~= 2 then
				other.ZIndex(2)
			end
		end
	end

	if newIndex ~= index then
		table.insert(others, newIndex, key)
		entry.Keys(others)
	end
end

table.freeze(CustomValue)

return CustomValue
