--[[--
    GreatUIDrag V3.2.0
    Copyright © 2026 Coffilhg (Roblox UserId 517222346)

    This Source Code Form is subject to the terms of the Mozilla Public
    License, v. 2.0. If a copy of the MPL was not distributed with this
    file, You can obtain one at https://mozilla.org/MPL/2.0/.

    GitHub Repository/Branch with latest version, documentation, etc:
    https://github.com/Coffilhg/Useful-Modules/tree/GreatUIDrag
    Stars are appreciated!
--]]--
--!strict
--!optimize 2

const UIS = game:GetService("UserInputService")
const RunS = game:GetService("RunService")
const GuiS = game:GetService("GuiService")

--- Dependencies (Not By @Coffilhg) ---

-- _Spring Obtained from (Toolbox) https://create.roblox.com/store/asset/71132874095126/Spring-Module
-- by @crusherfire (https://www.roblox.com/users/80102935/profile)
const Spring = require(`@self/_Spring`) -- or wherever it's located and whatever it's named

-- LemonSignal's Source Repository: https://github.com/Data-Oriented-House/LemonSignal
const Signal = require(`./LemonSignal`) -- or wherever it's located and whatever it's named

--- /E Dependencies (Not By @Coffilhg) ---





--- Default Side Padding for when Dragging ---
const Padding : UDim = UDim.new(0, 30)

--- Defaults (used on creation and by the setters whenever the given value isn't a number) ---
const DefaultDamping = 1
const DefaultSpeed = 27
const DefaultSensibility = 1
const DefaultDragStartDelay = 0.24
const DefaultSlideDistanceMultiplier = 1

--- Sliding mode ---
-- A slide eases each axis first order (see stepSlideAxis): from the release velocity v it slows down like friction
-- and covers v * the slide time (its time constant; set per element with SetSlideTime, these are the defaults)
-- isSlideClampedToBounds = true: the exact values of Android's picture-in-picture (AOSP, Apache-2.0, which Samsung's
-- is built on; the screen recordings fit 0.12 seconds and a speed of 27): PipMotionHelper flings with a friction of
-- 1.9, and FlingAnimation turns friction f into a velocity decay of e^(-4.2 * f * t), so the time constant is
-- 1 / (4.2 * 1.9) = 0.125 seconds; X's way to a side is the same fling (see _Slide)
const DefaultSlideTime = 1 / (4.2 * 1.9)
-- isSlideClampedToBounds = false
const DefaultFreeSlideTime = 0.3
-- A slide that flies past the bounds (isBounceOutOfBoundsEnabled), or X springing to the other side (see _Slide), is
-- brought back by AOSP's PiP spring: SpringConfig(700, DAMPING_RATIO_NO_BOUNCY), critically damped (see stepSpring)
-- with a stiffness of 700, which is a speed (natural frequency) of sqrt(700) = 26.5; set per element with SetSlideBounceSpeed
const DefaultSlideBounceSpeed = math.sqrt(700)
-- A slide is done once it's within this many pixels of its goal and slower than SlideRestSpeed (pixels per second);
-- the spring alone would count as "at rest" seconds later
const SlideRestDistance = 0.5
const SlideRestSpeed = 2
-- If the pointer stood still for this long before being let go, the element isn't thrown
const SlideStillTime = 0.08
-- The release velocity is measured over (at least) the last this many seconds before letting go; several
-- inputs can arrive within one frame (e.g. touch), measured between those the velocity would be huge
const SlideSampleTime = 0.05
-- How many of the latest pointer moves are kept for that (a ring buffer, reused)
const MoveHistorySize = 24


--- Utilities ---

-- Safe Get Number
const function sgn(value : number | any, default : number) : number
	return type(value) == "number" and value or default
end

--- Sliding (see DragElement._Slide) ---
type SlideAxis = {
	position : number, -- the element's top-left corner on this axis (absolute)
	velocity : number,
	goal : number, -- where a free axis would stop (position + velocity * timeConstant)
	timeConstant : number, -- of the ease
	side : number, -- 0 = free; -1 / 1 = brought to the min / max bound (followed live, e.g. on screen resizes)
	isSpringing : boolean, -- true = a spring brings it to springTarget (see stepSpring)
	springTarget : number,
	isClamped : boolean, -- (without bouncing) true = eases into the edge; false = stops where it hits it
	isDone : boolean,
}
type Slide = {
	x : SlideAxis,
	y : SlideAxis,
}

-- Moves a springing axis by deltaTime: a critically damped spring with the given speed (natural frequency),
-- stepped exactly, relative to the target: x(t) = (x0 + (v0 + w * x0) * t) * e^(-w * t).
-- Inline instead of a Spring object per axis: no allocation, and it runs on the same deltaTime as the ease
-- (the Spring module runs on its own os.clock)
const function stepSpring(axis : SlideAxis, deltaTime : number, speed : number)
	const target = axis.springTarget
	const offset = axis.position - target
	const velocity = axis.velocity
	const pull = velocity + speed * offset
	const decay = math.exp(-speed * deltaTime)
	const newOffset = (offset + pull * deltaTime) * decay
	const newVelocity = (velocity - speed * pull * deltaTime) * decay

	if math.abs(newOffset) < SlideRestDistance and math.abs(newVelocity) < SlideRestSpeed then
		axis.position, axis.velocity, axis.isDone = target, 0, true
		return
	end
	axis.position, axis.velocity = target + newOffset, newVelocity
end

-- Past the bounds with nowhere to go but further out (moving out, or the goal is out there too):
-- the spring brings it back to the edge, starting with the velocity it has; returns true if it started
const function bounceIfOut(axis : SlideAxis, goal : number, lo : number, hi : number) : boolean
	const position = axis.position
	if position < lo and goal < lo then
		axis.springTarget = lo
	elseif position > hi and goal > hi then
		axis.springTarget = hi
	else
		return false
	end

	axis.isSpringing = true
	return true
end

-- Moves one axis of a slide by deltaTime. lo / hi are the bounds of the element's top-left corner on that axis.
-- The ease is first order: the distance left decays exponentially, x(t) = goal - (goal - x0) * e^(-t / timeConstant),
-- so a free axis starting at velocity v covers v * timeConstant and slows down like friction
-- (velocity = distance left / timeConstant)
const function stepSlideAxis(
	axis : SlideAxis,
	deltaTime : number,
	lo : number,
	hi : number,
	isBounceEnabled : boolean,
	bounceSpeed : number
)
	if axis.isDone then
		return
	end

	-- springing back from past the bounds, or to a side (see _Slide)
	if axis.isSpringing then
		stepSpring(axis, deltaTime, bounceSpeed)
		return
	end

	local goal = axis.goal
	const side = axis.side
	if side < 0 then
		goal = lo
	elseif side > 0 then
		goal = hi
	end

	local position = axis.position
	const wasInside = position >= lo and position <= hi
	if isBounceEnabled then
		if bounceIfOut(axis, goal, lo, hi) then
			stepSpring(axis, deltaTime, bounceSpeed)
			return
		end
	elseif axis.isClamped or not wasInside then
		-- eases into the edge; also how an element let go outside the bounds comes back in
		goal = math.clamp(goal, lo, hi)
	end

	const timeConstant = axis.timeConstant
	const previous = position
	position += (goal - position) * (1 - math.exp(-deltaTime / timeConstant))
	axis.position = position
	axis.velocity = (goal - position) / timeConstant

	if isBounceEnabled then
		-- crossed an edge during this frame (heading further out): the spring takes over at the exact moment
		-- it crossed, with the velocity it had there, and runs for the rest of the frame. Starting it only at the
		-- frame's end let the weak friction carry the element up to a frame's worth of travel too far out
		-- (~50 pixels at 3000 pixels per second and 60 fps)
		local edge
		if previous <= hi and position > hi and goal > hi then
			edge = hi
		elseif previous >= lo and position < lo and goal < lo then
			edge = lo
		end
		if edge then
			-- x(t) = goal - (goal - previous) * e^(-t / timeConstant) reaches the edge at:
			const crossTime = -timeConstant * math.log((goal - edge) / (goal - previous))
			axis.position = edge
			axis.velocity = (goal - edge) / timeConstant
			axis.isSpringing = true
			axis.springTarget = edge
			stepSpring(axis, math.max(deltaTime - crossTime, 0), bounceSpeed)
			return
		end
	elseif wasInside and (position < lo or position > hi) then
		-- free slide without bouncing: an edge stops the element where it hits it
		axis.position, axis.velocity, axis.isDone = math.clamp(position, lo, hi), 0, true
		return
	end

	if math.abs(goal - position) < SlideRestDistance and math.abs(axis.velocity) < SlideRestSpeed then
		axis.position, axis.velocity, axis.isDone = goal, 0, true
	end
end

type UDimConvertable = UDim | number
type PaddingConverterCallbackKeys = "0" | "1" | "2" | "3" | "4"
type PaddingConverterCallbacks = {
	[PaddingConverterCallbackKeys]: (({[number]: UDimConvertable} | {})) -> (UDim, UDim, UDim, UDim),
}
type PaddingOptions = (number | UDim | {[number]: UDimConvertable} | {})?

const function toUDim(v : UDimConvertable) : UDim
	if typeof(v) == "UDim" then
		return v :: UDim
	end

	if type(v) == "number" then
		return UDim.new(0, v)
	end

	return Padding
end

const cbs: PaddingConverterCallbacks = {
	["0"] = function()
		return Padding, Padding, Padding, Padding
	end,
	["1"] = function(padding)
		const p = toUDim(padding[1])
		return p, p, p, p
	end,
	["2"] = function(padding)
		const xp = toUDim(padding[2])
		const yp = toUDim(padding[1])
		return yp, xp, yp, xp
	end,
	["3"] = function(padding)
		const xp = toUDim(padding[2])
		return toUDim(padding[1]), xp, toUDim(padding[3]), xp
	end,
	["4"] = function(padding)
		return toUDim(padding[1]), toUDim(padding[2]), toUDim(padding[3]), toUDim(padding[4])
	end,
}

const function normalizePadding(p : PaddingOptions)
	p = type(p) == "table" and p or (p and {p} or {})

	const k = `{math.min(#p, 4)}` :: PaddingConverterCallbackKeys
	const t, r, b, l = cbs[k](p)

	return {
		top = t,
		right = r,
		bottom = b,
		left = l,
	}
end



--- Global Variables ---
--[[
--	Stop is required here to handle the first ever
--	DragElement.InitDrag call; Afterwards the
--	LastDragElement is guaranteed to be a valid,
--	complete DragElement object; Represents the
--	Latest/lastest DragElement that was ever used
--]]
const NoDragElement : DragElement = {Stop = function() end,} :: DragElement
local LastDragElement : DragElement = NoDragElement

const PressUserInputTypes: {[Enum.UserInputType]: true} = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}
const MovedUserInputTypes: {[Enum.UserInputType]: true} = {
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.Touch] = true,
}

-- Where and when the latest press (mouse button 1 / touch) that's still held began. For touches, a GuiButton's
-- MouseButton1Down can fire a moment after the finger already started moving (a quick flick can even be over
-- by then); the drag starts from the press instead, so the element doesn't fall behind the finger
local PressPosition : Vector2? = nil
local PressClock = 0

--- UIS Connections ---

UIS.InputBegan:Connect(function(input : InputObject)
	if not PressUserInputTypes[input.UserInputType] then
		return
	end
	const inputPosition = input.Position
	-- InputObject.Position is already in absolute space
	PressPosition = Vector2.new(inputPosition.X, inputPosition.Y)
	PressClock = os.clock()
end)
UIS.InputEnded:Connect(function(input : InputObject)
	if not PressUserInputTypes[input.UserInputType] then
		return
	end
	PressPosition = nil

	if not LastDragElement["_isActive"] then
		return
	end
	
	LastDragElement:Stop()
end)
UIS.InputChanged:Connect(function(input : InputObject)
    const last = LastDragElement -- cache the DragElement
	if not last["_isActive"] then -- skip the NoDragElement
		return
	end

	-- MouseWheel, Gamepad thumbsticks, etc. also fire InputChanged, their Position isn't the pointer
	-- not MovedUserInputTypes[input.UserInputType], where MovedUserInputTypes[input.UserInputType] = true?
	if not MovedUserInputTypes[input.UserInputType] then
		return
	end

	if time() - (last._startTime or 0) < last["_delay"] then
		return
	end

	if not last["_contactConfirmed"] then
		last["_contactConfirmed"] = true
		last.OnDragStarted:Fire(last._lastTriggerHandle)
	end

	-- InputObject.Position is already in absolute space
	const pointer = Vector2.new(input.Position.X, input.Position.Y)

	-- pointer velocity for the Sliding mode
	if last._isSlidingModeEnabled then
		const now = os.clock()
		const index = last._moveIndex % MoveHistorySize + 1
		last._moveIndex = index
		last._moveTimes[index] = now
		last._movePositions[index] = pointer
		last._lastMoveTime = now
	end

	-- Sliding: the element sticks to the pointer 1:1 like Samsung's picture-in-picture (with the spring it would trail
	-- behind a quick flick); Sticky: the spring follows it
	if last._isSlidingModeEnabled then
		last._position:Reset(pointer)
	else
		last._position.Target = pointer
	end

	last:Reposition()
end)



--- DragElement definition ---

const DragElement = {}
DragElement.__index = DragElement

export type DragElement = typeof(DragElement)
export type DragHandle = (TextButton | ImageButton | GuiButton)
-- see :ApplyPreset
export type Preset = "Legacy" | "PictureInPicture"
-- see :SetBounds
export type Bounds = GuiObject | ScreenGui | boolean

-- Finds the ScreenGui the element lives in and listens to its AbsoluteSize/AbsolutePosition,
-- which change on viewport resizes, device switches and IgnoreGuiInset/ScreenInsets changes alike.
-- Same for the bounds object (see :SetBounds), if it's not the ScreenGui itself
function DragElement._AdjustScreenGui(self : DragElement)
	const screenConnections = self._screenConnections
	for _, connection in screenConnections do
		connection:Disconnect()
	end
	table.clear(screenConnections)



	const screenGui = self._dragElement:FindFirstAncestorOfClass("ScreenGui")
	self._screenGui = screenGui

	if not screenGui then
		self._blocked = true
		return
	end

	self._blocked = nil

	-- the ScreenGui's AbsoluteSize/AbsolutePosition are already final when these fire
	const function onScreenChanged()
		self:_Refit()
	end
	table.insert(screenConnections, screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(onScreenChanged))
	table.insert(screenConnections, screenGui:GetPropertyChangedSignal("AbsolutePosition"):Connect(onScreenChanged))

	const boundsObject = self:_GetBoundsObject()
	if boundsObject and boundsObject ~= screenGui then
		table.insert(screenConnections, boundsObject:GetPropertyChangedSignal("AbsoluteSize"):Connect(onScreenChanged))
		table.insert(screenConnections, boundsObject:GetPropertyChangedSignal("AbsolutePosition"):Connect(onScreenChanged))
		if boundsObject:IsA("ScrollingFrame") then
			table.insert(screenConnections, boundsObject:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(onScreenChanged))
		end
	end

	const bounds = self._bounds
	if typeof(bounds) == "Instance" then
		-- a bounds object that gets destroyed hands the bounds back to the ScreenGui
		-- (no warn: it's usually destroyed together with the element anyway)
		table.insert(screenConnections, bounds.Destroying:Connect(function()
			self._bounds = nil
			self:_AdjustScreenGui()
			self:_Refit()
		end))
		-- SetBounds refuses the dragElement itself and anything inside of it, but a bounds object can
		-- still be reparented inside of the dragElement later, that would cause unexpected behavior
		table.insert(screenConnections, bounds.AncestryChanged:Connect(function()
			if bounds:IsDescendantOf(self._dragElement) then
				warn(`GreatUIDrag bounds {bounds:GetFullName()} was moved inside of the element, falling back: using the ScreenGui`)
				self._bounds = nil
				self:_AdjustScreenGui()
				self:_Refit()
			end
		end))
	end

	self:_Recalculate()
end
-- The object whose rectangle the element is kept in (see :SetBounds); nil while there's no ScreenGui
function DragElement._GetBoundsObject(self : DragElement) : GuiBase2d?
	const screenGui = self._screenGui
	if not screenGui then
		return nil
	end

	const bounds = self._bounds
	if bounds == true then
		const parent = self._dragElement.Parent
		if parent and (parent:IsA("GuiObject") or parent:IsA("ScreenGui")) then
			return parent :: GuiBase2d
		end
		-- e.g. a Folder in between
		return screenGui
	end
	if typeof(bounds) == "Instance" then
		-- moved inside of the element (see _AdjustScreenGui): the AncestryChanged handler drops it, 
		-- but signals are deferred, so a re-fit (e.g. from its AbsolutePosition) may come first
		if bounds:IsDescendantOf(self._dragElement) then
			return screenGui
		end
		return bounds :: GuiBase2d
	end
	return screenGui
end
function DragElement._UpdateAnchorPoint(self : DragElement)
	self._anchorX = self._dragElement.AnchorPoint.X
	self._anchorY = self._dragElement.AnchorPoint.Y
end
-- Absolute position where the element's Position offset (0, 0) is
function DragElement._GetParentOrigin(self : DragElement) : Vector2
	const parent = self._dragElement.Parent
	if parent and parent:IsA("GuiBase2d") then
		if parent:IsA("ScrollingFrame") then
			return parent.AbsolutePosition - parent.CanvasPosition
		end
		return parent.AbsolutePosition
	end

	-- e.g. a Folder in between, GuiObjects then render relative to the ScreenGui
	const screenGui = self._screenGui
	return if screenGui then screenGui.AbsolutePosition else Vector2.zero
end
-- Bounds (for the element's top-left corner) in absolute space: the bounds object's rectangle (see :SetBounds,
-- the ScreenGui by default) minus the padding
function DragElement._Recalculate(self : DragElement)
	const boundsObject = self:_GetBoundsObject()
	if not boundsObject then
		return
	end

	local origin, size
	if boundsObject:IsA("ScrollingFrame") then
		-- its whole canvas, not just the visible window (the same space _GetParentOrigin uses for its children)
		origin = boundsObject.AbsolutePosition - boundsObject.CanvasPosition
		size = boundsObject.AbsoluteCanvasSize
	else
		origin = boundsObject.AbsolutePosition
		size = boundsObject.AbsoluteSize
	end
	const oX, oY = origin.X, origin.Y
	const sX, sY = size.X, size.Y
	const absoluteSize = self._absoluteSize
	const p = self._rawPadding
	const left, right, top, bottom = p.left, p.right, p.top, p.bottom

	const x1 = oX + left.Scale * sX + left.Offset --- left
	const x2 = oX + size.X - absoluteSize.X - (right.Scale * sX + right.Offset) --- right
	self._minInputX = math.min(x1, x2)
	self._maxInputX = math.max(x1, x2)

	const y1 = oY + top.Scale * sY + top.Offset --- top
	const y2 = oY + size.Y - absoluteSize.Y - (bottom.Scale * sY + bottom.Offset) --- bottom
	self._minInputY = math.min(y1, y2)
	self._maxInputY = math.max(y1, y2)

end
-- Re-clamps the element into the (possibly new) bounds
function DragElement._Refit(self : DragElement)
	if self:IsDestroyed() or self["_blocked"] then
		return
	end
	if not self._startObjectPos then
		-- Never been dragged yet, bound to the ScreenGui: leave it where the developer put it (how it always worked)
		if self._bounds == nil then
			return
		end
		-- bound to its Parent or another object (see :SetBounds): it's kept inside of them from the start, and follows
		-- them when they move or resize, dragged or not
		self._startObjectPos = self._dragElement.AbsolutePosition
		self._startMousePos = self._position.Position
		self._parentOrigin = self:_GetParentOrigin()
	end

	self._absoluteSize = self._dragElement.AbsoluteSize

	-- Resting element: re-anchor to where it is now, since the last drag's
	-- start positions may belong to a screen that doesn't exist anymore
	if not self._isActive and self._position:IsAtRest() then
		self._startObjectPos = self._dragElement.AbsolutePosition
		self._startMousePos = self._position.Position
		self._parentOrigin = self:_GetParentOrigin() -- see _FollowParent
	end

	self:_Recalculate()
	self:Reposition()
end
function DragElement._KeepAlive(
	self : DragElement,
	calledByReposition : boolean?
)

    if self:IsDestroyed() then
        return
    end

	if self["_springConnection"] then
		if calledByReposition then
			return
		end
		self._springConnection:Disconnect()
	end

	self._springConnection = RunS.Heartbeat:Connect(function(deltaTime : number)
		-- before the slide steps, so it steps within the parent's current place
		self:_FollowParent()
		-- a slide moves the element itself (see _Slide), the spring only holds where it is
		if self._slide then
			const isFinished = self:_StepSlide(deltaTime)
			self:Reposition()
			if not isFinished then
				return
			end
		end

		const isActive = self._isActive
		if self._position:IsAtRest() and not isActive then
			(self._springConnection :: RBXScriptConnection):Disconnect()
			self._springConnection = nil
			self:_EndSlide()
			self._isLooseClampActive = false

			self.OnDragCompleted:Fire(self._position.Target, self._contactConfirmed, self._lastTriggerHandle)
			return
		end

		self:Reposition()
	end)

end
function DragElement.Reposition(self : DragElement)

    if self:IsDestroyed() then
        return
    end

	if self["_blocked"] then
		self:Stop()
		return
	end
	
	-- the parent may have moved since the last time (see _FollowParent)
	self:_FollowParent()

	-- Never been dragged yet: nothing to reposition
	const startObjectPos = self._startObjectPos
	const startMousePos = self._startMousePos
	if not (startObjectPos and startMousePos) then
		return
	end

	const currentSpringState = self._position.Position

	const sensibility = self._sensibility
	const absoluteSize = self._absoluteSize

	-- absolute space position of the element's top-left corner
	local topLeftX = startObjectPos.X + (currentSpringState.X - startMousePos.X) * sensibility
	local topLeftY = startObjectPos.Y + (currentSpringState.Y - startMousePos.Y) * sensibility

	-- clamped to the bounds, unless:
	-- - a slide is running, it keeps to the bounds itself (see stepSlideAxis)
	-- - it's dragged and SetIsDragOutOfBoundsEnabled allows leaving them
	-- - it's let go and SetIsBounceOutOfBoundsEnabled lets it fly out while it moves
	const isActive = self._isActive
	local isClamped = true
	if self._slide then
		isClamped = false
	elseif isActive then
		isClamped = not self._isDragOutOfBoundsEnabled
	elseif self._isBounceOutOfBoundsEnabled then
		-- only while it still moves: a resting element is re-clamped (e.g. after the screen got resized)
		isClamped = self._position:IsAtRest()
	end

	if isClamped then
		if not isActive and self._isLooseClampActive then
			-- let go outside the bounds: it may come back in, but not go out any further (see _StartLooseClamp)
			topLeftX = math.clamp(topLeftX, self._looseMinX, self._looseMaxX)
			topLeftY = math.clamp(topLeftY, self._looseMinY, self._looseMaxY)
			self._looseMinX = math.min(self._minInputX, topLeftX)
			self._looseMaxX = math.max(self._maxInputX, topLeftX)
			self._looseMinY = math.min(self._minInputY, topLeftY)
			self._looseMaxY = math.max(self._maxInputY, topLeftY)
		else
			topLeftX = math.clamp(topLeftX, self._minInputX, self._maxInputX)
			topLeftY = math.clamp(topLeftY, self._minInputY, self._maxInputY)
		end
	end
	self._topLeftX = topLeftX
	self._topLeftY = topLeftY

	-- absolute space position of the element's AnchorPoint
	const absoluteX = topLeftX + absoluteSize.X * self._anchorX
	const absoluteY = topLeftY + absoluteSize.Y * self._anchorY

	-- Position offsets start where the parent starts.
	-- Rounded: UDim offsets are integers and writing a fraction truncates it. A re-fit computes the offset from the
	-- element's AbsolutePosition (float32) minus its parent's, which may come out a hair below the integer it really is
	-- (151.99997 for 152), and truncating that lost a pixel on every re-fit: an element bound to a parent that was
	-- dragged around drifted towards the parent's top-left corner
	const parentOrigin = self:_GetParentOrigin()
	const offsetX = math.round(absoluteX - parentOrigin.X)
	const offsetY = math.round(absoluteY - parentOrigin.Y)

	self.OnPositionChanged:Fire(offsetX, offsetY)

	self._dragElement.Position = UDim2.fromOffset(
		offsetX,
		offsetY
	)

	-- Only keep the spring loop alive while something is still moving.
	-- A plain re-clamp (viewport resize, IgnoreGuiInset change) must not start a loop,
	-- otherwise it would fire OnDragCompleted for a drag that never happened.
	if isActive or not self._position:IsAtRest() then
		self:_KeepAlive(true)
        return
	end

    --print("Not keeping alive")

end

-- Necessary for correct calculation of position;
-- In the first version it was exclusive to be executed internally for :InitDrag Method
function DragElement._OnDragInit(
	self : DragElement
)
	-- from where the press began (see PressPosition), if it's still held
	self:_StartFrom(self._dragElement.AbsolutePosition, PressPosition)
end

-- Puts the start of a (new) drag at startObjectPos (absolute top-left corner of the element) and the current pointer
function DragElement._StartFrom(
	self : DragElement,
	startObjectPos : Vector2,
	startPointer : Vector2?
)
	-- GetMouseLocation starts at the very top of the screen, absolute space starts below the TopBar
	const startMousePos = startPointer or UIS:GetMouseLocation() - GuiS:GetGuiInset()

	self._startMousePos = startMousePos :: Vector2
	self._startObjectPos = startObjectPos :: Vector2
	self._parentOrigin = self:_GetParentOrigin() -- see _FollowParent


	self._absoluteSize = self._dragElement.AbsoluteSize
	self:_Recalculate()

	-- Reset, not .Position and then .Target: in between, the old target pulled on the new position for the few microseconds
	-- between both writes, which left a tiny velocity that kept IsAtRest() false for almost half a second
	-- (so _Refit treated a resting element as moving)
	self._position:Reset(startMousePos)
end

-- Immediately sets the Position of the DragElement and resets it's target
-- If no position is given takes current players mouse position
function DragElement.SetPosition(
	self : DragElement,
	newDragElementPosition : UDim2?
)

    if self:IsDestroyed() then
        return
    end

	const previouslyBlocked = self["_blocked"]
	self["_blocked"] = true
	self:_EndSlide()
	self._isLooseClampActive = false

	if typeof(newDragElementPosition) == "UDim2" then
		self._dragElement.Position = newDragElementPosition
	else
		const mouseLocation = UIS:GetMouseLocation() - GuiS:GetGuiInset() - self:_GetParentOrigin()
		self._dragElement.Position = UDim2.fromOffset(mouseLocation.X, mouseLocation.Y)
	end

	self:_StartFrom(self._dragElement.AbsolutePosition)

	self["_blocked"] = previouslyBlocked
end

-- Setters: when the value isn't a number (e.g. not given), the same default as on creation is applied
-- All of them return self, so they can be chained

-- Spring damping; Lower = jelly, Higher = rock
function DragElement.SetDamping(
	self : DragElement,
	damping : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	const value = sgn(damping, DefaultDamping)
	self._damping = value -- also used by slides bouncing back from past the bounds
	self._position.Damping = value
	return self
end

-- Spring speed; More = faster interpolation
function DragElement.SetSpeed(
	self : DragElement,
	speed : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	const value = sgn(speed, DefaultSpeed)
	self._speed = value -- also used by slides bouncing back from past the bounds
	self._position.Speed = value
	return self
end

-- Same options as the constructor's paddingOptions; the element is re-fitted into the new bounds right away
function DragElement.SetPadding(
	self : DragElement,
	paddingOptions : PaddingOptions
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._rawPadding = normalizePadding(paddingOptions)
	-- recalculates the bounds and re-clamps; a never dragged element bound to the ScreenGui gets its bounds on the first drag
	self:_Refit()
	return self
end

function DragElement.SetSensibilityMultiplier(
	self : DragElement,
	sensibilityMultiplier : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._sensibility = sgn(sensibilityMultiplier, DefaultSensibility)

	-- The movement since the drag start is multiplied by the sensibility, so changing it
	-- mid-drag (or while the spring settles) would make the element jump; start from here instead
	if self._startObjectPos then
		self._startObjectPos = self._dragElement.AbsolutePosition
		self._startMousePos = self._position.Position
	end
	return self
end

-- Minimal press & hold time before OnDragStarted fires and the element starts following the pointer
function DragElement.SetDragStartDelay(
	self : DragElement,
	dragStartDelay : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._delay = sgn(dragStartDelay, DefaultDragStartDelay)
	return self
end

-- false (default) = Sticky: the goal is where the pointer was let go, the element springs (orbits) around it until it settles
-- true = Sliding: the element keeps sliding in the direction it was thrown and slows down
function DragElement.SetIsSlidingModeEnabled(
	self : DragElement,
	isSlidingModeEnabled : boolean?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._isSlidingModeEnabled = isSlidingModeEnabled == true
	return self
end

-- Only matters in the Sliding mode
-- true (default) = like Samsung's picture-in-picture: X is brought to a side (where it's heading), Y slides on and stays within the bounds
-- false = both axes slide on in the thrown direction; an edge stops the element where it hits it
function DragElement.SetIsSlideClampedToBounds(
	self : DragElement,
	isSlideClampedToBounds : boolean?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._isSlideClampedToBounds = isSlideClampedToBounds ~= false
	return self
end

-- Only matters in the Sliding mode: the slide's time constant in seconds, like a friction. A throw covers the release
-- velocity * slideTime and keeps sliding for a few times slideTime; more = farther and longer (it always leaves at the
-- pointer's speed). Also how fast X is brought to a side (isSlideClampedToBounds).
-- Not a positive number (e.g. not given) = the mode's default: DefaultSlideTime (clamped) or DefaultFreeSlideTime
function DragElement.SetSlideTime(
	self : DragElement,
	slideTime : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._slideTime = if type(slideTime) == "number" and slideTime > 0 then slideTime else nil
	return self
end

-- Only matters in the Sliding mode: multiplies the throw's speed (1 by default), so a throw covers the release velocity
-- * slideDistanceMultiplier * slideTime in the same time. 0 = not thrown; a negative one throws it the opposite way.
-- Anything but 1 makes the element's speed jump at the release (2 = it leaves at twice the pointer's speed)
function DragElement.SetSlideDistanceMultiplier(
	self : DragElement,
	slideDistanceMultiplier : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._slideDistanceMultiplier = sgn(slideDistanceMultiplier, DefaultSlideDistanceMultiplier)
	return self
end

-- Only matters in the Sliding mode: the speed (natural frequency) of the critically damped spring that brings a slide
-- back from past the bounds (isBounceOutOfBoundsEnabled), or X to a side it was thrown away from; lower = softer and
-- longer. Not a positive number (e.g. not given) = DefaultSlideBounceSpeed, sqrt(700) like Android's picture-in-picture
function DragElement.SetSlideBounceSpeed(
	self : DragElement,
	slideBounceSpeed : number?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._slideBounceSpeed = if type(slideBounceSpeed) == "number" and slideBounceSpeed > 0
		then slideBounceSpeed
		else DefaultSlideBounceSpeed
	return self
end

-- true = after being let go, the element may fly past the bounds while it still moves and is brought back by a spring
-- (with its damping and speed), like Samsung's picture-in-picture bouncing off the screen's edges.
-- A Sticky element just isn't clamped until it rests: with a damping below 1 it swings out and back
-- false (default) = it never leaves the bounds
function DragElement.SetIsBounceOutOfBoundsEnabled(
	self : DragElement,
	isBounceOutOfBoundsEnabled : boolean?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._isBounceOutOfBoundsEnabled = isBounceOutOfBoundsEnabled == true
	return self
end

-- true = the element follows the pointer outside the bounds too, and is brought back in once let go
-- false (default) = it's held at the edge while dragged past it
function DragElement.SetIsDragOutOfBoundsEnabled(
	self : DragElement,
	isDragOutOfBoundsEnabled : boolean?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	self._isDragOutOfBoundsEnabled = isDragOutOfBoundsEnabled == true
	return self
end

-- Where the element is kept; the padding applies inside that rectangle:
-- nil / false (default) = its ScreenGui, how it always worked
-- true = its Parent, followed when it's reparented (the ScreenGui while the Parent isn't a GuiObject, e.g. a Folder)
-- a GuiObject or ScreenGui = that object's rectangle, followed when it moves or resizes
-- (the ScreenGui again once that object is destroyed)
-- A ScrollingFrame's rectangle is its whole canvas, not just the visible window.
-- The element is moved into the new bounds right away, and kept inside of them from then on (even if it was never dragged;
-- only with the ScreenGui as bounds does an element that was never dragged stay where it was put, see _Refit)
function DragElement.SetBounds(
	self : DragElement,
	bounds : Bounds?
) : DragElement
	if self:IsDestroyed() then
		return self
	end

	const dragElement = self._dragElement
	if bounds == true then
		self._bounds = true
	elseif bounds == nil or bounds == false then
		self._bounds = nil
	elseif typeof(bounds) == "Instance" and (bounds:IsA("GuiObject") or bounds:IsA("ScreenGui")) then
		if bounds == dragElement or bounds:IsDescendantOf(dragElement) then
			-- it would move along with the element
			warn(`GreatUIDrag SetBounds "bounds" misinput: {bounds:GetFullName()} is the element itself or inside of it, using the ScreenGui`)
			self._bounds = nil
		else
			self._bounds = bounds
		end
	else
		warn(`GreatUIDrag SetBounds "bounds" misinput: expected GuiObject, ScreenGui, boolean or nil, got {bounds} with typeof {typeof(bounds)}, using the ScreenGui`)
		self._bounds = nil
	end

	self:_AdjustScreenGui()
	self:_Refit()
	return self
end

-- Applies a whole behaviour at once, by chaining the setters above (so it's chainable too). It sets the behaviour
-- options (modes, slide time, multiplier, bounce speed, drag start delay), never damping, speed, padding, sensibility
-- or bounds:
-- "Legacy" = the constructor's defaults: Sticky, it stays where it's let go (how it always worked)
-- "PictureInPicture" = Android's (and Samsung's) picture-in-picture: slides, goes to a side, bounces off the edges, can be
-- dragged outside the bounds and starts dragging right away
-- More presets: add another elseif and its name to Preset
-- if there's lots of Presets, migrate to a lookup table
function DragElement.ApplyPreset(
	self : DragElement,
	preset : Preset
) : DragElement
	if preset == `Legacy` then
		return self
			:SetIsBounceOutOfBoundsEnabled(false)
			:SetIsDragOutOfBoundsEnabled(false)
			:SetIsSlidingModeEnabled(false)
			:SetIsSlideClampedToBounds(true)
			:SetSlideTime()
			:SetSlideDistanceMultiplier()
			:SetSlideBounceSpeed()
			:SetDragStartDelay()
	elseif preset == `PictureInPicture` then
		return self
			:SetIsBounceOutOfBoundsEnabled(true)
			:SetIsDragOutOfBoundsEnabled(true)
			:SetIsSlidingModeEnabled(true)
			:SetIsSlideClampedToBounds(true)
			:SetSlideTime()
			:SetSlideDistanceMultiplier()
			:SetSlideBounceSpeed()
			:SetDragStartDelay(0)
	end

	warn(`GreatUIDrag ApplyPreset "preset" misinput: expected "Legacy" or "PictureInPicture", got {preset} of type {typeof(preset)}`)
	return self
end

-- The bounds of the element's top-left corner (see _Recalculate) solved for the pointer, where the spring runs:
-- the corner is at startObjectPos + (pointer - startMousePos) * sensibility (see Reposition);
-- a negative sensibility swaps the min and the max
function DragElement._GetPointerBounds(self : DragElement) : (Vector2?, Vector2?)
	const startObjectPos = self._startObjectPos
	const startMousePos = self._startMousePos
	const sensibility = self._sensibility
	if not (startObjectPos and startMousePos) or sensibility == 0 then
		return nil, nil
	end

	const startMousePosX, startMousePosY = startMousePos.X, startMousePos.Y
	const startObjectPosX, startObjectPosY = startObjectPos.X, startObjectPos.Y
	const x1 = startMousePosX + (self._minInputX - startObjectPosX) / sensibility
	const x2 = startMousePosX + (self._maxInputX - startObjectPosX) / sensibility
	const y1 = startMousePosY + (self._minInputY - startObjectPosY) / sensibility
	const y2 = startMousePosY + (self._maxInputY - startObjectPosY) / sensibility
	return Vector2.new(math.min(x1, x2), math.min(y1, y2)), Vector2.new(math.max(x1, x2), math.max(y1, y2))
end

-- The pointer (spring) position that puts the element's top-left corner at x, y; the reverse of Reposition.
-- Only valid while _startObjectPos and _startMousePos are set and the sensibility isn't 0
function DragElement._ToPointer(self : DragElement, x : number, y : number) : Vector2
	const startObjectPos = self._startObjectPos :: Vector2
	const startMousePos = self._startMousePos :: Vector2
	const sensibility = self._sensibility
	return Vector2.new(
		startMousePos.X + (x - startObjectPos.X) / sensibility,
		startMousePos.Y + (y - startObjectPos.Y) / sensibility
	)
end

-- The pointer's velocity over the last SlideSampleTime seconds before letting go (from the latest pointer moves)
function DragElement._MeasureReleaseVelocity(self : DragElement) : Vector2
	const times, positions = self._moveTimes, self._movePositions
	const newest = self._moveIndex
	const newestTime = times[newest]
	if not newestTime then
		return Vector2.zero
	end

	-- walk back to the latest move that's at least SlideSampleTime older (or the oldest one kept)
	local oldest = newest
	-- the back-th latest move (1 would be the newest itself); the ring buffer's indices are 1 to MoveHistorySize
	-- this is a little more optimized way of `for step = 1, MoveHistorySize - 1 do` and ``(newest - step - 1)``
	for back = 2, MoveHistorySize do
		const index = (newest - back) % MoveHistorySize + 1
		const t = times[index]
		if not t or t > newestTime then
			break -- not written yet (this drag), or wrapped around into newer ones
		end
		oldest = index
		if newestTime - t >= SlideSampleTime then
			break
		end
	end

	const elapsed = newestTime - times[oldest]
	if elapsed <= 0 then
		return Vector2.zero
	end
	return (positions[newest] - positions[oldest]) / elapsed
end

-- Everything about the element's motion (the drag's start, the spring, a slide, the loose clamp) is kept in absolute
-- space. While it still moves after being let go, its parent may move too (dragged around itself, a ScrollingFrame
-- scrolled): that shift is added to all of it, so the element keeps moving within its parent instead of holding its
-- place on the screen. While it's dragged it stays under the pointer instead (which is in absolute space too).
-- A resting element needs none of this: nothing moves it, its Position offset already follows the parent
function DragElement._FollowParent(self : DragElement)
	const parentOrigin = self:_GetParentOrigin()
	const previous = self._parentOrigin
	self._parentOrigin = parentOrigin
	if not previous or parentOrigin == previous then
		return
	end

	-- the bounds may move with the parent (bounds = true, a ScrollingFrame's canvas), dragged or not: while it's
	-- dragged, a scrolled canvas would otherwise keep clamping it to where the canvas was, letting it into the padding
	self:_Recalculate()

	-- the motion only while it moves on its own: the spring loop runs (see _KeepAlive) and it's not dragged
	if self._isActive or not self._springConnection then
		return
	end

	const shift = parentOrigin - previous
	const dx, dy = shift.X, shift.Y
	const startObjectPos = self._startObjectPos
	if startObjectPos then
		self._startObjectPos = startObjectPos + shift
	end
	self._topLeftX += dx
	self._topLeftY += dy
	self._looseMinX += dx
	self._looseMaxX += dx
	self._looseMinY += dy
	self._looseMaxY += dy

	const slide = self._slide
	if slide then
		const slideX, slideY = slide.x, slide.y
		slideX.position += dx
		slideX.goal += dx
		slideX.springTarget += dx
		slideY.position += dy
		slideY.goal += dy
		slideY.springTarget += dy
	end
end

-- Stops a running slide (see _Slide); the element stays where it is
function DragElement._EndSlide(self : DragElement)
	self._slide = nil
end

-- Sliding mode: once let go, the element is moved by a small simulation (see stepSlideAxis) instead of the spring,
-- in the element's space (its absolute top-left corner), per axis:
-- - each free axis slides on from the release velocity v and slows down like friction, covering v * slide time
-- - X with isSlideClampedToBounds is brought to a side instead (the one the element's center is heading for)
-- The spring only holds the element's current position meanwhile, so Reposition still places it
function DragElement._Slide(self : DragElement)
	const startObjectPos = self._startObjectPos
	const startMousePos = self._startMousePos
	const sensibility = self._sensibility
	if not (startObjectPos and startMousePos) or sensibility == 0 then
		return
	end

	const isClamped = self._isSlideClampedToBounds
	const slideTime = self._slideTime or (if isClamped then DefaultSlideTime else DefaultFreeSlideTime)

	-- not thrown if the pointer held still before being let go (or the multiplier is 0); it still
	-- snaps to a side (clamped) and comes back in if it was let go outside the bounds
	self._velocity = self:_MeasureReleaseVelocity()
	local velocity = Vector2.zero
	if os.clock() - self._lastMoveTime <= SlideStillTime then
		-- pointer space -> element space, and the throw's speed multiplier (see SetSlideDistanceMultiplier)
		velocity = self._velocity * (sensibility * self._slideDistanceMultiplier)
	end
	-- also where X is thrown to: the side its center is heading for (a flick throws it across)

	const x, y = self._topLeftX, self._topLeftY
	const minX, maxX = self._minInputX, self._maxInputX
	const slideGoalX = x + velocity.X * slideTime

	-- X with isSlideClampedToBounds goes to a side, like AOSP's PhysicsAnimator.flingThenSpring with
	-- flingMustReachMinOrMax: the side is the one where the element would slide to (its projected position vs the
	-- middle of the bounds). Held still (or too slowly), that's where its center is (0.49 vs 0.5 of the bounds)
	local side = 0
	local isXSpringing = false
	if isClamped then
		const middle = (minX + maxX) / 2
		side = if slideGoalX < middle then -1 else 1
		-- the direction it's thrown in; held still: towards the side its center is on (AOSP pushes it with 0.001)
		const direction = if velocity.X < 0 then -1 elseif velocity.X > 0 then 1 elseif x < middle then -1 else 1
		if side ~= direction then
			-- thrown towards the other side, but not far enough to cross the middle: a spring brings it back,
			-- starting with the velocity it has, so it carries on a bit before it turns
			isXSpringing = true
		elseif (side < 0 and slideGoalX < minX) or (side > 0 and slideGoalX > maxX) then
			-- thrown hard enough to slide past that side: X keeps sliding, so it hits the edge at speed and
			-- (isBounceOutOfBoundsEnabled) bounces off it, like Y
			side = 0
		end
		-- otherwise it eases to that side: the fling's speed is raised just enough to reach the edge, which is a
		-- first order ease with the slide's time constant
	end

	const slide : Slide = {
		x = {
			position = x,
			velocity = velocity.X,
			goal = slideGoalX,
			timeConstant = slideTime,
			side = side,
			isSpringing = isXSpringing,
			springTarget = if side < 0 then minX else maxX,
			isClamped = isClamped,
			isDone = false,
		},
		y = {
			position = y,
			velocity = velocity.Y,
			goal = y + velocity.Y * slideTime,
			timeConstant = slideTime,
			side = 0,
			isSpringing = false,
			springTarget = 0,
			isClamped = isClamped,
			isDone = false,
		},
	}
	self._slide = slide

	-- OnDragReleased reports the estimated goal (where it stops without bouncing); the spring holds the element meanwhile
	-- side = slide.x.side; slideGoalX = slide.x.goal;
	const goalX = if side < 0 then minX elseif side > 0 then maxX else math.clamp(slideGoalX, minX, maxX)
	const goalY = math.clamp(slide.y.goal, self._minInputY, self._maxInputY)
	const spring = self._position
	spring:Reset(self:_ToPointer(x, y))
	spring.Target = self:_ToPointer(goalX, goalY)
end

-- Moves the running slide by deltaTime; returns true once both axes are done (the element is placed for good)
function DragElement._StepSlide(self : DragElement, deltaTime : number) : boolean
	const slide = self._slide
	if not slide then
		return true
	end
	const slideX, slideY = slide.x, slide.y

	const isBounceEnabled = self._isBounceOutOfBoundsEnabled
	const bounceSpeed = self._slideBounceSpeed
	stepSlideAxis(slideX, deltaTime, self._minInputX, self._maxInputX, isBounceEnabled, bounceSpeed)
	stepSlideAxis(slideY, deltaTime, self._minInputY, self._maxInputY, isBounceEnabled, bounceSpeed)

	-- Reset: the spring stands still where the element is, so it's at rest once the slide ends
	self._position:Reset(self:_ToPointer(slide.x.position, slide.y.position))

	if slideX.isDone and slideY.isDone then
		self._slide = nil
		return true
	end
	return false
end

-- Brings the element back in (see SetIsDragOutOfBoundsEnabled), without letting it out any further:
-- the bounds are widened to where the element was let go and shrink as it comes back (see Reposition)
function DragElement._StartLooseClamp(self : DragElement)
	self._isLooseClampActive = true
	self._looseMinX = math.min(self._minInputX, self._topLeftX)
	self._looseMaxX = math.max(self._maxInputX, self._topLeftX)
	self._looseMinY = math.min(self._minInputY, self._topLeftY)
	self._looseMaxY = math.max(self._maxInputY, self._topLeftY)
end

function DragElement.InitDrag(
	self : DragElement,
	triggerHandle : DragHandle
)

    if self:IsDestroyed() then
        return
    end

	if self["_isActive"] then return end
	LastDragElement:Stop()
	self:_EndSlide() -- caught mid-slide
	self._isLooseClampActive = false
	self._startTime = time()
	self._lastTriggerHandle = triggerHandle
	self._isActive = true
	self._contactConfirmed = nil -- clear "_contactConfirmed" so it can be confirmed again



	self:_OnDragInit()

	-- the pointer velocity starts from where (and when) the pointer was pressed
	const now = os.clock()
	self._velocity = Vector2.zero
	table.clear(self._moveTimes)
	table.clear(self._movePositions)
	self._moveIndex = 1
	self._moveTimes[1] = if PressPosition then PressClock else now
	self._movePositions[1] = self._position.Target
	self._lastMoveTime = now



    -- assign before OnDragContact, so that even if
    -- OnDragContact does :Destroy, the LastDragElement
    -- the LastDragElement doesn't become a Destroyed
    -- DragElement (self in this case)
	LastDragElement = self



	self.OnDragContact:Fire(self._lastTriggerHandle)
end
function DragElement.Stop(self : DragElement)
	--warn(`Trying to stop DragElement with self["_isActive"] = {self["_isActive"]}`)
	if self["_isActive"] ~= true then return end -- prevent double stop (prevents OnDragReleased from firing twice)
	--warn(`STOPPING DragElement with self["_isActive"] = {self["_isActive"]}`)

	-- places the element where the drag left it, which is where a slide or the way back in starts from (_topLeftX/Y)
	if not self._blocked then
		self:Reposition()
	end

	self._isActive = false
	-- only if it was actually dragged (not just pressed)
	if self._contactConfirmed then
		if self._isSlidingModeEnabled then
			self:_Slide()
		elseif self._isBounceOutOfBoundsEnabled or self._isDragOutOfBoundsEnabled then
			-- the element isn't (fully) clamped on its way, so the goal itself must be within the bounds
			const low, high = self:_GetPointerBounds()
			if low and high then
				const spring = self._position
				spring.Target = spring.Target:Max(low):Min(high)
			end
			if not self._isBounceOutOfBoundsEnabled then
				self:_StartLooseClamp()
			end
		end
	end
	self:_KeepAlive()

	self.OnDragReleased:Fire(self._position.Target, self._contactConfirmed, self._lastTriggerHandle)
end

function DragElement.AddHandle(
	self : DragElement,
	dragHandle : ( DragHandle | {DragHandle} )?
)
    const connections = self._connections
    -- equivalent of self:IsDestroyed(), we just want it cached (as upvalue)
    if connections == nil then
        return
    end

	if type(dragHandle) == "table" then
		for _, handle in pairs(dragHandle) do
			if typeof(handle) ~= "Instance" then
				continue
			end

			if handle:IsA("GuiButton") then
				const function init()
					self:InitDrag(handle)
				end
				-- MouseButton1Down fires for touches too; TouchTap is not used, it never fired on a phone in testing
				table.insert(
                    connections,
                    handle.MouseButton1Down:Connect(init) -- For Desktop & Mobiles
                )
			end
		end
	elseif typeof(dragHandle) == "Instance" then
		assert(dragHandle:IsA("GuiButton"), "dragHandle MUST be a TextButton or an Imagebutton (or a GuiButton) Instance")

		const function init()
			self:InitDrag(dragHandle)
		end
		-- MouseButton1Down fires for touches too (see above why TouchTap is not used)
		table.insert(
            connections,
            dragHandle.MouseButton1Down:Connect(init) -- For Desktop & Mobiles
        )
	end
end

function DragElement.Destroy(self : DragElement)
	const connections = self._connections
	if not connections then return end -- already destroyed

	self._connections = nil -- IsDestroyed() is true from here on
	self._blocked = true    -- no more Reposition()
	self._isActive = false  -- an active drag is cancelled silently
	if LastDragElement == self then
		LastDragElement = NoDragElement
	end


	if self["_springConnection"] then
		self._springConnection:Disconnect()
		self._springConnection = nil
	end
	for _, connection in self._screenConnections do
		connection:Disconnect()
	end
	table.clear(self._screenConnections)

	for _, connection in connections do
		connection:Disconnect()
	end

	self.OnDragContact:DisconnectAll()
	self.OnDragStarted:DisconnectAll()
	self.OnDragReleased:DisconnectAll()
	self.OnDragCompleted:DisconnectAll()
	self.OnPositionChanged:DisconnectAll()
end

function DragElement.IsDestroyed(self : DragElement) : boolean
	return self._connections == nil
end

-- (Viewport resizes are handled per element by _AdjustScreenGui, through its ScreenGui's AbsoluteSize)



table.freeze(DragElement)

-- paddingOptions matches the css syntax: {paddingX, paddingY} or {top, right, bottom, left}
-- each padding value can be either a Number or a UDim
return function(
	dragElement : GuiObject,
	dragHandle : ( DragHandle | {DragHandle} )?,
	damping : number?,
	speed : number?,
	paddingOptions : PaddingOptions,
	sensibilityMultiplier : number?,
	dragStartDelay : number?,
	isBounceOutOfBoundsEnabled : boolean?,
	isDragOutOfBoundsEnabled : boolean?,
	isSlidingModeEnabled : boolean?,
	isSlideClampedToBounds : boolean?,
	slideTime : number?,
	slideDistanceMultiplier : number?,
	bounds : Bounds?
) : DragElement

	assert(dragElement:IsA("GuiObject"), "dragElement MUST be any GuiObject Instance (e.g.: Frame, ImageLabel, ScrollingFrame, TextLabel, etc.)")

	const self = setmetatable({}, DragElement) :: DragElement

    const connections: {RBXScriptConnection} = {}
    self._connections = connections :: {RBXScriptConnection}? -- nil after Destroyed

	self:AddHandle(dragHandle)


	self._rawPadding = normalizePadding(paddingOptions)
	self._dragElement = dragElement
	self._absoluteSize = dragElement.AbsoluteSize
	self._damping = sgn(damping, DefaultDamping)
	self._speed = sgn(speed, DefaultSpeed)
	self._position = Spring.new(dragElement.AbsolutePosition, self._damping, self._speed) :: Spring.Spring<Vector2>
	self._isActive = false
	self._sensibility = sgn(sensibilityMultiplier, DefaultSensibility)
	self._delay = sgn(dragStartDelay, DefaultDragStartDelay)
	self._isBounceOutOfBoundsEnabled = isBounceOutOfBoundsEnabled == true -- see :SetIsBounceOutOfBoundsEnabled
	self._isDragOutOfBoundsEnabled = isDragOutOfBoundsEnabled == true -- see :SetIsDragOutOfBoundsEnabled
	self._isSlidingModeEnabled = isSlidingModeEnabled == true -- see :SetIsSlidingModeEnabled
	self._isSlideClampedToBounds = isSlideClampedToBounds ~= false -- see :SetIsSlideClampedToBounds
	self._slideTime = if type(slideTime) == "number" and slideTime > 0 then slideTime else nil :: number? -- nil = the mode's default, see :SetSlideTime
	self._slideDistanceMultiplier = sgn(slideDistanceMultiplier, DefaultSlideDistanceMultiplier) -- see :SetSlideDistanceMultiplier
	self._slideBounceSpeed = DefaultSlideBounceSpeed -- see :SetSlideBounceSpeed
	self._slide = nil :: Slide? -- set while a slide runs, see _Slide
	self._isLooseClampActive = false -- see _StartLooseClamp
	self._looseMinX = 0
	self._looseMaxX = 0
	self._looseMinY = 0
	self._looseMaxY = 0
	self._velocity = Vector2.zero -- the pointer's release velocity, only measured in the Sliding mode (see _MeasureReleaseVelocity)
	self._moveTimes = {} :: {number} -- the latest pointer moves (ring buffer, see UIS.InputChanged)
	self._movePositions = {} :: {Vector2}
	self._moveIndex = 0
	self._lastMoveTime = os.clock()
	self._startTime = time()
	self._contactConfirmed = nil :: boolean?
	self._lastTriggerHandle = nil :: DragHandle?

	--- events (GoodSignal)
	--:Connect(function(triggerHandle) --[[your code]]-- end)
	self.OnDragContact = Signal.new() :: Signal.Signal<DragHandle?> -- first contact with the dragElement made;
	self.OnDragStarted = Signal.new() :: Signal.Signal<DragHandle?> -- fires after OnDragContact and dragStartDelay if not OnDragReleased;
	--:Connect(function(finalGoal, IsDragStartFiredBeforeReleased, triggerHandle) --[[your code]]-- end)
	self.OnDragReleased = Signal.new() :: Signal.Signal<Vector2, boolean?, DragHandle?> -- fires after dragElement gets released or another dragElement is starting, continues moving towards the final goal;
	self.OnDragCompleted = Signal.new() :: Signal.Signal<Vector2, boolean?, DragHandle?> -- fires after the final goal was reached;
	--:Connect(function(offsetX : number, offsetY : number) --[[your code]]-- end)
	self.OnPositionChanged = Signal.new() :: Signal.Signal<number, number> -- fires on Reposition / UIS.InputChanged while used;

	--- Dynamic
	--self._init = init -- init (self:InitDrag()) shortcut for runtime added drag handles

	--- types compliance
	self._blocked = nil :: boolean?
	self._screenGui = nil :: ScreenGui?
	self._bounds = nil :: (GuiObject | ScreenGui | true)? -- nil = the ScreenGui, see :SetBounds
	self._screenConnections = {} :: {RBXScriptConnection}
	self._anchorX = dragElement.AnchorPoint.X
	self._anchorY = dragElement.AnchorPoint.Y
	self._minInputX = 0
	self._maxInputX = 0
	self._minInputY = 0
	self._maxInputY = 0
	self._parentOrigin = nil :: Vector2? -- where the parent was the last time the element was placed, see _FollowParent
	self._topLeftX = 0 -- the element's last clamped top-left corner (absolute), see Reposition
	self._topLeftY = 0
    -- self._startMousePos = nil :: Vector2?
	-- self._startObjectPos = nil :: Vector2?
	self._springConnection = nil :: RBXScriptConnection?

    --self._startMousePos = Vector2.zero :: Vector2
	--self._startObjectPos = Vector2.zero :: Vector2

    -- NOTE: _startMousePos and _startObjectPos are intentionally NOT initialized here.
	-- They stay nil until the first drag/SetPosition, and :Reposition() relies on that
	-- to skip repositioning before the element was ever dragged.


	-- if you ever remove `SetBounds` here, bring back `_AdjustScreenGui`, cuz
	-- in V3.1.0 -> V3.2.0 `_AdjustScreenGui` was replaced with `SetBounds`
	self:SetBounds(bounds) -- also finds the ScreenGui (_AdjustScreenGui)
	table.insert(
        connections,
        -- AncestryChanged (not only Parent): moving an ancestor into another ScreenGui counts too
        dragElement.AncestryChanged:Connect(function()
            self:_AdjustScreenGui()
            -- bounds = true: a new Parent is new bounds, so it's moved into them right away
            -- (AbsolutePosition is already up to date here, the signal fires deferred)
            if self._bounds == true then
                self:_Refit()
            end
        end)
    )

    table.insert(
        connections,
        -- it's only :Once, but if :Destroy is used manually on DragElement, this must be in connections.
        dragElement.Destroying:Once(function()
            self:Destroy()
        end)
    )

	self:_UpdateAnchorPoint()
	table.insert(
        connections,
        dragElement:GetPropertyChangedSignal("AnchorPoint"):Connect(function()
            self:_UpdateAnchorPoint()
        end)
    )
	-- the element itself resized (e.g. a panel that expands): its bounds depend on its size, re-fit it into them
	table.insert(
        connections,
        dragElement:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            self:_Refit()
        end)
    )

	return self
end