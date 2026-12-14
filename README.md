#milk_universal_aimbot.lua
milk_universal_aimbot.lua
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

----------------------------------------------------------------- heartbeat: movement / misc
track(RunService.Heartbeat:Connect(function()
	-- fullbright
	if cfg.fullbright then
		if not lightOrig then
			lightOrig = {
				Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
				FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows,
				Ambient = Lighting.Ambient,
			}
		end
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 1e6
		Lighting.GlobalShadows = false
		Lighting.Ambient = Color3.new(1, 1, 1)
	elseif lightOrig then
		for k, v in pairs(lightOrig) do Lighting[k] = v end
		lightOrig = nil
	end

	-- hitboxes
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character then
			local r = p.Character:FindFirstChild("HumanoidRootPart")
			if r then
				if cfg.hitbox and isEnemy(p) then
					hb[r] = hb[r] or r.Size
					r.Size = Vector3.one * cfg.hitSize
					r.Transparency = 0.7
					r.CanCollide = false
				elseif hb[r] then
					r.Size = hb[r]
					r.Transparency = 1
					hb[r] = nil
				end
			end
		end
	end

	local ch = LP.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not (hum and root) then return end

	-- speed
	if cfg.speed then
		orig.ws = orig.ws or hum.WalkSpeed
		hum.WalkSpeed = cfg.speedVal
	elseif orig.ws then
		hum.WalkSpeed = orig.ws
		orig.ws = nil
	end

	-- jump
	if cfg.jump then
		orig.jp = orig.jp or hum.JumpPower
		hum.UseJumpPower = true
		hum.JumpPower = cfg.jumpVal
	elseif orig.jp then
		hum.JumpPower = orig.jp
		orig.jp = nil
	end

	-- fly
	if cfg.fly then
		flyOn = true
		hum.PlatformStand = true
		local d = Vector3.zero
		local cf = Cam.CFrame
		if UIS:IsKeyDown(Enum.KeyCode.W) then d += cf.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) then d -= cf.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.D) then d += cf.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) then d -= cf.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then d += Vector3.yAxis end
		if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then d -= Vector3.yAxis end
		root.AssemblyLinearVelocity = d.Magnitude > 0 and d.Unit * cfg.flySpeed or Vector3.zero
	elseif flyOn then
		flyOn = false
		hum.PlatformStand = false
	end

	-- bhop
	if cfg.bhop and UIS:IsKeyDown(Enum.KeyCode.Space) and hum.FloorMaterial ~= Enum.Material.Air then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end

	-- spin
	if cfg.spin then
		root.CFrame *= CFrame.Angles(0, math.rad(25), 0)
	end
end))

track(RunService.Stepped:Connect(function()
	if cfg.noclip and LP.Character then
		for _, v in ipairs(LP.Character:GetDescendants()) do
			if v:IsA("BasePart") then v.CanCollide = false end
		end
	end
end))

track(UIS.JumpRequest:Connect(function()
	if cfg.infJump and LP.Character then
		local h = LP.Character:FindFirstChildOfClass("Humanoid")
		if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end))

track(LP.Idled:Connect(function()
	if cfg.antiAfk then
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end
end))

----------------------------------------------------------------- actions
local function rejoin()
	pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
end

local function hop()
	local ok, res = pcall(function()
		return request({
			Url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100",
			Method = "GET",
		})
	end)
	if ok and res and res.Body then
		local okd, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
		if okd and data and data.data then
			for _, s in ipairs(data.data) do
				if s.id ~= game.JobId and s.playing < s.maxPlayers then
					pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, LP) end)
					return
				end
			end
		end
	end
end

----------------------------------------------------------------- ui
local C = {
	bg = Color3.fromRGB(22, 22, 26), panel = Color3.fromRGB(34, 34, 40),
	on = Color3.fromRGB(235, 235, 240), off = Color3.fromRGB(62, 62, 72),
	text = Color3.fromRGB(230, 230, 235), dim = Color3.fromRGB(150, 150, 160),
}

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end
local function corner(i, r) new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, i) end

local gui = new("ScreenGui", { Name = "MilkUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
if not gui.Parent then gui.Parent = LP:WaitForChild("PlayerGui") end

local main = new("Frame", {
	Size = UDim2.fromOffset(440, 360), Position = UDim2.new(0.5, -220, 0.5, -180),
	BackgroundColor3 = C.bg, BorderSizePixel = 0,
}, gui)
corner(main, 10)

local title = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1,
	Text = "  milk // universal", TextColor3 = C.text, Font = Enum.Font.GothamBold,
	TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
}, main)

-- drag
do
	local dragging, startPos, startInput
	track(title.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startPos, startInput = true, main.Position, i.Position
		end
	end))
	track(UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

local tabBar = new("Frame", { Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 34), BackgroundTransparency = 1 }, main)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, tabBar)

local pages, tabBtns = {}, {}
local function selectTab(name)
	for n, pg in pairs(pages) do pg.Visible = (n == name) end
	for n, b in pairs(tabBtns) do
		b.BackgroundColor3 = (n == name) and C.on or C.panel
		b.TextColor3 = (n == name) and C.bg or C.text
	end
end

local function addTab(name)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(78, 28), BackgroundColor3 = C.panel, Text = name,
		TextColor3 = C.te
