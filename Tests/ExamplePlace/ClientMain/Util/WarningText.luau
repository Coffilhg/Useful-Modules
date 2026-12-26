--!strict
--!optimize 2

-- Text in Roblox' warning color, written by RichGradient itself. A new warning lights up with
-- a stroke that fades away from the left to the right.

const RichGradient = require(`../../Packages/RichGradient`)

const RunS = game:GetService(`RunService`)

const WarningColor = ColorSequence.new(Color3.fromHex(`#f57630`), Color3.fromHex(`#ff7800`))
const StrokeColor = ColorSequence.new(Color3.fromHex(`#3c70ff`), Color3.fromHex(`#3cffdf`))
const StrokeThickness: number = 2
const AnimationTime: number = 1.4

const Escapes: {[string]: string} = {[`&`] = `&amp;`, [`<`] = `&lt;`, [`>`] = `&gt;`}

const WarningText = {}

-- @param text Plain text: any tags in it are shown as they are.
-- @return RichText
function WarningText.Color(text: string): string
	const escaped: string = string.gsub(text, `[&<>]`, Escapes)
	return RichGradient:Apply(escaped, WarningColor, nil, nil, nil, {weight = Enum.FontWeight.Bold})
end

-- Takes over the Text and the RichText of a label or a button.
-- @return A function that shows a plain text. With a key it's a warning, animated every time the key changes.
function WarningText.Attach(label: TextLabel | TextButton): (text: string, key: string?) -> ()
	local shown: string = ``
	local shownKey: string? = nil
	local graphemeTime: number = 0 -- the Time between two graphemes
	local animation: RBXScriptConnection? = nil

	const function stopAnimation()
		if animation then
			animation:Disconnect()
			animation = nil
		end
		label.Text = shown
	end

	const function startAnimation()
		stopAnimation()
		local elapsed: number = 0
		const function step(delta: number)
			elapsed += delta
			if elapsed >= AnimationTime then
				stopAnimation()
				return
			end
			-- The thickness is 0 at `from` and full at `to`. First half: from everything stroked to a slope over
			-- the whole text, second half: the slope leaves to the right. The Times start before 0 and end
			-- after 1, so the first and the last grapheme get fully stroked and fully cleared too.
			const progress: number = 1 - math.cos(math.pi * elapsed / AnimationTime) -- 0 to 2
			const first, second = math.min(progress, 1), math.max(progress - 1, 0)
			const from: number = graphemeTime * (first - 1) + second
			const to: number = first + graphemeTime * second
			label.Text = RichGradient:Stroke(shown, StrokeColor, nil, nil, nil, {
				thickness = {
					{Time = from, Value = 0},
					{Time = to, Value = StrokeThickness},
				},
			})
		end
		animation = RunS.PreRender:Connect(step)
		step(0)
	end

	return function(text: string, key: string?)
		const isNew: boolean = key ~= shownKey
		shownKey = key
		label.RichText = key ~= nil
		if not key then
			shown = text
			stopAnimation()
			return
		end
		shown = WarningText.Color(text)
		graphemeTime = 1 / math.max((utf8.len(text) or #text) - 1, 1)
		if isNew then
			startAnimation()
		elseif not animation then
			label.Text = shown
		end
	end
end

return table.freeze(WarningText)
