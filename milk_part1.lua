-- milk // universal aimbot + 50 utilities
-- rightshift: toggle ui | needs drawing api for esp/fov circle (chams, aim, move work without)

local env = (getgenv and getgenv()) or _G
if env.MilkUnload then pcall(env.MilkUnload) end

local function svc(n)
	local s = game:GetService(n)
	return cloneref and cloneref(s) or s
end

local Players = svc("Players")
local RunService = svc("RunService")
local UIS = svc("UserInputService")
local Workspace = svc("Workspace")
local Lighting = svc("Lighting")
local TeleportService = svc("TeleportService")
local VirtualUser = svc("VirtualUser")
local CoreGui = svc("CoreGui")
local HttpService = svc("HttpService")

local LP = Players.LocalPlayer
local Cam = Workspace.CurrentCamera
local mouse = LP:GetMouse()

----------------------------------------------------------------- config
local cfg = {
	-- aim
	aim = false, hold = true, part = "Head", priority = "Cursor",
	fov = 120, smooth = 0.25, predict = 0, maxDist = 1500,
	-- filters / extras
	team = true, wall = true, alive = true, sticky = false,
	showFov = true, snapline = true, humanize = false,
	silent = false, trigger = false, trigDelay = 0.05,
	-- esp
	esp = false, box = true, name = true, dist = true, health = true,
	tracer = false, tracerOrigin = "Bottom", chams = false, skel = false,
	headdot = false, teamColor = true, showTeam = false, rainbow = false,
	espDist = 2000, textSize = 13,
	-- movement
	speed = false, speedVal = 32, jump = false, jumpVal = 60,
	fly = false, flySpeed = 60, noclip = false, infJump = false,
	bhop = false, clickTp = false, spin = false,
	-- misc
	hitbox = false, hitSize = 8, fullbright = false,
	fovChange = false, fovVal = 90, crosshair = false, antiAfk = true,
}

----------------------------------------------------------------- state
local conns, drawn, esp, chams = {}, {}, {}, {}
local unloaded = false
local curTarget, lockedP, trigBusy
local orig, hb, lightOrig, camOrig, flyOn = {}, {}, nil, nil, false

local function track(c) conns[#conns + 1] = c return c end

local hasDraw = (Drawing and Drawing.new) and true or false
if not hasDraw then warn("[milk] no drawing api. esp/fov circle disabled.") end

local function D(t)
	if not hasDraw then
		return setmetatable({ Remove = function() end }, { __newindex = function() end })
	end
	local o = Drawing.new(t)
	drawn[#drawn + 1] = o
	return o
end

local holder = Instance.new("Folder")
holder.Name = "MilkHolder"
pcall(function() holder.Parent = (gethui and gethui()) or CoreGui end)
if not holder.Parent then holder.Parent = LP:WaitForChild("PlayerGui") end

----------------------------------------------------------------- helpers
local function isMate(p)
	return p.Team ~= nil and p.Team == LP.Team
end

local function isEnemy(p)
	if p == LP then return false end
	if cfg.team and isMate(p) then return false end
	return true
end

local function partOf(ch)
	if cfg.part == "Torso" then
		return ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
	elseif cfg.part == "Root" then
		return ch:FindFirstChild("HumanoidRootPart")
	end
	return ch:FindFirstChild("Head")
end

local function visible(part, ch)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { LP.Character, ch }
	local o = Cam.CFrame.Position
	return Workspace:Raycast(o, part.Position - o, rp) == nil
end

local function valid(p)
	local ch = p.Character
	if not ch then return end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if cfg.alive and hum.Health <= 0 then return end
	local part = partOf(ch)
	if not part then return end
	return ch, part
end

local function scan()
	local mp = UIS:GetMouseLocation()
	local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	local best, bestP, bestScore
	for _, p in ipairs(Players:GetPlayers()) do
		if isEnemy(p) then
			local ch, part = valid(p)
			if ch then
				local origin = myRoot and myRoot.Position or Cam.CFrame.Position
				local wd = (part.Position - origin).Magnitude
				if wd <= cfg.maxDist then
					local sp, on = Cam:WorldToViewportPoint(part.Position)
					if on then
						local d = (Vector2.new(sp.X, sp.Y) - mp).Magnitude
						if d <= cfg.fov and (not cfg.wall or visible(part, ch)) then
							local score = (cfg.priority == "Distance") and wd or d
							if not bestScore or score < bestScore then
								bestScore, best, bestP = score, part, p
							end
						end
					end
				end
			end
		end
	end
	return best, bestP
end

local function acquire()
	if cfg.sticky and lockedP then
		local ch, part = valid(lockedP)
		if ch and isEnemy(lockedP) then return part end
		lockedP = nil
	end
	local part, p = scan()
	lockedP = p
	return part
end

----------------------------------------------------------------- silent aim
if hookmetamethod and newcclosure and checkcaller then
	local old
	old = hookmetamethod(game, "__index", newcclosure(function(self, k)
		if cfg.silent and not unloaded and curTarget and not checkcaller() and self == mouse then
			if k == "Hit" then
				return CFrame.new(curTarget.Position)
			elseif k == "Target" then
				return curTarget
			end
		end
		return old(self, k)
	end))
end

----------------------------------------------------------------- drawings
local fovC = D("Circle")
fovC.NumSides = 64; fovC.Thickness = 1; fovC.Filled = false
fovC.Color = Color3.fromRGB(255, 255, 255)

local snap = D("Line")
snap.Thickness = 1; snap.Color = Color3.fromRGB(255, 60, 60)

local chH, chV = D("Line"), D("Line")
chH.Thickness = 1; chV.Thickness = 1
chH.Color = Color3.fromRGB(0, 255, 120); chV.Color = chH.Color

local R15 = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local R6 = {
	{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
	{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

local function mkESP(p)
	if esp[p] then return end
	local o = {}
	o.box = D("Square"); o.box.Thickness = 1; o.box.Filled = false
	o.name = D("Text"); o.name.Center = true; o.name.Outline = true
	o.hbg = D("Line"); o.hbg.Thickness = 3; o.hbg.Color = Color3.new(0, 0, 0)
	o.hfg = D("Line"); o.hfg.Thickness = 1
	o.tr = D("Line"); o.tr.Thickness = 1
	o.head = D("Circle"); o.head.NumSides = 16; o.head.Filled = false; o.head.Thickness = 1
	o.sk = {}
	for i = 1, 14 do
		local l = D("Line"); l.Thickness = 1; o.sk[i] = l
	end
	esp[p] = o
end

local function hideESP(o)
	for k, v in pairs(o) do
		if k == "sk" then
			for _, l in ipairs(v) do l.Visible = false end
		else
			v.Visible = false
		end
	end
end

local function killESP(p)
	local o = esp[p]
	if o then
		hideESP(o)
		for k, v in pairs(o) do
			if k == "sk" then
				for _, l in ipairs(v) do pcall(function() l:Remove() end) end
			else
				pcall(function() v:Remove() end)
			end
		end
		esp[p] = nil
	end
	if chams[p] then chams[p]:Destroy() chams[p] = nil end
end

local function espColor(p, rb)
	if cfg.rainbow then return rb end
	if cfg.teamColor and p.Team then return p.TeamColor.Color end
	return Color3.fromRGB(255, 70, 70)
end

local function updESP()
	local rb = Color3.fromHSV((tick() % 5) / 5, 1, 1)
	local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	local vs = Cam.ViewportSize
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then
			mkESP(p)
			local o = esp[p]
			local ch = p.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			local head = ch and ch:FindFirstChild("Head")
			local show = cfg.esp and hum and root and head and hum.Health > 0
				and (cfg.showTeam or not isMate(p))
			local dist = 0
			if show then
				dist = (root.Position - (myRoot and myRoot.Position or Cam.CFrame.Position)).Magnitude
				if dist > cfg.espDist then show = false end
			end
			local col = espColor(p, rb)

			-- chams
			if show and cfg.chams then
				local h = chams[p]
				if not h then
					h = Instance.new("Highlight")
					h.FillTransparency = 0.5
					h.OutlineTransparency = 0
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = holder
					chams[p] = h
				end
				h.Adornee = ch
				h.FillColor = col
				h.OutlineColor = col
			elseif chams[p] then
				chams[p]:Destroy()
				chams[p] = nil
			end

			-- drawings
			if show then
				local rp, on = Cam:WorldToViewportPoint(root.Position)
				if on then
					local top = Cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.8, 0))
					local bot = Cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
					local h = math.abs(bot.Y - top.Y)
					local w = h / 2
					local cx = rp.X

					o.box.Visible = cfg.box
					o.box.Size = Vector2.new(w, h)
					o.box.Position = Vector2.new(cx - w / 2, top.Y)
					o.box.Color = col

					local txt = (cfg.name and p.DisplayName or "") ..
						(cfg.dist and ((cfg.name and " " or "") .. "[" .. math.floor(dist) .. "m]") or "")
					o.name.Visible = cfg.name or cfg.dist
					o.name.Text = txt
					o.name.Size = cfg.textSize
					o.name.Position = Vector2.new(cx, top.Y - cfg.textSize - 3)
					o.name.Color = col

					local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
					local bx = cx - w / 2 - 5
					o.hbg.Visible = cfg.health
					o.hbg.From = Vector2.new(bx, top.Y + h)
					o.hbg.To = Vector2.new(bx, top.Y)
					o.hfg.Visible = cfg.health
					o.hfg.From = Vector2.new(bx, top.Y + h)
					o.hfg.To = Vector2.new(bx, top.Y + h - h * ratio)
					o.hfg.Color = Color3.fromHSV(ratio * 0.33, 1, 1)

					o.tr.Visible = cfg.tracer
					local origin
					if cfg.tracerOrigin == "Center" then
						origin = vs / 2
					elseif cfg.tracerOrigin == "Mouse" then
						origin = UIS:GetMouseLocation()
					else
						origin = Vector2.new(vs.X / 2, vs.Y)
					end
					o.tr.From = origin
					o.tr.To = Vector2.new(cx, top.Y + h)
					o.tr.Color = col

					if cfg.headdot then
						local hp = Cam:WorldToViewportPoint(head.Position)
						o.head.Visible = true
						o.head.Position = Vector2.new(hp.X, hp.Y)
						o.head.Radius = math.max(h / 12, 2)
						o.head.Color = col
					else
						o.head.Visible = false
					end

					if cfg.skel then
						local pairsList = ch:FindFirstChild("UpperTorso") and R15 or R6
						for i = 1, 14 do
							local line = o.sk[i]
							local pr = pairsList[i]
							local a = pr and ch:FindFirstChild(pr[1])
							local b = pr and ch:FindFirstChild(pr[2])
							if a and b then
								local pa, ona = Cam:WorldToViewportPoint(a.Position)
								local pb, onb = Cam:WorldToViewportPoint(b.Position)
								line.Visible = ona and onb
								line.From = Vector2.new(pa.X, pa.Y)
								line.To = Vector2.new(pb.X, pb.Y)
								line.Color = col
							else
								line.Visible = false
							end
						end
					else
						for _, l in ipairs(o.sk) do l.Visible = false end
					end
				else
					hideESP(o)
				end
			else
				hideESP(o)
			end
		end
	end
end

track(Players.PlayerRemoving:Connect(killESP))

----------------------------------------------------------------- render loop
track(RunService.RenderStepped:Connect(function()
	Cam = Workspace.CurrentCamera
	if not Cam then return end
	local mp = UIS:GetMouseLocation()
	local vs = Cam.ViewportSize

	-- target
	local holding = (not cfg.hold) or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	if not holding then lockedP = nil end
	if cfg.aim or cfg.silent or cfg.trigger then
		curTarget = acquire()
	else
		curTarget = nil
		lockedP = nil
	end

	-- fov circle
	fovC.Position = mp
	fovC.Radius = cfg.fov
	fovC.Visible = cfg.aim and cfg.showFov

	-- aim
	if cfg.aim and curTarget and holding then
		local pos = curTarget.Position + curTarget.AssemblyLinearVelocity * cfg.predict
		if cfg.humanize then
			pos += Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10)) / 50
		end
		Cam.CFrame = Cam.CFrame:Lerp(CFrame.lookAt(Cam.CFrame.Position, pos), math.clamp(cfg.smooth, 0.01, 1))
	end

	-- snapline
	if cfg.aim and cfg.snapline and curTarget then
		local sp, on = Cam:WorldToViewportPoint(curTarget.Position)
		snap.Visible = on
		snap.From = mp
		snap.To = Vector2.new(sp.X, sp.Y)
	else
		snap.Visible = false
	end

	-- triggerbot
	if cfg.trigger and not trigBusy then
		local t = mouse.Target
		local m = t and t:FindFirstAncestorOfClass("Model")
		local pl = m and Players:GetPlayerFromCharacter(m)
		local hum = m and m:FindFirstChildOfClass("Humanoid")
		if pl and isEnemy(pl) and hum and hum.Health > 0 then
			trigBusy = true
			task.delay(cfg.trigDelay, function()
				if mouse1click then pcall(mouse1click) end
				trigBusy = false
			end)
		end
	end

	-- crosshair
	chH.Visible = cfg.crosshair; chV.Visible = cfg.crosshair
	chH.From = Vector2.new(vs.X / 2 - 8, vs.Y / 2); chH.To = Vector2.new(vs.X / 2 + 8, vs.Y / 2)
	chV.From = Vector2.new(vs.X / 2, vs.Y / 2 - 8); chV.To = Vector2.new(vs.X / 2, vs.Y / 2 + 8)

	-- camera fov
	if cfg.fovChange then
		camOrig = camOrig or Cam.FieldOfView
		Cam.FieldOfView = cfg.fovVal
	elseif camOrig then
		Cam.FieldOfView = camOrig
		camOrig = nil
	end

	updESP()
end))

