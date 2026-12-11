-- The Pacer's body, built from parts on each client and animated procedurally every frame.
--   rig = PacerRig.build()               -- a Model in workspace (anchored parts, moved with BulkMoveTo)
--   planted = PacerRig.step(rig, dt, st) -- st: pos, look, head, speed, state, stage; returns "L"/"R" when a foot lands
-- What it looks like (from Elias Vane's description): a 7'9" humanoid of yellow, carpet-like stuff the same as
-- the walls; a lightbulb for a head, with the glowing filament for eyes; hands that end in long, thin pull-chain
-- strings that coil round you and lift you off the ground.
-- Forward kinematics: every part's CFrame comes from a joint chain each frame. Model space: x right, y up, the
-- front is -z. A positive x-angle swings a hanging limb forward; a negative one tips the torso forward.

local PacerRig = {}

local CARPET = Color3.fromRGB(196, 174, 98) -- the walls' colour
local CARPET_DARK = Color3.fromRGB(160, 138, 74)
local BRASS = Color3.fromRGB(176, 150, 92)
local CHAIN = Color3.fromRGB(186, 178, 150)
local FILAMENT = Color3.fromRGB(255, 176, 92)

local HIP_Y, THIGH, SHIN = 3.0, 1.6, 1.5
local TORSO, NECK, SOCKET, BULB = 2.2, 0.3, 0.45, 1.3
local SHOULDER_W, HIP_W = 0.78, 0.36
local UPPER, FORE = 1.45, 1.35
local CHAINS, LINKS, LINK = 2, 12, 0.3 -- per hand: strings, balls per string, spacing

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

local function newPart(model: Model, name: string, size: Vector3, color: Color3, mat: Enum.Material,
	shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

function PacerRig.build(): any
	local m = Instance.new("Model")
	m.Name = "ThePacer"
	local P: { [string]: BasePart } = {}
	local function add(name: string, size: Vector3, color: Color3?, mat: Enum.Material?, shape: Enum.PartType?)
		P[name] = newPart(m, name, size, color or CARPET, mat or Enum.Material.Fabric, shape)
		return P[name]
	end
	add("Pelvis", Vector3.new(1.05, 0.55, 0.55))
	add("Torso", Vector3.new(1.0, TORSO, 0.5))
	add("Chest", Vector3.new(1.25, 0.8, 0.6))
	add("Neck", Vector3.new(0.32, NECK + 0.2, 0.32), CARPET_DARK)
	add("Socket", Vector3.new(SOCKET, 0.62, 0.62), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	add("SocketRing", Vector3.new(0.12, 0.72, 0.72), Color3.fromRGB(120, 100, 64), Enum.Material.Metal, Enum.PartType.Cylinder)
	local glass = add("Bulb", Vector3.new(BULB, BULB * 1.08, BULB), Color3.fromRGB(255, 238, 205), Enum.Material.Glass,
		Enum.PartType.Ball)
	glass.Transparency = 0.45
	glass.CastShadow = false
	local glow = add("Glow", Vector3.new(BULB * 0.72, BULB * 0.72, BULB * 0.72), Color3.fromRGB(255, 196, 120),
		Enum.Material.Neon, Enum.PartType.Ball)
	glow.Transparency = 0.55
	glow.CastShadow = false
	-- the filament: two little glowing coils side by side, its eyes
	for e = 1, 2 do
		for k = 1, 3 do
			local f = add(`Fil{e}{k}`, Vector3.new(0.05, 0.22, 0.05), FILAMENT, Enum.Material.Neon)
			f.CastShadow = false
		end
		add(`Wire{e}`, Vector3.new(0.03, 0.5, 0.03), Color3.fromRGB(90, 80, 70), Enum.Material.Metal).CastShadow = false
	end
	for _, s in { "L", "R" } do
		add(s .. "Upper", Vector3.new(0.34, UPPER, 0.34))
		add(s .. "Fore", Vector3.new(0.28, FORE, 0.28))
		add(s .. "Hand", Vector3.new(0.3, 0.35, 0.22), CARPET_DARK)
		add(s .. "Thigh", Vector3.new(0.42, THIGH, 0.42))
		add(s .. "Shin", Vector3.new(0.34, SHIN, 0.34))
		add(s .. "Foot", Vector3.new(0.42, 0.25, 0.95), CARPET_DARK)
		for c = 1, CHAINS do
			for k = 1, LINKS do
				local b = add(`{s}C{c}_{k}`, Vector3.new(0.17, 0.17, 0.17), CHAIN, Enum.Material.Metal, Enum.PartType.Ball)
				b.CastShadow = false
			end
			add(`{s}Pull{c}`, Vector3.new(0.36, 0.17, 0.17), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 172, 96) -- warm, not the fluorescents' white: a sign it's near
	light.Range = 20
	light.Brightness = 2.2
	light.Shadows = true
	light.Parent = glow
	local list, cfs = {}, {}
	for _, p in P do
		table.insert(list, p)
	end
	m.PrimaryPart = P.Pelvis
	m.Parent = workspace
	-- chain simulation: points per string (index 0 is the hand)
	local chains = {}
	for _, s in { "L", "R" } do
		for c = 1, CHAINS do
			local pts, old = {}, {}
			for k = 0, LINKS do
				pts[k] = Vector3.new(0, 3 - k * LINK, 0)
				old[k] = pts[k]
			end
			table.insert(chains, { side = s, c = c, pts = pts, old = old })
		end
	end
	return {
		model = m, P = P, list = list, cfs = cfs, light = light, glass = glass, glow = glow, chains = chains,
		phase = 0, t = 0, lean = 0, crouch = 0, speed = 0, twist = 0, headPitch = 0, headRoll = 0, headYaw = 0,
		twitchAt = 0, twitchRoll = 0, twitchYaw = 0, twitchPitch = 0, glitch = 0, bright = 1, flick = 0,
		armPitch = 0, armOut = 0, reach = 0, coil = 0, coilTarget = nil :: Vector3?, slam = 0, owl = 0,
		lastFoot = 0, settled = false, pos = Vector3.zero, look = 0,
	}
end

local function smooth(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- st = { pos: Vector3 (ground), look, head, speed, state, stage, silent, kill: Vector3?, check: Vector3?, slam }
function PacerRig.step(rig: any, dt: number, st: any): string?
	rig.t += dt
	local t = rig.t
	local state = st.state or "wander"
	local speed = st.speed or 0
	rig.speed += (speed - rig.speed) * smooth(8, dt)
	local v = rig.speed
	local moving = math.clamp(v / 2.5, 0, 1)
	local chase = state == "chase" or state == "hunt"
	local stalk = state == "stalk" or state == "ambush" or state == "check"
	local stage = st.stage or 0
	local run = math.clamp((v - 12) / 30, 0, 1)

	-- posture targets
	local lean = if chase then -(0.25 + 0.55 * run) elseif stalk then -0.75 else -0.08
	local crouch = if stalk then 1.0 elseif chase then 0.25 * run else 0
	if state == "kill" then
		lean, crouch = 0.1, -0.2
	end
	rig.lean += (lean - rig.lean) * smooth(5, dt)
	rig.crouch += (crouch - rig.crouch) * smooth(4, dt)
	rig.slam = math.max(0, rig.slam - dt * 3)
	if st.slam then
		rig.slam = 1
	end

	-- the gait: long strides, longer the faster it goes; stalking is a slow, high-kneed creep
	local stride = if stalk then 3.4 else 4.6 + 7 * run
	local before = rig.phase
	rig.phase += 2 * math.pi * v / stride * dt
	local ph = rig.phase
	local sw = math.sin(ph)
	local legAmp = (if stalk then 0.55 else 0.5 + 0.55 * run) * moving
	local kneeAmp = (if stalk then 1.5 else 0.5 + 1.5 * run) * moving

	-- twitches: the head snaps to a new angle and slowly drifts back (not while it is locked on to you)
	if t >= rig.twitchAt then
		local calm = state == "wander" or state == "search" or state == "ambush" or state == "stalk"
		rig.twitchAt = t + (if calm then 0.8 + math.random() * 2.6 else 2 + math.random() * 3)
		if calm or math.random() < 0.3 then
			rig.twitchRoll = (math.random() * 2 - 1) * (if stalk then 0.75 else 0.5)
			rig.twitchYaw = (math.random() * 2 - 1) * 0.5
			rig.twitchPitch = (math.random() * 2 - 1) * 0.35
			if math.random() < 0.25 then
				rig.glitch = 0.18
			end
		end
	end
	rig.glitch = math.max(0, rig.glitch - dt)
	local decay = smooth(if chase then 3 else 0.9, dt)
	rig.twitchRoll -= rig.twitchRoll * decay
	rig.twitchYaw -= rig.twitchYaw * decay
	rig.twitchPitch -= rig.twitchPitch * decay
	-- standing still: the head turns further than a neck should (an owl's turn)
	local owl = if (state == "wander" or state == "ambush") and v < 0.5 then math.sin(t * 0.55) * 2.4 else 0
	rig.owl += (owl - rig.owl) * smooth(1.5, dt)
	local headYaw = math.clamp(st.head or 0, -1.2, 1.2) + rig.twitchYaw + rig.owl
	rig.headYaw += (headYaw - rig.headYaw) * smooth(if chase then 10 else 6, dt)
	-- a hard snap for the roll/pitch: no smoothing on the way out
	local headRoll = rig.twitchRoll + (if stalk then 0.42 else 0)
	local headPitch = rig.twitchPitch + (if stalk then 0.55 elseif chase then 0.35 + 0.5 * run else 0)
		+ (if state == "kill" then 0.6 else 0) - rig.lean * 0.8

	-- arms: hanging and swinging; swept back in a chase; reaching in a kill or a cabinet check
	local armSwing = -sw * (0.35 + 0.7 * run) * moving
	local armBase = if chase then -0.5 - 0.6 * run elseif stalk then 0.55 else 0.05
	local reach = if st.kill then 1 elseif st.check then 1 else 0
	rig.reach += (reach - rig.reach) * smooth(if reach > 0 then 12 else 4, dt)
	local reachPitch = 1.55 - rig.lean

	-- the bulb: bright and buzzing in a chase, dim and flickering while it stalks
	local bright = if state == "kill" then 3.5 elseif chase then 1.4 + 0.35 * stage elseif stalk then 0.25 else 0.9
	if math.random() < (if stalk then 0.12 else 0.02) then
		rig.flick = 0.06 + math.random() * 0.1
	end
	rig.flick = math.max(0, rig.flick - dt)
	local b = bright * (if rig.flick > 0 then 0.1 else 1)
	rig.bright += (b - rig.bright) * smooth(if rig.flick > 0 then 60 else 10, dt)

	-- ------------------------------------------------------------------------------------- the skeleton
	local jitter = if rig.glitch > 0 then Vector3.new((math.random() - 0.5) * 0.3, 0, (math.random() - 0.5) * 0.3)
		else Vector3.zero
	local root = CFrame.new(st.pos + jitter) * A(0, st.look or 0, 0)
	local bob = math.abs(math.cos(ph)) * (0.12 + 0.25 * run) * moving
	local hipY = HIP_Y - rig.crouch * 1.1 - bob + (if state == "kill" then 0.35 else 0)
	local pelvis = root * CFrame.new(0, hipY, 0) * A(rig.lean * 0.4 - rig.slam * 0.4, sw * 0.12 * moving, 0)
	local spine = pelvis * A(rig.lean * 0.6 - rig.slam * 0.5, -sw * 0.16 * moving, math.sin(t * 9) * 0.02 * rig.slam)
	local cfs = {}
	local P = rig.P
	cfs[P.Pelvis] = pelvis
	cfs[P.Torso] = spine * CFrame.new(0, TORSO / 2, 0)
	local top = spine * CFrame.new(0, TORSO, 0)
	cfs[P.Chest] = top * CFrame.new(0, -0.45, -0.02)
	local neck = top * A(headPitch * 0.4, rig.headYaw * 0.5, headRoll * 0.4)
	cfs[P.Neck] = neck * CFrame.new(0, NECK / 2, 0)
	local head = neck * CFrame.new(0, NECK, 0) * A(headPitch * 0.6, rig.headYaw * 0.5, headRoll * 0.6)
	cfs[P.Socket] = head * CFrame.new(0, SOCKET / 2, 0) * A(0, 0, math.pi / 2)
	cfs[P.SocketRing] = head * CFrame.new(0, 0.05, 0) * A(0, 0, math.pi / 2)
	local bulb = head * CFrame.new(0, SOCKET + BULB * 0.48, 0)
	cfs[P.Bulb] = bulb
	cfs[P.Glow] = bulb
	for e = 1, 2 do
		local ex = (e - 1.5) * 0.36
		for k = 1, 3 do
			-- a little zig-zag coil
			cfs[P[`Fil{e}{k}`]] = bulb * CFrame.new(ex + (k - 2) * 0.07, 0.05, -0.3) * A(0, 0, (if k % 2 == 0 then 0.7 else -0.7))
		end
		cfs[P[`Wire{e}`]] = bulb * CFrame.new(ex, -0.3, -0.25) * A(0.3, 0, 0)
	end

	local function limb(side: string, sign: number)
		-- leg
		local hipPitch = sign * sw * legAmp + (if stalk then 0.35 else 0.15 * run) + rig.crouch * 0.55
		local kneeBend = -(0.12 + kneeAmp * math.max(0, sign * math.cos(ph))) - rig.crouch * 0.95
		local hip = pelvis * CFrame.new(sign * HIP_W, -0.15, 0) * A(hipPitch - rig.lean * 0.4, 0, sign * 0.04)
		cfs[P[side .. "Thigh"]] = hip * CFrame.new(0, -THIGH / 2, 0)
		local knee = hip * CFrame.new(0, -THIGH, 0) * A(kneeBend, 0, 0)
		cfs[P[side .. "Shin"]] = knee * CFrame.new(0, -SHIN / 2, 0)
		local ankle = knee * CFrame.new(0, -SHIN, 0)
		local fp = ankle.Position
		cfs[P[side .. "Foot"]] = CFrame.new(fp.X, math.max(0.13, fp.Y - 0.05), fp.Z) * A(0, st.look or 0, 0)
			* CFrame.new(0, 0, -0.25)
		-- arm
		local swingA = sign * armSwing
		local pitch = armBase + swingA
		pitch += (reachPitch - pitch) * rig.reach
		local out = if stalk then 0.25 else 0.08 + 0.15 * run
		local shoulder = top * CFrame.new(sign * SHOULDER_W, -0.15, 0) * A(pitch, 0, sign * out)
		cfs[P[side .. "Upper"]] = shoulder * CFrame.new(0, -UPPER / 2, 0)
		local elbowBend = (if chase then 0.2 + 0.5 * run elseif stalk then 0.45 else 0.15) * (1 - rig.reach)
		local elbow = shoulder * CFrame.new(0, -UPPER, 0) * A(elbowBend, 0, 0)
		cfs[P[side .. "Fore"]] = elbow * CFrame.new(0, -FORE / 2, 0)
		local hand = elbow * CFrame.new(0, -FORE, 0)
		cfs[P[side .. "Hand"]] = hand * CFrame.new(0, -0.15, 0)
		return hand.Position
	end
	local hands = { L = limb("L", -1), R = limb("R", 1) }

	-- ------------------------------------------------------------------------------------- the strings
	local g = Vector3.new(0, -70, 0)
	local coilT = st.kill or st.check
	rig.coil += ((if coilT then 1 else 0) - rig.coil) * smooth(if coilT then 7 else 3, dt)
	local steps = if dt > 1 / 30 then 2 else 1
	local sdt = dt / steps
	for ci, ch in rig.chains do
		local pts, old = ch.pts, ch.old
		local anchor = hands[ch.side] + Vector3.new((ch.c - 1.5) * 0.12, -0.3, 0)
		if not rig.settled then
			for k = 0, LINKS do
				pts[k] = anchor + Vector3.new(0, -k * LINK, 0)
				old[k] = pts[k]
			end
		end
		local seg = LINK * (1 + rig.coil * 1.6)
		for _ = 1, steps do
			pts[0] = anchor
			for k = 1, LINKS do
				local p = pts[k]
				local vel = (p - old[k]) * 0.985
				old[k] = p
				local np = p + vel + g * sdt * sdt
				-- coiling: pulled to a spiral round the victim (or whipped to the cabinet handle)
				if coilT and rig.coil > 0.05 then
					local f = k / LINKS
					local target
					if st.kill then
						local ang = t * 7 + ci * 1.57 + f * 9
						local r = 1.15 - f * 0.25
						target = coilT + Vector3.new(math.cos(ang) * r, 0.9 - f * 2.4 + ci * 0.15, math.sin(ang) * r)
						target = anchor:Lerp(target, math.clamp(f * 1.6, 0, 1))
					else
						target = anchor:Lerp(coilT, f)
					end
					np = np:Lerp(target, rig.coil * 0.5)
				end
				if np.Y < 0.08 then
					np = Vector3.new(np.X, 0.08, np.Z)
				end
				pts[k] = np
			end
			for _ = 1, 4 do
				for k = 1, LINKS do
					local a, bb = pts[k - 1], pts[k]
					local d = bb - a
					local len = d.Magnitude
					if len > 1e-4 then
						local diff = (len - seg) / len
						if k == 1 then
							pts[k] = bb - d * diff
						else
							pts[k - 1] = a + d * diff * 0.5
							pts[k] = bb - d * diff * 0.5
						end
					end
				end
				pts[0] = anchor
			end
		end
		for k = 1, LINKS do
			cfs[P[`{ch.side}C{ch.c}_{k}`]] = CFrame.new(pts[k])
		end
		local tip, prev = pts[LINKS], pts[LINKS - 1]
		local dir = tip - prev
		cfs[P[`{ch.side}Pull{ch.c}`]] = CFrame.lookAt(tip, tip + (if dir.Magnitude > 1e-3 then dir else Vector3.yAxis))
			* A(0, math.pi / 2, 0) * CFrame.new(0.12, 0, 0)
	end
	rig.settled = true

	-- write it all out
	local list, out = rig.list, rig.cfs
	table.clear(out)
	for i, p in list do
		out[i] = cfs[p] or p.CFrame
	end
	workspace:BulkMoveTo(list, out, Enum.BulkMoveMode.FireCFrameChanged)

	rig.light.Brightness = 2.2 * rig.bright
	rig.light.Range = 14 + 8 * math.min(rig.bright, 2)
	rig.glow.Transparency = math.clamp(0.85 - 0.3 * rig.bright, 0.05, 0.95)
	for e = 1, 2 do
		for k = 1, 3 do
			rig.P[`Fil{e}{k}`].Transparency = math.clamp(0.9 - 0.7 * rig.bright, 0, 0.9)
		end
	end
	rig.pos = st.pos

	-- a foot lands twice a stride
	if moving > 0.3 and math.floor(ph / math.pi) ~= math.floor(before / math.pi) then
		return if math.floor(ph / math.pi) % 2 == 0 then "L" else "R"
	end
	return nil
end

function PacerRig.bulbPosition(rig: any): Vector3
	return rig.P.Bulb.Position
end

return PacerRig
