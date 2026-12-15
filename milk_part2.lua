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
		TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false,
	}, tabBar)
	corner(b)
	local pg = new("ScrollingFrame", {
		Size = UDim2.new(1, -16, 1, -72), Position = UDim2.fromOffset(8, 68),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false,
	}, main)
	new("UIListLayout", { Padding = UDim.new(0, 4) }, pg)
	pages[name], tabBtns[name] = pg, b
	track(b.MouseButton1Click:Connect(function() selectTab(name) end))
	return pg
end

local function label(parent, text, w)
	return new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(w or 1, -10, 1, 0), Position = UDim2.fromOffset(10, 0),
		Text = text, TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function toggle(pg, text, key)
	local b = new("TextButton", { Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = C.panel, Text = "", AutoButtonColor = false }, pg)
	corner(b)
	label(b, text, 0.8)
	local st = new("Frame", {
		Size = UDim2.fromOffset(32, 16), Position = UDim2.new(1, -42, 0.5, -8),
		BackgroundColor3 = cfg[key] and C.on or C.off,
	}, b)
	corner(st, 8)
	track(b.MouseButton1Click:Connect(function()
		cfg[key] = not cfg[key]
		st.BackgroundColor3 = cfg[key] and C.on or C.off
	end))
end

local function cycle(pg, text, key, opts)
	local b = new("TextButton", { Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = C.panel, Text = "", AutoButtonColor = false }, pg)
	corner(b)
	local l = label(b, text .. ": " .. tostring(cfg[key]))
	track(b.MouseButton1Click:Connect(function()
		local idx = table.find(opts, cfg[key]) or 0
		cfg[key] = opts[(idx % #opts) + 1]
		l.Text = text .. ": " .. tostring(cfg[key])
	end))
end

local function slider(pg, text, key, min, max, step)
	local f = new("Frame", { Size = UDim2.new(1, -6, 0, 40), BackgroundColor3 = C.panel }, pg)
	corner(f)
	local l = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(10, 2),
		Text = text .. ": " .. tostring(cfg[key]), TextColor3 = C.text, Font = Enum.Font.Gotham,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, f)
	local bar = new("Frame", { Size = UDim2.new(1, -20, 0, 6), Position = UDim2.fromOffset(10, 28), BackgroundColor3 = C.off }, f)
	corner(bar, 3)
	local fill = new("Frame", { Size = UDim2.new((cfg[key] - min) / (max - min), 0, 1, 0), BackgroundColor3 = C.on }, bar)
	corner(fill, 3)
	local dragging = false
	local function setFrom(x)
		local r = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		local v = min + r * (max - min)
		v = math.floor(v / step + 0.5) * step
		v = math.clamp(tonumber(string.format("%.4f", v)), min, max)
		cfg[key] = v
		fill.Size = UDim2.new((v - min) / (max - min), 0, 1, 0)
		l.Text = text .. ": " .. tostring(v)
	end
	track(f.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFrom(i.Position.X)
		end
	end))
	track(UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			setFrom(i.Position.X)
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

local function button(pg, text, fn)
	local b = new("TextButton", {
		Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = C.panel, Text = text,
		TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = true,
	}, pg)
	corner(b)
	track(b.MouseButton1Click:Connect(function() task.spawn(fn) end))
end

-- tabs
local tAim = addTab("aim")
toggle(tAim, "aimbot", "aim")
toggle(tAim, "hold right mouse", "hold")
cycle(tAim, "aim part", "part", { "Head", "Torso", "Root" })
cycle(tAim, "priority", "priority", { "Cursor", "Distance" })
slider(tAim, "fov", "fov", 20, 600, 5)
slider(tAim, "aim speed", "smooth", 0.02, 1, 0.01)
slider(tAim, "prediction", "predict", 0, 0.3, 0.005)
slider(tAim, "max distance", "maxDist", 50, 3000, 50)

local tFil = addTab("filters")
toggle(tFil, "team check", "team")
toggle(tFil, "wall check", "wall")
toggle(tFil, "alive check", "alive")
toggle(tFil, "sticky target", "sticky")
toggle(tFil, "show fov circle", "showFov")
toggle(tFil, "snapline", "snapline")
toggle(tFil, "humanize", "humanize")
toggle(tFil, "silent aim", "silent")
toggle(tFil, "triggerbot", "trigger")
slider(tFil, "trigger delay", "trigDelay", 0, 0.5, 0.01)

local tEsp = addTab("esp")
toggle(tEsp, "esp", "esp")
toggle(tEsp, "box", "box")
toggle(tEsp, "name", "name")
toggle(tEsp, "distance", "dist")
toggle(tEsp, "health bar", "health")
toggle(tEsp, "tracers", "tracer")
cycle(tEsp, "tracer origin", "tracerOrigin", { "Bottom", "Center", "Mouse" })
toggle(tEsp, "chams", "chams")
toggle(tEsp, "skeleton", "skel")
toggle(tEsp, "head dot", "headdot")
toggle(tEsp, "team colors", "teamColor")
toggle(tEsp, "show teammates", "showTeam")
toggle(tEsp, "rainbow", "rainbow")
slider(tEsp, "esp distance", "espDist", 100, 5000, 100)
slider(tEsp, "text size", "textSize", 9, 24, 1)

local tMov = addTab("move")
toggle(tMov, "speed", "speed")
slider(tMov, "speed value", "speedVal", 16, 200, 1)
toggle(tMov, "jump power", "jump")
slider(tMov, "jump value", "jumpVal", 50, 300, 5)
toggle(tMov, "fly (wasd/space/shift)", "fly")
slider(tMov, "fly speed", "flySpeed", 10, 300, 5)
toggle(tMov, "noclip", "noclip")
toggle(tMov, "infinite jump", "infJump")
toggle(tMov, "bunny hop", "bhop")
toggle(tMov, "ctrl+click teleport", "clickTp")
toggle(tMov, "spinbot", "spin")

local tMisc = addTab("misc")
toggle(tMisc, "hitbox expander", "hitbox")
slider(tMisc, "hitbox size", "hitSize", 2, 30, 1)
toggle(tMisc, "fullbright", "fullbright")
toggle(tMisc, "camera fov", "fovChange")
slider(tMisc, "camera fov value", "fovVal", 30, 120, 1)
toggle(tMisc, "crosshair", "crosshair")
toggle(tMisc, "anti afk", "antiAfk")
button(tMisc, "rejoin", rejoin)
button(tMisc, "server hop", hop)

local function unload()
	for k, v in pairs(cfg) do
		if type(v) == "boolean" then cfg[k] = false end
	end
	task.wait(0.2)
	unloaded = true
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for p in pairs(esp) do killESP(p) end
	for _, o in ipairs(drawn) do pcall(function() o:Remove() end) end
	for p, h in pairs(chams) do pcall(function() h:Destroy() end) end
	pcall(function() gui:Destroy() end)
	pcall(function() holder:Destroy() end)
	env.MilkUnload = nil
end
env.MilkUnload = unload
button(tMisc, "unload", unload)

-- floating toggle (mobile friendly) + rightshift
local fab = new("TextButton", {
	Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = C.bg,
	Text = "m", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 16,
}, gui)
corner(fab, 17)
track(fab.MouseButton1Click:Connect(function() main.Visible = not main.Visible end))

track(UIS.InputBegan:Connect(function(i, gp)
	if i.KeyCode == Enum.KeyCode.RightShift then
		main.Visible = not main.Visible
		return
	end
	if gp then return end
	if cfg.clickTp and i.UserInputType == Enum.UserInputType.MouseButton1 and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
		local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
		if r and mouse.Hit then
			r.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 3, 0))
		end
	end
end))

selectTab("aim")
