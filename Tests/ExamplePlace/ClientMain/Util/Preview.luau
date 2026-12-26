--!strict
--!optimize 2

-- Helpers for previewing colors and transparencies in the UI.

const Preview = {}

const function RelativeLuminance(color: Color3): number
	-- Convert sRGB values to linear luminance (WCAG 2.x standard)
	const function toLinear(c: number): number
		return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
	end

	return 0.2126 * toLinear(color.R) + 0.7152 * toLinear(color.G) + 0.0722 * toLinear(color.B)
end

-- black or white, whichever reads better on `color`
const function ContrastColor(color: Color3): Color3
	-- 0.179 luminance is the standard cutoff threshold for black vs. white text
	return if RelativeLuminance(color) > 0.179 then Color3.new(0, 0, 0) else Color3.new(1, 1, 1)
end

const function EvalColorSequence(sequence: ColorSequence, t: number): Color3
	const keypoints = sequence.Keypoints
	if t <= keypoints[1].Time then return keypoints[1].Value end
	if t >= keypoints[#keypoints].Time then return keypoints[#keypoints].Value end

	for i = 1, #keypoints - 1 do
		const k1 = keypoints[i]
		const k2 = keypoints[i + 1]
		if t >= k1.Time and t <= k2.Time then
			const timeDelta = k2.Time - k1.Time
			if timeDelta == 0 then
				return k2.Value
			end
			return k1.Value:Lerp(k2.Value, (t - k1.Time) / timeDelta)
		end
	end
	return keypoints[1].Value
end

-- a black/white text sequence that stays readable over `bgSequence`
function Preview.ContrastSequence(bgSequence: ColorSequence): ColorSequence
	const SAMPLES = 8 -- Sample resolution along time [0, 1]
	const rawPoints: {{Time: number, Color: Color3}} = {}

	-- 1. Sample background luminance across the sequence
	for i = 0, SAMPLES do
		const t = i / SAMPLES
		table.insert(rawPoints, {Time = t, Color = ContrastColor(EvalColorSequence(bgSequence, t))})
	end

	-- 2. Build keypoints with step-transitions to avoid gray mid-tone deadzones
	const resultKeypoints: {ColorSequenceKeypoint} = {}
	local prevColor: Color3 = rawPoints[1].Color
	table.insert(resultKeypoints, ColorSequenceKeypoint.new(0, prevColor))

	for i = 2, #rawPoints do
		const pt = rawPoints[i]
		if pt.Color ~= prevColor then
			-- Flip detected: Insert step transition points right next to each other
			const midTime = (rawPoints[i - 1].Time + pt.Time) / 2
			table.insert(resultKeypoints, ColorSequenceKeypoint.new(math.max(0, midTime - 0.001), prevColor))
			table.insert(resultKeypoints, ColorSequenceKeypoint.new(math.min(1, midTime + 0.001), pt.Color))
			prevColor = pt.Color
		end
	end

	-- Ensure final keypoint at t = 1 exists
	if resultKeypoints[#resultKeypoints].Time < 1 then
		table.insert(resultKeypoints, ColorSequenceKeypoint.new(1, prevColor))
	end

	return ColorSequence.new(resultKeypoints)
end

-- A copy of `sequence` that a UIGradient can show: values clamped to 0-1 and no envelope.
-- Only for DISPLAY, the real values are never clamped.
function Preview.DisplayTransparency(sequence: NumberSequence): NumberSequence
	const keypoints: {NumberSequenceKeypoint} = {}
	for _, keypoint in sequence.Keypoints do
		table.insert(keypoints, NumberSequenceKeypoint.new(keypoint.Time, math.clamp(keypoint.Value, 0, 1)))
	end
	return NumberSequence.new(keypoints)
end

-- An attribute's keypoints (sorted by Time) as colors, the way RichGradient reads them:
-- numbers are blended (the higher, the lighter), names switch abruptly (a color for each name)
-- and there's nothing before the first name.
function Preview.AttributeSequence(keypoints: {{Time: number, Value: any}}): ColorSequence
	const Nothing = Color3.fromRGB(32, 32, 36)
	const Lowest, Highest = Color3.fromRGB(50, 50, 58), Color3.fromRGB(125, 125, 140)

	local minimum, maximum = math.huge, -math.huge
	local isBlended = true
	for _, keypoint in keypoints do
		if type(keypoint.Value) ~= `number` then
			isBlended = false
			break
		end
		minimum = math.min(minimum, keypoint.Value)
		maximum = math.max(maximum, keypoint.Value)
	end

	const function ValueColor(value: any): Color3
		if isBlended then
			return Lowest:Lerp(Highest, if maximum > minimum then (value - minimum) / (maximum - minimum) else 0.5)
		end
		local hash = 0
		for _, byte in {string.byte(tostring(value), 1, -1)} do
			hash = (hash * 31 + byte) % 65521
		end
		return Color3.fromHSV(hash % 360 / 360, 0.55, 0.5)
	end

	local current = if isBlended then ValueColor(keypoints[1].Value) else Nothing
	const result: {ColorSequenceKeypoint} = {ColorSequenceKeypoint.new(0, current)}
	for _, keypoint in keypoints do
		if not isBlended then
			table.insert(result, ColorSequenceKeypoint.new(keypoint.Time, current)) -- up to here, then the next color
		end
		current = ValueColor(keypoint.Value)
		table.insert(result, ColorSequenceKeypoint.new(keypoint.Time, current))
	end
	table.insert(result, ColorSequenceKeypoint.new(1, current))
	return ColorSequence.new(result)
end

table.freeze(Preview)

return Preview
