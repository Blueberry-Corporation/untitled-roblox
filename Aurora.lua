--[[
	Aurora
	Key: Aurora   (type it, then press START)

	Config lives in CONFIG below. Everything else is the UI and the command engine.
	Settings are saved to  Aurora/_settings.json  and the key to  Aurora/_license.json
]]
print("[Aurora] boot: start")

local CONFIG = {
	Name = "Aurora",
	Version = "1.0.0",
	Logo = "rbxassetid://94558432874378",
	Key = "Aurora", -- set to "" to turn the key screen off
	GetKeyUrl = "", -- set a link to show a GET KEY button on the key screen
	Folder = "Aurora",
	DisplayOrder = 50,
	Tagline = "Take control. Command everything.",
}

-- true = no decorative animation. Also switchable in Settings (Reduced effects).
if shared.AuroraLowGfx == nil then
	shared.AuroraLowGfx = false
end

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

-- Executing twice would stack a second UI on the first. Tear the old one down first;
-- destroying it fires its Destroying handler, which stops its loops and listeners.
do
	for _, key in ipairs({ "AuroraGui", "SynapseGui" }) do
		local old = shared[key]
		if typeof(old) == "Instance" then
			pcall(function()
				old:Destroy()
			end)
		end
		shared[key] = nil
	end
	local hosts = {}
	pcall(function()
		hosts[#hosts + 1] = game:GetService("CoreGui")
	end)
	pcall(function()
		local h = gethui and gethui()
		if typeof(h) == "Instance" then
			hosts[#hosts + 1] = h
		end
	end)
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then
		hosts[#hosts + 1] = pg
	end
	for _, host in ipairs(hosts) do
		pcall(function()
			for _, child in ipairs(host:GetChildren()) do
				if child.Name == "AuroraHome" or child.Name == "AuroraIntro" or child.Name == "SynapseHome" then
					child:Destroy()
				end
			end
		end)
	end
end

-- frame rate before the UI exists, so the FPS guard can tell what the UI costs
do
	local t0, n = os.clock(), 0
	repeat
		RunService.Heartbeat:Wait()
		n += 1
	until os.clock() - t0 >= 0.4 or n >= 90
	shared.AuroraBaseFps = n / math.max(os.clock() - t0, 0.001)
end

-- ============================================================ store
local Store = { data = {}, pending = false }
Store.settingsFile = CONFIG.Folder .. "/_settings.json"
Store.licenseFile = CONFIG.Folder .. "/_license.json"

local function ensureFolder()
	pcall(function()
		if makefolder and isfolder and not isfolder(CONFIG.Folder) then
			makefolder(CONFIG.Folder)
		end
	end)
end

local function readJson(path)
	local out
	pcall(function()
		if readfile and isfile and isfile(path) then
			out = HttpService:JSONDecode(readfile(path))
		end
	end)
	return type(out) == "table" and out or {}
end

function Store.load()
	Store.data = readJson(Store.settingsFile)
end

function Store.save()
	if Store.pending then
		return
	end
	Store.pending = true
	task.delay(0.4, function()
		Store.pending = false
		pcall(function()
			if not writefile then
				return
			end
			ensureFolder()
			writefile(Store.settingsFile, HttpService:JSONEncode(Store.data))
		end)
	end)
end

function Store.set(key, value)
	Store.data[key] = value
	Store.save()
end

function Store.licenseOk()
	if CONFIG.Key == "" then
		return true
	end
	return readJson(Store.licenseFile).key == CONFIG.Key
end

function Store.saveLicense(key)
	pcall(function()
		if writefile then
			ensureFolder()
			writefile(Store.licenseFile, HttpService:JSONEncode({ key = key }))
		end
	end)
end

Store.load()

-- ============================================================ palette
local C = {
	bg = Color3.fromRGB(8, 6, 14),
	card = Color3.fromRGB(23, 17, 40),
	cardHi = Color3.fromRGB(32, 24, 56),
	line = Color3.fromRGB(72, 52, 120),
	text = Color3.fromRGB(246, 242, 255),
	sub = Color3.fromRGB(160, 148, 192),
	dim = Color3.fromRGB(108, 98, 138),
	off = Color3.fromRGB(52, 44, 76),
	white = Color3.new(1, 1, 1),
	good = Color3.fromRGB(110, 231, 183),
	bad = Color3.fromRGB(251, 113, 133),
	warn = Color3.fromRGB(252, 196, 70),
}

local ACCENTS = {
	{ Name = "Amethyst", A = Color3.fromRGB(168, 85, 247), B = Color3.fromRGB(99, 102, 241) },
	{ Name = "Orchid", A = Color3.fromRGB(217, 70, 239), B = Color3.fromRGB(139, 92, 246) },
	{ Name = "Nebula", A = Color3.fromRGB(139, 92, 246), B = Color3.fromRGB(56, 189, 248) },
	{ Name = "Twilight", A = Color3.fromRGB(192, 132, 252), B = Color3.fromRGB(244, 114, 182) },
	{ Name = "Indigo", A = Color3.fromRGB(129, 140, 248), B = Color3.fromRGB(167, 139, 250) },
}

local function findAccent(name)
	for _, e in ipairs(ACCENTS) do
		if e.Name == name then
			return e
		end
	end
	return ACCENTS[1]
end

local FAMILY = "rbxasset://fonts/families/Montserrat.json"
local F = {
	Black = Font.new(FAMILY, Enum.FontWeight.ExtraBold),
	Bold = Font.new(FAMILY, Enum.FontWeight.Bold),
	Semi = Font.new(FAMILY, Enum.FontWeight.SemiBold),
	Med = Font.new(FAMILY, Enum.FontWeight.Medium),
	Reg = Font.new(FAMILY, Enum.FontWeight.Regular),
}

-- ============================================================ gui helpers
local Fx = { reduced = shared.AuroraLowGfx == true or Store.data.Reduced == true }
local alive = true
local Conns = {}

local function keep(conn)
	Conns[#Conns + 1] = conn
	return conn
end

local function new(class, props, children)
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		inst.BackgroundTransparency = 1
		if inst:IsA("GuiButton") then
			inst.AutoButtonColor = false
		end
		if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
			inst.FontFace = F.Med
			inst.TextColor3 = C.text
			inst.TextSize = 14
		end
		if class == "ScrollingFrame" then
			inst.ScrollBarThickness = 3
			inst.ScrollBarImageTransparency = 0.35
			inst.CanvasSize = UDim2.new()
			inst.AutomaticCanvasSize = Enum.AutomaticSize.Y
			inst.ScrollingDirection = Enum.ScrollingDirection.Y
		end
	end
	local parent
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				inst[k] = v
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(r)
	return new("UICorner", { CornerRadius = r >= 1000 and UDim.new(1, 0) or UDim.new(0, r) })
end

local function stroke(color, transparency, thickness)
	return new("UIStroke", {
		Color = color or C.line,
		Transparency = transparency or 0.5,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function pad(l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0),
		PaddingTop = UDim.new(0, t or l or 0),
		PaddingRight = UDim.new(0, r or l or 0),
		PaddingBottom = UDim.new(0, b or t or l or 0),
	})
end

local function listLayout(dir, gap, align)
	return new("UIListLayout", {
		FillDirection = dir or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

local function tween(inst, time, props, style, dir)
	if Fx.reduced then
		time = math.min(time, 0.1)
	end
	local t = TweenService:Create(
		inst,
		TweenInfo.new(time, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

local function loopTween(inst, info, props)
	local t = TweenService:Create(inst, info, props)
	t:Play()
	return t
end

local function isTap(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

-- press feedback: a quick squeeze and spring back
local function pressFx(btn, amount)
	amount = amount or 0.96
	local scale = btn:FindFirstChild("PressScale") or new("UIScale", { Name = "PressScale", Parent = btn })
	btn.InputBegan:Connect(function(input)
		if isTap(input) then
			tween(scale, 0.08, { Scale = amount }, Enum.EasingStyle.Quad)
		end
	end)
	btn.InputEnded:Connect(function(input)
		if isTap(input) then
			tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end)
end

local function hoverFx(btn, idle, over, prop)
	prop = prop or "BackgroundTransparency"
	btn.MouseEnter:Connect(function()
		tween(btn, 0.15, { [prop] = over })
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, 0.2, { [prop] = idle })
	end)
end

-- ============================================================ theme (live accent)
local Theme = { A = ACCENTS[1].A, B = ACCENTS[1].B, binds = {}, grads = {}, token = 0 }

local function seqFor(mode)
	if mode == "loop" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.A),
			ColorSequenceKeypoint.new(0.5, Theme.B),
			ColorSequenceKeypoint.new(1, Theme.A),
		})
	end
	return ColorSequence.new(Theme.A, Theme.B)
end

-- bind a property to the accent: key is "A" or "B"
function Theme.bind(inst, prop, key)
	Theme.binds[#Theme.binds + 1] = { inst = inst, prop = prop, key = key }
	inst[prop] = Theme[key]
	return inst
end

-- accent gradient on a frame / stroke / text. mode "loop" is seamless when rotated
function Theme.grad(parent, rotation, mode)
	local g = Instance.new("UIGradient")
	g.Rotation = rotation or 0
	g.Color = seqFor(mode)
	g.Parent = parent
	Theme.grads[#Theme.grads + 1] = { g = g, mode = mode }
	return g
end

local function paintTheme(a, b)
	Theme.A, Theme.B = a, b
	local root = Theme.root
	local liveBinds = {}
	for _, bd in ipairs(Theme.binds) do
		if bd.inst.Parent and (not root or bd.inst:IsDescendantOf(root)) then
			bd.inst[bd.prop] = Theme[bd.key]
			liveBinds[#liveBinds + 1] = bd
		end
	end
	Theme.binds = liveBinds
	local liveGrads = {}
	for _, gd in ipairs(Theme.grads) do
		if gd.g.Parent and (not root or gd.g:IsDescendantOf(root)) then
			gd.g.Color = seqFor(gd.mode)
			liveGrads[#liveGrads + 1] = gd
		end
	end
	Theme.grads = liveGrads
	if Theme.onPaint then
		Theme.onPaint()
	end
end

function Theme.apply(entry, animate)
	Theme.token += 1
	local mine = Theme.token
	local fromA, fromB = Theme.A, Theme.B
	if not animate or Fx.reduced then
		paintTheme(entry.A, entry.B)
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while alive and mine == Theme.token do
			local t = math.min((os.clock() - t0) / 0.4, 1)
			local e = t * t * (3 - 2 * t)
			paintTheme(fromA:Lerp(entry.A, e), fromB:Lerp(entry.B, e))
			if t >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

do
	local entry = findAccent(Store.data.Accent)
	Theme.A, Theme.B = entry.A, entry.B
end

-- ============================================================ mounting
local function mountGui(g, order)
	local hosts = {}
	pcall(function()
		local h = typeof(gethui) == "function" and gethui() or nil
		if typeof(h) == "Instance" then
			hosts[#hosts + 1] = h
		end
	end)
	pcall(function()
		hosts[#hosts + 1] = game:GetService("CoreGui")
	end)
	for _, host in ipairs(hosts) do
		local ok = pcall(function()
			g.Parent = host
		end)
		if ok and g.Parent == host then
			g.DisplayOrder = order
			pcall(function()
				g.OnTopOfCoreBlur = true
			end)
			return true
		end
	end
	g.DisplayOrder = order
	g.Parent = LocalPlayer:WaitForChild("PlayerGui")
	return false
end

local function viewportOf(g)
	local s = g.AbsoluteSize
	if s.X < 50 or s.Y < 50 then
		local cam = Workspace.CurrentCamera
		return cam and cam.ViewportSize or Vector2.new(1280, 720)
	end
	return s
end

-- soft glow: a few concentric circles fade out like a blurred orb
local function glowOrb(parent, diameter, color, base, position)
	local holder = new("Frame", {
		Name = "Orb",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(diameter, diameter),
		Parent = parent,
	})
	for i, mul in ipairs({ 1.9, 1.5, 1.2, 0.9 }) do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(mul, mul),
			BackgroundColor3 = color,
			BackgroundTransparency = math.clamp(base + (4 - i) * 0.025 + (i == 1 and 0.04 or 0), 0, 1),
			Parent = holder,
		}, { corner(1000) })
	end
	return holder
end

local function openLink(url)
	local opened = pcall(function()
		GuiService:OpenBrowserWindow(url)
	end)
	if opened then
		return "Opening the link..."
	end
	local ok = pcall(function()
		(setclipboard or toclipboard)(url)
	end)
	return ok and "Link copied. Paste it in your browser." or url
end

-- ============================================================ shared widgets
-- segmented control with a sliding indicator. options: strings or { Label =, Value = }
local function segmented(parent, props, options, initial, onChange, radius)
	radius = radius or 10
	local n = #options
	local labels, values = {}, {}
	for i, o in ipairs(options) do
		if type(o) == "table" then
			labels[i], values[i] = o.Label, o.Value
		else
			labels[i], values[i] = o, o
		end
	end
	local root = new("Frame", {
		BackgroundColor3 = C.card,
		BackgroundTransparency = 0.15,
		Parent = parent,
	}, { corner(radius), stroke(C.line, 0.6, 1) })
	for k, v in pairs(props) do
		root[k] = v
	end
	local inner = new("Frame", {
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		Parent = root,
	})
	local ind = new("Frame", {
		Name = "Indicator",
		Size = UDim2.fromScale(1 / n, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		Parent = inner,
	}, { corner(radius - 3) })
	Theme.grad(ind, 25)
	local buttons = {}
	local current
	local function set(value, animate)
		local idx = 1
		for i, v in ipairs(values) do
			if v == value then
				idx = i
			end
		end
		current = values[idx]
		local goal = UDim2.fromScale((idx - 1) / n, 0)
		if animate == false then
			ind.Position = goal
		else
			tween(ind, 0.34, { Position = goal }, Enum.EasingStyle.Quint)
		end
		for i, b in ipairs(buttons) do
			local on = i == idx
			if animate == false then
				b.TextColor3 = on and C.white or C.sub
			else
				tween(b, 0.2, { TextColor3 = on and C.white or C.sub })
			end
		end
	end
	for i = 1, n do
		local b = new("TextButton", {
			Text = labels[i],
			FontFace = F.Semi,
			TextSize = 13,
			TextColor3 = C.sub,
			Position = UDim2.fromScale((i - 1) / n, 0),
			Size = UDim2.fromScale(1 / n, 1),
			ZIndex = 2,
			Parent = inner,
		})
		buttons[i] = b
		b.Activated:Connect(function()
			if current ~= values[i] then
				set(values[i], true)
				if onChange then
					onChange(values[i])
				end
			end
		end)
	end
	set(initial, false)
	return { Frame = root, set = set, get = function()
		return current
	end }
end

-- pill switch. interactive = false when a parent button owns the click
local function switch(parent, props, initial, onChange, interactive)
	local root = new(interactive == false and "Frame" or "TextButton", {
		Text = "",
		Size = UDim2.fromOffset(44, 24),
		BackgroundColor3 = C.off,
		BackgroundTransparency = 0,
		Parent = parent,
	}, { corner(12) })
	for k, v in pairs(props or {}) do
		root[k] = v
	end
	local fill = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		Parent = root,
	}, { corner(12) })
	Theme.grad(fill, 20)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		ZIndex = 2,
		Parent = root,
	}, { corner(9) })
	local value = false
	local function set(v, animate)
		value = v and true or false
		local pos = value and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		if animate == false then
			knob.Position = pos
			fill.BackgroundTransparency = value and 0 or 1
		else
			tween(knob, 0.28, { Position = pos }, Enum.EasingStyle.Back)
			tween(fill, 0.22, { BackgroundTransparency = value and 0 or 1 })
		end
	end
	set(initial, false)
	if interactive ~= false then
		root.Activated:Connect(function()
			set(not value, true)
			if onChange then
				onChange(value)
			end
		end)
	end
	return { Frame = root, set = set, get = function()
		return value
	end }
end

-- gradient button: the gradient sits on a background frame so it never tints the label
local function gradButton(parent, props, text, textSize, radius)
	local btn = new("TextButton", { Text = "", Parent = parent })
	for k, v in pairs(props) do
		btn[k] = v
	end
	local fill = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		Parent = btn,
	}, { corner(radius or 10) })
	Theme.grad(fill, 20)
	local label = new("TextLabel", {
		Text = text,
		FontFace = F.Bold,
		TextSize = textSize or 13,
		TextColor3 = C.white,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = btn,
	})
	pressFx(btn)
	return btn, label
end

-- an X drawn from two bars, so no icon asset or font glyph is needed
local function crossIcon(parent, size, color)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Parent = parent,
	})
	for _, rot in ipairs({ 45, -45 }) do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0, 2),
			Rotation = rot,
			BackgroundColor3 = color or C.sub,
			BackgroundTransparency = 0,
			Parent = holder,
		}, { corner(1) })
	end
	return holder
end

-- a sliders icon from bars and dots
local function tuneIcon(parent, size, color)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Parent = parent,
	})
	local rows = { { 0.28, 0.32 }, { 0.72, 0.7 } }
	for _, r in ipairs(rows) do
		new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, r[1]),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = color or C.sub,
			BackgroundTransparency = 0,
			Parent = holder,
		}, { corner(1) })
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(r[2], r[1]),
			Size = UDim2.fromOffset(6, 6),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 2,
			Parent = holder,
		}, { corner(3) })
	end
	return holder
end

-- drag helper (mouse and touch). Returns nothing; calls opts.onMove(delta), opts.onEnd(moved)
local function makeDraggable(handle, opts)
	local tracking, startInput, startPoint, moved
	local function point()
		if startInput and startInput.UserInputType == Enum.UserInputType.Touch then
			return Vector2.new(startInput.Position.X, startInput.Position.Y)
		end
		return UserInputService:GetMouseLocation()
	end
	handle.InputBegan:Connect(function(input)
		if not isTap(input) or tracking then
			return
		end
		tracking, startInput, moved = true, input, false
		startPoint = point()
		if opts.onBegin then
			opts.onBegin()
		end
	end)
	keep(UserInputService.InputChanged:Connect(function(input)
		if not tracking then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input == startInput then
			local delta = point() - startPoint
			if not moved and delta.Magnitude >= (opts.threshold or 4) then
				moved = true
			end
			if moved then
				opts.onMove(delta)
			end
		end
	end))
	keep(UserInputService.InputEnded:Connect(function(input)
		if tracking and (input == startInput or (isTap(input) and input.UserInputType == startInput.UserInputType)) then
			tracking = false
			startInput = nil
			if opts.onEnd then
				opts.onEnd(moved)
			end
		end
	end))
end

-- ============================================================ system bits
local Sys = {
	notify = nil,
	notifyCfg = {
		side = Store.data.NotifySide == "Left" and "Left" or "Right",
		duration = tonumber(Store.data.NotifyDuration) or 3.5,
	},
}

function Sys.measureFps(seconds)
	local t0, n = os.clock(), 0
	repeat
		RunService.Heartbeat:Wait()
		n += 1
	until os.clock() - t0 >= seconds
	return n / math.max(os.clock() - t0, 0.001)
end

function Sys.applyFps(value)
	local applied = false
	pcall(function()
		local fn = setfpscap or set_fps_cap
		if not fn and getgenv then
			local env = getgenv()
			fn = env.setfpscap or env.set_fps_cap
		end
		if fn then
			fn(value)
			applied = true
		end
	end)
	return applied
end

if tonumber(Store.data.FpsCap) and Store.data.FpsCap >= 1 then
	Sys.applyFps(Store.data.FpsCap)
end

local UI = { tab = "Commands" }

-- ============================================================ intro + key screen
local function runIntro()
	local needKey = not Store.licenseOk()
	local quick = Fx.reduced or Store.data.SkipIntro == true
	if not needKey and quick then
		return
	end

	local ig = new("ScreenGui", {
		Name = "AuroraIntro",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	mountGui(ig, 2147483000)
	pcall(function()
		ig.ScreenInsets = Enum.ScreenInsets.None
	end)

	local bg = new("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		Active = true,
		Parent = ig,
	}, {
		new("UIGradient", {
			Rotation = 135,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 14, 50)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(8, 6, 15)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(3, 3, 8)),
			}),
		}),
	})

	local orbs = new("Frame", { Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = bg })
	local orbA = glowOrb(orbs, 520, Color3.fromRGB(124, 58, 237), 0.88, UDim2.fromScale(0.18, 0.12))
	local orbB = glowOrb(orbs, 460, Color3.fromRGB(79, 70, 229), 0.9, UDim2.fromScale(0.86, 0.92))
	local drift = {}
	if not Fx.reduced then
		drift[1] = loopTween(
			orbA,
			TweenInfo.new(9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromScale(0.3, 0.24) }
		)
		drift[2] = loopTween(
			orbB,
			TweenInfo.new(11, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromScale(0.72, 0.8) }
		)
	end

	local col = new("CanvasGroup", {
		Name = "Column",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		GroupTransparency = 1,
		Parent = bg,
	}, {
		listLayout(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center),
	})
	local colScale = new("UIScale", { Scale = 0.92, Parent = col })

	-- logo with a slowly turning ring
	local logoWrap = new("Frame", { Size = UDim2.fromOffset(92, 92), LayoutOrder = 1, Parent = col })
	local ring = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(88, 88),
		Parent = logoWrap,
	}, { corner(1000) })
	local ringStroke = new("UIStroke", {
		Thickness = 2.5,
		Color = C.white,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = ring,
	})
	local ringGrad = Theme.grad(ringStroke, 0, "loop")
	local disc = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(78, 78),
		BackgroundColor3 = Color3.fromRGB(14, 10, 26),
		BackgroundTransparency = 0,
		Parent = logoWrap,
	}, { corner(1000) })
	local logoImg = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(54, 54),
		Image = CONFIG.Logo,
		ScaleType = Enum.ScaleType.Fit,
		Parent = disc,
	})
	local logoFallback = new("TextLabel", {
		Text = "A",
		FontFace = F.Black,
		TextSize = 38,
		TextColor3 = C.white,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = disc,
	})
	Theme.grad(logoFallback, 45)
	task.delay(3, function()
		if logoImg.Parent and not logoImg.IsLoaded then
			logoImg.Visible = false
			logoFallback.Visible = true
		end
	end)
	if not Fx.reduced then
		drift[3] = loopTween(
			ringGrad,
			TweenInfo.new(5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1),
			{ Rotation = 360 }
		)
	end

	local title = new("TextLabel", {
		Text = CONFIG.Name,
		FontFace = F.Black,
		TextSize = 40,
		TextColor3 = C.white,
		Size = UDim2.new(1, 0, 0, 48),
		LayoutOrder = 2,
		Parent = col,
	})
	Theme.grad(title, 0)
	new("TextLabel", {
		Text = CONFIG.Tagline,
		FontFace = F.Med,
		TextSize = 13,
		TextColor3 = C.sub,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 3,
		Parent = col,
	})

	local lower = new("Frame", { Size = UDim2.new(1, 0, 0, 118), LayoutOrder = 4, Parent = col })

	-- key area
	local keyGroup = new("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		GroupTransparency = 1,
		Visible = false,
		Parent = lower,
	})
	local boxCard = new("Frame", {
		Position = UDim2.fromOffset(0, 14),
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = C.card,
		BackgroundTransparency = 0.1,
		Parent = keyGroup,
	}, { corner(12) })
	local boxStroke = stroke(C.line, 0.35, 1)
	boxStroke.Parent = boxCard
	local canPaste = pcall(function()
		return getclipboard or readclipboard or fromclipboard
	end) and (getclipboard or readclipboard or fromclipboard) ~= nil
	local box = new("TextBox", {
		Text = "",
		PlaceholderText = "Enter your key",
		PlaceholderColor3 = C.dim,
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = F.Semi,
		TextSize = 15,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, canPaste and -82 or -32, 1, 0),
		Parent = boxCard,
	})
	if canPaste then
		local paste = new("TextButton", {
			Text = "Paste",
			FontFace = F.Semi,
			TextSize = 12,
			TextColor3 = C.sub,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(54, 30),
			BackgroundColor3 = C.cardHi,
			BackgroundTransparency = 0.2,
			Parent = boxCard,
		}, { corner(8) })
		pressFx(paste)
		paste.Activated:Connect(function()
			local ok, clip = pcall(function()
				return (getclipboard or readclipboard or fromclipboard)()
			end)
			if ok and type(clip) == "string" then
				box.Text = string.gsub(clip, "^%s*(.-)%s*$", "%1")
			end
		end)
	end
	box.Focused:Connect(function()
		tween(boxStroke, 0.2, { Transparency = 0, Color = Theme.A })
	end)
	box.FocusLost:Connect(function()
		tween(boxStroke, 0.25, { Transparency = 0.35, Color = C.line })
	end)

	local hasLink = CONFIG.GetKeyUrl ~= ""
	local startBtn = gradButton(keyGroup, {
		Position = UDim2.fromOffset(0, 68),
		Size = hasLink and UDim2.new(0.62, -4, 0, 44) or UDim2.new(1, 0, 0, 44),
	}, "START", 14, 12)
	local msg = new("TextLabel", {
		Text = "",
		FontFace = F.Med,
		TextSize = 12,
		TextColor3 = C.bad,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 12),
		Parent = keyGroup,
	})
	if hasLink then
		local getBtn = new("TextButton", {
			Text = "GET KEY",
			FontFace = F.Bold,
			TextSize = 13,
			TextColor3 = C.text,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 68),
			Size = UDim2.new(0.38, -4, 0, 44),
			BackgroundColor3 = C.card,
			BackgroundTransparency = 0.1,
			Parent = keyGroup,
		}, { corner(12), stroke(C.line, 0.4, 1) })
		pressFx(getBtn)
		getBtn.Activated:Connect(function()
			msg.TextColor3 = C.sub
			msg.Text = openLink(CONFIG.GetKeyUrl)
		end)
	end

	-- loading area
	local loadGroup = new("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		GroupTransparency = 1,
		Visible = false,
		Parent = lower,
	})
	local track = new("Frame", {
		Position = UDim2.fromOffset(20, 30),
		Size = UDim2.new(1, -40, 0, 5),
		BackgroundColor3 = C.off,
		BackgroundTransparency = 0.2,
		Parent = loadGroup,
	}, { corner(3) })
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		Parent = track,
	}, { corner(3) })
	Theme.grad(fill, 0)
	local status = new("TextLabel", {
		Text = "Starting",
		FontFace = F.Med,
		TextSize = 12,
		TextColor3 = C.sub,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = loadGroup,
	})

	-- keep the card above the on-screen keyboard
	local function fit()
		local v = viewportOf(ig)
		local kb = UserInputService.OnScreenKeyboardVisible and UserInputService.OnScreenKeyboardSize.Y or 0
		local availY = math.max(v.Y - kb, 160)
		local s = math.clamp(math.min((v.X - 32) / 340, (availY - 20) / 300, 1.15), 0.5, 1.15)
		colScale.Scale = s
		tween(col, 0.3, { Position = UDim2.new(0.5, 0, 0, availY / 2) })
	end
	fit()
	local c1 = ig:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local c2 = UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(fit)

	local accepted = not needKey
	local busy = false
	local function shake()
		task.spawn(function()
			for _, dx in ipairs({ -8, 8, -5, 5, -2, 0 }) do
				if not boxCard.Parent then
					return
				end
				tween(boxCard, 0.045, { Position = UDim2.fromOffset(dx, 14) }, Enum.EasingStyle.Quad)
				task.wait(0.05)
			end
		end)
	end
	local function submit()
		if busy or accepted then
			return
		end
		local key = string.gsub(box.Text, "^%s*(.-)%s*$", "%1")
		if key == "" then
			msg.TextColor3 = C.bad
			msg.Text = "Enter your key first."
			shake()
			return
		end
		if key ~= CONFIG.Key then
			msg.TextColor3 = C.bad
			msg.Text = "Wrong key."
			boxStroke.Color = C.bad
			boxStroke.Transparency = 0
			shake()
			task.delay(0.8, function()
				if boxStroke.Parent then
					tween(boxStroke, 0.3, { Transparency = 0.35, Color = C.line })
				end
			end)
			return
		end
		busy = true
		Store.saveLicense(key)
		msg.TextColor3 = C.good
		msg.Text = "Welcome."
		pcall(function()
			box:ReleaseFocus()
		end)
		accepted = true
	end
	startBtn.Activated:Connect(submit)
	box.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)

	-- sequence
	tween(bg, 0.6, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine)
	task.wait(0.15)
	local target = colScale.Scale
	colScale.Scale = target * 0.9
	tween(colScale, 0.9, { Scale = target }, Enum.EasingStyle.Back)
	tween(col, 0.7, { GroupTransparency = 0 }, Enum.EasingStyle.Sine)
	task.wait(quick and 0.3 or 0.8)

	if needKey then
		keyGroup.Visible = true
		tween(keyGroup, 0.45, { GroupTransparency = 0 }, Enum.EasingStyle.Sine)
		while not accepted and ig.Parent do
			task.wait(0.05)
		end
		task.wait(0.35)
		tween(keyGroup, 0.25, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
		task.wait(0.28)
		keyGroup.Visible = false
	end

	if not quick then
		loadGroup.Visible = true
		tween(loadGroup, 0.3, { GroupTransparency = 0 }, Enum.EasingStyle.Sine)
		local steps = { { "Preparing", 0.35 }, { "Loading commands", 0.75 }, { "Almost there", 1 } }
		for _, s in ipairs(steps) do
			status.Text = s[1]
			tween(fill, 0.55, { Size = UDim2.fromScale(s[2], 1) }, Enum.EasingStyle.Quint)
			task.wait(0.45)
		end
		status.Text = "Ready"
		task.wait(0.3)
	end

	-- hand over to the main UI
	tween(col, 0.5, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
	tween(colScale, 0.5, { Scale = target * 1.06 }, Enum.EasingStyle.Quad)
	task.wait(0.2)
	tween(bg, 0.5, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	for _, d in ipairs(orbs:GetDescendants()) do
		if d:IsA("Frame") then
			tween(d, 0.5, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
		end
	end
	task.wait(0.55)
	c1:Disconnect()
	c2:Disconnect()
	for _, t in ipairs(drift) do
		pcall(function()
			t:Cancel()
		end)
	end
	ig:Destroy()
end

runIntro()
print("[Aurora] boot: intro done")

-- ============================================================ main window
local gui = new("ScreenGui", {
	Name = "AuroraHome",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
mountGui(gui, CONFIG.DisplayOrder)
pcall(function()
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
end)
shared.AuroraGui = gui
Theme.root = gui
UI.gui = gui
UI.state = "closed"

local L = { W = 640, H = 430, compact = false, portrait = false }

local holder = new("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(L.W, L.H),
	Visible = false,
	Parent = gui,
})
local fitScale = new("UIScale", { Name = "Fit", Parent = holder })

local shadowA = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 8),
	Size = UDim2.new(1, 30, 1, 30),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Parent = holder,
}, { corner(28) })
local shadowB = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 14),
	Size = UDim2.new(1, 64, 1, 64),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Parent = holder,
}, { corner(44) })

local shell = new("Frame", {
	Name = "Shell",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	Parent = holder,
}, { corner(18) })
local popScale = new("UIScale", { Name = "Pop", Scale = 0.94, Parent = shell })
local edge = new("UIStroke", {
	Thickness = 1.4,
	Color = C.white,
	Transparency = 1,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Parent = shell,
})
local edgeGrad = Theme.grad(edge, 0, "loop")

local win = new("CanvasGroup", {
	Name = "Body",
	Size = UDim2.fromScale(1, 1),
	GroupTransparency = 1,
	Parent = shell,
}, { corner(18) })

-- background: black to deep purple, with two soft drifting glows
new("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = C.white,
	BackgroundTransparency = 0,
	Parent = win,
}, {
	new("UIGradient", {
		Rotation = 125,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(27, 15, 52)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(10, 7, 19)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 4, 9)),
		}),
	}),
})
local ambient = new("Frame", { Name = "Ambient", Size = UDim2.fromScale(1, 1), Parent = win })
local orb1 = glowOrb(ambient, 360, Color3.fromRGB(124, 58, 237), 0.87, UDim2.fromScale(0.08, 0.02))
local orb2 = glowOrb(ambient, 320, Color3.fromRGB(79, 70, 229), 0.9, UDim2.fromScale(0.96, 1))
local loops = {}
local function startLoops()
	for _, t in ipairs(loops) do
		pcall(function()
			t:Cancel()
		end)
	end
	table.clear(loops)
	if Fx.reduced then
		return
	end
	loops[#loops + 1] = loopTween(
		orb1,
		TweenInfo.new(10, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = UDim2.fromScale(0.22, 0.14) }
	)
	loops[#loops + 1] = loopTween(
		orb2,
		TweenInfo.new(12, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = UDim2.fromScale(0.8, 0.86) }
	)
	loops[#loops + 1] = loopTween(
		edgeGrad,
		TweenInfo.new(7, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1),
		{ Rotation = 360 }
	)
end

-- ---- header
local header = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 56), Parent = win })
local logoImg = new("ImageLabel", {
	Name = "Logo",
	Image = CONFIG.Logo,
	ScaleType = Enum.ScaleType.Fit,
	Position = UDim2.fromOffset(16, 13),
	Size = UDim2.fromOffset(30, 30),
	Parent = header,
})
local logoFallback = new("TextLabel", {
	Text = "A",
	FontFace = F.Black,
	TextSize = 26,
	TextColor3 = C.white,
	Position = UDim2.fromOffset(16, 13),
	Size = UDim2.fromOffset(30, 30),
	Visible = false,
	Parent = header,
})
Theme.grad(logoFallback, 45)
task.delay(3, function()
	if logoImg.Parent and not logoImg.IsLoaded then
		logoImg.Visible = false
		logoFallback.Visible = true
	end
end)
local titleLabel = new("TextLabel", {
	Text = CONFIG.Name,
	FontFace = F.Black,
	TextSize = 20,
	TextColor3 = C.white,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(56, 8),
	Size = UDim2.fromOffset(120, 22),
	Parent = header,
})
Theme.grad(titleLabel, 0)
local statusLabel = new("TextLabel", {
	Text = "",
	FontFace = F.Reg,
	TextSize = 12,
	TextColor3 = C.sub,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(56, 31),
	Size = UDim2.new(1, -120, 0, 16),
	Parent = header,
})
local closeBtn = new("TextButton", {
	Name = "Hide",
	Text = "",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.fromOffset(32, 32),
	BackgroundColor3 = C.card,
	BackgroundTransparency = 0.3,
	Parent = header,
}, { corner(1000) })
local closeCross = crossIcon(closeBtn, 12, C.sub)
pressFx(closeBtn, 0.9)
closeBtn.MouseEnter:Connect(function()
	tween(closeBtn, 0.15, { BackgroundTransparency = 0 })
	for _, bar in ipairs(closeCross:GetChildren()) do
		tween(bar, 0.15, { BackgroundColor3 = C.white })
	end
end)
closeBtn.MouseLeave:Connect(function()
	tween(closeBtn, 0.2, { BackgroundTransparency = 0.3 })
	for _, bar in ipairs(closeCross:GetChildren()) do
		tween(bar, 0.2, { BackgroundColor3 = C.sub })
	end
end)

function UI.status(text)
	statusLabel.Text = tostring(text or "")
	statusLabel.TextTransparency = 0.7
	tween(statusLabel, 0.35, { TextTransparency = 0 })
end

-- ---- tabs
local TAB_ORDER = { Commands = 1, Settings = 2 }
local tabs = segmented(win, { Name = "Tabs" }, { "Commands", "Settings" }, "Commands", function(name)
	UI.selectTab(name)
end)
local pageHost = new("Frame", { Name = "Pages", Parent = win })
local pageCmd = new("CanvasGroup", { Name = "Commands", Size = UDim2.fromScale(1, 1), Parent = pageHost })
local pageSet = new("CanvasGroup", {
	Name = "Settings",
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	GroupTransparency = 1,
	Parent = pageHost,
})
local pages = { Commands = pageCmd, Settings = pageSet }

local tabToken = 0
function UI.selectTab(name)
	if name == UI.tab then
		return
	end
	local from, to = pages[UI.tab], pages[name]
	local dir = TAB_ORDER[name] > TAB_ORDER[UI.tab] and 1 or -1
	UI.tab = name
	tabs.set(name, true)
	tabToken += 1
	local mine = tabToken
	to.Visible = true
	to.GroupTransparency = 1
	to.Position = UDim2.fromOffset(26 * dir, 0)
	tween(to, 0.42, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) })
	tween(from, 0.22, { GroupTransparency = 1, Position = UDim2.fromOffset(-26 * dir, 0) })
	task.delay(0.24, function()
		if mine == tabToken then
			from.Visible = false
		end
	end)
end

-- ---- layout (portrait phone / landscape phone / desktop)
local function clampWindow()
	local v = viewportOf(gui)
	local s = fitScale.Scale
	local halfX, halfY = L.W * s / 2, L.H * s / 2
	local p = holder.Position
	local cx = math.clamp(p.X.Scale * v.X + p.X.Offset, halfX, math.max(v.X - halfX, halfX))
	local cy = math.clamp(p.Y.Scale * v.Y + p.Y.Offset, halfY, math.max(v.Y - halfY, halfY))
	holder.Position = UDim2.fromScale(cx / v.X, cy / v.Y)
end

function UI.layout()
	local v = viewportOf(gui)
	local portrait = v.X < v.Y * 0.95
	local compact = (not portrait) and v.Y < 520
	local W, H = 640, 430
	if portrait then
		W, H = 400, 620
	elseif compact then
		W, H = 600, 332
	end
	L.W, L.H, L.portrait, L.compact = W, H, portrait, compact
	local fitS = math.min((v.X - 16) / W, (v.Y - 16) / H)
	local pref = Store.data.Scale
	local s = type(pref) == "number" and math.min(pref, fitS) or math.clamp(fitS, 0.5, 1.2)
	s = math.max(math.min(s, fitS), 0.4)
	holder.Size = UDim2.fromOffset(W, H)
	fitScale.Scale = s
	if compact then
		header.Size = UDim2.new(1, 0, 0, 50)
		header.Position = UDim2.new()
		tabs.Frame.Parent = header
		tabs.Frame.AnchorPoint = Vector2.new(1, 0.5)
		tabs.Frame.Position = UDim2.new(1, -58, 0.5, 0)
		tabs.Frame.Size = UDim2.fromOffset(200, 32)
		pageHost.Position = UDim2.fromOffset(0, 50)
		pageHost.Size = UDim2.new(1, 0, 1, -50)
		statusLabel.Size = UDim2.new(1, -330, 0, 16)
	else
		header.Size = UDim2.new(1, 0, 0, 56)
		tabs.Frame.Parent = win
		tabs.Frame.AnchorPoint = Vector2.new(0, 0)
		tabs.Frame.Position = UDim2.fromOffset(16, 58)
		tabs.Frame.Size = UDim2.new(1, -32, 0, 36)
		pageHost.Position = UDim2.fromOffset(0, 102)
		pageHost.Size = UDim2.new(1, 0, 1, -102)
		statusLabel.Size = UDim2.new(1, -120, 0, 16)
	end
	clampWindow()
end

-- ---- commands page skeleton
local PAD = 16
local searchCard = new("Frame", {
	Name = "Search",
	Position = UDim2.fromOffset(PAD, 2),
	Size = UDim2.new(1, -PAD * 2, 0, 42),
	BackgroundColor3 = C.card,
	BackgroundTransparency = 0.12,
	Parent = pageCmd,
}, { corner(12) })
local searchStroke = stroke(C.line, 0.45, 1)
searchStroke.Parent = searchCard
local prompt = new("TextLabel", {
	Text = ">",
	FontFace = F.Black,
	TextSize = 16,
	Position = UDim2.fromOffset(14, 0),
	Size = UDim2.fromOffset(14, 42),
	Parent = searchCard,
})
Theme.bind(prompt, "TextColor3", "A")
local cmdBox = new("TextBox", {
	Name = "CommandBox",
	Text = "",
	PlaceholderText = "Type a command, e.g. fly 80",
	PlaceholderColor3 = C.dim,
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
	FontFace = F.Semi,
	TextSize = 14,
	Position = UDim2.fromOffset(34, 0),
	Size = UDim2.new(1, -34 - 76, 1, 0),
	Parent = searchCard,
})
cmdBox.Focused:Connect(function()
	tween(searchStroke, 0.2, { Transparency = 0, Color = Theme.A })
end)
cmdBox.FocusLost:Connect(function()
	tween(searchStroke, 0.25, { Transparency = 0.45, Color = C.line })
end)
local runBtn = gradButton(searchCard, {
	Name = "Run",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -6, 0.5, 0),
	Size = UDim2.fromOffset(62, 30),
}, "Run", 13, 9)

local chipRow = new("Frame", {
	Name = "Chips",
	Position = UDim2.fromOffset(PAD, 52),
	Size = UDim2.new(1, -PAD * 2, 0, 28),
	Parent = pageCmd,
}, { listLayout(Enum.FillDirection.Horizontal, 8) })
local chips = {}
local CHIP_DEFS = { { "All", "all" }, { "Active", "active" }, { "Toggles", "toggle" }, { "Actions", "action" } }
for i, def in ipairs(CHIP_DEFS) do
	local chip = new("TextButton", {
		Text = "",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
		BackgroundColor3 = C.card,
		BackgroundTransparency = 0.25,
		LayoutOrder = i,
		Parent = chipRow,
	}, { corner(14), pad(13, 0, 13, 0) })
	local fill = new("Frame", {
		Position = UDim2.fromOffset(-13, 0),
		Size = UDim2.new(1, 26, 1, 0),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		Parent = chip,
	}, { corner(14) })
	Theme.grad(fill, 20)
	local label = new("TextLabel", {
		Text = def[1],
		FontFace = F.Semi,
		TextSize = 12,
		TextColor3 = C.sub,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
		ZIndex = 2,
		Parent = chip,
	})
	pressFx(chip, 0.94)
	chips[def[2]] = { btn = chip, fill = fill, label = label, name = def[1] }
end

local list = new("ScrollingFrame", {
	Name = "CommandList",
	Position = UDim2.fromOffset(PAD, 88),
	Size = UDim2.new(1, -PAD * 2, 1, -88),
	ClipsDescendants = true,
	ScrollBarImageColor3 = C.line,
	Parent = pageCmd,
}, { listLayout(Enum.FillDirection.Vertical, 6), pad(0, 0, 4, 14) })
local emptyLabel = new("TextLabel", {
	Name = "Empty",
	Text = "No commands match.",
	FontFace = F.Med,
	TextSize = 13,
	TextColor3 = C.dim,
	Size = UDim2.new(1, 0, 0, 60),
	Visible = false,
	LayoutOrder = 9999,
	Parent = list,
})

-- command settings sheet (slides up over the list)
local sheetScrim = new("TextButton", {
	Name = "Scrim",
	Text = "",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 10,
	Parent = pageCmd,
})
local sheet = new("Frame", {
	Name = "Sheet",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	Size = UDim2.new(1, 0, 0.8, 0),
	BackgroundColor3 = Color3.fromRGB(18, 13, 32),
	BackgroundTransparency = 0,
	Visible = false,
	ZIndex = 11,
	Parent = pageCmd,
}, { corner(18), stroke(C.line, 0.4, 1) })
local sheetTitle = new("TextLabel", {
	Text = "",
	FontFace = F.Bold,
	TextSize = 16,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(PAD + 2, 12),
	Size = UDim2.new(1, -120, 0, 24),
	ZIndex = 12,
	Parent = sheet,
})
local sheetDone = gradButton(sheet, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -PAD, 0, 10),
	Size = UDim2.fromOffset(66, 30),
	ZIndex = 12,
}, "Done", 13, 9)
local sheetBody = new("ScrollingFrame", {
	Position = UDim2.fromOffset(PAD, 50),
	Size = UDim2.new(1, -PAD * 2, 1, -58),
	ScrollBarImageColor3 = C.line,
	ZIndex = 12,
	Parent = sheet,
}, { listLayout(Enum.FillDirection.Vertical, 8), pad(0, 0, 4, 8) })
UI.sheet = { frame = sheet, scrim = sheetScrim, title = sheetTitle, body = sheetBody, done = sheetDone, open = false }

function UI.closeSheet()
	local sh = UI.sheet
	if not sh.open then
		return
	end
	sh.open = false
	tween(sheet, 0.28, { Position = UDim2.new(0, 0, 1, sheet.AbsoluteSize.Y + 10) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	tween(sheetScrim, 0.28, { BackgroundTransparency = 1 })
	task.delay(0.3, function()
		if not sh.open then
			sheet.Visible = false
			sheetScrim.Visible = false
		end
	end)
end

function UI.showSheet(title)
	local sh = UI.sheet
	sh.open = true
	sheetTitle.Text = title
	sheetScrim.Visible = true
	sheet.Visible = true
	sheet.Position = UDim2.new(0, 0, 1, sheet.AbsoluteSize.Y + 10)
	tween(sheet, 0.5, { Position = UDim2.new(0, 0, 1, 0) }, Enum.EasingStyle.Quint)
	tween(sheetScrim, 0.3, { BackgroundTransparency = 0.45 })
end
sheetDone.Activated:Connect(UI.closeSheet)
sheetScrim.Activated:Connect(UI.closeSheet)

-- ---- settings page
do
	local scroller = new("ScrollingFrame", {
		Name = "SettingsScroll",
		Position = UDim2.fromOffset(PAD, 2),
		Size = UDim2.new(1, -PAD * 2, 1, -2),
		ClipsDescendants = true,
		ScrollBarImageColor3 = C.line,
		Parent = pageSet,
	}, { listLayout(Enum.FillDirection.Vertical, 8), pad(0, 0, 4, 16) })
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	local function section(text)
		local lbl = new("TextLabel", {
			Text = string.upper(text),
			FontFace = F.Bold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 26),
			LayoutOrder = nextOrder(),
			Parent = scroller,
		}, { pad(2, 8, 0, 0) })
		Theme.bind(lbl, "TextColor3", "A")
	end

	local function card(height)
		return new("Frame", {
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = C.card,
			BackgroundTransparency = 0.2,
			LayoutOrder = nextOrder(),
			Parent = scroller,
		}, { corner(14), stroke(C.line, 0.65, 1) })
	end

	local function heading(parent, title, desc, widthScale)
		new("TextLabel", {
			Text = title,
			FontFace = F.Semi,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(14, desc and 9 or 0),
			Size = UDim2.new(widthScale or 1, -28, 0, desc and 18 or 54),
			Parent = parent,
		})
		if desc then
			new("TextLabel", {
				Text = desc,
				FontFace = F.Reg,
				TextSize = 11,
				TextColor3 = C.sub,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(14, 28),
				Size = UDim2.new(widthScale or 1, -28, 0, 16),
				Parent = parent,
			})
		end
	end

	local function stackedSegmented(title, desc, options, initial, onChange)
		local c = card(92)
		heading(c, title, desc)
		local seg = segmented(c, {
			Position = UDim2.fromOffset(14, 50),
			Size = UDim2.new(1, -28, 0, 32),
		}, options, initial, onChange)
		return seg
	end

	local function switchRow(title, desc, initial, onChange)
		local c = card(56)
		heading(c, title, desc, 0.78)
		return switch(c, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
		}, initial, onChange)
	end

	section("Appearance")
	do
		local c = card(92)
		heading(c, "Accent", "Gradient used across the interface")
		local row = new("Frame", {
			Position = UDim2.fromOffset(14, 50),
			Size = UDim2.new(1, -28, 0, 32),
			Parent = c,
		}, { listLayout(Enum.FillDirection.Horizontal, 12) })
		local swatches = {}
		local function mark(name)
			for n, s in pairs(swatches) do
				tween(s.ring, 0.2, { Transparency = n == name and 0 or 1 })
			end
		end
		for i, entry in ipairs(ACCENTS) do
			local sw = new("TextButton", {
				Text = "",
				Size = UDim2.fromOffset(32, 32),
				BackgroundColor3 = C.white,
				BackgroundTransparency = 0,
				LayoutOrder = i,
				Parent = row,
			}, {
				corner(1000),
				new("UIGradient", { Rotation = 45, Color = ColorSequence.new(entry.A, entry.B) }),
			})
			local ringF = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, 8, 1, 8),
				Parent = sw,
			}, { corner(1000) })
			local ring = new("UIStroke", {
				Color = C.white,
				Thickness = 2,
				Transparency = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = ringF,
			})
			swatches[entry.Name] = { ring = ring }
			pressFx(sw, 0.88)
			sw.Activated:Connect(function()
				Store.set("Accent", entry.Name)
				Theme.apply(entry, true)
				mark(entry.Name)
			end)
		end
		mark(findAccent(Store.data.Accent).Name)
	end
	local sizeSeg = stackedSegmented("Interface size", "Auto fits your screen", {
		{ Label = "Auto", Value = "Auto" },
		{ Label = "Small", Value = 0.85 },
		{ Label = "Medium", Value = 1 },
		{ Label = "Large", Value = 1.15 },
	}, type(Store.data.Scale) == "number" and Store.data.Scale or "Auto", function(value)
		Store.set("Scale", value)
		UI.layout()
	end)

	section("Effects")
	UI.reducedSwitch = switchRow("Reduced effects", "Fewer animations. Lighter on low-end devices", Fx.reduced, function(on)
		UI.setReduced(on, true)
	end)
	switchRow("Skip intro", "Go straight to the window on launch", Store.data.SkipIntro == true, function(on)
		Store.set("SkipIntro", on)
	end)

	section("Performance")
	stackedSegmented("FPS cap", "Needs an executor with setfpscap", {
		{ Label = "Max", Value = 0 },
		{ Label = "30", Value = 30 },
		{ Label = "60", Value = 60 },
		{ Label = "120", Value = 120 },
		{ Label = "240", Value = 240 },
	}, tonumber(Store.data.FpsCap) or 0, function(value)
		Store.set("FpsCap", value)
		if not Sys.applyFps(value) and Sys.notify then
			Sys.notify(nil, "This executor has no setfpscap.", "warn")
		end
	end)

	section("Notifications")
	stackedSegmented("Position", "Where toasts appear", { "Right", "Left" }, Sys.notifyCfg.side, function(value)
		Sys.notifyCfg.side = value
		Store.set("NotifySide", value)
		UI.placeToasts()
		Sys.notify(nil, "Toasts now appear on the " .. string.lower(value) .. ".", "info")
	end)
	stackedSegmented("Duration", "How long a toast stays", {
		{ Label = "2s", Value = 2 },
		{ Label = "3.5s", Value = 3.5 },
		{ Label = "6s", Value = 6 },
		{ Label = "10s", Value = 10 },
	}, Sys.notifyCfg.duration, function(value)
		Sys.notifyCfg.duration = value
		Store.set("NotifyDuration", value)
	end)

	if UserInputService.KeyboardEnabled then
		section("Controls")
		UI.keyNames = {
			{ Label = "R Shift", Value = "RightShift" },
			{ Label = "R Ctrl", Value = "RightControl" },
			{ Label = "Insert", Value = "Insert" },
			{ Label = "Home", Value = "Home" },
		}
		stackedSegmented("Toggle key", "Shows or hides Aurora", UI.keyNames, Store.data.ToggleKey or "RightShift", function(value)
			Store.set("ToggleKey", value)
		end)
	end

	section("About")
	do
		local c = card(112)
		heading(c, CONFIG.Name .. " " .. CONFIG.Version, "Black and purple command center")
		local unload = new("TextButton", {
			Text = "Unload Aurora",
			FontFace = F.Bold,
			TextSize = 13,
			TextColor3 = C.bad,
			Position = UDim2.fromOffset(14, 58),
			Size = UDim2.new(1, -28, 0, 38),
			BackgroundColor3 = C.bad,
			BackgroundTransparency = 0.88,
			Parent = c,
		}, { corner(10), stroke(C.bad, 0.6, 1) })
		pressFx(unload)
		hoverFx(unload, 0.88, 0.78)
		local armed = false
		unload.Activated:Connect(function()
			if not armed then
				armed = true
				unload.Text = "Tap again to unload"
				task.delay(2.5, function()
					armed = false
					if unload.Parent then
						unload.Text = "Unload Aurora"
					end
				end)
				return
			end
			gui:Destroy()
		end)
	end
end

-- ---- window drag (header), clamped on screen
do
	local startPos
	makeDraggable(header, {
		onBegin = function()
			startPos = holder.Position
		end,
		onMove = function(delta)
			local v = viewportOf(gui)
			local s = fitScale.Scale
			local halfX, halfY = L.W * s / 2, L.H * s / 2
			local cx = math.clamp(startPos.X.Scale * v.X + startPos.X.Offset + delta.X, halfX, math.max(v.X - halfX, halfX))
			local cy = math.clamp(startPos.Y.Scale * v.Y + startPos.Y.Offset + delta.Y, halfY, math.max(v.Y - halfY, halfY))
			holder.Position = UDim2.fromScale(cx / v.X, cy / v.Y)
		end,
	})
end

-- ---- launcher orb (draggable, snaps to the nearest side)
local orb = new("Frame", {
	Name = "Launcher",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.94, 0.42),
	Size = UDim2.fromOffset(54, 54),
	Visible = false,
	ZIndex = 20,
	Parent = gui,
})
local orbScale = new("UIScale", { Scale = 0, Parent = orb })
new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 3),
	Size = UDim2.new(1, 10, 1, 10),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.75,
	Parent = orb,
}, { corner(1000) })
local orbRing = new("Frame", { Size = UDim2.fromScale(1, 1), Parent = orb }, { corner(1000) })
local orbStroke = new("UIStroke", {
	Thickness = 2.5,
	Color = C.white,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Parent = orbRing,
})
local orbGrad = Theme.grad(orbStroke, 0, "loop")
local orbDisc = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -8, 1, -8),
	BackgroundColor3 = Color3.fromRGB(14, 10, 26),
	BackgroundTransparency = 0,
	Parent = orb,
}, { corner(1000) })
local orbLogo = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(30, 30),
	Image = CONFIG.Logo,
	ScaleType = Enum.ScaleType.Fit,
	Parent = orbDisc,
})
local orbFallback = new("TextLabel", {
	Text = "A",
	FontFace = F.Black,
	TextSize = 24,
	TextColor3 = C.white,
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	Parent = orbDisc,
})
Theme.grad(orbFallback, 45)
task.delay(3, function()
	if orbLogo.Parent and not orbLogo.IsLoaded then
		orbLogo.Visible = false
		orbFallback.Visible = true
	end
end)
local orbHit = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = orb })
local orbLoops = {}
function UI.startOrbLoops()
	for _, t in ipairs(orbLoops) do
		pcall(function()
			t:Cancel()
		end)
	end
	table.clear(orbLoops)
	if Fx.reduced then
		return
	end
	orbLoops[1] = loopTween(
		orbGrad,
		TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1),
		{ Rotation = 360 }
	)
	orbLoops[2] = loopTween(
		orbStroke,
		TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Thickness = 3.6 }
	)
end

do
	local startPos
	makeDraggable(orbHit, {
		threshold = 7,
		onBegin = function()
			startPos = orb.Position
			tween(orbScale, 0.1, { Scale = 0.92 }, Enum.EasingStyle.Quad)
		end,
		onMove = function(delta)
			local v = viewportOf(gui)
			local half = 27
			local cx = math.clamp(startPos.X.Scale * v.X + delta.X, half, v.X - half)
			local cy = math.clamp(startPos.Y.Scale * v.Y + delta.Y, half, v.Y - half)
			orb.Position = UDim2.fromScale(cx / v.X, cy / v.Y)
		end,
		onEnd = function(moved)
			tween(orbScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			if not moved then
				UI.toggle()
				return
			end
			local v = viewportOf(gui)
			local cx = orb.Position.X.Scale * v.X
			local goal = cx < v.X / 2 and 37 or v.X - 37
			tween(orb, 0.45, { Position = UDim2.fromScale(goal / v.X, orb.Position.Y.Scale) }, Enum.EasingStyle.Back)
		end,
	})
end

-- ---- open / close
function UI.open()
	if UI.state == "open" then
		return
	end
	UI.state = "open"
	UI.layout()
	holder.Visible = true
	popScale.Scale = 0.9
	win.GroupTransparency = 1
	edge.Transparency = 1
	tween(popScale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(win, 0.38, { GroupTransparency = 0 }, Enum.EasingStyle.Sine)
	tween(edge, 0.5, { Transparency = 0.4 })
	tween(shadowA, 0.5, { BackgroundTransparency = 0.84 })
	tween(shadowB, 0.5, { BackgroundTransparency = 0.93 })
	tween(orbScale, 0.2, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.22, function()
		if UI.state == "open" then
			orb.Visible = false
		end
	end)
end

function UI.close()
	if UI.state ~= "open" then
		return
	end
	UI.state = "closed"
	UI.closeSheet()
	pcall(function()
		cmdBox:ReleaseFocus()
	end)
	tween(popScale, 0.24, { Scale = 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(win, 0.24, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
	tween(edge, 0.24, { Transparency = 1 })
	tween(shadowA, 0.24, { BackgroundTransparency = 1 })
	tween(shadowB, 0.24, { BackgroundTransparency = 1 })
	orb.Visible = true
	tween(orbScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.26, function()
		if UI.state == "closed" then
			holder.Visible = false
		end
	end)
end

function UI.toggle()
	if UI.state == "open" then
		UI.close()
	else
		UI.open()
	end
end
closeBtn.Activated:Connect(UI.close)

function UI.setReduced(on, fromUser)
	Fx.reduced = on and true or false
	shared.AuroraLowGfx = Fx.reduced
	if fromUser then
		Store.set("Reduced", Fx.reduced)
	end
	startLoops()
	UI.startOrbLoops()
	ambient.Visible = not Fx.reduced
	if UI.reducedSwitch then
		UI.reducedSwitch.set(Fx.reduced, true)
	end
end

-- ---- toasts
local toastHost = new("Frame", {
	Name = "Toasts",
	Size = UDim2.fromOffset(320, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	ZIndex = 30,
	Parent = gui,
}, { listLayout(Enum.FillDirection.Vertical, 8) })
local toastList = {}
local toastOrder = 0

function UI.placeToasts()
	local v = viewportOf(gui)
	local w = math.min(320, v.X - 24)
	local narrow = v.X < 520
	local right = Sys.notifyCfg.side ~= "Left"
	toastHost.Size = UDim2.fromOffset(w, 0)
	local ax = narrow and 0.5 or (right and 1 or 0)
	toastHost.AnchorPoint = Vector2.new(ax, 0)
	toastHost.Position = UDim2.new(ax, narrow and 0 or (right and -12 or 12), 0, 12)
	local layout = toastHost:FindFirstChildOfClass("UIListLayout")
	layout.HorizontalAlignment = narrow and Enum.HorizontalAlignment.Center
		or (right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left)
end

local function dismissToast(entry)
	if entry.gone then
		return
	end
	entry.gone = true
	for i, e in ipairs(toastList) do
		if e == entry then
			table.remove(toastList, i)
			break
		end
	end
	local right = entry.right
	tween(entry.card, 0.28, { GroupTransparency = 1, Position = UDim2.fromOffset((right and 1 or -1) * (entry.width + 30), 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.delay(0.22, function()
		if entry.wrap.Parent then
			tween(entry.wrap, 0.25, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quint)
		end
	end)
	task.delay(0.5, function()
		if entry.wrap.Parent then
			entry.wrap:Destroy()
		end
	end)
end

function UI.toast(title, text, kind)
	if not alive then
		return
	end
	kind = kind or "info"
	local color = kind == "success" and C.good or kind == "error" and C.bad or kind == "warn" and C.warn or Theme.A
	local right = Sys.notifyCfg.side ~= "Left"
	local v = viewportOf(gui)
	local width = math.min(320, v.X - 24)
	local message = tostring(text or "")
	local hasTitle = type(title) == "string" and title ~= ""

	local params = Instance.new("GetTextBoundsParams")
	params.Text = message
	params.Font = F.Med
	params.Size = 13
	params.Width = width - 44
	local ok, bounds = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	local textH = ok and bounds.Y or (math.ceil(#message / 34) * 17)
	local height = math.max(46, textH + 26 + (hasTitle and 18 or 0))

	toastOrder += 1
	local wrap = new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = toastOrder,
		Parent = toastHost,
	})
	local card = new("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset((right and 1 or -1) * (width + 30), 0),
		GroupTransparency = 1,
		Parent = wrap,
	}, { corner(12) })
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0,
		Parent = card,
	}, {
		new("UIGradient", {
			Rotation = 20,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 20, 54)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 9, 22)),
			}),
		}),
	})
	local frame = new("Frame", { Size = UDim2.fromScale(1, 1), Parent = card }, { corner(12) })
	new("UIStroke", {
		Color = color,
		Transparency = 0.55,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})
	new("Frame", {
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(0, 3, 1, -20),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		Parent = card,
	}, { corner(2) })
	if hasTitle then
		new("TextLabel", {
			Text = title,
			FontFace = F.Bold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(22, 9),
			Size = UDim2.new(1, -34, 0, 17),
			Parent = card,
		})
	end
	new("TextLabel", {
		Text = message,
		FontFace = F.Med,
		TextSize = 13,
		TextColor3 = hasTitle and C.sub or C.text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = hasTitle and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		Position = UDim2.fromOffset(22, hasTitle and 27 or 0),
		Size = UDim2.new(1, -34, 1, hasTitle and -34 or 0),
		Parent = card,
	})
	local life = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.45,
		Parent = card,
	})
	local tap = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = card })

	local entry = { wrap = wrap, card = card, right = right, width = width }
	toastList[#toastList + 1] = entry
	tap.Activated:Connect(function()
		dismissToast(entry)
	end)
	if #toastList > 4 then
		dismissToast(toastList[1])
	end
	tween(card, 0.5, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
	local duration = math.max(tonumber(Sys.notifyCfg.duration) or 3.5, 1)
	TweenService:Create(life, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }):Play()
	task.delay(duration, function()
		dismissToast(entry)
	end)
end

Sys.notify = function(title, text, kind)
	UI.toast(title, text, kind)
end

-- ---- keyboard (touch): lift the window above the on-screen keyboard
do
	local saved
	local function adjust()
		local v = viewportOf(gui)
		if UI.state ~= "open" then
			return
		end
		if UserInputService.OnScreenKeyboardVisible then
			saved = saved or holder.Position
			local kb = UserInputService.OnScreenKeyboardSize.Y
			local availY = math.max(v.Y - kb, 120)
			local halfY = L.H * fitScale.Scale / 2
			local cy = math.max(halfY + 6, availY / 2)
			if halfY * 2 <= availY then
				cy = availY / 2
			end
			tween(holder, 0.3, { Position = UDim2.new(saved.X.Scale, 0, 0, cy) })
		elseif saved then
			tween(holder, 0.3, { Position = saved })
			saved = nil
		end
	end
	keep(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(adjust))
end

keep(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	UI.layout()
	UI.placeToasts()
end))

keep(UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local ok, key = pcall(function()
		return Enum.KeyCode[Store.data.ToggleKey or "RightShift"]
	end)
	if ok and input.KeyCode == key then
		UI.toggle()
	end
end))

gui.Destroying:Once(function()
	alive = false
	for _, conn in ipairs(Conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Conns)
end)

UI.layout()
UI.placeToasts()
tabs.set("Commands", false)
UI.setReduced(Fx.reduced, false)
print("[Aurora] boot: window built")

-- ============================================================ command engine
-- The registry and commands below are the original ones. Only the row/badge code was replaced
-- by Engine.onState, which the Aurora list listens to.
local Engine = { commands = {}, byName = {} }

local function buildEngine()
		local Lighting = game:GetService("Lighting")
		local TeleportService = game:GetService("TeleportService")
		local VirtualUser = game:GetService("VirtualUser")

		local function report(msg)
			UI.status(msg)
		end

		-- ============================== registry ==============================
		local commands, byName = Engine.commands, Engine.byName

		local function register(def)
			def.kind = def.kind or "action"
			def.usage = def.usage or ""
			def.aliases = def.aliases or {}
			def.active = false
			-- per-command settings: cfg holds the current values, argKey names the setting a typed first argument overrides
			def.cfg = {}
			for _, s in ipairs(def.settings or {}) do
				def.cfg[s.key] = s.default
			end
			if def.argKey and def.on then
				local inner, key = def.on, def.argKey
				def.on = function(args)
					if args[1] == nil then
						args = { tostring(def.cfg[key]) }
					end
					return inner(args)
				end
			end
			commands[#commands + 1] = def
			byName[def.name] = def
			for _, alias in ipairs(def.aliases) do
				byName[alias] = def
			end
		end

		local function refreshRow(def)
			if Engine.onState then
				pcall(Engine.onState, def)
			end
		end

		local function setToggle(def, on, args)
			if on then
				if def.active then
					pcall(def.off)
				end
				def.args = args or {}
				def.active = true
				local ok, res = pcall(def.on, def.args)
				if not ok then
					def.active = false
					pcall(def.off)
					refreshRow(def)
					return false, def.name .. ": " .. tostring(res)
				end
				refreshRow(def)
				return true, type(res) == "string" and res or (def.name .. " on")
			end
			if def.active then
				def.active = false
				pcall(def.off)
			end
			refreshRow(def)
			return true, def.name .. " off"
		end

		local function execute(line)
			line = string.gsub(tostring(line or ""), "^[%s;:!]+", "")
			local parts = {}
			for word in string.gmatch(line, "%S+") do
				parts[#parts + 1] = word
			end
			if #parts == 0 then
				return false, "empty command"
			end
			local word = string.lower(table.remove(parts, 1))
			local def = byName[word]
			local negate = false
			if not def and string.sub(word, 1, 2) == "un" then
				local base = byName[string.sub(word, 3)]
				if base and base.kind == "toggle" then
					def, negate = base, true
				end
			end
			if not def then
				report("Unknown command '" .. word .. "' - type cmds")
				if Sys.notify then
					Sys.notify(nil, "Unknown command '" .. word .. "'.", "error")
				end
				return false, "unknown command"
			end

			local ok, msg
			if def.kind == "toggle" then
				if negate then
					ok, msg = setToggle(def, false)
				elseif #parts > 0 then
					ok, msg = setToggle(def, true, parts)
				else
					ok, msg = setToggle(def, not def.active, parts)
				end
			else
				local good, res = pcall(def.run, parts)
				ok = good
				msg = good and (type(res) == "string" and res or (def.name .. " done")) or (def.name .. ": " .. tostring(res))
			end
			report(msg)
			if Sys.notify and not def.silent then
				local kind = "error"
				if ok then
					kind = (def.kind == "toggle" and not def.active) and "info" or "success"
				end
				Sys.notify(nil, msg, kind)
			end
			return ok, msg
		end

		-- ============================== helpers ==============================
		local function getHum()
			local char = LocalPlayer.Character
			return char and char:FindFirstChildOfClass("Humanoid")
		end

		local function getRoot()
			local char = LocalPlayer.Character
			if not char then
				return nil
			end
			return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
		end

		local function findPlayer(query)
			query = string.lower(tostring(query or ""))
			if query == "" then
				return nil
			end
			local best
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local n, d = string.lower(plr.Name), string.lower(plr.DisplayName)
					if n == query or d == query then
						return plr
					end
					if not best and (string.sub(n, 1, #query) == query or string.sub(d, 1, #query) == query) then
						best = plr
					end
				end
			end
			return best
		end

		-- movement input: three sources, the strongest one wins.
		-- 1) PlayerModule ControlModule  2) Humanoid.MoveDirection  3) WASD
		-- The ControlModule is retried every 2s instead of being cached as "failed" forever,
		-- and a live-but-silent ControlModule (game disabled it) no longer hides the other sources.
		local controls, controlsTriedAt = nil, -10
		local function getControls()
			if controls then
				return controls
			end
			if os.clock() - controlsTriedAt < 2 then
				return nil
			end
			controlsTriedAt = os.clock()
			pcall(function()
				local scripts = LocalPlayer:FindFirstChild("PlayerScripts")
				local mod = scripts and scripts:FindFirstChild("PlayerModule")
				if mod then
					local got = require(mod):GetControls()
					if got then
						controls = got
					end
				end
			end)
			return controls
		end

		-- returns camera-relative input (x = right, z = backward, so forward is negative z) and the source name
		local function readMove(hum, cam)
			local bestV, bestSrc, bestMag = Vector3.zero, "none", 0.01
			local c = getControls()
			if c then
				local ok, v = pcall(function()
					return c:GetMoveVector()
				end)
				if ok and typeof(v) == "Vector3" and v.Magnitude > bestMag then
					bestV, bestSrc, bestMag = v, "ControlModule", v.Magnitude
				end
			end
			if hum and cam then
				local md = hum.MoveDirection
				local look = cam.CFrame.LookVector
				local flat = Vector3.new(look.X, 0, look.Z)
				if md.Magnitude > bestMag and flat.Magnitude > 0.01 then
					local o = CFrame.lookAt(Vector3.zero, flat.Unit):VectorToObjectSpace(md)
					bestV, bestSrc, bestMag = Vector3.new(o.X, 0, o.Z), "MoveDirection", md.Magnitude
				end
			end
			local kx = (UserInputService:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UserInputService:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
			local kz = (UserInputService:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (UserInputService:IsKeyDown(Enum.KeyCode.W) and 1 or 0)
			if (kx ~= 0 or kz ~= 0) and bestMag < 1 then
				bestV, bestSrc = Vector3.new(kx, 0, kz).Unit, "keyboard"
			end
			return bestV, bestSrc
		end

		-- ============================== commands ==============================
		-- 1. fly
		do
			local st = {}
			register({
				name = "fly", usage = "[speed]", desc = "Fly with the camera. Space up, Ctrl down",
				argKey = "speed",
				settings = {
					{ key = "speed", label = "Fly speed", type = "number", default = 60, min = 1, max = 1000 },
					{ key = "mode", label = "Mode", type = "choice", options = { "Velocity", "CFrame", "Normal" }, default = "Velocity" },
				},
				kind = "toggle", perChar = true,
				on = function(args)
					local speed = math.clamp(tonumber(args[1]) or 60, 1, 1000)
					-- Velocity: BodyVelocity + BodyGyro + PlatformStand
					-- CFrame:   moves the root by speed * dt, velocity zeroed, PlatformStand
					-- Normal:   AssemblyLinearVelocity only, no BodyMovers, no PlatformStand
					local mode = byName.fly.cfg.mode
					local hum, root = getHum(), getRoot()
					if not hum or not root then
						error("no character yet", 0)
					end

					-- the game may delete BodyMovers or reset PlatformStand mid-round, so both are re-asserted every frame
					local function ensureMovers()
						if not st.bv or st.bv.Parent ~= root then
							if st.bv then
								pcall(function()
									st.bv:Destroy()
								end)
							end
							local bv = Instance.new("BodyVelocity")
							bv.Name = "AuroraFlyVelocity"
							bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
							bv.Velocity = Vector3.zero
							bv.Parent = root
							st.bv = bv
						end
						if not st.bg or st.bg.Parent ~= root then
							if st.bg then
								pcall(function()
									st.bg:Destroy()
								end)
							end
							local bg = Instance.new("BodyGyro")
							bg.Name = "AuroraFlyGyro"
							bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
							bg.P = 9e4
							bg.CFrame = root.CFrame
							bg.Parent = root
							st.bg = bg
						end
					end

					local stand = mode ~= "Normal"
					if mode == "Velocity" then
						ensureMovers()
					end
					if stand then
						hum.PlatformStand = true
					end
					st.src = "none"
					st.upUntil = 0
					-- the mobile jump button has no key, JumpRequest is the only signal it gives
					st.jumpConn = UserInputService.JumpRequest:Connect(function()
						st.upUntil = os.clock() + 0.25
					end)
					st.conn = RunService.Heartbeat:Connect(function(dt)
						local cam = Workspace.CurrentCamera
						if not cam or not root.Parent or hum.Health <= 0 then
							return
						end
						if mode == "Velocity" then
							ensureMovers()
						end
						if stand and not hum.PlatformStand then
							hum.PlatformStand = true
						end
						local input, src = readMove(hum, cam)
						if src ~= "none" and src ~= st.src then
							st.src = src
							report("fly on, " .. mode .. ", speed " .. speed .. " | input: " .. src)
						end
						local look = cam.CFrame.LookVector
						local v = look * (-input.Z) + cam.CFrame.RightVector * input.X
						if UserInputService:IsKeyDown(Enum.KeyCode.Space) or os.clock() < st.upUntil then
							v += Vector3.yAxis
						end
						if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
							v -= Vector3.yAxis
						end
						if v.Magnitude > 1 then
							v = v.Unit
						end
						local flat = Vector3.new(look.X, 0, look.Z)
						if mode == "Velocity" then
							st.bv.Velocity = v * speed
							root.AssemblyLinearVelocity = v * speed
							if flat.Magnitude > 0.01 then
								st.bg.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
							end
						elseif mode == "CFrame" then
							root.AssemblyLinearVelocity = Vector3.zero
							root.AssemblyAngularVelocity = Vector3.zero
							local pos = root.Position + v * speed * dt
							if flat.Magnitude > 0.01 then
								root.CFrame = CFrame.lookAt(pos, pos + flat)
							else
								root.CFrame = root.CFrame.Rotation + pos
							end
						else
							root.AssemblyLinearVelocity = v * speed
						end
					end)
					return "fly on, " .. mode .. ", speed " .. speed
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					if st.jumpConn then
						st.jumpConn:Disconnect()
						st.jumpConn = nil
					end
					if st.bv then
						st.bv:Destroy()
						st.bv = nil
					end
					if st.bg then
						st.bg:Destroy()
						st.bg = nil
					end
					local hum, root = getHum(), getRoot()
					if hum then
						hum.PlatformStand = false
					end
					if root then
						root.AssemblyLinearVelocity = Vector3.zero
					end
				end,
			})
		end

		-- 1b. flyjump: mid-air jump with no cooldown, hold jump to keep rising
		do
			local st = {}
			register({
				name = "flyjump", aliases = { "fj" }, usage = "[power]", desc = "Jump in mid-air with no cooldown. Hold to rise",
				argKey = "power",
				settings = {
					{ key = "power", label = "Jump power", type = "number", default = 50, min = 1, max = 500 },
				},
				kind = "toggle", perChar = true,
				on = function(args)
					local power = math.clamp(tonumber(args[1]) or 50, 1, 500)
					if not getHum() or not getRoot() then
						error("no character yet", 0)
					end
					st.pulseUntil = 0
					st.jumpConn = UserInputService.JumpRequest:Connect(function()
						st.pulseUntil = os.clock() + 0.2
					end)
					st.conn = RunService.Heartbeat:Connect(function()
						local r = getRoot()
						if not r or not r.Parent then
							return
						end
						if UserInputService:IsKeyDown(Enum.KeyCode.Space) or os.clock() < st.pulseUntil or (getHum() and getHum().Jump) then
							local vel = r.AssemblyLinearVelocity
							r.AssemblyLinearVelocity = Vector3.new(vel.X, power, vel.Z)
						end
					end)
					return "flyjump on, power " .. power
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					if st.jumpConn then
						st.jumpConn:Disconnect()
						st.jumpConn = nil
					end
				end,
			})
		end

		-- 1c. invisible: the root is sent far below the map for the replication step only
		-- Frame order: RenderStepped -> physics -> Heartbeat -> network send.
		--   Heartbeat:               save the real CFrame, move the root down (this is what gets replicated)
		--   RenderStepped (First):   put the root back before physics and the camera run next frame
		-- Your own client never simulates or renders from the hidden position, so no CameraOffset is needed.
		-- The restore is a bound step instead of RenderStepped:Wait() inside Heartbeat, which stacked a
		-- waiting thread per frame. Movement another script applied while hidden is carried over on restore.
		do
			local st = { origT = {} }

			local function hiddenY()
				local floorY = Workspace.FallenPartsDestroyHeight
				if byName.invisible.cfg.depth == "Deep" or floorY < -1e6 then
					return -200000
				end
				return floorY + 30
			end

			local function restore()
				local r = st.root
				if st.saved and r and r.Parent then
					r.CFrame = st.saved + (r.Position - st.down)
				end
				st.saved = nil
			end

			register({
				name = "invisible", aliases = { "invis", "ghost" }, desc = "Hide from other players (you stay visible to yourself)",
				settings = {
					{ key = "depth", label = "Depth", type = "choice", options = { "Safe", "Deep" }, default = "Safe" },
					{ key = "ghost", label = "Self fade", type = "number", default = 0.5, min = 0, max = 1 },
				},
				kind = "toggle", perChar = true,
				on = function()
					local hum, root = getHum(), getRoot()
					if not hum or not root then
						error("no character yet", 0)
					end
					local ghost = math.clamp(tonumber(byName.invisible.cfg.ghost) or 0.5, 0, 1)
					st.origT = {}
					for _, d in ipairs(hum.Parent:GetDescendants()) do
						if d:IsA("BasePart") and d ~= root and d.Transparency < 1 then
							st.origT[d] = d.Transparency
							d.Transparency = math.max(d.Transparency, ghost)
						end
					end
					st.saved = nil
					pcall(RunService.UnbindFromRenderStep, RunService, "AuroraInvisible")
					RunService:BindToRenderStep("AuroraInvisible", Enum.RenderPriority.First.Value, restore)
					st.hb = RunService.Heartbeat:Connect(function()
						local h, r = getHum(), getRoot()
						if not h or not r or not r.Parent or h.Health <= 0 or h.Sit then
							return
						end
						if st.saved then
							return
						end
						st.root = r
						st.saved = r.CFrame
						local p = r.Position
						st.down = Vector3.new(p.X, hiddenY(), p.Z)
						r.CFrame = r.CFrame.Rotation + st.down
					end)
					return "invisible on, " .. byName.invisible.cfg.depth
				end,
				off = function()
					if st.hb then
						st.hb:Disconnect()
						st.hb = nil
					end
					pcall(RunService.UnbindFromRenderStep, RunService, "AuroraInvisible")
					restore()
					for part, t in pairs(st.origT) do
						if part.Parent then
							part.Transparency = t
						end
					end
					st.origT = {}
				end,
			})
		end

		-- 2. bhop
		do
			local st = {}
			register({
				name = "bhop", usage = "[speed]", desc = "Hold jump to bunny hop, optional WalkSpeed",
				kind = "toggle", perChar = true,
				on = function(args)
					local hum = getHum()
					if not hum then
						error("no character yet", 0)
					end
					local want = tonumber(args[1])
					if want then
						want = math.clamp(want, 0, 1000)
					end
					st.orig = hum.WalkSpeed
					st.conn = RunService.Heartbeat:Connect(function()
						local h = getHum()
						if not h or h.Health <= 0 then
							return
						end
						if want and h.WalkSpeed ~= want then
							h.WalkSpeed = want
						end
						if h.FloorMaterial ~= Enum.Material.Air
							and (UserInputService:IsKeyDown(Enum.KeyCode.Space) or h.Jump) then
							h:ChangeState(Enum.HumanoidStateType.Jumping)
						end
					end)
					return want and ("bhop on, walkspeed " .. want) or "bhop on - hold jump"
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					local h = getHum()
					if h and st.orig then
						h.WalkSpeed = st.orig
					end
					st.orig = nil
				end,
			})
		end

		-- 3. equiptools
		register({
			name = "equiptools", aliases = { "equipall" }, desc = "Equip every tool in your backpack",
			run = function()
				local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
				local char = LocalPlayer.Character
				if not backpack or not char then
					error("no backpack or character", 0)
				end
				local n = 0
				for _, item in ipairs(backpack:GetChildren()) do
					if item:IsA("Tool") then
						item.Parent = char
						n += 1
					end
				end
				return "equipped " .. n .. " tool(s)"
			end,
		})

		-- 4. spin
		do
			local st = {}
			register({
				name = "spin", usage = "[speed]", desc = "Spin your character around",
				argKey = "speed", settings = { { key = "speed", label = "Spin speed", type = "number", default = 20, min = -500, max = 500 } },
				kind = "toggle", perChar = true,
				on = function(args)
					local speed = math.clamp(tonumber(args[1]) or 20, -500, 500)
					local root = getRoot()
					if not root then
						error("no character yet", 0)
					end
					local bav = Instance.new("BodyAngularVelocity")
					bav.Name = "AuroraSpin"
					bav.MaxTorque = Vector3.new(0, 1e9, 0)
					bav.P = 1e5
					bav.AngularVelocity = Vector3.new(0, speed, 0)
					bav.Parent = root
					st.bav = bav
					return "spin on, speed " .. speed
				end,
				off = function()
					if st.bav then
						st.bav:Destroy()
						st.bav = nil
					end
				end,
			})
		end

		-- 5. noclip
		do
			local st = { touched = {}, parts = {} }

			-- the part list is cached and kept in sync by events, so the per-frame loop allocates nothing;
			-- the old version called GetDescendants() on every Stepped, which is where the lag came from
			local function track(inst)
				if inst:IsA("BasePart") then
					st.parts[inst] = true
				end
			end

			local function unbind()
				if st.addConn then
					st.addConn:Disconnect()
					st.addConn = nil
				end
				if st.remConn then
					st.remConn:Disconnect()
					st.remConn = nil
				end
				table.clear(st.parts)
			end

			local function bind(char)
				unbind()
				if not char then
					return
				end
				for _, d in ipairs(char:GetDescendants()) do
					track(d)
				end
				st.addConn = char.DescendantAdded:Connect(track)
				st.remConn = char.DescendantRemoving:Connect(function(d)
					st.parts[d] = nil
					st.touched[d] = nil
				end)
			end

			register({
				name = "noclip", desc = "Walk through walls", kind = "toggle",
				on = function()
					bind(LocalPlayer.Character)
					st.charConn = LocalPlayer.CharacterAdded:Connect(bind)
					st.conn = RunService.Stepped:Connect(function()
						for part in pairs(st.parts) do
							if part.CanCollide then
								st.touched[part] = true
								part.CanCollide = false
							end
						end
					end)
					return "noclip on"
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					if st.charConn then
						st.charConn:Disconnect()
						st.charConn = nil
					end
					unbind()
					for part in pairs(st.touched) do
						if part.Parent then
							part.CanCollide = true
						end
					end
					st.touched = {}
				end,
			})
		end

		-- 6. speed
		-- Normal:   sets WalkSpeed and re-asserts it on the property signal, Stepped and Heartbeat
		--           (games that reset WalkSpeed every frame lose the fight)
		-- CFrame:   leaves WalkSpeed alone, adds (speed - WalkSpeed) * dt of movement along the input direction every frame
		-- Teleport: the same distance, applied in hops every "step" seconds
		-- CFrame and Teleport do not depend on WalkSpeed, so they work where the game controls it
		do
			local st = {}

			-- horizontal world-space move direction, from MoveDirection first, then the ControlModule / keys
			local function worldMove(hum)
				local md = hum.MoveDirection
				if md.Magnitude > 0.01 then
					return md
				end
				local cam = Workspace.CurrentCamera
				if not cam then
					return Vector3.zero
				end
				local input = readMove(hum, cam)
				if input.Magnitude < 0.01 then
					return Vector3.zero
				end
				local look, right = cam.CFrame.LookVector, cam.CFrame.RightVector
				local f = Vector3.new(look.X, 0, look.Z)
				local r = Vector3.new(right.X, 0, right.Z)
				if f.Magnitude < 0.01 or r.Magnitude < 0.01 then
					return Vector3.zero
				end
				local d = f.Unit * (-input.Z) + r.Unit * input.X
				return d.Magnitude > 1 and d.Unit or d
			end

			register({
				name = "speed", aliases = { "walkspeed", "ws" }, usage = "[n]", desc = "Set speed (CFrame, Teleport or Normal)",
				argKey = "value",
				settings = {
					{ key = "value", label = "Speed", type = "number", default = 50, min = 0, max = 1000 },
					{ key = "mode", label = "Mode", type = "choice", options = { "CFrame", "Teleport", "Normal" }, default = "Normal" },
					{ key = "step", label = "Teleport step (s)", type = "number", default = 0.1, min = 0.02, max = 1 },
				},
				kind = "toggle", perChar = true,
				on = function(args)
					local want = math.clamp(tonumber(args[1]) or 50, 0, 1000)
					local cfg = byName.speed.cfg
					local mode = cfg.mode
					local step = math.clamp(tonumber(cfg.step) or 0.1, 0.02, 1)
					local hum = getHum()
					if not hum then
						error("no character yet", 0)
					end

					if mode == "Normal" then
						st.orig = hum.WalkSpeed
						hum.WalkSpeed = want
						local function hold()
							local h = getHum()
							if h and h.WalkSpeed ~= want then
								h.WalkSpeed = want
							end
						end
						st.sig = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(hold)
						st.conn = RunService.Stepped:Connect(hold)
						st.conn2 = RunService.Heartbeat:Connect(hold)
						return "speed " .. want .. ", Normal"
					end

					st.acc = 0
					st.conn = RunService.Heartbeat:Connect(function(dt)
						local h, r = getHum(), getRoot()
						if not h or not r or h.Health <= 0 or h.Sit then
							return
						end
						local dir = worldMove(h)
						if dir.Magnitude < 0.01 then
							st.acc = 0
							return
						end
						-- only the part the game's own WalkSpeed does not already cover
						local extra = math.max(want - h.WalkSpeed, 0)
						if extra <= 0 then
							return
						end
						if mode == "CFrame" then
							r.CFrame = r.CFrame + dir * extra * dt
						else
							st.acc += dt
							if st.acc >= step then
								r.CFrame = r.CFrame + dir * extra * st.acc
								st.acc = 0
							end
						end
					end)
					return "speed " .. want .. ", " .. mode
				end,
				off = function()
					for _, key in ipairs({ "sig", "conn", "conn2" }) do
						if st[key] then
							st[key]:Disconnect()
							st[key] = nil
						end
					end
					local h = getHum()
					if h and st.orig then
						h.WalkSpeed = st.orig
					end
					st.orig = nil
				end,
			})
		end

		-- 7. jumppower
		do
			local st = {}
			register({
				name = "jumppower", aliases = { "jp" }, usage = "[n]", desc = "Set JumpPower (default 100)",
				argKey = "value", settings = { { key = "value", label = "JumpPower", type = "number", default = 100, min = 0, max = 1000 } },
				kind = "toggle", perChar = true,
				on = function(args)
					local want = math.clamp(tonumber(args[1]) or 100, 0, 1000)
					local hum = getHum()
					if not hum then
						error("no character yet", 0)
					end
					st.origPower, st.origUse = hum.JumpPower, hum.UseJumpPower
					hum.UseJumpPower = true
					hum.JumpPower = want
					st.conn = RunService.Heartbeat:Connect(function()
						local h = getHum()
						if h then
							if not h.UseJumpPower then
								h.UseJumpPower = true
							end
							if h.JumpPower ~= want then
								h.JumpPower = want
							end
						end
					end)
					return "jumppower " .. want
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					local h = getHum()
					if h and st.origPower then
						h.UseJumpPower = st.origUse
						h.JumpPower = st.origPower
					end
					st.origPower, st.origUse = nil, nil
				end,
			})
		end

		-- 8. infjump: one mid-air jump per press, at most one per cooldown
		-- The jump is applied directly (state change plus upward velocity at your JumpPower), because
		-- ChangeState(Jumping) alone is ignored while airborne. Presses are read from JumpRequest and from the
		-- rising edge of Humanoid.Jump, since JumpRequest does not re-fire while the mobile button stays down.
		do
			local st = {}
			register({
				name = "infjump", aliases = { "ij" }, usage = "[cooldown]", desc = "Jump again in mid-air",
				argKey = "cooldown",
				settings = {
					{ key = "cooldown", label = "Cooldown (s)", type = "number", default = 0.1, min = 0, max = 10 },
				},
				kind = "toggle",
				on = function(args)
					local cd = math.clamp(tonumber(args[1]) or 0.1, 0, 10)
					st.last = -10
					st.prevJump = false
					local function doJump()
						local now = os.clock()
						if now - st.last < cd then
							return
						end
						local h, r = getHum(), getRoot()
						if not h or not r or h.Health <= 0 then
							return
						end
						st.last = now
						h:ChangeState(Enum.HumanoidStateType.Jumping)
						local power = h.UseJumpPower and h.JumpPower or math.sqrt(2 * Workspace.Gravity * h.JumpHeight)
						local v = r.AssemblyLinearVelocity
						r.AssemblyLinearVelocity = Vector3.new(v.X, power, v.Z)
					end
					st.conn = UserInputService.JumpRequest:Connect(doJump)
					st.poll = RunService.Heartbeat:Connect(function()
						local h = getHum()
						local down = h ~= nil and h.Jump
						if down and not st.prevJump then
							doJump()
						end
						st.prevJump = down
					end)
					return "infinite jump on, cooldown " .. cd .. "s"
				end,
				off = function()
					for _, key in ipairs({ "conn", "poll" }) do
						if st[key] then
							st[key]:Disconnect()
							st[key] = nil
						end
					end
				end,
			})
		end

		-- 9. gravity
		do
			local st = {}
			register({
				name = "gravity", aliases = { "grav" }, usage = "[n]", desc = "Set workspace gravity (default 50)",
				argKey = "value", settings = { { key = "value", label = "Gravity", type = "number", default = 50, min = 0, max = 1000 } },
				kind = "toggle",
				on = function(args)
					local want = tonumber(args[1]) or 50
					if st.orig == nil then
						st.orig = Workspace.Gravity
					end
					Workspace.Gravity = want
					return "gravity " .. want
				end,
				off = function()
					if st.orig ~= nil then
						Workspace.Gravity = st.orig
						st.orig = nil
					end
				end,
			})
		end

		-- 10. fov
		do
			local st = {}
			register({
				name = "fov", usage = "[n]", desc = "Set camera field of view (default 100)", kind = "toggle",
				argKey = "value", settings = { { key = "value", label = "Field of view", type = "number", default = 100, min = 1, max = 120 } },
				on = function(args)
					local want = math.clamp(tonumber(args[1]) or 100, 1, 120)
					local cam = Workspace.CurrentCamera
					if not cam then
						error("no camera", 0)
					end
					if st.orig == nil then
						st.orig = cam.FieldOfView
					end
					st.conn = RunService.RenderStepped:Connect(function()
						local c = Workspace.CurrentCamera
						if c and c.FieldOfView ~= want then
							c.FieldOfView = want
						end
					end)
					return "fov " .. want
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					local cam = Workspace.CurrentCamera
					if cam and st.orig ~= nil then
						cam.FieldOfView = st.orig
					end
					st.orig = nil
				end,
			})
		end

		-- 11. zoom
		register({
			name = "zoom", usage = "[max]", desc = "Raise the camera max zoom distance",
			run = function(args)
				local want = math.max(0.5, tonumber(args[1]) or 100000)
				LocalPlayer.CameraMaxZoomDistance = want
				return "max zoom " .. want
			end,
		})

		-- 12. fullbright
		do
			local st = {}
			local KEYS = { "Brightness", "ClockTime", "FogEnd", "GlobalShadows", "Ambient", "OutdoorAmbient" }
			local WANT = {
				Brightness = 2,
				ClockTime = 14,
				FogEnd = 100000,
				GlobalShadows = false,
				Ambient = Color3.fromRGB(178, 178, 178),
				OutdoorAmbient = Color3.fromRGB(178, 178, 178),
			}
			register({
				name = "fullbright", aliases = { "fb" }, desc = "Remove darkness and fog", kind = "toggle",
				on = function()
					st.saved = {}
					for _, key in ipairs(KEYS) do
						st.saved[key] = Lighting[key]
					end
					st.conn = RunService.Heartbeat:Connect(function()
						for key, value in pairs(WANT) do
							if Lighting[key] ~= value then
								Lighting[key] = value
							end
						end
					end)
					return "fullbright on"
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					for key, value in pairs(st.saved or {}) do
						Lighting[key] = value
					end
					st.saved = nil
				end,
			})
		end

		-- 13. time
		register({
			name = "time", usage = "<0-24>", desc = "Set the time of day (clock hours)",
			run = function(args)
				local hours = tonumber(args[1])
				if not hours or hours < 0 or hours > 24 then
					error("usage: time <0-24>", 0)
				end
				Lighting.ClockTime = hours
				return "time set to " .. hours
			end,
		})

		-- 14. esp
		do
			local st = { tags = {}, conns = {}, charConns = {}, accum = 0, running = false }
			local function untag(plr)
				local t = st.tags[plr]
				if t then
					if t.hl then
						t.hl:Destroy()
					end
					if t.bb then
						t.bb:Destroy()
					end
					st.tags[plr] = nil
				end
			end
			local function tag(plr)
				if plr == LocalPlayer or not st.running then
					return
				end
				local char = plr.Character
				if not char then
					return
				end
				untag(plr)
				local head = char:WaitForChild("Head", 5)
				if not head or not st.running or plr.Character ~= char then
					return
				end
				local hl = Instance.new("Highlight")
				hl.Name = "AuroraESP"
				hl.FillColor = Color3.fromRGB(219, 0, 0)
				hl.FillTransparency = 0.6
				hl.OutlineColor = Color3.new(1, 1, 1)
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.Parent = char
				local bb = Instance.new("BillboardGui")
				bb.Name = "AuroraESPTag"
				bb.Adornee = head
				bb.AlwaysOnTop = true
				bb.Size = UDim2.fromOffset(180, 30)
				bb.StudsOffset = Vector3.new(0, 2.4, 0)
				bb.Parent = head
				local text = Instance.new("TextLabel")
				text.BackgroundTransparency = 1
				text.Size = UDim2.fromScale(1, 1)
				text.Font = Enum.Font.GothamBold
				text.TextSize = 14
				text.TextColor3 = Color3.new(1, 1, 1)
				text.TextStrokeTransparency = 0.4
				text.Text = plr.DisplayName
				text.Parent = bb
				st.tags[plr] = { hl = hl, bb = bb, text = text, head = head }
			end
			local function watch(plr)
				if plr == LocalPlayer or st.charConns[plr] then
					return
				end
				st.charConns[plr] = plr.CharacterAdded:Connect(function()
					task.spawn(tag, plr)
				end)
				task.spawn(tag, plr)
			end
			register({
				name = "esp", desc = "Highlight players with name and distance", kind = "toggle",
				on = function()
					st.running = true
					for _, plr in ipairs(Players:GetPlayers()) do
						watch(plr)
					end
					st.conns[#st.conns + 1] = Players.PlayerAdded:Connect(watch)
					st.conns[#st.conns + 1] = Players.PlayerRemoving:Connect(function(plr)
						if st.charConns[plr] then
							st.charConns[plr]:Disconnect()
							st.charConns[plr] = nil
						end
						untag(plr)
					end)
					st.conns[#st.conns + 1] = RunService.Heartbeat:Connect(function(dt)
						st.accum += dt
						if st.accum < 0.25 then
							return
						end
						st.accum = 0
						local root = getRoot()
						for plr, t in pairs(st.tags) do
							if t.head and t.head.Parent and t.text then
								local dist = root and math.floor((t.head.Position - root.Position).Magnitude) or 0
								t.text.Text = string.format("%s [%d]", plr.DisplayName, dist)
							end
						end
					end)
					return "esp on"
				end,
				off = function()
					st.running = false
					for _, conn in ipairs(st.conns) do
						conn:Disconnect()
					end
					st.conns = {}
					for plr, conn in pairs(st.charConns) do
						conn:Disconnect()
						st.charConns[plr] = nil
					end
					for plr in pairs(st.tags) do
						untag(plr)
					end
				end,
			})
		end

		-- 15. tp
		register({
			name = "tp", aliases = { "goto" }, usage = "<player>", desc = "Teleport to a player (name prefix works)",
			run = function(args)
				local target = findPlayer(args[1])
				if not target then
					error("usage: tp <player> - no player matched", 0)
				end
				local theirs = target.Character and (target.Character:FindFirstChild("HumanoidRootPart"))
				local mine = getRoot()
				if not theirs or not mine then
					error("character missing", 0)
				end
				mine.CFrame = theirs.CFrame * CFrame.new(0, 0, 3)
				return "teleported to " .. target.DisplayName
			end,
		})

		-- 16. view
		do
			local st = {}
			register({
				name = "view", aliases = { "spectate" }, usage = "<player>", desc = "Spectate a player",
				kind = "toggle",
				on = function(args)
					local target = findPlayer(args[1])
					if not target then
						error("usage: view <player> - no player matched", 0)
					end
					st.target = target
					st.conn = RunService.RenderStepped:Connect(function()
						local cam = Workspace.CurrentCamera
						local char = st.target and st.target.Character
						local hum = char and char:FindFirstChildOfClass("Humanoid")
						if cam and hum and cam.CameraSubject ~= hum then
							cam.CameraSubject = hum
						end
					end)
					return "viewing " .. target.DisplayName
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
					st.target = nil
					local cam = Workspace.CurrentCamera
					local hum = getHum()
					if cam and hum then
						cam.CameraSubject = hum
					end
				end,
			})
		end

		-- 17. reset
		register({
			name = "reset", aliases = { "die" }, desc = "Reset your character",
			run = function()
				local hum = getHum()
				if not hum then
					error("no character", 0)
				end
				hum.Health = 0
				return "reset"
			end,
		})

		-- 18. refresh
		register({
			name = "refresh", aliases = { "re" }, desc = "Respawn and return to the same spot",
			run = function()
				local hum, root = getHum(), getRoot()
				if not hum or not root then
					error("no character", 0)
				end
				local spot = root.CFrame
				local conn
				conn = LocalPlayer.CharacterAdded:Connect(function(char)
					conn:Disconnect()
					local newRoot = char:WaitForChild("HumanoidRootPart", 10)
					if newRoot then
						task.wait(0.1)
						newRoot.CFrame = spot
					end
				end)
				hum.Health = 0
				return "refreshing at your position"
			end,
		})

		-- 19. rejoin
		register({
			name = "rejoin", aliases = { "rj" }, desc = "Rejoin the current server",
			run = function()
				if #Players:GetPlayers() <= 1 then
					TeleportService:Teleport(game.PlaceId, LocalPlayer)
				else
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
				end
				return "rejoining..."
			end,
		})

		-- 20. serverhop
		register({
			name = "serverhop", aliases = { "hop", "shop" }, desc = "Join another public server of this game",
			run = function()
				local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
				local body
				local fn = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or nil
				if fn then
					local ok, res = pcall(fn, { Url = url, Method = "GET" })
					if ok and type(res) == "table" then
						body = res.Body
					end
				end
				if type(body) ~= "string" then
					local ok, res = pcall(function()
						return game:HttpGet(url)
					end)
					if ok then
						body = res
					end
				end
				if type(body) ~= "string" then
					error("no HTTP function available (request / HttpGet)", 0)
				end
				local data = HttpService:JSONDecode(body)
				local pool = {}
				for _, server in ipairs(data.data or {}) do
					if server.id ~= game.JobId and type(server.playing) == "number" and type(server.maxPlayers) == "number"
						and server.playing < server.maxPlayers then
						pool[#pool + 1] = server.id
					end
				end
				if #pool == 0 then
					error("no other public server found", 0)
				end
				TeleportService:TeleportToPlaceInstance(game.PlaceId, pool[math.random(#pool)], LocalPlayer)
				return "hopping..."
			end,
		})

		-- 21. antiafk
		do
			local st = {}
			register({
				name = "antiafk", aliases = { "afk" }, desc = "Stop the 20 minute idle kick", kind = "toggle",
				on = function()
					st.conn = LocalPlayer.Idled:Connect(function()
						VirtualUser:CaptureController()
						VirtualUser:ClickButton2(Vector2.new())
					end)
					return "anti-afk on"
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
				end,
			})
		end

		-- 22. clicktp
		do
			local st = {}
			register({
				name = "clicktp", aliases = { "ctp" }, desc = "Ctrl + click to teleport (PC)", kind = "toggle",
				on = function()
					st.conn = UserInputService.InputBegan:Connect(function(input, processed)
						if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
							return
						end
						if not UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
							return
						end
						local mouse = LocalPlayer:GetMouse()
						local root = getRoot()
						if root and mouse.Hit then
							root.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 3, 0))
						end
					end)
					return "click teleport on - hold Ctrl and click"
				end,
				off = function()
					if st.conn then
						st.conn:Disconnect()
						st.conn = nil
					end
				end,
			})
		end

		-- 23. freeze
		do
			local st = {}
			register({
				name = "freeze", desc = "Anchor your character in place", kind = "toggle", perChar = true,
				on = function()
					local root = getRoot()
					if not root then
						error("no character yet", 0)
					end
					root.Anchored = true
					st.root = root
					return "frozen"
				end,
				off = function()
					if st.root then
						st.root.Anchored = false
						st.root = nil
					end
				end,
			})
		end

		-- 24. sit
		register({
			name = "sit", desc = "Make your character sit",
			run = function()
				local hum = getHum()
				if not hum then
					error("no character", 0)
				end
				hum.Sit = true
				return "sitting"
			end,
		})

		-- 25. light
		do
			local st = {}
			register({
				name = "light", desc = "Carry a light around (local)", kind = "toggle", perChar = true,
				on = function()
					local root = getRoot()
					if not root then
						error("no character yet", 0)
					end
					local lamp = Instance.new("PointLight")
					lamp.Name = "AuroraLight"
					lamp.Range = 60
					lamp.Brightness = 2
					lamp.Shadows = false
					lamp.Parent = root
					st.lamp = lamp
					return "light on"
				end,
				off = function()
					if st.lamp then
						st.lamp:Destroy()
						st.lamp = nil
					end
				end,
			})
		end

		-- 26. fpscap
		register({
			name = "fpscap", usage = "[n]", desc = "Set the executor FPS cap (default 240)",
			run = function(args)
				if type(setfpscap) ~= "function" then
					error("setfpscap is not available in this executor", 0)
				end
				local want = math.clamp(math.floor(tonumber(args[1]) or 240), 1, 1000)
				setfpscap(want)
				return "fps cap " .. want
			end,
		})

		-- 27. pos
		register({
			name = "pos", aliases = { "position" }, desc = "Show and copy your position",
			run = function()
				local root = getRoot()
				if not root then
					error("no character", 0)
				end
				local p = root.Position
				local text = string.format("%.2f, %.2f, %.2f", p.X, p.Y, p.Z)
				if type(setclipboard) == "function" then
					pcall(setclipboard, text)
				end
				return "position " .. text
			end,
		})

		-- 28. unequiptools
		register({
			name = "unequiptools", aliases = { "unequipall" }, desc = "Put all held tools back in the backpack",
			run = function()
				local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
				local char = LocalPlayer.Character
				if not backpack or not char then
					error("no backpack or character", 0)
				end
				local n = 0
				for _, item in ipairs(char:GetChildren()) do
					if item:IsA("Tool") then
						item.Parent = backpack
						n += 1
					end
				end
				return "unequipped " .. n .. " tool(s)"
			end,
		})

		-- 29. stopall
		register({
			name = "stopall", aliases = { "off" }, desc = "Turn off every active toggle command",
			run = function()
				local n = 0
				for _, def in ipairs(commands) do
					if def.kind == "toggle" and def.active then
						setToggle(def, false)
						n += 1
					end
				end
				return "stopped " .. n .. " command(s)"
			end,
		})

		-- notify: sends a test toast; the gear picks the side and how long it stays
		register({
			name = "notify", aliases = { "toast" }, usage = "[text]", desc = "Test notification. Gear: side and duration",
			silent = true,
			settings = {
				{ key = "side", label = "Side", type = "choice", options = { "Right", "Left" }, default = "Right" },
				{ key = "duration", label = "Duration (s)", type = "number", default = 3.5, min = 1, max = 15 },
			},
			run = function(args)
				local text = #args > 0 and table.concat(args, " ")
					or ("Notifications show at the top " .. string.lower(Sys.notifyCfg.side))
				UI.placeToasts()
				Sys.notify(nil, text, "info")
				return "notification sent"
			end,
		})
		-- the gear and Sys.notify share one table
		byName.notify.cfg = Sys.notifyCfg

		-- lite: reduced effects (same switch as in Settings)
		register({
			name = "lite", desc = "Reduced effects: fewer animations, lighter on weak devices", silent = true,
			run = function()
				UI.setReduced(true, true)
				Sys.notify(nil, "Reduced effects on.", "success")
				return "reduced effects on"
			end,
		})

		-- 30. cmds
		register({
			name = "cmds", aliases = { "help", "commands" }, usage = "[filter]", desc = "Show or filter the command list",
			hidden = true,
			run = function(args)
				local shown = UI.setQuery(args[1] or "")
				return shown .. " of " .. #commands .. " commands"
			end,
		})

		-- chat: ;fly 80 works too
		keep(LocalPlayer.Chatted:Connect(function(msg)
			if string.sub(msg, 1, 1) == ";" then
				execute(string.sub(msg, 2))
			end
		end))

		-- commands that follow the character are re-applied after a respawn
		keep(LocalPlayer.CharacterAdded:Connect(function(char)
			task.spawn(function()
				char:WaitForChild("Humanoid", 10)
				char:WaitForChild("HumanoidRootPart", 10)
				task.wait(0.25)
				for _, def in ipairs(commands) do
					if def.active and def.perChar then
						pcall(def.off)
						local ok, err = pcall(def.on, def.args or {})
						if not ok then
							def.active = false
							refreshRow(def)
							report(def.name .. ": " .. tostring(err))
						end
					end
				end
			end)
		end))

		Engine.execute = execute
		Engine.setToggle = setToggle
		Engine.report = report
		Engine.refreshRow = refreshRow
end

buildEngine()
print("[Aurora] boot: " .. #Engine.commands .. " commands registered")

-- ============================================================ command list + wiring
do
	local commands, byName = Engine.commands, Engine.byName
	local execute = Engine.execute
	local ROW_H = 54
	local filterKind = "all"
	local query = ""

	local function esc(s)
		s = string.gsub(tostring(s), "&", "&amp;")
		s = string.gsub(s, "<", "&lt;")
		s = string.gsub(s, ">", "&gt;")
		return s
	end

	for index, def in ipairs(commands) do
		local gearRoom = def.settings and 40 or 0
		local controlW = def.kind == "toggle" and 44 or 46
		local row = new("TextButton", {
			Name = "Cmd_" .. def.name,
			Text = "",
			Size = UDim2.new(1, 0, 0, ROW_H),
			BackgroundColor3 = C.card,
			BackgroundTransparency = 0.2,
			ClipsDescendants = true,
			LayoutOrder = index,
			Parent = list,
		}, { corner(12) })
		local rowStroke = stroke(C.line, 0.65, 1)
		rowStroke.Parent = row
		local tint = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 1,
			Parent = row,
		}, { corner(12) })
		Theme.grad(tint, 20)
		pressFx(row, 0.985)

		local usage = def.usage ~= "" and ('  <font color="rgb(140,128,176)" size="12">' .. esc(def.usage) .. "</font>") or ""
		new("TextLabel", {
			Name = "Name",
			Text = esc(def.name) .. usage,
			RichText = true,
			FontFace = F.Bold,
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -(controlW + gearRoom + 34), 0, 20),
			ZIndex = 2,
			Parent = row,
		})
		new("TextLabel", {
			Name = "Description",
			Text = def.desc or "",
			FontFace = F.Reg,
			TextSize = 12,
			TextColor3 = C.sub,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(14, 29),
			Size = UDim2.new(1, -(controlW + gearRoom + 34), 0, 16),
			ZIndex = 2,
			Parent = row,
		})

		local ui = { row = row, stroke = rowStroke, tint = tint }
		if def.kind == "toggle" then
			ui.switch = switch(row, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				ZIndex = 2,
			}, false, nil, false)
		else
			local pill = new("Frame", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(46, 26),
				ZIndex = 2,
				Parent = row,
			}, { corner(13) })
			local pillStroke = new("UIStroke", {
				Color = Theme.A,
				Transparency = 0.35,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = pill,
			})
			Theme.bind(pillStroke, "Color", "A")
			local pillText = new("TextLabel", {
				Text = "RUN",
				FontFace = F.Bold,
				TextSize = 11,
				Size = UDim2.fromScale(1, 1),
				Parent = pill,
			})
			Theme.bind(pillText, "TextColor3", "A")
		end

		if def.settings then
			local gear = new("TextButton", {
				Name = "Gear",
				Text = "",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -(12 + controlW + 8), 0.5, 0),
				Size = UDim2.fromOffset(30, 30),
				BackgroundColor3 = C.cardHi,
				BackgroundTransparency = 0.35,
				ZIndex = 3,
				Parent = row,
			}, { corner(9) })
			tuneIcon(gear, 14, C.sub)
			pressFx(gear, 0.9)
			hoverFx(gear, 0.35, 0.05)
			gear.Activated:Connect(function()
				UI.openSettings(def)
			end)
		end

		row.MouseEnter:Connect(function()
			tween(row, 0.15, { BackgroundTransparency = 0.05 })
		end)
		row.MouseLeave:Connect(function()
			tween(row, 0.25, { BackgroundTransparency = 0.2 })
		end)
		row.Activated:Connect(function()
			if string.find(def.usage, "<", 1, true) then
				cmdBox.Text = def.name .. " "
				cmdBox:CaptureFocus()
			else
				execute(def.name)
			end
		end)
		if def.hidden then
			row.Visible = false
		end
		def.ui = ui
	end

	-- accent changed: active rows keep their outline in the new colour
	Theme.onPaint = function()
		for _, def in ipairs(commands) do
			if def.active and def.ui then
				def.ui.stroke.Color = Theme.A
			end
		end
	end

	Engine.onState = function(def)
		local u = def.ui
		if not u then
			return
		end
		if u.switch then
			u.switch.set(def.active, true)
		end
		tween(u.tint, 0.35, { BackgroundTransparency = def.active and 0.9 or 1 })
		tween(u.stroke, 0.35, { Transparency = def.active and 0.2 or 0.65, Color = def.active and Theme.A or C.line })
		UI.updateChips()
		if filterKind == "active" then
			UI.applyFilter()
		end
	end

	-- ---- filter + chips
	local function matches(def, q, base, byDesc)
		if q == "" then
			return true
		end
		local names = { def.name }
		for _, alias in ipairs(def.aliases) do
			names[#names + 1] = alias
		end
		for _, n in ipairs(names) do
			if string.find(n, q, 1, true) or (base and base ~= "" and string.find(n, base, 1, true)) then
				return true
			end
		end
		return byDesc and string.find(string.lower(def.desc or ""), q, 1, true) ~= nil
	end

	function UI.applyFilter()
		local q = string.lower(string.match(query, "^%s*(%S*)") or "")
		local base = string.sub(q, 1, 2) == "un" and string.sub(q, 3) or nil
		local function pass(byDesc)
			local n = 0
			for _, def in ipairs(commands) do
				local ok = matches(def, q, base, byDesc)
				if ok and filterKind ~= "all" then
					if filterKind == "active" then
						ok = def.active == true
					else
						ok = def.kind == filterKind
					end
				end
				if def.hidden then
					ok = false
				end
				def.ui.row.Visible = ok
				if ok then
					n += 1
				end
			end
			return n
		end
		local shown = pass(false)
		if shown == 0 and q ~= "" and #q >= 3 then
			shown = pass(true)
		end
		emptyLabel.Visible = shown == 0
		return shown
	end

	function UI.updateChips()
		local active = 0
		for _, def in ipairs(commands) do
			if def.kind == "toggle" and def.active then
				active += 1
			end
		end
		for key, ch in pairs(chips) do
			local on = key == filterKind
			tween(ch.fill, 0.25, { BackgroundTransparency = on and 0 or 1 })
			tween(ch.label, 0.2, { TextColor3 = on and C.white or C.sub })
			if key == "active" then
				ch.label.Text = active > 0 and ("Active " .. active) or "Active"
			end
		end
	end

	function UI.cascadeRows()
		if Fx.reduced then
			return
		end
		local n = 0
		for _, def in ipairs(commands) do
			local row = def.ui.row
			if row.Visible then
				n += 1
				if n > 9 then
					break
				end
				row.Size = UDim2.new(1, 0, 0, 0)
				task.delay((n - 1) * 0.04, function()
					if row.Parent then
						tween(row, 0.5, { Size = UDim2.new(1, 0, 0, ROW_H) }, Enum.EasingStyle.Back)
					end
				end)
			end
		end
		task.delay(1.2, function()
			for _, def in ipairs(commands) do
				if def.ui.row.Parent then
					def.ui.row.Size = UDim2.new(1, 0, 0, ROW_H)
				end
			end
		end)
	end

	for key, ch in pairs(chips) do
		ch.btn.Activated:Connect(function()
			if filterKind == key then
				return
			end
			filterKind = key
			UI.updateChips()
			UI.applyFilter()
			UI.cascadeRows()
			list.CanvasPosition = Vector2.zero
		end)
	end

	function UI.setQuery(text)
		cmdBox.Text = text
		query = text
		return UI.applyFilter()
	end

	-- ---- per-command settings sheet
	local function applySetting(def, key, value)
		def.cfg[key] = value
		if def == byName.notify then
			Store.set(key == "side" and "NotifySide" or "NotifyDuration", value)
			UI.placeToasts()
		end
		if def.active then
			local _, msg = Engine.setToggle(def, true, {})
			Engine.report(msg)
		end
	end

	function UI.openSettings(def)
		for _, child in ipairs(UI.sheet.body:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for order, s in ipairs(def.settings or {}) do
			local isNumber = s.type == "number"
			local card = new("Frame", {
				Size = UDim2.new(1, 0, 0, isNumber and 58 or 92),
				BackgroundColor3 = C.card,
				BackgroundTransparency = 0.15,
				LayoutOrder = order,
				ZIndex = 12,
				Parent = UI.sheet.body,
			}, { corner(12), stroke(C.line, 0.65, 1) })
			new("TextLabel", {
				Text = s.label,
				FontFace = F.Semi,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(14, isNumber and 10 or 9),
				Size = UDim2.new(0.6, -14, 0, 18),
				ZIndex = 13,
				Parent = card,
			})
			if isNumber then
				if s.min and s.max then
					new("TextLabel", {
						Text = s.min .. " to " .. s.max,
						FontFace = F.Reg,
						TextSize = 11,
						TextColor3 = C.sub,
						TextXAlignment = Enum.TextXAlignment.Left,
						Position = UDim2.fromOffset(14, 30),
						Size = UDim2.new(0.6, -14, 0, 16),
						ZIndex = 13,
						Parent = card,
					})
				end
				local fieldBg = new("Frame", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -12, 0.5, 0),
					Size = UDim2.fromOffset(104, 34),
					BackgroundColor3 = Color3.fromRGB(10, 7, 20),
					BackgroundTransparency = 0.1,
					ZIndex = 13,
					Parent = card,
				}, { corner(9) })
				local fieldStroke = stroke(C.line, 0.45, 1)
				fieldStroke.Parent = fieldBg
				local field = new("TextBox", {
					Text = tostring(def.cfg[s.key]),
					ClearTextOnFocus = false,
					FontFace = F.Semi,
					TextSize = 14,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 14,
					Parent = fieldBg,
				})
				field.Focused:Connect(function()
					tween(fieldStroke, 0.2, { Transparency = 0, Color = Theme.A })
				end)
				field.FocusLost:Connect(function()
					tween(fieldStroke, 0.25, { Transparency = 0.45, Color = C.line })
					local n = tonumber(field.Text)
					if n then
						applySetting(def, s.key, math.clamp(n, s.min or -math.huge, s.max or math.huge))
					end
					field.Text = tostring(def.cfg[s.key])
				end)
			else
				local seg = segmented(card, {
					Position = UDim2.fromOffset(14, 48),
					Size = UDim2.new(1, -28, 0, 32),
					ZIndex = 13,
				}, s.options, def.cfg[s.key], function(value)
					applySetting(def, s.key, value)
				end)
				for _, d in ipairs(seg.Frame:GetDescendants()) do
					if d:IsA("GuiObject") then
						d.ZIndex = math.max(d.ZIndex, 13)
					end
				end
			end
		end
		UI.showSheet(def.name .. " settings")
	end

	-- ---- command input
	local history, hIndex = {}, 1
	local function submit()
		local text = cmdBox.Text
		cmdBox.Text = ""
		if string.find(text, "%S") then
			history[#history + 1] = text
			if #history > 30 then
				table.remove(history, 1)
			end
			hIndex = #history + 1
			execute(text)
		end
	end
	cmdBox.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)
	runBtn.Activated:Connect(submit)
	cmdBox:GetPropertyChangedSignal("Text"):Connect(function()
		if string.find(cmdBox.Text, "\t", 1, true) then
			cmdBox.Text = string.gsub(cmdBox.Text, "\t", "")
			return
		end
		query = cmdBox.Text
		UI.applyFilter()
	end)

	-- Up/Down walk the history, Tab completes the first match (keyboard)
	keep(UserInputService.InputBegan:Connect(function(input)
		if not cmdBox:IsFocused() then
			return
		end
		if input.KeyCode == Enum.KeyCode.Up and #history > 0 then
			hIndex = math.max(1, hIndex - 1)
			cmdBox.Text = history[hIndex]
			cmdBox.CursorPosition = #cmdBox.Text + 1
		elseif input.KeyCode == Enum.KeyCode.Down and #history > 0 then
			hIndex = math.min(#history + 1, hIndex + 1)
			cmdBox.Text = history[hIndex] or ""
			cmdBox.CursorPosition = #cmdBox.Text + 1
		elseif input.KeyCode == Enum.KeyCode.Tab then
			for _, def in ipairs(commands) do
				if def.ui.row.Visible then
					cmdBox.Text = def.name .. " "
					cmdBox.CursorPosition = #cmdBox.Text + 1
					break
				end
			end
		end
	end))

	-- turning everything off when Aurora is unloaded
	gui.Destroying:Once(function()
		for _, def in ipairs(commands) do
			if def.kind == "toggle" and def.active then
				def.active = false
				pcall(def.off)
			end
		end
	end)

	UI.updateChips()
	UI.applyFilter()
	UI.status(#commands .. " commands ready. Chat ;cmd works too")
end

-- ============================================================ launch
UI.open()
task.delay(0.2, UI.cascadeRows)
task.delay(0.9, function()
	if alive and Sys.notify then
		Sys.notify(CONFIG.Name, "Loaded " .. #Engine.commands .. " commands.", "success")
	end
end)

-- FPS guard: if the UI is what cost the frames, switch to reduced effects by itself
task.spawn(function()
	task.wait(3)
	if not alive or Fx.reduced then
		return
	end
	local base = shared.AuroraBaseFps
	local now = Sys.measureFps(1.5)
	if base and base > 20 and now < base * 0.65 then
		UI.setReduced(true, true)
		Sys.notify(CONFIG.Name, string.format("UI was costing frames (%d to %d FPS). Reduced effects on.", math.floor(base), math.floor(now)), "warn")
	end
end)

print("[Aurora] boot: ready")
