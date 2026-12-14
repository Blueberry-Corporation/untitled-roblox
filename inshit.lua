(function(...)

local _nvShared = nil
pcall(function() if type(getgenv) == "function" then _nvShared = getgenv() end end)
if rawget(_G, "_nv_session") or (type(_nvShared) == "table" and rawget(_nvShared, "_nv_session")) then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Novoline", Text = "Already running in this session", Duration = 3})
	end)
	return
end
_G._nv_session = true
if type(_nvShared) == "table" then _nvShared._nv_session = true end

local _nvL = {bootAt = os.clock()}
function _nvL.discard(obj)
	if typeof(obj) ~= "Instance" then return end
	pcall(function()
		if obj:IsA("GuiObject") then obj.Visible = false elseif obj:IsA("LayerCollector") then obj.Enabled = false end
		game:GetService("Debris"):AddItem(obj, 0)
	end)
end
local NV_ASSETS = "https://gitlab.com/PrismSoftworks/novoline/-/raw/main/assets/"

local _nvAny = function(collection)
	for key, value in collection do
		return key, value
	end
	return nil
end

local _nvClear = function(collection)
	local keys = table.create(8)
	local count = 0
	for key in collection do
		count += 1
		keys[count] = key
	end
	for index = 1, count do
		collection[keys[index]] = nil
	end
end

local function feelPresses(object, className)
	if className ~= "TextButton" and className ~= "ImageButton" then return end
	object.MouseButton1Down:Connect(function()
		local feel = _G._nv_haptic
		if feel then feel("tap", object) end
	end)
end
local createInstance = function(className, properties)
	local object = Instance.new(className)
	feelPresses(object, className)
	if properties == nil then
		return object
	end
	local parent = properties.Parent
	for key, value in properties do
		if key == "Icon" then
			if _G._nv_setIcon then
				_G._nv_setIcon(object, value)
			else
				_nvL.iconQueue = _nvL.iconQueue or {}
				_nvL.iconQueue[object] = value
			end
		elseif key ~= "Parent" and type(key) == "string" then
			object[key] = value
		end
	end
	if parent ~= nil then
		object.Parent = parent
	end
	return object
end

do
require("./ui/styles")({
	_nvL = _nvL,
	createInstance = createInstance,
})
end

do
	local env = (type(getgenv) == "function" and getgenv()) or nil
	local already = env and rawget(env, "_nv_safeWrite")
	local rawWrite = already and rawget(env, "_nv_rawWrite") or writefile
	if type(rawWrite) == "function" then
		local rawDel, rawIs, rawRead, rawAsset = delfile, isfile, readfile, getcustomasset
		local assets = {}
		local fileOf = {}
		local function safeWrite(path, data, ...)
			if type(path) == "string" and type(rawIs) == "function" then
				local okIs, exists = pcall(rawIs, path)
				if okIs and exists then
					if type(data) == "string" and #data < 4000000 and type(rawRead) == "function" then
						local okRead, old = pcall(rawRead, path)
						if okRead and old == data then return end
					end
					if type(rawDel) == "function" then pcall(rawDel, path) end
				end
				assets[path] = nil
			end
			return rawWrite(path, data, ...)
		end
		local function cachedAsset(path, ...)
			local hit = type(path) == "string" and assets[path]
			if hit then return hit end
			local out = rawAsset(path, ...)
			if type(path) == "string" and type(out) == "string" and out ~= "" then assets[path] = out; fileOf[out] = path end
			return out
		end
		_G._nv_assetFile = function(asset) return type(asset) == "string" and fileOf[asset] or nil end
		writefile = safeWrite
		if type(rawAsset) == "function" then getcustomasset = cachedAsset end
		if env then
			pcall(function()
				env._nv_rawWrite = rawWrite
				env._nv_safeWrite = safeWrite
				env._nv_assetFile = _G._nv_assetFile
				env.writefile = safeWrite
				if type(rawAsset) == "function" then env.getcustomasset = cachedAsset end
			end)
		end
	end
end

local function _nvN(n)
	if type(n) == "number" then return n end
	local v = tonumber(n)
	if type(v) == "number" then return v end
	return 0
end

;(function()
    local _mk = string.char(95,78,86,76,95,88)
    if _G[_mk] then return end
    _G[_mk] = true
    local dup = false
    pcall(function()
        dup = game:GetAttribute(_mk) and true or false
    end)
    if dup then _G[_mk] = nil; return end
    pcall(function() game:SetAttribute(_mk, true) end)
end)()

do
    require("./core/loader")({
    	_nvL = _nvL,
    	createInstance = createInstance,
    })
end

local _safeLoadstring = loadstring or load
local _safeHttpGet = game.HttpGet

local function _nv_env()
	local env = _G
	pcall(function()
		if type(getgenv) == "function" then
			local e = getgenv()
			if type(e) == "table" then env = e end
		end
	end)
	return env
end
local _genv = _nv_env()
local _request = rawget(_genv, "request") or rawget(_genv, "http_request")

do
	require("./core/http")({
		_nvL = _nvL,
		_request = _request,
	})
end


do
	require("./core/socketThrottle")({
		_genv = _genv,
		_nvN = _nvN,
	})
end

if not game:IsLoaded() then game.Loaded:Wait() end

;(function()
	local env = _nv_env()
	local function running()
		return type(env.nametags_client) == "table" or (type(shared) == "table" and type(shared.nametags_client) == "table")
	end
	if running() or rawget(env, "_nv_tags") then return end
	env._nv_tags = true
	local CLIENT_URL = "https://ugh.rawth.net/client.lua"
	local CLIENT_LOAD_ATTEMPTS = 4
	local CLIENT_LOAD_RETRY_INTERVAL_SEC = 1.2
	local function fetchClient()
		if type(_G._nv_installWsThrottle) == "function" then
			pcall(_G._nv_installWsThrottle)
		end
		local body = _nvL._nvHttpGet(CLIENT_URL, { minLen = 32, expect = "lua", retries = 2, retryDelay = 0.8 })
		if type(body) ~= "string" then return nil end
		return _safeLoadstring(body)
	end
	task.spawn(function()
		task.wait(math.max(0, 5 - (os.clock() - _nvL.bootAt)))
		local settingsBy = os.clock() + 10
		while not _nvL.settingsLoaded and os.clock() < settingsBy do task.wait(0.2) end
		local chunk
		for attempt = 1, CLIENT_LOAD_ATTEMPTS do
			if running() then return end
			local ok, fn = pcall(fetchClient)
			chunk = ok and type(fn) == "function" and fn or nil
			if chunk then break end
			if attempt < CLIENT_LOAD_ATTEMPTS then
				task.wait(CLIENT_LOAD_RETRY_INTERVAL_SEC)
			end
		end
		if chunk and not running() then
			pcall(chunk)
		else
			env._nv_tags = nil
		end
	end)
end)()


if _G._nv_ls_setstage then _G._nv_ls_setstage("Loading resources..", 0.32) elseif _G._nv_ls_status then _G._nv_ls_status.Text = "Loading resources.." end
local tweenService = game:GetService("TweenService")
local players = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
_nvL.marketplaceService = game:GetService("MarketplaceService")
_nvL.lp = players.LocalPlayer
if not _nvL.lp then
	pcall(function()
		_nvL.lp = players.LocalPlayerAdded:Wait()
	end)
end
do
	local refHolder
	local nilRef
	local function holder()
		if not refHolder then refHolder = createInstance("Part") end
		return refHolder
	end
	local function mintRef(inst)
		local ok, handle = pcall(function()
			local box = holder()
			box:SetAttribute("r", inst)
			return box:GetAttribute("r")
		end)
		if ok and typeof(handle) == "InstanceHandle" then return handle end
		return nil
	end
	_G._nv_setRepRoot = function(root, target)
		if not root or typeof(sethiddenproperty) ~= "function" then return false end
		if nilRef == nil then
			nilRef = false
			if typeof(gethiddenproperty) == "function" then
				local ok, value = pcall(gethiddenproperty, holder(), "PhysicsRepRootRef")
				if ok and typeof(value) == "InstanceHandle" then nilRef = value end
			end
		end
		if nilRef then
			local ref = nilRef
			if target then ref = mintRef(target) end
			if ref and pcall(sethiddenproperty, root, "PhysicsRepRootRef", ref) then return true end
		end
		return (pcall(sethiddenproperty, root, "PhysicsRepRootPart", target))
	end
end
function _nvL.getClientPingMs()
	local ok, ms = pcall(function()
		return math.floor(_nvL.lp:GetNetworkPing() * 1000)
	end)
	if ok then return ms end
	ok, ms = pcall(function()
		return math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue())
	end)
	return ok and ms or 0
end
_nvL.gui = _nvL.lp:WaitForChild("PlayerGui")
local mouse = _nvL.lp:GetMouse()
local _isMobile = userInputService.TouchEnabled and not userInputService.KeyboardEnabled

local C = {
    PANEL = Color3.fromRGB(23, 23, 23),
    STROKE = Color3.fromRGB(55, 55, 55),
    ACCENT = Color3.fromRGB(226, 226, 226),
    TEXT = Color3.fromRGB(244, 244, 244),
    DIM = Color3.fromRGB(160, 160, 160),
    ACTION = Color3.fromRGB(238, 238, 238),
    DANGER = Color3.fromRGB(239, 68, 68),
    BG = Color3.fromRGB(18, 18, 18),
    CARD = Color3.fromRGB(30, 30, 30),
    ELEVATED = Color3.fromRGB(40, 40, 40),
    OVERLAY = Color3.fromRGB(15, 15, 15),
    SHINE = Color3.fromRGB(255, 255, 255),
    DIV = Color3.fromRGB(44, 44, 44),
    SUB = Color3.fromRGB(205, 205, 205),
    TIME = Color3.fromRGB(190, 190, 190),
    GLOW = Color3.fromRGB(110, 110, 110),
}

function _G._nv_addBlendedShine(parent, radius, zIndex)
	if not parent then return end
	local prior = parent:FindFirstChild("SurfaceShine")
	if prior then return prior end
	local rad = radius or 10
	local wash = createInstance("Frame", {
		Name = "SurfaceShine",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.SHINE,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ZIndex = zIndex or (parent.ZIndex + 1),
		Active = false,
	})
	pcall(function() wash.Interactable = false end)
	pcall(function() wash.Parent = parent end)
	pcall(function()
		createInstance("UICorner", { Parent = wash, CornerRadius = UDim.new(0, rad) })
	end)
	pcall(function()
		local washGrad = createInstance("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.42, 0.58),
			NumberSequenceKeypoint.new(0.78, 0.92),
			NumberSequenceKeypoint.new(1, 1),
		}),
			Parent = wash,
		})
	end)
	return wash
end


local function _nv_accentColorSequence()
	local hi = C.ACCENT or Color3.fromRGB(32, 186, 168)
	local lo = hi:Lerp(Color3.new(0, 0, 0), 0.22)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, hi),
		ColorSequenceKeypoint.new(1, lo),
	})
end

function _G._nv_addColorGradient(parent, radius, zIndex)
	if not parent then return end
	local prior = parent:FindFirstChild("ColorGradient")
	if prior then
		pcall(function()
			local g = prior:FindFirstChildOfClass("UIGradient")
			if g then g.Color = _nv_accentColorSequence() end
		end)
		return prior
	end
	local rad = radius or 10
	local wash = createInstance("Frame", {
		Name = "ColorGradient",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = zIndex or (parent.ZIndex + 1),
		Active = false,
	})
	pcall(function() wash.Interactable = false end)
	pcall(function() wash.Parent = parent end)
	pcall(function()
		createInstance("UICorner", { Parent = wash, CornerRadius = UDim.new(0, rad) })
	end)
	pcall(function()
		local washGrad = createInstance("UIGradient", {
			Rotation = 90,
			Offset = Vector2.new(0, 0.5),
			Color = _nv_accentColorSequence(),
			Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.42, 0.58),
			NumberSequenceKeypoint.new(0.78, 0.92),
			NumberSequenceKeypoint.new(1, 1),
		}),
			Parent = wash,
		})
	end)
	pcall(function()
		local bag = _G._nvColorGradients
		if type(bag) ~= "table" then
			bag = {}
			_G._nvColorGradients = bag
		end
		bag[#bag + 1] = wash
	end)
	return wash
end


function _G._nv_addBlueCornerGlow(parent, radius, zIndex, rotation)
	if not parent then return end
	local glow = createInstance("Frame", {
		Name = "BlueCornerGlow",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.ACCENT,
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		ZIndex = zIndex or parent.ZIndex,
		Active = false,
		Visible = _G._nvThemeName ~= "Modern",
		Parent = parent,
	})
	local glowCorner = createInstance("UICorner", { CornerRadius = UDim.new(0, radius or 14), Parent = glow })
	local glowGradient = createInstance("UIGradient", {
		Rotation = rotation or 35,
		Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.18, 0.72),
		NumberSequenceKeypoint.new(0.48, 0.94),
		NumberSequenceKeypoint.new(0.72, 1),
		NumberSequenceKeypoint.new(1, 1),
	}),
		Parent = glow,
	})
	do
		local bag = _G._nvCornerGlows
		if type(bag) ~= "table" then
			bag = {}
			_G._nvCornerGlows = bag
		end
		bag[#bag + 1] = glow
	end
	return glow
end

function _G._nv_syncPageGlow(parent, radius, zIndex, rotation)
	if not parent then return end
	local existing = parent:FindFirstChild("PageGlow")
	local existing2 = parent:FindFirstChild("PageGlow2")
	if _G._nvThemeName ~= "Modern" then
		if existing then existing:Destroy() end
		if existing2 then existing2:Destroy() end
		return
	end
	local function paint(glow, rot, bt)
		if not glow then
			glow = createInstance("Frame", { Name = (rot < 0) and "PageGlow" or "PageGlow2", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, Active = false, Parent = parent })
			local glowCorner = createInstance("UICorner", { CornerRadius = UDim.new(0, radius or 14), Parent = glow })
			local glowGradient = createInstance("UIGradient", { Parent = glow })
		end
		glow.BackgroundColor3 = C.ACCENT
		glow.BackgroundTransparency = bt
		glow.ZIndex = zIndex or parent.ZIndex
		glow.Visible = true
		local g = glow:FindFirstChildOfClass("UIGradient")
		if g then
			g.Rotation = rot
			g.Color = ColorSequence.new(C.ACCENT, Color3.fromRGB(16, 16, 18))
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.22),
				NumberSequenceKeypoint.new(0.24, 0.58),
				NumberSequenceKeypoint.new(0.52, 0.90),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		return glow
	end
	paint(existing, rotation or -35, 0.55)
	paint(existing2, 145, 0.78)
end


function _G._nv_refreshPageGlows()
	local bag = _G._nvPageGlowHosts
	if type(bag) ~= "table" then return end
	for i = #bag, 1, -1 do
		local h = bag[i]
		if not (h and h.p and h.p.Parent) then
			table.remove(bag, i)
		else
			_G._nv_syncPageGlow(h.p, h.r, h.z, h.rot)
		end
	end
end

local font = Enum.Font.GothamSemibold


do
	require("./core/hiddenGui")({
		_nvL = _nvL,
	})
end

do
 if type(_G._nv_previewCleanup)=="function" then pcall(_G._nv_previewCleanup)end
 local roots=setmetatable({},{__mode="k"})
 local enabled=_genv.NovolinePreviewBackdrop==true
 local shown=true
 local backdrop = createInstance("ScreenGui", { Name = "NV_PreviewBackdrop", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
 pcall(function()backdrop.ScreenInsets=Enum.ScreenInsets.None end)
 backdrop.Parent=_nvL.coreGui
 local black = createInstance("Frame", {
 	Parent = backdrop,
 	Name = "Black",
 	BackgroundColor3 = Color3.new(0,0,0),
 	BackgroundTransparency = 0,
 	BorderSizePixel = 0,
 	Size = UDim2.fromScale(1,1),
 	Active = true,
 })
 local function sync()
  backdrop.Enabled=enabled and shown
  for root,order in roots do
   if root.Parent then root.DisplayOrder=enabled and math.min(2147483647,1000001+order)or order end
  end
 end
 function _G._nv_previewRegister(root)
  if not root:IsA("ScreenGui")or root==backdrop then return end
  if roots[root]==nil then roots[root]=root.DisplayOrder end
  if enabled then root.DisplayOrder=math.min(2147483647,1000001+roots[root])end
 end
 function _G._nv_previewVisibility(visible)shown=visible==true;sync()end
 function _G._nv_previewCleanup()
  enabled=false;sync()backdrop:Destroy()
 end
 sync()
end

do
local _sidebar = createInstance("Frame")
local _sidebarStroke = createInstance("UIStroke")
end
_nvL.buttons = {}
local logo = nil
local tabWindows = {}
_nvL.cpGradient = createInstance("UIGradient")
_nvL.cpStroke = createInstance("UIStroke")
_nvL.sliderRegistry = {}
_nvL.applyTheme = function() end
_nvL.applyThemeTo = function() end
_nvL.currentThemeName = "Modern"
_G._nvThemeName = _nvL.currentThemeName
_G._nvSeedPalette = function(name)
	if name == "Dark" then name = "Fluent" end
	if name ~= "Modern" then return end
	C.BG = Color3.fromRGB(16, 16, 16)
	C.PANEL = Color3.fromRGB(18, 18, 18)
	C.CARD = Color3.fromRGB(28, 28, 28)
	C.ELEVATED = Color3.fromRGB(40, 40, 40)
	C.OVERLAY = Color3.fromRGB(12, 12, 12)
	C.ACCENT = Color3.fromRGB(226, 226, 226)
	C.ACTION = Color3.fromRGB(238, 238, 238)
	C.GLOW = Color3.fromRGB(110, 110, 110)
end
_nvL.notifEnabled = true
_nvL.welcomeEnabled = true
_nvL.menuWallpaper = ""
_nvL.menuWallpaperOpacity = 0.5
_nvL.singleTabEnabled = false
_nvL.tabOrder = {1, 2, 3, 4, 5, 6, 7}
_nvL.tabHidden = {}
_nvL.startTab = 0
_nvL.cardHidden = {}
_nvL.autoHideNavbar = false
_nvL.placeWindows = false
_nvL.tabDocking = true
_nvL.tabDockCorners = {}
_nvL.bgFpsCapEnabled = false
_nvL.unlockFpsEnabled = false
_nvL.musicSource = "mp3"
_nvL.spoofEnabled = false
_nvL.spoofFakeName = ""
_nvL.spoofFakeDisplay = ""
_nvL.spoofVerified = false
_nvL.commandPrefix = ";"
_nvL.sidebarKeybind = "K"
_nvL.cmdBarKeybind = "Semicolon"
_nvL.keybindListening = false
_nvL.isOpen = false
_nvL._sidebarReady = false
_nvL.autoExecEnabled = true
_nvL.hideNametags = false
local _nv_safety = {
	spatialShield = false,
	antiSpam = true,
	spamNotifs = true,
	webhookChat = false,
	webhookJoin = false,
	webhookChatUrl = "",
	webhookJoinUrl = "",
}
local _nv_version = "V3.7"
_nvL.reloadCustom = function() end
_G._nv_selfThumbs = {}
_G._nv_thumbFor = function(uid, kind, size)
	local me = game:GetService("Players").LocalPlayer
	local id = uid
	if me and tonumber(uid) == me.UserId and tonumber(_G._nv_charUserId) then id = _G._nv_charUserId end
	return "rbxthumb://type=" .. tostring(kind or "AvatarHeadShot") .. "&id=" .. tostring(id) .. "&w=" .. tostring(size or 150) .. "&h=" .. tostring(size or 150)
end
do
	local watched = setmetatable({}, {__mode = "k"})
	_G._nv_setThumb = function(img, uid, kind, size)
		local me = game:GetService("Players").LocalPlayer
		if me and tonumber(uid) == me.UserId then
			if not _G._nv_selfThumbs[img] then _G._nv_selfThumbs[img] = {kind, size} end
			if not watched[img] then
				watched[img] = true
				img.Destroying:Connect(function() _G._nv_selfThumbs[img] = nil end)
			end
		else
			_G._nv_selfThumbs[img] = nil
		end
		img.Image = _G._nv_thumbFor(uid, kind, size)
	end
end
_G._nv_refreshSelfThumbs = function()
	local me = game:GetService("Players").LocalPlayer
	if not me then return end
	for img, spec in _G._nv_selfThumbs do
		if img.Parent then img.Image = _G._nv_thumbFor(me.UserId, spec[1], spec[2]) end
	end
end

_nvL._nv_binds = {}
_nvL._nv_autoexec = {}
_G._nv_bindsEnabled = (_G._nv_bindsEnabled ~= false)

local _nv_profileStore = _G._nv_profileStore or {
	path = "Novoline/profiles.json",
	data = { version = 1, order = {}, profiles = {} },
	defaults = {
		notifEnabled = true,
		welcomeEnabled = true,
		singleTabEnabled = false,
		autoHideNavbar = false,
		placeWindows = false,
		tabDocking = true,
		tabDockCorners = {},
		saveWindows = false,
		immersiveMusic = true,
		haptics = true,
		islandReanim = true,
		islandToggles = true,
		islandTarget = true,
		islandValues = true,
		islandAlerts = true,
		islandFriends = true,
		islandVoiceOn = false,
		openPanelOnRun = true,
		snapCards = true,
		islandLyrics = false,
		islandLyricsPane = true,
		hideRobloxUi = true,
		rbxChatDark = 0,
		rbxTopGlass = 0,
		rbxLogo = false,
		rbxTint = false,
		rbxTintA = 0.6,
		rbxTintB = 0.6,
		glassBlur = true,
		playerArtBlur = false,
		uiOpacityMain = 0.92,
		uiOpacityPop = 0.92,
		uiOpacityV = 2,
		commandPrefix = ";",
		sidebarKeybind = "K",
		cmdBarKeybind = "Semicolon",
		spoofEnabled = false,
		spoofFakeName = "",
		charAvatar = "",
		spoofFakeDisplay = "",
		spoofVerified = false,
		musicSource = "mp3",
		musicSpotify = false,
		musicApple = false,
		scHideProtected = true,
		autoExecEnabled = true,
		bgFpsCapEnabled = false,
		unlockFpsEnabled = false,
		bindsEnabled = true,
		hideNametags = false,
		spatialShield = false,
		antiSpam = true,
		spamNotifs = true,
		webhookChat = false,
		webhookJoin = false,
		webhookChatUrl = "",
		webhookJoinUrl = "",
	},
}
_G._nv_profileStore = _nv_profileStore

function _nv_profileStore:captureSettings()
	return {
		notifEnabled = _nvL.notifEnabled,
		welcomeEnabled = _nvL.welcomeEnabled,
		singleTabEnabled = _nvL.singleTabEnabled,
		autoHideNavbar = _nvL.autoHideNavbar,
		placeWindows = _nvL.placeWindows,
		tabDocking = _nvL.tabDocking ~= false,
		tabDockCorners = _nv_profileStore:clone(_nvL.tabDockCorners),
		saveWindows = _G._nv_saveWindows == true,
		immersiveMusic = _G._nv_immersiveMusic ~= false,
		haptics = _G._nv_haptics ~= false,
		islandReanim = _G._nv_islandReanim ~= false,
		islandToggles = _G._nv_islandToggles ~= false,
		islandTarget = _G._nv_islandTarget ~= false,
		islandValues = _G._nv_islandValues ~= false,
		islandAlerts = _G._nv_islandAlerts ~= false,
		islandFriends = _G._nv_islandFriends ~= false,
		islandVoiceOn = _G._nv_islandVoice == true,
		openPanelOnRun = _G._nv_autoOpenPanels ~= false,
		snapCards = _G._nv_snapCards ~= false,
		islandLyrics = _G._nv_islandLyrics == true,
		islandLyricsPane = _G._nv_islandLyricsPane ~= false,
		islandDock = _G._nv_islandDock == "left" and "left" or "top",
		hideRobloxUi = _G._nv_hideRobloxUi ~= false,
		rbxChatDark = tonumber(_G._nv_rbxChatDark) or 0,
		rbxTopGlass = tonumber(_G._nv_rbxTopGlass) or 0,
		rbxLogo = _G._nv_rbxLogo == true,
		rbxTint = _G._nv_rbxTint == true,
		rbxTintA = tonumber(_G._nv_rbxTintA) or 0.6,
		rbxTintB = tonumber(_G._nv_rbxTintB) or 0.6,
		glassBlur = _G._nv_glassBlur ~= false,
		playerArtBlur = _G._nv_playerArtBlur == true,
		tabOrder = _nvL.tabOrder,
		tabHidden = _nvL.tabHiddenList and _nvL.tabHiddenList() or {},
		startTab = _nvL.startTab,
		cardHidden = _nvL.cardHiddenList and _nvL.cardHiddenList() or {},
		themeName = _G._nv_themeName or "Default",
		themeHex = _G._nv_hexOf and _G._nv_hexOf(_G._nv_themeColor) or "",
		themeCustom = _G._nv_hexOf and _G._nv_hexOf(_G._nv_themeCustom) or "",
		commandPrefix = _nvL.commandPrefix,
		sidebarKeybind = _nvL.sidebarKeybind,
		cmdBarKeybind = _nvL.cmdBarKeybind,
		spoofEnabled = _nvL.spoofEnabled,
		spoofFakeName = _nvL.spoofFakeName,
		charAvatar = _G._nv_charName or "",
		spoofFakeDisplay = _nvL.spoofFakeDisplay,
		spoofVerified = _nvL.spoofVerified,
		musicSource = _nvL.musicSource,
		musicSpotify = _G._nv_musicSpotify == true,
		musicApple = _G._nv_musicApple == true,
		scHideProtected = _nvL.scHideProtected ~= false,
		theme = _nvL.currentThemeName,
		autoExecEnabled = _nvL.autoExecEnabled,
		bgFpsCapEnabled = _nvL.bgFpsCapEnabled,
		unlockFpsEnabled = _nvL.unlockFpsEnabled,
		bindsEnabled = (_G._nv_bindsEnabled ~= false),
		hideNametags = _nvL.hideNametags,
		spatialShield = _nv_safety.spatialShield,
		antiSpam = _nv_safety.antiSpam,
		spamNotifs = _nv_safety.spamNotifs,
		webhookChat = _nv_safety.webhookChat,
		webhookJoin = _nv_safety.webhookJoin,
		webhookChatUrl = _nv_safety.webhookChatUrl,
		webhookJoinUrl = _nv_safety.webhookJoinUrl,
		menuWallpaper = _nvL.menuWallpaper,
		menuWallpaperOpacity = _nvL.menuWallpaperOpacity,
		uiOpacityMain = _G._nv_getUiOpacity and _G._nv_getUiOpacity("main") or 0.92,
		uiOpacityPop = _G._nv_getUiOpacity and _G._nv_getUiOpacity("pop") or 0.92,
		uiOpacityV = 2,
	}
end

function _nv_profileStore:applySettings(data)
	local src = (type(data) == "table" and data) or self.defaults
	if type(src.notifEnabled)     == "boolean" then _nvL.notifEnabled = src.notifEnabled end
	if type(src.welcomeEnabled)   == "boolean" then _nvL.welcomeEnabled = src.welcomeEnabled end
	if type(src.singleTabEnabled) == "boolean" then _nvL.singleTabEnabled = src.singleTabEnabled end
	if type(src.autoHideNavbar)   == "boolean" then _nvL.autoHideNavbar = src.autoHideNavbar end
	if type(src.placeWindows)     == "boolean" then _nvL.placeWindows = src.placeWindows end
	if type(src.tabDocking)       == "boolean" then _nvL.tabDocking = src.tabDocking end
	if type(src.tabDockCorners)   == "table" then _nvL.tabDockCorners = self:clone(src.tabDockCorners) end
	_G._nv_saveWindows = src.saveWindows == true
	_G._nv_immersiveMusic = src.immersiveMusic ~= false
	_G._nv_haptics = src.haptics ~= false
	_G._nv_islandReanim = src.islandReanim ~= false
	_G._nv_islandToggles = src.islandToggles ~= false
	_G._nv_islandTarget = src.islandTarget ~= false
	_G._nv_islandValues = src.islandValues ~= false
	_G._nv_islandAlerts = src.islandAlerts ~= false
	_G._nv_islandFriends = src.islandFriends ~= false
	_G._nv_islandVoice = src.islandVoiceOn == true
	_G._nv_musicSpotify = src.musicSpotify == true
	_G._nv_musicApple = src.musicApple == true and not _G._nv_musicSpotify
	_G._nv_autoOpenPanels = src.openPanelOnRun ~= false
	_G._nv_snapCards = src.snapCards ~= false
	_G._nv_islandLyrics = src.islandLyrics == true
	_G._nv_islandLyricsPane = src.islandLyricsPane ~= false
	_G._nv_islandDock = src.islandDock == "left" and "left" or "top"
	_G._nv_hideRobloxUi = src.hideRobloxUi ~= false
	_G._nv_rbxChatDark = tonumber(src.rbxChatDark) or 0
	_G._nv_rbxTopGlass = tonumber(src.rbxTopGlass) or 0
	_G._nv_rbxLogo = src.rbxLogo == true
	_G._nv_rbxTint = src.rbxTint == true
	_G._nv_rbxTintA = tonumber(src.rbxTintA) or 0.6
	_G._nv_rbxTintB = tonumber(src.rbxTintB) or 0.6
	_G._nv_glassBlur = src.glassBlur ~= false
	_G._nv_playerArtBlur = src.playerArtBlur == true
	if type(src.tabOrder) == "table" and #src.tabOrder == 7 then
		local seen, ok = {}, true
		for _, i in src.tabOrder do
			if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > 7 or seen[i] then ok = false break end
			seen[i] = true
		end
		if ok then _nvL.tabOrder = src.tabOrder end
	end
	if type(src.tabHidden) == "table" then
		_nvL.tabHidden = {}
		for _, i in src.tabHidden do
			if type(i) == "number" and i >= 1 and i <= 7 and i ~= 6 then _nvL.tabHidden[i] = true end
		end
	end
	if type(src.startTab) == "number" and src.startTab >= 0 and src.startTab <= 7 then _nvL.startTab = math.floor(src.startTab) end
	if type(src.cardHidden) == "table" then
		_nvL.cardHidden = {}
		for n = 1, math.min(#src.cardHidden, 64) do
			local key = src.cardHidden[n]
			if type(key) == "string" and string.match(key, "^[1-57]:[%w_]+$") then _nvL.cardHidden[key] = true end
		end
	end
	if type(src.themeName) == "string" then
		_G._nv_themeSaved = {name = src.themeName, hex = src.themeHex, custom = src.themeCustom}
		if _G._nv_themeLoad then pcall(_G._nv_themeLoad) end
	end
	if type(src.menuWallpaper)    == "string"  then _nvL.menuWallpaper = src.menuWallpaper end
	if type(src.menuWallpaperOpacity) == "number" then _nvL.menuWallpaperOpacity = math.clamp(src.menuWallpaperOpacity, 0, 1) end
	local opCurrent = tonumber(src.uiOpacityV) == 2
	_nvL.uiOpSaved = {
		main = opCurrent and type(src.uiOpacityMain) == "number" and math.clamp(src.uiOpacityMain, 0.35, 1) or 0.92,
		pop = opCurrent and type(src.uiOpacityPop) == "number" and math.clamp(src.uiOpacityPop, 0.35, 1) or 0.92,
	}
	if _G._nv_setUiOpacity then
		_G._nv_setUiOpacity("main", _nvL.uiOpSaved.main, true)
		_G._nv_setUiOpacity("pop", _nvL.uiOpSaved.pop, true)
	end
	if _isMobile then _nvL.autoHideNavbar = false end
	pcall(function()
		if type(_G._nv_applyAutoHideNavbar) == "function" then
			_G._nv_applyAutoHideNavbar(_nvL.autoHideNavbar)
		end
	end)
	if type(src.spoofEnabled)     == "boolean" then _nvL.spoofEnabled = src.spoofEnabled end
	if type(src.spoofVerified)    == "boolean" then _nvL.spoofVerified = src.spoofVerified end
	if type(src.commandPrefix)    == "string"  and src.commandPrefix ~= "" then _nvL.commandPrefix = src.commandPrefix end
	if type(src.sidebarKeybind)   == "string"  and src.sidebarKeybind ~= "" then _nvL.sidebarKeybind = src.sidebarKeybind end
	if type(src.cmdBarKeybind)    == "string"  and src.cmdBarKeybind ~= "" then _nvL.cmdBarKeybind = src.cmdBarKeybind end
	if _nvL.cmdBarKeybind == "F6" then _nvL.cmdBarKeybind = "Semicolon" end
	if type(src.spoofFakeName)    == "string"  then _nvL.spoofFakeName = src.spoofFakeName end
	_G._nv_charName = type(src.charAvatar) == "string" and src.charAvatar or ""
	if _G._nv_charApply then task.defer(_G._nv_charApply) end
	if type(src.spoofFakeDisplay) == "string"  then _nvL.spoofFakeDisplay = src.spoofFakeDisplay end
	_nvL.scHideProtected = src.scHideProtected ~= false
	if type(src.autoExecEnabled)     == "boolean" then _nvL.autoExecEnabled = src.autoExecEnabled end
	if type(src.unlockFpsEnabled)    == "boolean" then
		_nvL.unlockFpsEnabled = src.unlockFpsEnabled
		if _G._nv_applyUnlockFps then _G._nv_applyUnlockFps(_nvL.unlockFpsEnabled) end
	end
	if type(src.bgFpsCapEnabled)     == "boolean" then
		_nvL.bgFpsCapEnabled = src.bgFpsCapEnabled
		if _G._nv_applyBgFpsCap then _G._nv_applyBgFpsCap(_nvL.bgFpsCapEnabled) end
	end
	if type(src.bindsEnabled)        == "boolean" then _G._nv_bindsEnabled = src.bindsEnabled end
	if type(src.hideNametags)        == "boolean" then _nvL.hideNametags = src.hideNametags end
	if type(src.spatialShield)       == "boolean" then _nv_safety.spatialShield = src.spatialShield end
	if type(src.antiSpam)            == "boolean" then _nv_safety.antiSpam = src.antiSpam end
	if type(src.spamNotifs)          == "boolean" then _nv_safety.spamNotifs = src.spamNotifs end
	if type(src.webhookChat)         == "boolean" then _nv_safety.webhookChat = src.webhookChat end
	if type(src.webhookJoin)         == "boolean" then _nv_safety.webhookJoin = src.webhookJoin end
	if type(src.webhookChatUrl)      == "string"  then _nv_safety.webhookChatUrl = src.webhookChatUrl end
	if type(src.webhookJoinUrl)      == "string"  then _nv_safety.webhookJoinUrl = src.webhookJoinUrl end
	_G._nv_commandPrefix = _nvL.commandPrefix
	pcall(function()
		_nv_env().tag_show = _nvL.hideNametags and "false" or "true"
	end)
end

function _nv_profileStore:clone(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in value do out[k] = self:clone(v) end
	return out
end

function _nv_profileStore:load()
	pcall(function()
		if not (isfile and isfile(self.path)) then return end
		local hs = game:GetService("HttpService")
		local ok, data = pcall(hs.JSONDecode, hs, readfile(self.path))
		if not (ok and type(data) == "table") then return end
		if type(data.profiles) ~= "table" then data.profiles = {} end
		if type(data.order) ~= "table" then data.order = {} end
		if type(data.version) ~= "number" then data.version = 1 end
		self.data = data
	end)
end

function _nv_profileStore:save()
	pcall(function()
		if not isfolder("Novoline") then makefolder("Novoline") end
		local hs = game:GetService("HttpService")
		writefile(self.path, hs:JSONEncode(self.data))
	end)
end

_nv_profileStore:load()

local saveSettings = function()
    pcall(function()
        local hs = game:GetService("HttpService")
        local path = "Novoline/settings.json"
        if not isfolder("Novoline") then makefolder("Novoline") end
        writefile(path, hs:JSONEncode(_nv_profileStore:captureSettings()))
    end)
end
_G._nv_saveSettings = saveSettings
_nvL.loadSettings = function()
    pcall(function()
        local path = "Novoline/settings.json"
        if not (isfile and isfile(path)) then return end
        local hs = game:GetService("HttpService")
        local ok, data = pcall(hs.JSONDecode, hs, readfile(path))
        if not (ok and type(data) == "table") then return end
        _nv_profileStore:applySettings(data)
    end)
end
local sfx = {
    tabOpen = function() end,
    tabClose = function() end,
    hover = function() end,
    scroll = function() end,
    notify = function() end,
}

pcall(_nvL.loadSettings)
_nvL.settingsLoaded = true
pcall(function()
	local saved
	if type(isfile) == "function" and isfile("Novoline/theme.txt") and type(readfile) == "function" then
		saved = readfile("Novoline/theme.txt"):match("^%s*(.-)%s*$") or ""
	end
	if saved == "Dark" then saved = "Fluent" end
	local migrated = false
	pcall(function()
		migrated = type(isfile) == "function" and isfile("Novoline/theme_default_modern.txt")
	end)
	if not migrated then
		saved = "Modern"
		pcall(function()
			if type(makefolder) == "function" and not isfolder("Novoline") then makefolder("Novoline") end
			if type(writefile) == "function" then
				writefile("Novoline/theme.txt", "Modern")
				writefile("Novoline/theme_default_modern.txt", "1")
			end
		end)
	elseif saved ~= "Fluent" and saved ~= "Modern" then
		saved = "Modern"
		pcall(function()
			if type(writefile) == "function" then writefile("Novoline/theme.txt", "Modern") end
		end)
	end
	_nvL.currentThemeName = saved
	_G._nvThemeName = saved
end)
pcall(_G._nvSeedPalette, _nvL.currentThemeName)
if _G._nv_ls_setstage then _G._nv_ls_setstage("Loading resources..", 0.58) elseif _G._nv_ls_status then _G._nv_ls_status.Text = "Loading resources.." end
_G._nv_commandPrefix = _nvL.commandPrefix

local _spatial = {
	conn = nil, addedConn = nil, removingConn = nil, reapplyConn = nil,
	suppressed = {}, sounds = {}, cooldown = 0,
	told = setmetatable({}, {__mode = "k"}),
}

function _spatial.announce(sound)
	local now = os.clock()
	if now - (_spatial.told[sound] or -99) < 20 then return end
	_spatial.told[sound] = now
	task.delay(0.2, function()
		local players = game:GetService("Players")
		local owner
		for _, p in players:GetPlayers() do
			if p.Character and sound:IsDescendantOf(p.Character) then owner = p; break end
		end
		local alert = _G._nv_islandAlert
		if owner == players.LocalPlayer then
			if alert and _G._nv_islandAlerts ~= false then return end
		elseif alert and alert({
			kind = "shield",
			title = sound.Volume == 0 and "Silenced a loud sound" or "Turned down a loud sound",
			sub = owner and ("From " .. owner.DisplayName .. "'s character") or nil,
			source = owner and owner.DisplayName or nil,
			icon = "mute",
		}) then
			return
		end
		if os.clock() >= _spatial.cooldown then
			_spatial.cooldown = os.clock() + 15
			if _nvL.notify then _nvL.notify("Spatial Shield", "A high-volume audio is being played (" .. sound.Name .. ") and it has been suppressed.") end
		end
	end)
end

local function startSpatialShield()
	if _spatial.conn then return end
	local function suppress(sound)
		local vol = sound.Volume
		if vol > 0.55 then
			_spatial.suppressed[sound.SoundId] = "S"
			sound.Volume = 0.5
		elseif vol > 0.2 then
			_spatial.suppressed[sound.SoundId] = "S2"
			sound.Volume = 0.1
		else
			_spatial.suppressed[sound.SoundId] = "Mute"
			sound.Volume = 0
		end
		_spatial.announce(sound)
	end
	table.clear(_spatial.sounds)
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("Sound") then _spatial.sounds[inst] = true end
	end
	_spatial.addedConn = workspace.DescendantAdded:Connect(function(inst)
		if inst:IsA("Sound") then _spatial.sounds[inst] = true end
	end)
	_spatial.removingConn = workspace.DescendantRemoving:Connect(function(inst)
		_spatial.sounds[inst] = nil
	end)
	_spatial.conn = game:GetService("RunService").Heartbeat:Connect(function()
		if not _nv_safety.spatialShield then return end
		for sound in _spatial.sounds do
			if sound.Parent == nil then
				_spatial.sounds[sound] = nil
			elseif sound.Playing and sound.PlaybackLoudness * sound.Volume >= 25 then
				suppress(sound)
			end
		end
	end)
	_spatial.reapplyConn = game.DescendantAdded:Connect(function(inst)
		if inst:IsA("Sound") and _spatial.suppressed[inst.SoundId] then
			local lvl = _spatial.suppressed[inst.SoundId]
			inst.Volume = lvl == "S" and 0.5 or lvl == "S2" and 0.1 or 0
		end
	end)
end
local function stopSpatialShield()
	if _spatial.conn then _spatial.conn:Disconnect()  _spatial.conn = nil end
	if _spatial.addedConn then _spatial.addedConn:Disconnect()  _spatial.addedConn = nil end
	if _spatial.removingConn then _spatial.removingConn:Disconnect()  _spatial.removingConn = nil end
	if _spatial.reapplyConn then _spatial.reapplyConn:Disconnect()  _spatial.reapplyConn = nil end
	table.clear(_spatial.sounds)
end
if _nv_safety.spatialShield then task.defer(startSpatialShield) end

local spamGuard = {
	keywords = {
		{"blox", "pink", "robux"},
		{"blox", "pink", "reward"},
		{"friend used", "blox", "robux"},
		{"your friend", "robux", "reward"},
	},
	lastNotify = 0,
	hidAt = -99,
	senders = {},
	processedObjs = setmetatable({}, {__mode = "k"}),
	setup = false,
}

function spamGuard:isSpam(msg)
	local lower = (msg or ""):lower()
	if lower == "" then return false end
	if lower:find("blox%.pink") and (lower:find("robux") or lower:find("reward")) then return true end
	local normalized = lower:gsub("[%p%c]", " "):gsub("%s+", " ")
	local tokens = {}
	for word in normalized:gmatch("%S+") do tokens[word] = true end
	local function hasAll(words)
		for _, w in words do if not tokens[w] then return false end end
		return true
	end
	if hasAll({"blox", "pink"}) and (tokens["robux"] or tokens["reward"]) then return true end
	for _, trio in self.keywords do if hasAll(trio) then return true end end
	return false
end

function spamGuard:remember(message)
	local name
	pcall(function()
		local players = game:GetService("Players")
		local p = message.TextSource and players:GetPlayerByUserId(message.TextSource.UserId)
		if p and p ~= players.LocalPlayer then name = p.DisplayName end
	end)
	if not name then return end
	table.insert(self.senders, 1, {text = message.Text, name = name, at = os.clock()})
	self.senders[9] = nil
end

function spamGuard:senderOf(shown)
	if type(shown) ~= "string" then return nil end
	local now = os.clock()
	for _, r in self.senders do
		if now - r.at < 5 and shown:find(r.text, 1, true) then return r.name end
	end
	return nil
end

function spamGuard:notify(shown, unhidden)
	if not _nv_safety.spamNotifs then return end
	local now = os.clock()
	if now - self.lastNotify < 1 then return end
	self.lastNotify = now
	task.delay(0.15, function()
		local sender = self:senderOf(shown)
		local alert = _G._nv_islandAlert
		if alert and alert({
			kind = "spam",
			title = unhidden and "Couldn't find spam to hide" or "Hid a spam message",
			sub = sender and ("From " .. sender) or nil,
			source = sender,
			icon = unhidden and "eye" or "eyeoff",
		}) then return end
		if unhidden then
			_nvL.notify("Chat Spam Not Hidden", "Couldn't hide a suspected spam bot message.")
		else
			_nvL.notify("Chat Spam Blocked", "Filtered a suspected spam bot message.")
		end
	end)
end

function spamGuard:destroy(obj)
	if not obj or self.processedObjs[obj] then return false end
	self.processedObjs[obj] = true
	local ok = pcall(function()
		local parent = obj.Parent
		if parent and parent:IsA("Frame") then
			self.processedObjs[parent] = true
			parent.Visible = false
		else
			obj.Visible = false
		end
	end)
	if ok then self.hidAt = os.clock() end
	return ok
end

function spamGuard:scrub()
	if not _nv_safety.antiSpam then return end
	local coreGui = game:GetService("CoreGui")
	local chatGuis = {}
	local lc = coreGui:FindFirstChild("Chat")
	local ec = coreGui:FindFirstChild("ExperienceChat")
	if lc then table.insert(chatGuis, lc) end
	if ec then table.insert(chatGuis, ec) end
	for _, chatGui in chatGuis do
		for _, desc in chatGui:GetDescendants() do
			if (desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox")) and desc.Text and self:isSpam(desc.Text) then
				if self:destroy(desc) then self:notify(desc.Text) end
			end
		end
	end
end

function spamGuard:setupScrubber()
	if self.setup then return end
	self.setup = true
	local coreGui = game:GetService("CoreGui")
	local hooked = {}
	local function hookChatGui(chatGui)
		if not chatGui or hooked[chatGui] then return end
		hooked[chatGui] = true
		chatGui.DescendantAdded:Connect(function(desc)
			if not _nv_safety.antiSpam then return end
			if desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
				task.defer(function()
					if self:isSpam(desc.Text or "") then
						if self:destroy(desc) then self:notify(desc.Text) end
					end
				end)
			end
		end)
	end
	hookChatGui(coreGui:FindFirstChild("Chat"))
	hookChatGui(coreGui:FindFirstChild("ExperienceChat"))
	pcall(function()
		coreGui.ChildAdded:Connect(function(child)
			if child.Name == "Chat" or child.Name == "ExperienceChat" then hookChatGui(child) end
		end)
	end)
	local tcs = game:FindFirstChildOfClass("TextChatService")
	if tcs then
		tcs.MessageReceived:Connect(function(message)
			if not _nv_safety.antiSpam or not message then return end
			if not self:isSpam(message.Text or "") then return end
			self:remember(message)
			task.spawn(function() self:scrub() end)
			local at, text = os.clock(), message.Text
			task.delay(1.5, function()
				self:scrub()
				if _nv_safety.antiSpam and self.hidAt < at - 1 then self:notify(text, true) end
			end)
		end)
	end
end

task.spawn(function() spamGuard:setupScrubber() end)

local function sendWebhook(url, data)
	if not url or url == "" then return end
	local reqFunc = http_request or httprequest or request or httpRequest
	if not reqFunc then return end
	pcall(reqFunc, {
		Url = url,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = game:GetService("HttpService"):JSONEncode(data),
	})
end

local _webhookConns = {}
local function hookWebhooks()
	for _, c in _webhookConns do pcall(function() c:Disconnect() end) end
	_webhookConns = {}
	local plrs = game:GetService("Players")

	if _nv_safety.webhookChat and _nv_safety.webhookChatUrl ~= "" then
		local function hookPlayerChat(p)
			local cc = p.Chatted:Connect(function(msg)
				if not _nv_safety.webhookChat then return end
				sendWebhook(_nv_safety.webhookChatUrl, {
					content = msg,
					username = p.DisplayName .. " (@" .. p.Name .. ")",
					avatar_url = "https://www.roblox.com/headshot-thumbnail/image?userId=" .. p.UserId .. "&width=420&height=420&format=png",
					allowed_mentions = { parse = {} },
				})
			end)
			table.insert(_webhookConns, cc)
		end
		for _, p in plrs:GetPlayers() do hookPlayerChat(p) end
		local ca = plrs.PlayerAdded:Connect(hookPlayerChat)
		table.insert(_webhookConns, ca)
	end

	if _nv_safety.webhookJoin and _nv_safety.webhookJoinUrl ~= "" then
		local ca = plrs.PlayerAdded:Connect(function(p)
			if not _nv_safety.webhookJoin then return end
			sendWebhook(_nv_safety.webhookJoinUrl, {
				content = p.DisplayName .. " (@" .. p.Name .. ") joined the server.",
				username = p.DisplayName,
				avatar_url = "https://www.roblox.com/headshot-thumbnail/image?userId=" .. p.UserId .. "&width=420&height=420&format=png",
				allowed_mentions = { parse = {} },
			})
		end)
		local cr = plrs.PlayerRemoving:Connect(function(p)
			if not _nv_safety.webhookJoin then return end
			sendWebhook(_nv_safety.webhookJoinUrl, {
				content = p.DisplayName .. " (@" .. p.Name .. ") left the server.",
				username = p.DisplayName,
				avatar_url = "https://www.roblox.com/headshot-thumbnail/image?userId=" .. p.UserId .. "&width=420&height=420&format=png",
				allowed_mentions = { parse = {} },
			})
		end)
		table.insert(_webhookConns, ca)
		table.insert(_webhookConns, cr)
	end
end
hookWebhooks()

pcall(function()
    local hs = game:GetService("HttpService")
    if isfile and isfile("Novoline/binds.json") then
        local ok, data = pcall(hs.JSONDecode, hs, readfile("Novoline/binds.json"))
        if ok and type(data) == "table" then _nvL._nv_binds = data end
    end
end)

pcall(function()
    local hs = game:GetService("HttpService")
    if isfile and isfile("Novoline/autoexecute.json") then
        local ok, data = pcall(hs.JSONDecode, hs, readfile("Novoline/autoexecute.json"))
        if ok and type(data) == "table" then _nvL._nv_autoexec = data end
    end
end)

do
    local qot = queue_on_teleport or queueonteleport
    if type(qot) == "function" then
        local _s = {104,116,116,112,115,58,47,47,110,111,118,111,108,105,110,101,46,112,114,111}
        local _u = "" for _,v in _s do _u = _u .. string.char(v) end
        qot([[
            do
                local LOCK = "Novoline/.exec_lock"
                local now = os.time()
                local ok, raw = pcall(readfile, LOCK)
                if ok and tonumber(raw) and (now - tonumber(raw)) < 10 then return end
                pcall(function()
                    if not isfolder("Novoline") then makefolder("Novoline") end
                    writefile(LOCK, tostring(now))
                end)
            end
            local ok, data = pcall(function()
                local hs = game:GetService("HttpService")
                return hs:JSONDecode(readfile("Novoline/settings.json"))
            end)
            if ok and type(data) == "table" and data.autoExecEnabled == false then return end
            if not game:IsLoaded() then game.Loaded:Wait() end
            loadstring(game:HttpGet("]] .. _u .. [["))()
        ]])
    end
end

_G._nv_propertyTweens = setmetatable({}, { __mode = "k" })
local _nvTextLock = setmetatable({}, { __mode = "k" })
function _nvL._nvTextLockState(uiScale)
	local state = _nvTextLock[uiScale]
	if state ~= nil then return state or nil end
	local host = uiScale.Parent
	if not (host and host:IsA("GuiObject")) then
		_nvTextLock[uiScale] = false
		return nil
	end
	local function nested(d)
		local p = d.Parent
		while p and p ~= host do
			if p:IsA("GuiObject") then
				local u = p:FindFirstChildOfClass("UIScale")
				if u and u.Name ~= "TextLock" then return true end
			end
			p = p.Parent
		end
		return false
	end
	local texts = {}
	for _, d in host:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextBox") or (d:IsA("TextButton") and d.Text ~= "")) and not d.TextScaled and not nested(d) then
			if #texts >= 8 then
				_nvTextLock[uiScale] = false
				return nil
			end
			texts[#texts + 1] = d
		end
	end
	if #texts == 0 then
		_nvTextLock[uiScale] = false
		return nil
	end
	state = { on = false, list = {} }
	for i = 1, #texts do
		local lock = createInstance("UIScale", { Name = "TextLock", Parent = texts[i] })
		state.list[i] = lock
	end
	_nvTextLock[uiScale] = state
	uiScale:GetPropertyChangedSignal("Scale"):Connect(function()
		local current = _nvTextLock[uiScale]
		if not current then return end
		local inv = 1
		if current.on then
			local s = uiScale.Scale
			if s > 0.05 and math.abs(s - 1) >= 0.004 then inv = 1 / s end
		end
		for i = 1, #current.list do
			local lock = current.list[i]
			if lock.Parent and math.abs(lock.Scale - inv) > 0.0008 then lock.Scale = inv end
		end
	end)
	return state
end
local _nvTextService = game:GetService("TextService")
function _G._nvFitText(label, maxSize, minSize)
	if not (label and label.Parent) or label:GetAttribute("_nvFit") then return end
	label:SetAttribute("_nvFit", true)
	label.TextScaled = false
	maxSize, minSize = maxSize or label.TextSize, minSize or 8
	local pending = false
	local function width()
		local s, p = 1, label.Parent
		while p and p:IsA("GuiObject") do
			local u = p:FindFirstChildOfClass("UIScale")
			if u and u.Name ~= "TextLock" and u.Scale > 0.05 then s *= u.Scale end
			p = p.Parent
		end
		return label.AbsoluteSize.X / s
	end
	local function apply()
		if not label.Parent then return end
		local held = label.Parent
		while held do
			if held.GetAttribute and held:GetAttribute("_nvPlaceHold") then
				if not pending then
					pending = true
					task.delay(0.08, function()
						pending = false
						apply()
					end)
				end
				return
			end
			held = held.Parent
		end
		local w = width()
		if w < 12 then return end
		local font, text, size = label.Font, label.Text, maxSize
		if text ~= "" then
			local ok, measured = pcall(_nvTextService.GetTextSize, _nvTextService, text, maxSize, font, Vector2.new(4000, 80))
			local px = ok and measured and measured.X or 0
			if px > w and px > 0 then
				size = math.max(minSize, math.floor(maxSize * w / px + 0.001))
				local ok2, again = pcall(_nvTextService.GetTextSize, _nvTextService, text, size, font, Vector2.new(4000, 80))
				local px2 = ok2 and again and again.X or 0
				if px2 > w and size > minSize then size = math.max(minSize, math.floor(size * w / px2 + 0.001)) end
			end
		end
		if label.TextSize ~= size then label.TextSize = size end
	end
	label:GetPropertyChangedSignal("Text"):Connect(function()
		pending = false
		apply()
	end)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if pending then return end
		pending = true
		task.delay(0.12, function()
			pending = false
			apply()
		end)
	end)
	task.defer(apply)
end
do
	require("./ui/fades")({
		_nvAny = _nvAny,
		runService = runService,
		tweenService = tweenService,
	})
end
local function tween(obj, info, goals)
	if not (obj and obj.Parent) then return end
	if goals.GroupTransparency ~= nil and obj:GetAttribute("NvFade") then
		local others = {}
		for key, value in goals do
			if key ~= "GroupTransparency" then others[key] = value end
		end
		local fade = _G._nv_frameFade(obj, goals.GroupTransparency, info)
		if not _nvAny(others) then return fade end
		goals = others
	end
	local reveal = _G._nv_revealBase
	local pending = reveal and not _G._nv_revealing and reveal[obj]
	if pending then
		for key in goals do
			if pending[key] ~= nil then pending[key] = nil end
		end
	end
	if obj:IsA("UIScale") and type(goals.Scale) == "number" then
		local a, b = obj.Scale, goals.Scale
		local state = _nvL._nvTextLockState(obj)
		if state then
			state.on = a >= 0.9 and a <= 1.12 and b >= 0.9 and b <= 1.12
			if not state.on then
				for i = 1, #state.list do
					local lock = state.list[i]
					if lock.Parent and lock.Scale ~= 1 then lock.Scale = 1 end
				end
			end
		end
	end
	local tracked = _G._nv_propertyTweens[obj]
	if not tracked then
		tracked = {}
		_G._nv_propertyTweens[obj] = tracked
	end
	local meta = _G._nv_tweenMeta
	if not meta then
		meta = setmetatable({}, {__mode = "k"})
		_G._nv_tweenMeta = meta
	end
	local cancelled = {}
	local carry = {}
	for property in goals do
		local previous = tracked[property]
		if previous and not cancelled[previous] then
			cancelled[previous] = true
			local m = meta[previous]
			local state = previous.PlaybackState
			if m and (state == Enum.PlaybackState.Playing or state == Enum.PlaybackState.Delayed) then
				local rest = nil
				for key, value in m.goals do
					if goals[key] == nil then
						rest = rest or {}
						rest[key] = value
					end
				end
				if rest then carry[#carry + 1] = {m, rest} end
			end
			pcall(function() previous:Cancel() end)
			for trackedProperty, trackedTween in tracked do
				if trackedTween == previous then tracked[trackedProperty] = nil end
			end
		end
	end
	local motion
	pcall(function()
		motion = tweenService:Create(obj, info, goals)
	end)
	if not motion then return end
	meta[motion] = {goals = goals, info = info, start = os.clock()}
	for property in goals do tracked[property] = motion end
	pcall(function() motion:Play() end)
	for i = 1, #carry do
		local m, rest = carry[i][1], carry[i][2]
		local used = os.clock() - m.start
		local wait = math.max(0, m.info.DelayTime - used)
		local left = math.max(0.05, m.info.Time - math.max(0, used - m.info.DelayTime))
		local restInfo = TweenInfo.new(left, m.info.EasingStyle, m.info.EasingDirection, 0, false, wait)
		local follow
		pcall(function() follow = tweenService:Create(obj, restInfo, rest) end)
		if follow then
			meta[follow] = {goals = rest, info = restInfo, start = os.clock()}
			for key in rest do tracked[key] = follow end
			pcall(function() follow:Play() end)
		end
	end
	return motion
end

do
	require("./ui/microKit")({
		C = C,
		createInstance = createInstance,
		tween = tween,
	})
end

do
	require("./ui/glassSlider")({
		createInstance = createInstance,
		tween = tween,
		userInputService = userInputService,
	})
end

local ICONS = {
    { name = "Home",       w = 420,  panelH = 440 },
    { name = "Commands",   w = 420,  panelH = 320 },
    { name = "Playerlist", w = 420,  panelH = 300 },
    { name = "Music",      w = 400,  panelH = 470 },
    { name = "Scripts",    w = 420,  panelH = 480 },
    { name = "Settings",   w = 420,  panelH = 320 },
    { name = "Plus",       w = 500,  panelH = 350 },
}

_nvL.activeIndex = 0
_nvL._savedTabIndex = 1
_nvL.panelOpen = false
do
local _musicCoverActive = false
end

local function tw(o, info, props)
	return tween(o, info, props)
end

local T_FAST = TweenInfo.new(0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
do
local _T_MED = TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
local _T_SEP_IN = TweenInfo.new(0.26, Enum.EasingStyle.Quint,       Enum.EasingDirection.Out)
local _T_SEP_OUT = TweenInfo.new(0.18, Enum.EasingStyle.Quint,       Enum.EasingDirection.In)
end

if _G._nv_ls_setstage then _G._nv_ls_setstage("Loading resources..", 0.82) elseif _G._nv_ls_status then _G._nv_ls_status.Text = "Loading resources.." end
local sg = createInstance("ScreenGui", { Name = "GlassCommandBar", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true, DisplayOrder = 56 })
_G._nv_stealthParent(sg)
if not pcall(function()
	require("./ui/haptics")({
		container = sg,
		userInputService = userInputService,
	})
end) then
	_G._nv_haptic, _G._nv_hapticsReset = nil, nil
end

_nvL.navIcons = {}




local _fabSg = createInstance("ScreenGui", { Name = "NV_FAB", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 99999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
_G._nv_stealthParent(_fabSg)
do
	local bag = _G._nvThemeRoots
	if type(bag) ~= "table" then
		bag = {}
		_G._nvThemeRoots = bag
	end
	bag[#bag + 1] = _fabSg
end

local FAB_W, FAB_H = 118, 32
local _fab = createInstance("Frame", {
	Name = "MobileToggle",
	Size = UDim2.new(0, FAB_W, 0, FAB_H),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = C.CARD,
	ZIndex = 200,
	Active = true,
	Visible = false,
	Parent = _fabSg,
})
createInstance("UICorner", { Parent = _fab, CornerRadius = UDim.new(1, 0) })

local _fabX, _fabY = 0, 0
function _nvL._fabTop()
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local band = (ok and typeof(inset) == "Vector2") and inset.Y or 36
	return math.max(6, math.floor((band - FAB_H) / 2 + 0.5))
end
local function _setFabPos(x, y)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
	local half = FAB_W / 2 + 8
	_fabX = math.clamp(tonumber(x) or vp.X / 2, half, math.max(half, vp.X - half))
	_fabY = _nvL._fabTop()
	_fab.Position = UDim2.new(0, _fabX, 0, _fabY)
end
do
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
	_setFabPos(vp.X / 2, 0)
end
task.defer(function()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
	_setFabPos(vp.X / 2, 0)
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			_setFabPos(_fabX, 0)
		end)
	end
end)

local _fabIcon = createInstance("ImageLabel", {
	Parent = _fab,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 11, 0.5, 0),
	Size = UDim2.new(0, 18, 0, 18),
	Image = "rbxassetid://137047199953006",
	ImageColor3 = Color3.fromRGB(255, 255, 255),
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 201,
})
do
	local label = createInstance("TextLabel", {
		Parent = _fab,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 35, 0.5, 0),
		Size = UDim2.new(1, -46, 1, 0),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Text = "Novoline",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 201,
	})
	_fabIcon:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		label.TextColor3 = _fabIcon.ImageColor3
	end)
end

do
local _fabBtn = createInstance("TextButton", { Parent = _fab, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 202, AutoButtonColor = false })

local _fabWasDragged = false
_fabBtn.Activated:Connect(function()
	if _fabWasDragged then _fabWasDragged = false; return end
	if not _nvL._fabOpenUI then return end
	_nvL._fabOpenUI()
end)

local _fabInp = nil
local _fabStart = Vector2.zero
local _fabFabStart = Vector2.zero

_fabBtn.InputBegan:Connect(function(inp)
	if inp.UserInputType ~= Enum.UserInputType.Touch
	and inp.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	_fabInp = inp
	_fabWasDragged = false
	_fabStart = Vector2.new(inp.Position.X, inp.Position.Y)
	_fabFabStart = Vector2.new(_fabX, _fabY)
end)

runService.RenderStepped:Connect(function()
	if not _fabInp then return end
	local delta = Vector2.new(_fabInp.Position.X, _fabInp.Position.Y) - _fabStart
	if not _fabWasDragged and math.abs(delta.X) < 14 then return end
	_fabWasDragged = true
	_setFabPos(_fabFabStart.X + delta.X, 0)
end)

userInputService.InputEnded:Connect(function(inp)
	if inp == _fabInp then _fabInp = nil end
end)
end


do
local _WP_TARGET_TRANSPARENCY = 0.85
end
local bgWallpaper = createInstance("ImageLabel", {
	Name = "Wallpaper",
	Size = UDim2.new(1, 0, 1, 0),
	Position = UDim2.new(0, 0, 0, 0),
	BackgroundTransparency = 1,
	Image = "",
	ImageColor3 = Color3.fromRGB(255, 254, 254),
	ImageTransparency = 1,
	ScaleType = Enum.ScaleType.Crop,
	ZIndex = 1,
})

do
local uiScale = createInstance("UIScale", { Parent = sg, Scale = 1 })
local _wrapScale = nil
end

_nvL._updateScale = function() end

_nvL.shadow = createInstance("ImageLabel", {
	Name = "Shadow",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 60),
	AnchorPoint = Vector2.new(0, 0),
	Size = UDim2.new(0, 400, 0, 580),
	Image = "rbxassetid://6014261993",
	ImageColor3 = Color3.fromRGB(0, 0, 0),
	ImageTransparency = 0.62,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Rect.new(49, 49, 450, 450),
	ZIndex = 19,
	Visible = false,
	Parent = sg,
})

_nvL.overlay = createInstance("Frame", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 10,
	Visible = false,
	Parent = sg,
})

local main = createInstance("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0, 1),
	Size = UDim2.new(0, 430, 0, 610),
	Position = UDim2.new(0, 16, 1, -82),
	BackgroundColor3 = C.PANEL,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	ZIndex = 20,
	Visible = false,
	Parent = sg,
})
createInstance("UICorner", { Parent = main, CornerRadius = UDim.new(0, 16) })

do
local _mainSink = createInstance("TextButton", { Parent = main, Name = "InputSink", Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1, Text = "", ZIndex = 1, AutoButtonColor = false })
end

bgWallpaper.Visible = false  bgWallpaper.Parent = main

_nvL.grad = createInstance("UIGradient", {
	Parent = main,
	Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0,   Color3.fromRGB(24, 24, 28)),
	ColorSequenceKeypoint.new(1,   Color3.fromRGB(18, 18, 22)),
}),
	Rotation = 180,
})

local homeOverlay = nil
do
end
_nvL.closeHomeOverlay = function() end
do
local _homeWash = nil
end


_nvL._fabOpenUI = function()
	if _G._nvDiscordHoldUi then return end
	if _nvL.isOpen then
		_nvL.isOpen = false
		if _G._nv_setWrapVisible then _G._nv_setWrapVisible(false) end
		if _G._nv_playOpenSound then pcall(_G._nv_playOpenSound, true) end
		_fabIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
	else
		_nvL.isOpen = true
		if _G._nv_setWrapVisible then _G._nv_setWrapVisible(true) end
		if _G._nv_playOpenSound then pcall(_G._nv_playOpenSound) end
		_fabIcon.ImageColor3 = C.ACCENT
	end
end

local musicCoverActive = false
local musicIslandCover = createInstance("ImageLabel", {
	Name = "MusicIslandCover",
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	Image = "",
	ImageTransparency = 1,
	ScaleType = Enum.ScaleType.Crop,
	ZIndex = 3,
	Parent = main,
})
createInstance("UICorner", { Parent = musicIslandCover, CornerRadius = UDim.new(0, 12) })
local _micDim = createInstance("Frame", { Parent = musicIslandCover, BackgroundColor3 = Color3.fromRGB(0,0,0), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1,0,1,0), ZIndex = 3 })
createInstance("UICorner", { Parent = _micDim, CornerRadius = UDim.new(0, 12) })
local _micDimGrad = createInstance("UIGradient", {
	Parent = _micDim,
	Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0,0.40), NumberSequenceKeypoint.new(0.12,0.62),
	NumberSequenceKeypoint.new(0.22,0.78), NumberSequenceKeypoint.new(0.45,0.85),
	NumberSequenceKeypoint.new(0.55,0.85), NumberSequenceKeypoint.new(0.78,0.60),
	NumberSequenceKeypoint.new(0.87,0.15), NumberSequenceKeypoint.new(1,0.02),
}),
	Rotation = 90,
})


function _nvL.showMusicCover()
	if musicIslandCover.Image == "" then return end
	musicCoverActive = true
	tw(musicIslandCover, TweenInfo.new(0.5, Enum.EasingStyle.Quint), {ImageTransparency = 0})
	tw(_micDim,          TweenInfo.new(0.5, Enum.EasingStyle.Quint), {BackgroundTransparency = 0})
end
local function hideMusicCover()
	if not musicCoverActive then return end
	musicCoverActive = false
	tw(musicIslandCover, TweenInfo.new(0.4, Enum.EasingStyle.Quint), {ImageTransparency = 1})
	tw(_micDim,          TweenInfo.new(0.35, Enum.EasingStyle.Quint), {BackgroundTransparency = 1})
end

function _nvL.shiftBackpack(_open) end

local topBar = createInstance("Frame", { Name = "TopBar", Size = UDim2.new(1,0,0,44), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 21, Parent = main })

_nvL._tdiv = createInstance("Frame", {
	Parent = topBar,
	Size = UDim2.new(1,-32,0,1),
	Position = UDim2.new(0,16,1,-1),
	Visible = false,
	BackgroundColor3 = C.DIV,
	BorderSizePixel = 0,
	BackgroundTransparency = 0,
	ZIndex = 22,
})

logo = createInstance("ImageLabel", {
	Name = "Logo",
	BackgroundTransparency = 1,
	Position = UDim2.new(0,16,0.5,0),
	AnchorPoint = Vector2.new(0,0.5),
	Size = UDim2.new(0, 18, 0, 18),
	Image = "rbxassetid://99791678050387",
	ImageColor3 = C.ACCENT,
	ZIndex = 22,
	Parent = topBar,
})

_nvL._activeTabLabel = createInstance("TextLabel", {
	Parent = topBar,
	Name = "ActiveTabLabel",
	BackgroundTransparency = 1,
	Position = UDim2.new(0,40,0,0),
	Size = UDim2.new(1,-76,1,0),
	Text = "Home",
	TextColor3 = C.TEXT,
	TextSize = 13,
	Font = Enum.Font.GothamMedium,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 22,
})

local _closeBtn = createInstance("TextButton", {
	Parent = topBar,
	Name = "Close",
	AnchorPoint = Vector2.new(1,0.5),
	Position = UDim2.new(1,-12,0.5,0),
	Size = UDim2.new(0,26,0,26),
	BackgroundColor3 = C.BG,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	ZIndex = 22,
	Visible = _isMobile,
	Active = _isMobile,
})
createInstance("UICorner", { Parent = _closeBtn, CornerRadius = UDim.new(1,0) })
do
local _cbStroke = createInstance("UIStroke", { Parent = _closeBtn, Color = C.STROKE, Thickness = 1, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

_nvL._closeIco = createInstance("ImageLabel", {
	Parent = _closeBtn,
	AnchorPoint = Vector2.new(0.5,0.5),
	Position = UDim2.new(0.5,0,0.5,0),
	Size = UDim2.new(0, 12, 0, 12),
	BackgroundTransparency = 1,
	Icon = "dismiss",
	ImageColor3 = C.DIM,
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 23,
})

_closeBtn.MouseEnter:Connect(function()
	tw(_closeBtn, T_FAST, {BackgroundColor3 = Color3.fromRGB(60, 28, 28)})
	tw(_nvL._closeIco, T_FAST, {ImageColor3 = C.DANGER})
end)
_closeBtn.MouseLeave:Connect(function()
	tw(_closeBtn, T_FAST, {BackgroundColor3 = C.BG})
	tw(_nvL._closeIco, T_FAST, {ImageColor3 = C.DIM})
end)
_closeBtn.MouseButton1Click:Connect(function()
	_nvL.isOpen = false
	if _G._nv_setWrapVisible then _G._nv_setWrapVisible(false) end
	if _isMobile then _fabIcon.ImageColor3 = Color3.fromRGB(255, 255, 255) end
end)

local contentArea = createInstance("Frame", { Name = "ContentArea", BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 1, 0), ClipsDescendants = true, ZIndex = 21 })

local contentFrames = {}
local builders = {}

local _globalBg = createInstance("ImageLabel", {
	Name = "GlobalTabBg",
	BackgroundColor3 = C.PANEL,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	ScaleType = Enum.ScaleType.Crop,
	ImageTransparency = 1,
	ZIndex = 13,
	Visible = false,
})
createInstance("UICorner", { Parent = _globalBg, CornerRadius = UDim.new(0, 14) })

local _globalOv = createInstance("Frame", {
	Name = "GlobalTabOverlay",
	BackgroundColor3 = C.OVERLAY,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, 0),
	ZIndex = 14,
	Visible = false,
})
createInstance("UICorner", { Parent = _globalOv, CornerRadius = UDim.new(0, 14) })

do
local _globalBgLoaded = false
end

_nvL._homeShownAt = nil
local _tabBuilt = {}
local function _nv_createTabFrame(idx, startVisible)
	local cf = createInstance("Frame", {
		Name = "Content_" .. ICONS[idx].name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 22,
		ClipsDescendants = true,
		Visible = startVisible,
		Parent = contentArea,
	})
	contentFrames[idx] = cf

	return cf
end

function _nvL._nv_unloadTab(idx)
	local cf = contentFrames[idx]
	if cf and cf.Parent then
		cf.Visible = false
	elseif cf then
		contentFrames[idx] = nil
		_tabBuilt[idx] = nil
	end
end

function _nvL._nv_unloadOtherTabs(keepIdx)
	local toDrop = {}
	for i in contentFrames do
		if i ~= keepIdx then
			toDrop[#toDrop + 1] = i
		end
	end
	for _, i in toDrop do
		_nvL._nv_unloadTab(i)
	end
end

local function _nv_ensureTabBuilt(idx)
	if _tabBuilt[idx] then return true end
	local cf = contentFrames[idx]
	if not cf or not cf.Parent then return false end
	if not builders[idx] then return false end
	_tabBuilt[idx] = true
	local _ok, _err = pcall(builders[idx], cf)
	if not _ok then
		_tabBuilt[idx] = false
		warn("Novoline: Tab builder error for " .. tostring(ICONS[idx] and ICONS[idx].name) .. ": " .. tostring(_err))
		return false
	end
	task.defer(function() pcall(_nvL.applyThemeTo, cf) end)
	task.defer(function() if _G._nv_scrollFadeAll then pcall(_G._nv_scrollFadeAll, cf) end end)
	return true
end

_G._nv_tabMotionToken = 0
do
function _nvL.showTab(idx, animated)
	if idx == 1 then _nvL._homeShownAt = _nvL._homeShownAt or os.clock() end
	contentArea.Visible = true
	_G._nv_tabMotionToken = _nvN(_G._nv_tabMotionToken) + 1
	local motionToken = _G._nv_tabMotionToken
	local nextFrame = contentFrames[idx]
	if not contentFrames[idx] then
		nextFrame = _nv_createTabFrame(idx, animated == false)
	else
		nextFrame.Position = UDim2.new(0, 0, 0, 0)
		nextFrame.Size = UDim2.new(1, 0, 1, 0)
	end
	if not _tabBuilt[idx] then
		if builders[idx] then
			_nv_ensureTabBuilt(idx)
		else
			task.spawn(function()
				local spins = 0
				while not builders[idx] and nextFrame.Parent and spins < 200 do
					spins = _nvN(spins) + 1
					task.wait(0.05)
				end
				if nextFrame.Parent then _nv_ensureTabBuilt(idx) end
			end)
		end
	end
	local hadOutgoing = false
	for i, cf in contentFrames do
		if cf and cf.Parent and i ~= idx and cf.Visible then
			if animated == false then
				cf.Visible = false
			else
				hadOutgoing = true
			end
		end
	end
	if animated == false then
		nextFrame.Visible = true
		nextFrame.Position = UDim2.new(0, 0, 0, 0)
		nextFrame.Size = UDim2.new(1, 0, 1, 0)
		_nvL._nv_unloadOtherTabs(idx)
	else
		nextFrame.Visible = false
		nextFrame.Position = UDim2.new(0, 0, 0, 0)
		nextFrame.Size = UDim2.new(1, 0, 1, 0)
		task.delay(hadOutgoing and 0.06 or 0, function()
			if motionToken ~= _G._nv_tabMotionToken or not nextFrame.Parent then return end
			for i, cf in contentFrames do
				if i ~= idx and cf and cf.Parent then
					cf.Visible = false
					cf.Position = UDim2.new(0, 0, 0, 0)
					cf.Size = UDim2.new(1, 0, 1, 0)
				end
			end
			nextFrame.Visible = true
			nextFrame.Position = UDim2.new(0, 0, 0, 12)
			tween(nextFrame, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)})
			if _G._nv_cascade then pcall(_G._nv_cascade, nextFrame, {step = 0.04}) end
			_nvL._nv_unloadOtherTabs(idx)
		end)
	end
 _globalBg.Visible=false
 _globalOv.Visible=false
	if idx == 4 then _nvL.showMusicCover() else hideMusicCover() end
	if idx == 1 and _G._nv_resetHomeLanding then pcall(_G._nv_resetHomeLanding) end
end

do
local _input
local _btnRefs
end

local _fixedPanels = {}

_G._nv_glassParts = setmetatable({}, {__mode = "k"})
do
	require("./ui/glass")({
		createInstance = createInstance,
	})
end
do
	require("./ui/themePresets")({
		C = C,
		createInstance = createInstance,
		tween = tween,
		userInputService = userInputService,
	})
end
_G._nv_switchLook = {
	ON = Color3.fromRGB(242, 242, 244), OFF = Color3.fromRGB(58, 58, 62),
	KNOB_ON = Color3.fromRGB(18, 18, 20), KNOB_OFF = Color3.new(1, 1, 1),
	TONE = 0.4, MOTION = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
}
_G._nv_switchFills = _G._nv_switchFills or {}
_G._nv_switchAccent = function()
	local c = _G._nv_tintColor
	if typeof(c) ~= "Color3" then c = _G._nv_themeColor end
	if typeof(c) ~= "Color3" then return Color3.new(1, 1, 1) end
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.min(s, 0.7), math.max(v, 0.85))
end
_G._nv_repaintSwitches = function(duration)
	local col = _G._nv_switchAccent()
	for fill in _G._nv_switchFills do
		if fill.Parent then tween(fill, TweenInfo.new(duration or 0.6), {BackgroundColor3 = col}) else _G._nv_switchFills[fill] = nil end
	end
end
_G._nv_switch = function(parent, on, o)
	o = o or {}
	local look = _G._nv_switchLook
	local W, H, KW, KH, PW, PH = 52, 26, 32, 22, 44, 30
	local track = createInstance(o.clickable and "TextButton" or "Frame")
	if o.clickable then track.Text = "" track.AutoButtonColor = false end
	track.Name = o.name or "Switch"
	track.AnchorPoint = o.anchor or Vector2.new(1, 0.5)
	track.Position = o.position or UDim2.new(1, -14, 0.5, 0)
	track.Size = UDim2.fromOffset(W, H) track.BorderSizePixel = 0 track.ZIndex = o.z or 21
	track.BackgroundColor3 = Color3.new(1, 1, 1) track.BackgroundTransparency = 0.86
	track:SetAttribute("NvNoTone", true)
	createInstance("UICorner", { Parent = track, CornerRadius = UDim.new(1, 0) })
	local fill = createInstance("Frame", { Parent = track, Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = track.ZIndex })
	fill:SetAttribute("NvNoTone", true)
	_G._nv_switchFills[fill] = true
	fill.Destroying:Connect(function() _G._nv_switchFills[fill] = nil end)
	createInstance("UICorner", { Parent = fill, CornerRadius = UDim.new(1, 0) })
	local knob = createInstance("Frame", { Parent = track, Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(KW, KH), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = track.ZIndex + 1 })
	knob:SetAttribute("NvNoTone", true)
	createInstance("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })
	local rim = createInstance("UIStroke", { Parent = knob, Name = "GlassRim", Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 1 })
	pcall(function()
		createInstance("UIShadow", { Parent = knob, Name = "KnobShadow", Color = Color3.new(0, 0, 0), BlurRadius = UDim.new(0, 6), Offset = UDim2.fromOffset(0, 1), Transparency = 0.62 })
	end)
	local state, pressed = on and true or false, false
	local drag, pressBtn, token, travelAt = nil, nil, 0, 0
	local PRESS = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local SETTLE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local GLIDE = TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local FILL = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local NOW = TweenInfo.new(0)
	local LENS, ON_FILL = 0.82, 0.25
	local accent = _G._nv_switchAccent
	local function knobX(v) return v and (W - 2 - KW / 2) or (2 + KW / 2) end
	local function render(info)
		local lens = pressed and drag ~= nil and drag.moved == true
		local kg = {
			Size = lens and UDim2.fromOffset(PW, PH) or UDim2.fromOffset(KW, KH),
			Position = UDim2.new(0, knobX(state), 0.5, 0),
			BackgroundTransparency = lens and LENS or 0,
		}
		local fg = {BackgroundTransparency = state and ON_FILL or 1}
		fill.BackgroundColor3 = accent()
		if info then
			tween(knob, info, kg)
			tween(fill, info, fg)
			tween(rim, info, {Transparency = lens and 0.25 or 1})
		else
			knob.Size, knob.Position, knob.BackgroundTransparency = kg.Size, kg.Position, kg.BackgroundTransparency
			fill.BackgroundTransparency = fg.BackgroundTransparency
			rim.Transparency = lens and 0.25 or 1
		end
	end
	local function settle()
		pressed = false
		fill.BackgroundColor3 = accent()
		tween(knob, GLIDE, {Position = UDim2.new(0, knobX(state), 0.5, 0)})
		tween(knob, SETTLE, {Size = UDim2.fromOffset(KW, KH), BackgroundTransparency = 0})
		tween(rim, SETTLE, {Transparency = 1})
		tween(fill, FILL, {BackgroundTransparency = state and ON_FILL or 1})
	end
	local function travel()
		token += 1
		travelAt = os.clock()
		settle()
	end
	local function set(v, animate)
		local changed = (v and true or false) ~= state
		state = v and true or false
		if changed and pressed and _G._nv_haptic then _G._nv_haptic("toggle") end
		if animate and changed and not drag then
			travel()
		else
			render(animate and look.MOTION or nil)
		end
	end
	local function hookPress(btn)
		if pressBtn then return end
		pressBtn = btn
		btn.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				pressed = true
				token += 1
				drag = {startX = input.Position.X, from = state, moved = false, input = input}
			end
		end)
	end
	local moved = userInputService.InputChanged:Connect(function(input)
		local d = drag
		if not (pressed and d) then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= d.input then return end
		local scale = track.AbsoluteSize.X / W
		if scale <= 0 then scale = 1 end
		local dx = (input.Position.X - d.startX) / scale
		if not d.moved then
			if math.abs(dx) < 6 then return end
			d.moved = true
			d.blocked = pressBtn and pcall(function() pressBtn.Interactable = false end) or false
			tween(knob, PRESS, {Size = UDim2.fromOffset(PW, PH), BackgroundTransparency = LENS})
			tween(rim, PRESS, {Transparency = 0.25})
		end
		local lo, hi = knobX(false), knobX(true)
		local x = math.clamp(knobX(d.from) + dx, lo, hi)
		local progress = (x - lo) / math.max(1, hi - lo)
		tween(knob, NOW, {Position = UDim2.new(0, x, 0.5, 0)})
		fill.BackgroundColor3 = accent()
		tween(fill, NOW, {BackgroundTransparency = 1 - (1 - ON_FILL) * progress})
		d.goal = progress > 0.5
	end)
	local released = userInputService.InputEnded:Connect(function(input)
		if not pressed then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local d = drag
		drag = nil
		local at = os.clock()
		if d and d.moved then
			if d.blocked and pressBtn then
				task.defer(function() pcall(function() pressBtn.Interactable = true end) end)
				if d.goal ~= nil and d.goal ~= state and getconnections then
					for _, sig in {pressBtn.MouseButton1Click, pressBtn.Activated} do
						local cs = getconnections(sig)
						if #cs > 0 then
							for _, c in cs do pcall(function() c:Fire() end) end
							break
						end
					end
				end
			end
			if travelAt < at then settle() end
			return
		end
		task.delay(0.25, function()
			if travelAt < at and pressed then settle() end
		end)
	end)
	track.Destroying:Connect(function()
		moved:Disconnect()
		released:Disconnect()
	end)
	set(on, false)
	track.Parent = parent
	if track:IsA("GuiButton") then
		hookPress(track)
	else
		local p, depth = parent, 0
		while p and depth < 3 and not p:IsA("GuiButton") do p, depth = p.Parent, depth + 1 end
		if p and p:IsA("GuiButton") then
			hookPress(p)
		else
			track.ChildAdded:Connect(function(c)
				if c:IsA("GuiButton") then hookPress(c) end
			end)
		end
	end
	return set, track, knob
end
function _G._nv_glass(obj, radius, noShadow)
	obj.BorderSizePixel = 0
	local corner = obj:FindFirstChildOfClass("UICorner") or createInstance("UICorner", { Parent = obj })
	corner.CornerRadius = UDim.new(0, radius)
	local surface = obj
	if obj:IsA("CanvasGroup") then
		obj.BackgroundTransparency = 1
		surface = createInstance("Frame", { Parent = obj, Name = "Surface", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 2 })
		createInstance("UICorner", { Parent = surface, CornerRadius = UDim.new(0, radius) })
	end
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	surface.BackgroundTransparency = 0
	local rimHost = obj:IsA("CanvasGroup") and surface or obj
	local body = createInstance("UIGradient", { Parent = surface, Name = "Body", Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(8, 8, 9), Color3.fromRGB(26, 26, 28)) })
	local rim = createInstance("UIStroke", { Parent = rimHost, Name = "Rim", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.new(1, 1, 1), Thickness = 1 })
	pcall(function() rim.BorderStrokePosition = Enum.BorderStrokePosition.Inner end)
	local light = createInstance("UIGradient", {
		Parent = rim,
		Rotation = 90,
		Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.84), NumberSequenceKeypoint.new(0.5, 0.92), NumberSequenceKeypoint.new(1, 0.78)}),
	})
	_G._nv_glassParts[body] = rim
	if _G._nv_paintGlass then _G._nv_paintGlass(body, rim) end
	if not noShadow then
		pcall(function()
			local s = createInstance("UIShadow", {
				Name = "DarkGlow",
				Color = Color3.new(0, 0, 0),
				BlurRadius = UDim.new(0, 26),
				Offset = UDim2.fromOffset(0, 10),
				Transparency = 0.45,
				ZIndex = -1,
				Parent = obj,
			})
			if obj:IsA("CanvasGroup") then
				local function follow() s.Transparency = _G._nv_glowT(s, 0.45 + 0.55 * obj.GroupTransparency) end
				obj:GetPropertyChangedSignal("GroupTransparency"):Connect(follow)
				follow()
			else
				s.Transparency = _G._nv_glowT(s, 0.45)
			end
		end)
	end
	return rim
end
_G._nv_glowT = _G._nv_glowT or function(sh, t) sh:SetAttribute("NvGlowT", t) return t end
_G._nv_glass(_fab, FAB_H / 2)
do
	require("./ui/icons")({
		_nvL = _nvL,
		_safeLoadstring = _safeLoadstring,
	})
	require("./ui/commandIcons")({})
end


do

require("./ui/menu")({
	C = C,
	ICONS = ICONS,
	_globalBg = _globalBg,
	_globalOv = _globalOv,
	_isMobile = _isMobile,
	_nvAny = _nvAny,
	_nvClear = _nvClear,
	_nvL = _nvL,
	_nv_createTabFrame = _nv_createTabFrame,
	_nv_ensureTabBuilt = _nv_ensureTabBuilt,
	_tabBuilt = _tabBuilt,
	builders = builders,
	contentArea = contentArea,
	contentFrames = contentFrames,
	createInstance = createInstance,
	hideMusicCover = hideMusicCover,
	logo = logo,
	main = main,
	players = players,
	runService = runService,
	saveSettings = saveSettings,
	tween = tween,
	tweenService = tweenService,
	userInputService = userInputService,
})

end

do
	require("./core/fpsCap")({
		_isMobile = _isMobile,
		_nvL = _nvL,
		userInputService = userInputService,
	})
end

do
	local HINT_FILE = "Novoline/interface_hint.txt"
	_G._nv_openHint = function()
		local seen = false
		pcall(function()
			if type(readfile) ~= "function" or type(isfile) ~= "function" or not isfile(HINT_FILE) then return end
			local data = readfile(HINT_FILE)
			seen = type(data) == "string" and data ~= ""
		end)
		if seen then return end
		_nvL.notify("Interface", "Press " .. tostring(_nvL.sidebarKeybind) .. " to open the interface.", 5)
		pcall(function()
			if type(writefile) ~= "function" then return end
			if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("Novoline") then
				makefolder("Novoline")
			end
			writefile(HINT_FILE, "1")
		end)
	end
end

userInputService.InputBegan:Connect(function(input_obj, gameProcessed)
	if gameProcessed then return end
	if input_obj.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local ok, kc = pcall(function() return Enum.KeyCode[_nvL.sidebarKeybind] end)
	if ok and kc and input_obj.KeyCode == kc then
		if _G._nvDiscordHoldUi then return end
		if os.clock() - (_G._nv_toggleAt or 0) < 0.35 then return end
		_G._nv_toggleAt = os.clock()
		if not _nvL.isOpen then
			_nvL.isOpen = true
			if _G._nv_setWrapVisible then _G._nv_setWrapVisible(true) end
			if _G._nv_playOpenSound then pcall(_G._nv_playOpenSound) end
			if _isMobile then _fabIcon.ImageColor3 = C.ACCENT end
		else
			_nvL.isOpen = false
			if _G._nv_setWrapVisible then _G._nv_setWrapVisible(false) end
			if _G._nv_playOpenSound then pcall(_G._nv_playOpenSound, true) end
			if _isMobile then _fabIcon.ImageColor3 = Color3.fromRGB(255, 255, 255) end
			_G._nv_openHint()
		end
	elseif input_obj.KeyCode == Enum.KeyCode.Escape and _nvL.isOpen then
		if _G._nv_collapsePill and _G._nv_collapsePill() then return end
		if (homeOverlay and homeOverlay.Visible) then
			if (homeOverlay and homeOverlay.Visible) then _nvL.closeHomeOverlay() end
		else
			_nvL.isOpen = false
			if _G._nv_setWrapVisible then _G._nv_setWrapVisible(false) end
			if _isMobile then _fabIcon.ImageColor3 = Color3.fromRGB(255, 255, 255) end
			_G._nv_openHint()
		end
	end
end)

task.spawn(function()
	local INVITE_CODE = "prismsoftworks"
	local FLAG_FILE = "Novoline/discord_invited.txt"

	if not (isfile and isfile(FLAG_FILE)) then
		pcall(function()
			if not isfolder("Novoline") then makefolder("Novoline") end
			writefile(FLAG_FILE, "1")
			local hs = game:GetService("HttpService")
			local request = (syn and syn.request) or (http and http.request) or http_request or request
			if request then
				request({
					Url = "http://127.0.0.1:6463/rpc?v=1",
					Method = "POST",
					Headers = {
						["Content-Type"] = "application/json",
						["Origin"] = "https://discord.com"
					},
					Body = hs:JSONEncode({
						cmd = "INVITE_BROWSER",
						args = { code = INVITE_CODE },
						nonce = hs:GenerateGUID(false)
					})
				})
			end
		end)
	end
end)

local function saveBinds()
    pcall(function()
        local hs = game:GetService("HttpService")
        if not isfolder("Novoline") then makefolder("Novoline") end
        writefile("Novoline/binds.json", hs:JSONEncode(_nvL._nv_binds))
    end)
end

_nvL.chordSame = {
    LeftShift = {"LeftShift", "RightShift"}, RightShift = {"LeftShift", "RightShift"},
    LeftControl = {"LeftControl", "RightControl"}, RightControl = {"LeftControl", "RightControl"},
    LeftAlt = {"LeftAlt", "RightAlt"}, RightAlt = {"LeftAlt", "RightAlt"},
    LeftMeta = {"LeftMeta", "RightMeta", "LeftSuper", "RightSuper"}, RightMeta = {"LeftMeta", "RightMeta", "LeftSuper", "RightSuper"},
    LeftSuper = {"LeftMeta", "RightMeta", "LeftSuper", "RightSuper"}, RightSuper = {"LeftMeta", "RightMeta", "LeftSuper", "RightSuper"},
}
function _nvL.chordFor(keyName)
    local binds = _nvL._nv_binds
    for _, held in userInputService:GetKeysPressed() do
        local name = held.KeyCode.Name
        if name ~= keyName then
            for _, other in _nvL.chordSame[name] or {name} do
                local cmd = binds[other .. "+" .. keyName] or binds[keyName .. "+" .. other]
                if cmd then return cmd end
            end
        end
    end
    return nil
end
function _nvL.sameKey(a, b)
    if a == b then return true end
    for _, name in _nvL.chordSame[a] or {} do
        if name == b then return true end
    end
    return false
end
function _nvL.keyInChord(bound, keyName)
    local a, b = tostring(bound):match("^(.-)%+(.+)$")
    return a ~= nil and (_nvL.sameKey(a, keyName) or _nvL.sameKey(b, keyName))
end
function _nvL.chordMatches(bound, keyName)
    local a, b = tostring(bound):match("^(.-)%+(.+)$")
    if not a then return false end
    local other
    if _nvL.sameKey(a, keyName) then other = b elseif _nvL.sameKey(b, keyName) then other = a else return false end
    for _, held in userInputService:GetKeysPressed() do
        if _nvL.sameKey(other, held.KeyCode.Name) then return true end
    end
    return false
end
_nvL.keyWords = {
    LeftMeta = "Cmd", RightMeta = "Cmd", LeftSuper = "Cmd", RightSuper = "Cmd", LeftShift = "Shift", RightShift = "Shift",
    LeftControl = "Ctrl", RightControl = "Ctrl", LeftAlt = "Alt", RightAlt = "Alt", Return = "Enter",
}
_G._nv_keyLabel = function(key)
    local parts = {}
    for part in tostring(key):gmatch("[^+]+") do parts[#parts + 1] = _nvL.keyWords[part] or part end
    return table.concat(parts, " ")
end

local function saveAutoExec()
    pcall(function()
        local hs = game:GetService("HttpService")
        if not isfolder("Novoline") then makefolder("Novoline") end
        writefile("Novoline/autoexecute.json", hs:JSONEncode(_nvL._nv_autoexec))
    end)
end

userInputService.InputBegan:Connect(function(inp, gp)
    if gp then return end
    if _nvL.keybindListening then return end
    if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if userInputService:GetFocusedTextBox() then return end
    if _G._nv_bindsEnabled == false then return end
    local keyName = inp.KeyCode.Name
    local cmd = _nvL.chordFor(keyName) or _nvL._nv_binds[keyName]
    if not cmd then return end
    task.spawn(function()
        if type(_G._nvFireBoundCmd) == "function" then
            pcall(_G._nvFireBoundCmd, cmd)
        elseif _G._nv_execCmd then
            pcall(_G._nv_execCmd, cmd, false)
        end
    end)
end)

_nvL.activeIndex = 0
contentArea.Visible = false

do
 require("./features/artwork")({
 	_genv = _genv,
 	createInstance = createInstance,
 	sg = sg,
 })

end

if _G._nv_ls_setstage then _G._nv_ls_setstage("Loading resources..") elseif _G._nv_ls_status then _G._nv_ls_status.Text = "Loading resources.." end

_G._nvDiscordHoldUi = false
_G._nv_bootHold = true

_nvL.isOpen = false
_nvL._sidebarReady = true
_G._nv_bootPulse = os.clock()
if _isMobile then _fab.Visible = true; _fab.Active = true end
task.wait()

do

	require("./core/account")({
		C = C,
		_nvL = _nvL,
		createInstance = createInstance,
		tweenService = tweenService,
	})
end

local function _nvMakeSliderSwitch(parent, default, zindex, layout)
	layout = type(layout) == "table" and layout or {}
	local set, track = _G._nv_switch(parent, default, {z = zindex or 14, anchor = layout.anchor, position = layout.position, name = "SwitchTrack"})
	local visualOn = default and true or false
	return function(active, animated)
		active = active and true or false
		if visualOn == active then return end
		visualOn = active
		set(active, animated)
	end, track
end

local function makeToggle(parent, yOffset, label, default, callback, showDiv)
	local row = createInstance("Frame", { Parent = parent, BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, yOffset), Size = UDim2.new(1, 0, 0, 36), ZIndex = 13 })

	local lbl = createInstance("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.new(0.6, -18, 1, 0),
		Font = font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextColor3 = C.TEXT,
		Text = label,
		ZIndex = 14,
	})

	local setSwitch = _nvMakeSliderSwitch(row, default, 14)

	local btn = createInstance("TextButton", { Parent = row, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 16 })

	local div = createInstance("Frame", {
		Parent = row,
		BackgroundColor3 = C.DIV,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -1),
		Size = UDim2.new(1, -28, 0, 1),
		Visible = false,
		BackgroundTransparency = 0,
		ZIndex = 14,
	})

	local active = default
	btn.MouseButton1Click:Connect(function()
		active = not active
		setSwitch(active, true)
		if callback then callback(active) end
	end)

	if callback then task.spawn(callback, default) end

	return div
end



do
end

function _G._nv_pageHeader(panel,title,subtitle)
 local artwork=type(_genv.NovolineArtwork)=="table" and _genv.NovolineArtwork[title]
 local header=artwork and _G._nv_mountArtwork(panel,title,UDim2.fromOffset(0,0),UDim2.new(1,0,0,128),12)
  or createInstance("Frame", { Parent = panel })
 header.Name="Header";header.BackgroundTransparency=1;header.BorderSizePixel=0
 header.Size=UDim2.new(1,0,0,66)header.ZIndex=12
 local name = createInstance("TextLabel", {
 	Parent = header,
 	Name = "Title",
 	BackgroundTransparency = 1,
 	Position = UDim2.fromOffset(14,9),
 	Size = UDim2.new(1,-28,0,28),
 	Font = Enum.Font.GothamBold,
 	TextSize = 23,
 	TextColor3 = C.TEXT,
 	TextXAlignment = Enum.TextXAlignment.Left,
 	Text = title,
 	ZIndex = 14,
 })
 local sub = createInstance("TextLabel", {
 	Parent = header,
 	Name = "Subtitle",
 	BackgroundTransparency = 1,
 	Position = UDim2.fromOffset(14,39),
 	Size = UDim2.new(1,-28,0,18),
 	Font = Enum.Font.GothamMedium,
 	TextSize = 12,
 	TextColor3 = C.SUB,
 	TextXAlignment = Enum.TextXAlignment.Left,
 	Text = subtitle or "",
 	ZIndex = 14,
 })
 return header,sub
end
function _G._nv_pressable(item,amount)
 if not item:IsA("GuiButton") or item:GetAttribute("NoPress") or item:GetAttribute("NvPress") or item:FindFirstChildOfClass("UIScale") then return end
 item:SetAttribute("NvPress", true)
 local scale, tint
 local down=false
 local function hasText()
  if item:IsA("TextButton") and item.Text ~= "" then return true end
  for _, d in item:GetDescendants() do
   if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and d.Name ~= "NvGlyph" and d.Visible and d.Text ~= "" then return true end
  end
  return false
 end
 item.MouseButton1Down:Connect(function()
  down=true
  if hasText() then
   if not tint then
    local holder = item:FindFirstChild("Press") or createInstance("Folder", { Parent = item, Name = "Press" })
    tint = createInstance("Frame", {
     Parent = holder,
     Name = "PressTint",
     BackgroundColor3 = Color3.new(1, 1, 1),
     BackgroundTransparency = 1,
     BorderSizePixel = 0,
     Size = UDim2.fromScale(1, 1),
     Active = false,
     ZIndex = item.ZIndex,
    })
    tint:SetAttribute("NvNoTone", true)
    local corner = item:FindFirstChildOfClass("UICorner")
    if not corner then
     for _, ch in item:GetChildren() do
      if ch:IsA("GuiObject") and ch.Size.X.Scale == 1 and ch.Size.Y.Scale == 1 then
       corner = ch:FindFirstChildOfClass("UICorner")
       if corner then break end
      end
     end
    end
    createInstance("UICorner", { Parent = tint, CornerRadius = corner and corner.CornerRadius or UDim.new(0, 8) })
   end
   tween(tint,TweenInfo.new(.08,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=.93})
   return
  end
  scale = scale or createInstance("UIScale", { Parent = item, Name = "PressScale" })
  tween(scale,TweenInfo.new(.08,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Scale=amount or (item.AbsoluteSize.X>200 and .985 or .94)})
 end)
 local function release()
  if not down then return end
  down=false
  if tint then tween(tint,TweenInfo.new(.25,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=1}) end
  if scale then tween(scale,TweenInfo.new(.3,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Scale=1}) end
 end
 item.MouseButton1Up:Connect(release)item.MouseLeave:Connect(release)
end
_G._nv_revealBase=_G._nv_revealBase or setmetatable({},{__mode="k"})
_nvL._nvRevealProps={TextLabel="TextTransparency",TextButton="TextTransparency",TextBox="TextTransparency",ImageLabel="ImageTransparency",ImageButton="ImageTransparency"}
_nvL._nvSettle=TweenInfo.new(.36,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
function _G._nv_reveal(root,delay,rise)
 if not(root and root.Parent)then return end
 local base=_G._nv_revealBase
 local restore={}
 local function capture(node)
  local goal=base[node]
  if not goal then
   goal={}
   local rv=_G._nv_fadeRestValue
   local function now(key)return rv and rv(node,key)or node[key]end
   if node:IsA("GuiObject")then
    local bt=now("BackgroundTransparency")
    if bt<1 then goal.BackgroundTransparency=bt end
    local prop=_nvL._nvRevealProps[node.ClassName]
    if prop then local v=now(prop)if v<1 then goal[prop]=v end end
   elseif node:IsA("UIStroke")or node.Name=="ButtonGlow"then
    local v=now("Transparency")
    if v<1 then goal.Transparency=v end
   end
   if not _nvAny(goal)then return end
   base[node]=goal
  end
  for key in goal do node[key]=1 end
  restore[#restore+1]={node,goal}
 end
 capture(root)
 for _,node in root:GetDescendants() do capture(node)end
 local mover=root
 if root:GetAttribute("_nvFade")and root.Parent and root.Parent:IsA("CanvasGroup")then mover=root.Parent end
 local home=rise and rise~=0 and mover:IsA("GuiObject")and(mover:GetAttribute("_nvRevealHome")or mover.Position)
 if home then mover:SetAttribute("_nvRevealHome",home)mover.Position=home+UDim2.fromOffset(0,rise)end
 task.delay(delay or 0,function()
  _G._nv_revealing=true
  for _,item in restore do if item[1].Parent then pcall(tween,item[1],_nvL._nvSettle,item[2])end end
  _G._nv_revealing=false
  if home and mover.Parent then tween(mover,_nvL._nvSettle,{Position=home})end
  task.delay(.4,function()
   for _,item in restore do if base[item[1]]==item[2]then base[item[1]]=nil end end
   if home and mover.Parent and mover:GetAttribute("_nvRevealHome")==home then mover:SetAttribute("_nvRevealHome",nil)end
   if _G._nv_applyUiOpacitySoon then _G._nv_applyUiOpacitySoon() end
  end)
 end)
end
_nvL._nvChrome={Wallpaper=true,UtilitySurface=true,WpOverlay=true,PanelOverlay=true,BlueCornerGlow=true,ResizeHandle=true,ResizeGrip=true,SurfaceShine=true,Header=false}
_nvL._NV_FADE_PX=36
function _G._nv_scrollFade(scroll)
 if not(scroll and scroll:IsA("ScrollingFrame")and scroll.Parent)or scroll:GetAttribute("_nvFade")then return end
 local horizontal=scroll.ScrollingDirection==Enum.ScrollingDirection.X
 local span=horizontal and scroll.AbsoluteSize.X or scroll.AbsoluteSize.Y
 if span>0 and span<60 then return end
 scroll:SetAttribute("_nvFade",true)
 local group = createInstance("CanvasGroup", {
 	Name = scroll.Name.."Fade",
 	BackgroundTransparency = 1,
 	BorderSizePixel = 0,
 	AnchorPoint = scroll.AnchorPoint,
 	Position = scroll.Position,
 	Size = scroll.Size,
 	ZIndex = scroll.ZIndex,
 	LayoutOrder = scroll.LayoutOrder,
 	Visible = scroll.Visible,
 	Parent = scroll.Parent,
 })
 scroll.AnchorPoint=Vector2.zero;scroll.Position=UDim2.new()scroll.Size=UDim2.fromScale(1,1)
 scroll.Parent=group
 local fade = createInstance("UIGradient", { Parent = group, Rotation = horizontal and 0 or 90 })
 local function forward(prop,rest)
  scroll:GetPropertyChangedSignal(prop):Connect(function()
   if scroll[prop]~=rest then group[prop]=scroll[prop];scroll[prop]=rest end
  end)
 end
 forward("Position",UDim2.new())forward("Size",UDim2.fromScale(1,1))forward("AnchorPoint",Vector2.zero)
 scroll:GetPropertyChangedSignal("Visible"):Connect(function()group.Visible=scroll.Visible end)
 scroll:GetPropertyChangedSignal("ZIndex"):Connect(function()group.ZIndex=scroll.ZIndex end)
 scroll.AncestryChanged:Connect(function()
  if scroll.Parent==nil then group:Destroy()
  elseif scroll.Parent~=group then group.Parent=nil end
 end)
 local function update()
  local view=horizontal and scroll.AbsoluteWindowSize.X or scroll.AbsoluteWindowSize.Y
  local canvas=horizontal and scroll.AbsoluteCanvasSize.X or scroll.AbsoluteCanvasSize.Y
  local pos=horizontal and scroll.CanvasPosition.X or scroll.CanvasPosition.Y
  if view<=0 then return end
  local above=math.max(pos,0)
  local below=math.max(canvas-view-pos,0)
  local topLen=math.min(above,_nvL._NV_FADE_PX)/view
  local bottomLen=math.min(below,_nvL._NV_FADE_PX)/view
  local keys={NumberSequenceKeypoint.new(0,above>.5 and 1 or 0)}
  if topLen>.002 then keys[#keys+1]=NumberSequenceKeypoint.new(math.min(topLen,.45),0)end
  if bottomLen>.002 then keys[#keys+1]=NumberSequenceKeypoint.new(math.max(1-bottomLen,.55),0)end
  keys[#keys+1]=NumberSequenceKeypoint.new(1,below>.5 and 1 or 0)
  fade.Transparency=NumberSequence.new(keys)
 end
 for _,prop in {"CanvasPosition","AbsoluteWindowSize","AbsoluteCanvasSize"} do
  scroll:GetPropertyChangedSignal(prop):Connect(update)
 end
 update()
end
function _G._nv_scrollView(scroll)
 local origin=scroll:FindFirstChild("_nvOrigin")
 if not origin then
  origin=createInstance("Frame",{Name="_nvOrigin",BackgroundTransparency=1,BorderSizePixel=0,Size=UDim2.new(),Position=UDim2.new(),Parent=scroll})
 end
 local s=1
 local p=scroll
 while p and not p:IsA("LayerCollector") do
  local u=p:FindFirstChildOfClass("UIScale")
  if u and u.Scale>0 then s*=u.Scale end
  p=p.Parent
 end
 local y=math.max(scroll.AbsolutePosition.Y-origin.AbsolutePosition.Y,0)/s
 return y,scroll.AbsoluteWindowSize.Y/s,s,origin
end
function _G._nv_onScrollMoved(scroll,fn)
 local _,_,_,origin=_G._nv_scrollView(scroll)
 origin:GetPropertyChangedSignal("AbsolutePosition"):Connect(fn)
 scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(fn)
 scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(fn)
end
function _G._nv_scrollFadeAll(root)
 if not root or root:GetAttribute("_nvFadeWatch")then return end
 root:SetAttribute("_nvFadeWatch",true)
 for _,d in root:GetDescendants() do
  if d:IsA("ScrollingFrame")then pcall(_G._nv_scrollFade,d)end
 end
 root.DescendantAdded:Connect(function(d)
  if d:IsA("ScrollingFrame")then task.defer(function()pcall(_G._nv_scrollFade,d)end)end
 end)
end
function _G._nv_cascade(container,opts)
 opts=opts or {}
 local limit=opts.limit or 260
 local function under(node)
  local n=0
  local stack,top={node},1
  while top>0 do
   local cur=stack[top];top-=1
   for _,c in cur:GetChildren() do
    n+=1
    if n>=limit then return false end
    top+=1;stack[top]=c
   end
  end
  return true
 end
 local items={}
 for _,child in container:GetChildren() do
  if child:IsA("GuiObject")and child.Visible and not _nvL._nvChrome[child.Name]and under(child)then
   items[#items+1]=child
  end
 end
 table.sort(items,function(a,b)
  local ay,by=a.AbsolutePosition.Y,b.AbsolutePosition.Y
  if math.abs(ay-by)>4 then return ay<by end
  return a.AbsolutePosition.X<b.AbsolutePosition.X
 end)
 for i,child in items do
  _G._nv_reveal(child,(opts.delay or 0)+math.min((i-1)*(opts.step or .035),.3),opts.rise)
 end
end
function _G._nv_pageSurface(frame,interactive)
 frame.BorderSizePixel=0;frame.BackgroundColor3=Color3.new(1,1,1)frame.BackgroundTransparency=.965
 local corner=frame:FindFirstChildOfClass("UICorner") or createInstance("UICorner", { Parent = frame })
 corner.CornerRadius=UDim.new(0,12)
 local fill=frame:FindFirstChildOfClass("UIGradient")if fill then fill:Destroy()end
 local stroke=frame:FindFirstChildOfClass("UIStroke") or createInstance("UIStroke", { Parent = frame })
 stroke.Enabled=true;stroke.Color=Color3.new(1,1,1)stroke.Thickness=1;stroke.Transparency=.94;stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
 if interactive then
  frame.AutoButtonColor=false
  _G._nv_pressable(frame)
  frame.MouseEnter:Connect(function()
   tween(frame,TweenInfo.new(.14),{BackgroundTransparency=.92})
   tween(stroke,TweenInfo.new(.14),{Transparency=.86})
  end)
  frame.MouseLeave:Connect(function()
   tween(frame,TweenInfo.new(.18),{BackgroundTransparency=.965})
   tween(stroke,TweenInfo.new(.18),{Transparency=.94})
  end)
 end
 return stroke
end
function _G._nv_pageSearch(card,input)
 card.ClipsDescendants=false
 local stroke=_G._nv_pageSurface(card,false)
 card.BackgroundTransparency=.955
 input.AnchorPoint=Vector2.new(input.AnchorPoint.X,.5)
 input.Position=UDim2.new(input.Position.X.Scale,input.Position.X.Offset,.5,0)
 input.Size=UDim2.new(input.Size.X.Scale,input.Size.X.Offset,0,22)
 input.TextYAlignment=Enum.TextYAlignment.Center
 input.BorderSizePixel=0;input.MultiLine=false;input.TextWrapped=false;input.TextScaled=false
 input.TextTruncate=Enum.TextTruncate.None;input.ClipsDescendants=true
 input.Focused:Connect(function()tween(stroke,TweenInfo.new(.14),{Transparency=.7})end)
 input.FocusLost:Connect(function()tween(stroke,TweenInfo.new(.18),{Transparency=.94})end)
end

function _G._nv_mountMusicImmersion(panel,cover,art,onMode,isPlaceholder)
 local shell=panel.Parent and panel.Parent.Parent
 local surface=shell and shell:FindFirstChild("MusicHeaderArtwork")
 local background=surface and surface:FindFirstChild("Artwork")
 local fade=background and background:FindFirstChild("ArtworkEdgeFade")
 if not (background and fade)then return end
 local restingSize=surface.Size
 local restingTransparency=background.ImageTransparency
 local restingFade=fade.Transparency
 local restingImage
 local active=false
 local switch = createInstance("TextButton", { Parent = cover, Name = "ToggleImmersive", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1,1), ZIndex = 16, AutoButtonColor = false })
 local stroke=cover:FindFirstChildOfClass("UIStroke")
 local function available()
  local image=art.Image
  return type(image)=="string" and image~="" and not isPlaceholder(image)
 end
 local function setActive(on)
  on=on==true and available()
  if on==active then return end
  active=on
  switch:SetAttribute("Immersive",active)
  if active then
   restingImage=background.Image
   surface.Size=UDim2.fromScale(1,1)
   background.Image=art.Image
   background.ImageTransparency=.65
   fade.Transparency=NumberSequence.new({
    NumberSequenceKeypoint.new(0,.08),NumberSequenceKeypoint.new(.5,.18),
    NumberSequenceKeypoint.new(.8,.5),NumberSequenceKeypoint.new(1,.78),
   })
  else
   surface.Size=restingSize
   background.Image=restingImage or background.Image
   background.ImageTransparency=restingTransparency
   fade.Transparency=restingFade
  end
  if stroke then tween(stroke,TweenInfo.new(.18),{Transparency=active and .5 or .88})end
  onMode(active)
 end
 switch.Activated:Connect(function()
  if not active and not available()then
   _nvL.notify("Music","Play a track with cover art to use an immersive background.",3)
   return
  end
  setActive(not active)
 end)
 switch.MouseEnter:Connect(function()
  if stroke and available()then tween(stroke,TweenInfo.new(.14),{Transparency=.35})end
 end)
 switch.MouseLeave:Connect(function()
  if stroke then tween(stroke,TweenInfo.new(.18),{Transparency=active and .5 or .88})end
 end)
 local changed=art:GetPropertyChangedSignal("Image"):Connect(function()
  switch:SetAttribute("ImmersiveAvailable",available())
  if active then
   if available()then background.Image=art.Image else setActive(false)end
  end
 end)
 switch:SetAttribute("Immersive",false)
 switch:SetAttribute("ImmersiveAvailable",available())
 panel.Destroying:Connect(function()changed:Disconnect()end)
end

function _G._nv_makeRfEdgeFade(parent, opts)
	if not parent then return end
	opts = opts or {}
	local fade = createInstance("Frame", {
		Name = opts.name or "EdgeFade",
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = (opts.shown == false) and 1 or 0,
		BorderSizePixel = 0,
		Active = false,
	})
	pcall(function() fade.Interactable = false end)
	fade.ZIndex = opts.zIndex or 45
	fade.AnchorPoint = opts.anchor or Vector2.new(1, 1)
	fade.Position = opts.position or UDim2.fromScale(1, 1)
	fade.Size = opts.size or UDim2.new(1, 0, 0, 36)
	fade.Parent = parent
	if opts.radius and opts.radius > 0 then
		createInstance("UICorner", { Parent = fade, CornerRadius = UDim.new(0, opts.radius) })
	end
	local g = createInstance("UIGradient", {
		Name = "FadeGradient",
		Rotation = opts.rotation or 270,
		Offset = Vector2.new(0, 0),
		Color = ColorSequence.new(C.PANEL),
		Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.42, 0.62),
		NumberSequenceKeypoint.new(0.78, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	}),
		Parent = fade,
	})
	pcall(function()
		local bag = _G._nvEdgeFades
		if type(bag) ~= "table" then
			bag = {}
			_G._nvEdgeFades = bag
		end
		bag[#bag + 1] = fade
	end)
	return fade
end

function _G._nv_bindScrollEdgeFades(scroll, opts)
	if not (scroll and scroll:IsA("ScrollingFrame")) then return end
	if _G._nv_scrollFade then
		pcall(_G._nv_scrollFade, scroll)
		return
	end
	if scroll:GetAttribute("nvEdgeFade") then return end
	scroll:SetAttribute("nvEdgeFade", true)
	opts = opts or {}
	local host = opts.host or scroll.Parent
	if not host then return end
	local topY = tonumber(opts.top) or 0
	local h = tonumber(opts.height) or 36
	local z = opts.zIndex or 40
	local rad = opts.radius
	if rad == nil then rad = 14 end
	local T = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local top = _G._nv_makeRfEdgeFade(host, {
		name = "ScrollTopFade",
		anchor = Vector2.new(0, 0),
		position = UDim2.new(0, 0, 0, topY),
		size = UDim2.new(1, 0, 0, h),
		rotation = 90,
		radius = 0,
		zIndex = z,
		shown = false,
	})
	local bot = nil
	if opts.bottom ~= false then
		bot = _G._nv_makeRfEdgeFade(host, {
			name = "ScrollBottomFade",
			anchor = Vector2.new(1, 1),
			position = UDim2.fromScale(1, 1),
			size = UDim2.new(1, 0, 0, h),
			rotation = 270,
			radius = rad,
			zIndex = z,
			shown = false,
		})
	end

	local function setFade(fr, on)
		if not (fr and fr.Parent) then return end
		tween(fr, T, { BackgroundTransparency = on and 0 or 1 })
	end

	local function sync()
		pcall(function()
			local win = scroll.AbsoluteWindowSize.Y
			local can = scroll.AbsoluteCanvasSize.Y
			local pos = scroll.CanvasPosition.Y
			setFade(top, pos > 3)
			if bot then setFade(bot, (can - win - pos) > 3) end
		end)
	end

	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(sync)
	scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(sync)
	scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(sync)
	task.defer(sync)
	return top, bot
end


local function makeCard(parent, yOffset, height)
	local card = createInstance("Frame", {
		Parent = parent,
		BackgroundColor3 = C.CARD,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.new(0,10,0,yOffset),
		Size = UDim2.new(1,-20,0,height),
		ZIndex = 12,
	})
	createInstance("UICorner", { Parent = card, CornerRadius = UDim.new(0,8) })
	local s = createInstance("UIStroke", { Parent = card, Color = C.STROKE, Thickness = 1, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	pcall(function() s.LineJoinMode = Enum.LineJoinMode.Round end)
	return card
end

local function makeRow(parent, yOffset, label, value, showDivider)
	local row = createInstance("Frame", { Parent = parent, BackgroundTransparency = 1, Position = UDim2.new(0,0,0,yOffset), Size = UDim2.new(1,0,0,36), ZIndex = 13 })

	local lbl = createInstance("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0,0.5),
		Position = UDim2.new(0,14,0.5,0),
		Size = UDim2.new(0.58,-18,1,0),
		Font = font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = C.TEXT,
		Text = label,
		ZIndex = 14,
	})

	local val = createInstance("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1,0.5),
		Position = UDim2.new(1,-14,0.5,0),
		Size = UDim2.new(0.42,-18,1,0),
		Font = font,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = C.DIM,
		Text = tostring(value),
		ZIndex = 14,
	})

	if showDivider then
		local div = createInstance("Frame", {
			Parent = row,
			BackgroundColor3 = C.DIV,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0,1),
			BackgroundTransparency = 0,
			Position = UDim2.new(0,14,1,0),
			Size = UDim2.new(1,-28,0,1),
			ZIndex = 14,
			Visible = false,
		})
	end

	return val
end

local function makeKeybind(parent, yOffset, label, defaultKey, onChange, clearOnEscape, allowMouse)
return require("./ui/keybindRow")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	font = font,
	saveSettings = saveSettings,
	sfx = sfx,
	tween = tween,
	userInputService = userInputService,
}, parent, yOffset, label, defaultKey, onChange, clearOnEscape, allowMouse)
end

function _nvL.makeScroll(parent, headerH, canvasH)
	local scroll = createInstance("ScrollingFrame", {
		Name = "Scroll",
		Position = UDim2.new(0, 0, 0, headerH),
		Size = UDim2.new(1, 0, 1, -headerH),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ScrollBarImageColor3 = C.ACCENT,
		ScrollBarImageTransparency = 0.6,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
	})
	pcall(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
	scroll.ZIndex = 11
	scroll.Parent = parent
	return scroll
end

_nvL.sliderRegistry = {}

do
end

local screen = sg

_G._floatingPanelScales = {}


local _nvFloatCloseRest = setmetatable({}, { __mode = "k" })

_G._nv_placeFloatingPanel = function(pnl)
return require("./ui/panelPlacement")({
	_fixedPanels = _fixedPanels,
	_nvL = _nvL,
	screen = screen,
}, pnl)
end



function _G._nv_utilitySurface(pnl)
 pnl.BackgroundTransparency=1
 local corner=pnl:FindFirstChildOfClass('UICorner') or createInstance('UICorner', { Parent = pnl })
 corner.CornerRadius=UDim.new(0,20)
 local surface=pnl:FindFirstChild('UtilitySurface') or createInstance('Frame', { Parent = pnl })
 surface.Name='UtilitySurface';surface.Size=UDim2.fromScale(1,1)
 surface.BackgroundColor3=Color3.new(1,1,1)surface.BackgroundTransparency=.06
 surface.BorderSizePixel=0;surface.Active=false;surface.ZIndex=pnl.ZIndex
 local round=surface:FindFirstChildOfClass('UICorner') or createInstance('UICorner', { Parent = surface })
 round.CornerRadius=UDim.new(0,20)
 local g=surface:FindFirstChildOfClass('UIGradient') or createInstance('UIGradient', { Parent = surface })
 surface.BackgroundTransparency=0
 g.Rotation=90;g.Color=ColorSequence.new(Color3.fromRGB(8,8,9),Color3.fromRGB(26,26,28))
 corner.CornerRadius=UDim.new(0,28)round.CornerRadius=UDim.new(0,28)
 local edge=pnl:FindFirstChildOfClass('UIStroke') or surface:FindFirstChildOfClass('UIStroke') or createInstance('UIStroke', { Parent = surface })
 edge.Parent=surface
 edge.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;edge.Color=Color3.new(1,1,1)edge.Thickness=1;edge.Transparency=0
 pcall(function() edge.BorderStrokePosition=Enum.BorderStrokePosition.Inner end)
 local rim=edge:FindFirstChildOfClass('UIGradient') or createInstance('UIGradient', { Parent = edge })
 rim.Rotation=90;rim.Color=ColorSequence.new(Color3.new(1,1,1))
 rim.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.84),NumberSequenceKeypoint.new(.5,.92),NumberSequenceKeypoint.new(1,.78)})
 if _G._nv_glassParts then _G._nv_glassParts[g]=edge if _G._nv_paintGlass then _G._nv_paintGlass(g,edge) end end
 if not pnl:FindFirstChild('DarkGlow') then
  pcall(function()
   local sh = createInstance('UIShadow', {
     Name = 'DarkGlow',
     Color = Color3.new(0,0,0),
     BlurRadius = UDim.new(0,30),
     Offset = UDim2.fromOffset(0,12),
     Transparency = .45,
     ZIndex = -1,
     Parent = pnl,
   })
   sh.Transparency = _G._nv_glowT(sh, .45)
  end)
 end
end

do
	require("./ui/opacity")({
		_globalBg = _globalBg,
		_globalOv = _globalOv,
		_nvL = _nvL,
		createInstance = createInstance,
		saveSettings = saveSettings,
	})
end

function _G._nv_utilitySlider(parent,label,initial,minimum,maximum,onChange,formatValue)
return require("./ui/slider")({
	createInstance = createInstance,
}, parent, label, initial, minimum, maximum, onChange, formatValue)
end

do
	require("./features/spotify")({
		_nvL = _nvL,
	})
end

do
	require("./features/lyrics")({})
end

do
	require("./ui/lyricFlow")({
		createInstance = createInstance,
	})
end

do
	require("./features/appleMusic")({
		_nvL = _nvL,
	})
end

do
 require("./core/configs")({
 	_nvL = _nvL,
 })
end

function _G._nv_mountInlineMusic(panel,library,nowPlaying,header,subtitle,onOpen)
return require("./ui/inlineMusic")({
	C = C,
	createInstance = createInstance,
	tween = tween,
}, panel, library, nowPlaying, header, subtitle, onOpen)
end

function _G._nv_reanimationLayout(state,panel)
return require("./panels/reanimLayout")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
	userInputService = userInputService,
}, state, panel)
end

_G._nv_panelZooms = function(pnl)
	for _, d in pnl:GetDescendants() do
		if d:IsA("ScrollingFrame") then
			local node, grows = d, true
			while node and node ~= pnl do
				if not node:IsA("GuiObject") or node.Size.Y.Scale <= 0 then grows = false break end
				node = node.Parent
			end
			if grows and node == pnl then return false end
		end
	end
	return true
end

_G._nv_panelLimits = function(pnl, ignoreContent)
	local dw = tonumber(pnl:GetAttribute("_nvDesignW")) or pnl.Size.X.Offset
	local dh = tonumber(pnl:GetAttribute("_nvDesignH")) or pnl.Size.Y.Offset
	local grow, wide = nil, false
	for _, d in pnl:GetDescendants() do
		if d:IsA("ScrollingFrame") then
			local node, ok, xs = d, true, true
			while node and node ~= pnl do
				if not node:IsA("GuiObject") or node.Size.Y.Scale <= 0 then ok = false break end
				if node.Size.X.Scale <= 0 then xs = false end
				node = node.Parent
			end
			if ok and node == pnl then
				grow = grow or d
				if xs then
					local fill, items = 0, 0
					for _, c in d:GetChildren() do
						if c:IsA("GuiObject") then
							items += 1
							if c.Size.X.Scale > 0 then fill += 1 end
						end
					end
					if items > 0 and fill * 2 >= items then wide = true end
				end
			end
		end
	end
	local maxW = wide and math.floor(dw * 1.5) or dw
	local maxH = math.floor(dh * 2.5)
	if grow and not ignoreContent then
		local k = pnl.AbsoluteSize.Y / math.max(1, pnl.Size.Y.Offset)
		if k <= 0 then k = 1 end
		local overflow = math.max(0, grow.AbsoluteCanvasSize.Y - grow.AbsoluteSize.Y) / k
		maxH = math.min(maxH, math.max(dh, pnl.Size.Y.Offset + overflow))
	end
	return dw, dh, math.max(dw, maxW), math.max(dh, maxH)
end

_G._nv_playPlacedOpen = function(pnl, uiScale, rect)
	local sc = tonumber(rect.scale) or 1
	if sc <= 0 then sc = 1 end
	local offsetW = math.max(1, tonumber(rect.offsetW) or pnl.Size.X.Offset)
	local offsetH = math.max(1, tonumber(rect.offsetH) or pnl.Size.Y.Offset)
	pnl.Size = UDim2.fromOffset(offsetW, offsetH)
	pnl:SetAttribute("_nvStretched", true)
	pnl:SetAttribute("_nvPlaceScale", sc)
	pnl:SetAttribute("_nvPlaceHold", true)
	local restAnchor = pnl.AnchorPoint
	local px = rect.x + restAnchor.X * rect.w
	local py = rect.y + restAnchor.Y * rect.h
	local cx = rect.x + rect.w * 0.5
	local cy = rect.y + rect.h * 0.5
	pnl.AnchorPoint = Vector2.new(0.5, 0.5)
	pnl.Position = UDim2.fromOffset(cx, cy)
	uiScale.Scale = sc * 0.8
	local locks = {}
	for _, d in pnl:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextBox") or (d:IsA("TextButton") and d.Text ~= "")) and not d.TextScaled then
			local lock = d:FindFirstChild("PlaceLock")
			if not (lock and lock:IsA("UIScale")) then
				lock = createInstance("UIScale", { Name = "PlaceLock", Parent = d, Scale = 1 })
			end
			locks[#locks + 1] = lock
		end
	end
	local lockConn
	local function applyLocks()
		local s = uiScale.Scale
		if s < 0.05 then s = 0.05 end
		local inv = sc / s
		for i = 1, #locks do
			local lock = locks[i]
			if lock.Parent and math.abs(lock.Scale - inv) > 0.0008 then lock.Scale = inv end
		end
	end
	local function clearLocks()
		if lockConn then lockConn:Disconnect() lockConn = nil end
		for i = 1, #locks do
			local lock = locks[i]
			if lock.Parent then lock:Destroy() end
		end
	end
	applyLocks()
	lockConn = uiScale:GetPropertyChangedSignal("Scale"):Connect(applyLocks)
	pnl:SetAttribute("NvFade", true)
	if _G._nv_frameFade then _G._nv_frameFade(pnl, 1) end
	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	tween(pnl, ti, {GroupTransparency = 0})
	tween(uiScale, ti, {Scale = sc})
	local tok = pnl:GetAttribute("_nvCloseTok")
	task.delay(0.52, function()
		if uiScale.Parent and not pnl:GetAttribute("_nvClosing") then uiScale.Scale = sc end
		applyLocks()
		clearLocks()
		pnl:SetAttribute("_nvPlaceHold", nil)
		if not pnl.Parent or pnl:GetAttribute("_nvClosing") then return end
		if pnl:GetAttribute("_nvCloseTok") ~= tok then return end
		local moved = pnl.AnchorPoint.X ~= 0.5 or pnl.AnchorPoint.Y ~= 0.5
			or math.abs(pnl.Position.X.Offset - cx) > 1 or math.abs(pnl.Position.Y.Offset - cy) > 1
		if moved then return end
		pnl.AnchorPoint = restAnchor
		pnl.Position = UDim2.fromOffset(px, py)
	end)
end

_G._nv_askPlaceWindow = function(pnl, showAt)
return require("./ui/placeWindowPrompt")({
	_nvL = _nvL,
	runService = runService,
	screen = screen,
	tween = tween,
	tweenService = tweenService,
	userInputService = userInputService,
}, pnl, showAt)
end

;(function()
return require("./ui/windows")({
	tween = tween,
})
end)()

;(function()
return require("./ui/tabDock")({
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
	userInputService = userInputService,
})
end)()

local function makeFloatingPanel(w, h, anchorX, anchorY)
return require("./ui/floatingPanel")({
	C = C,
	_fixedPanels = _fixedPanels,
	_nvFloatCloseRest = _nvFloatCloseRest,
	_nvL = _nvL,
	createInstance = createInstance,
	runService = runService,
	screen = screen,
	tween = tween,
	userInputService = userInputService,
}, w, h, anchorX, anchorY)
end

local function makePanelTitleBar(pnl, title, onClose)
return require("./ui/panelTitleBar")({
	C = C,
	_nvFloatCloseRest = _nvFloatCloseRest,
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
}, pnl, title, onClose)
end

builders[1] = function(panel)
return require("./tabs/home")({
	C = C,
	_genv = _genv,
	_nvL = _nvL,
	createInstance = createInstance,
	players = players,
	sg = sg,
	tween = tween,
}, panel)
end

if _nvL.wrap and (_nvL.isOpen or _nvL.wrap.Visible) and _nvL.wrap:GetAttribute("Expanded") then
	_nvL.setActiveTab(1, false)
end

local function getRootPart(char)
	if char and char:FindFirstChildOfClass("Humanoid") then
		return char:FindFirstChildOfClass("Humanoid").RootPart
	end
return end

_G._nvMove = _G._nvMove or {
	noclipOn = false,
	noclipConn = nil,
	noclipCache = {},
	infJumpConn = nil,
	infJumpStateConn = nil,
	infJumpCharConn = nil,
	infJumpLandOnly = false,
	infJumpLastLand = 0,
	FLYING = false,
	QEfly = true,
	iyflyspeed = 1,
	vehicleflyspeed = 1,
	flyKeyDown = nil,
	flyKeyUp = nil,
	_flyControl = nil,
	_flyMouseHeld = false,
	flyMouseDown = nil,
	flyMouseUp = nil,
}
local _mv = _G._nvMove

do
_mv.noclipHold = _mv.noclipHold or {}
_mv.noclipWas = _mv.noclipWas or setmetatable({}, {__mode = "k"})
local function inChar(p)
	local char = players.LocalPlayer.Character
	return char ~= nil and p.Parent ~= nil and p:IsDescendantOf(char)
end
local function giveBack(p)
	if not _mv.noclipWas[p] then return end
	_mv.noclipWas[p] = nil
	pcall(function() p.CanCollide = true end)
end
function _mv.noclipStep()
	if not _mv.noclipOn then return end
	for _, p in _mv.noclipCache do
		if p.CanCollide and inChar(p) then
			_mv.noclipWas[p] = true
			p.CanCollide = false
		end
	end
end
function _mv.noclipRestore()
	for p in _mv.noclipWas do
		if inChar(p) then pcall(function() p.CanCollide = true end) end
	end
	table.clear(_mv.noclipWas)
end
function _mv.setNoclip(key, on)
	_mv.noclipHold[key] = on and true or nil
	_mv.noclipOn = next(_mv.noclipHold) ~= nil
	if _mv.noclipOn then
		if not _mv.noclipConn then _mv.noclipConn = runService.Stepped:Connect(_mv.noclipStep) end
		return
	end
	if _mv.noclipConn then _mv.noclipConn:Disconnect() ; _mv.noclipConn = nil end
	_mv.noclipRestore()
end
if _mv.noclipConn then
	_mv.noclipConn:Disconnect()
	_mv.noclipConn = nil
	if _mv.noclipOn then
		if next(_mv.noclipHold) == nil then _mv.noclipHold.user = true end
		_mv.noclipConn = runService.Stepped:Connect(_mv.noclipStep)
	end
end
local cacheConns = {}
local function rebuildNoclipCache(char)
	for _, c in cacheConns do c:Disconnect() end
	table.clear(cacheConns)
	_mv.noclipCache = {}
	table.clear(_mv.noclipWas)
	if not char then return end
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then _mv.noclipCache[#_mv.noclipCache + 1] = p end
	end
	cacheConns[1] = char.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then _mv.noclipCache[#_mv.noclipCache + 1] = d end
	end)
	cacheConns[2] = char.DescendantRemoving:Connect(function(d)
		if not d:IsA("BasePart") then return end
		giveBack(d)
		local i = table.find(_mv.noclipCache, d)
		if i then table.remove(_mv.noclipCache, i) end
	end)
end
players.LocalPlayer.CharacterAdded:Connect(rebuildNoclipCache)
if players.LocalPlayer.Character then rebuildNoclipCache(players.LocalPlayer.Character) end
end

_nvL.lp.CharacterAdded:Connect(function()
	task.defer(function()
		if not sg.Parent then
			_G._nv_stealthParent(sg)
		end
		if _nvL.panelOpen then
			task.wait(0.5)
			pcall(_nvL.shiftBackpack, true)
		end
	end)
end)

;(function()
return require("./features/fly")({
	_isMobile = _isMobile,
	_mv = _mv,
	_nvL = _nvL,
	createInstance = createInstance,
	getRootPart = getRootPart,
	runService = runService,
	userInputService = userInputService,
})
end)()

do
	require("./features/superfly")({
		_nvL = _nvL,
		createInstance = createInstance,
		getRootPart = getRootPart,
		runService = runService,
	})
end

do
	require("./features/hatFly")({
		_nvL = _nvL,
		createInstance = createInstance,
		getRootPart = getRootPart,
		runService = runService,
		userInputService = userInputService,
	})
end

_nvL.invisRunning = false
_nvL.TurnVisible = function() end

_nvL.fakelagActive = false

_nvL.swimming = false
_nvL.swimConn = nil
_nvL.swimGrav = nil

local hiddenMap = {}

do
require("./features/freecam")({
	_nvL = _nvL,
	runService = runService,
	userInputService = userInputService,
})

end

local spec = {target = nil, charConn = nil, camConn = nil}
_G._nv_spec = spec
spec.lock = function()
	local t = spec.target
	if not (t and t.Character) then return end
	workspace.CurrentCamera.CameraSubject = t.Character:FindFirstChildOfClass("Humanoid") or t.Character
end
spec.stop = function()
	if spec.charConn then spec.charConn:Disconnect()  spec.charConn = nil end
	if spec.camConn  then spec.camConn:Disconnect()   spec.camConn = nil end
	spec.target = nil
	pcall(function()
		workspace.CurrentCamera.CameraSubject = _nvL.lp.Character and _nvL.lp.Character:FindFirstChildOfClass("Humanoid") or _nvL.lp.Character
	end)
end
spec.retarget = function(p)
	pcall(spec.stop)
	spec.target = p
	pcall(spec.lock)
	spec.charConn = p.CharacterAdded:Connect(function() task.wait() ; pcall(spec.lock) end)
	spec.camConn = workspace.CurrentCamera:GetPropertyChangedSignal("CameraSubject"):Connect(function()
		if spec.target then pcall(spec.lock) end
	end)
	local prof = _G._nv_profileRuntime
	if prof and prof.activeArgs and prof.activeArgs.spectate ~= nil then prof:set("spectate", p.Name) end
end

local _cs = {
	flingActive=false, flingDiedConn=nil,
	afConn=nil,
	ftpOn=false, ftpConn=nil,
	carpetLoop=nil, carpetDied=nil, carpetTrack=nil, carpetAnim=nil,
	stalkConn=nil, stalkTarget=nil,
	stareConn=nil, stareNearConn=nil,
	headstandConn=nil, headstandDied=nil, headstandJumpConn=nil, headstandParts={},
	antiAfkConn=nil, antiAfkStored={},
	annoyActive=false,
	loopWsConn=nil, loopWsCharConn=nil, loopWsVal=nil,
	loopJpConn=nil, loopJpCharConn=nil, loopJpVal=nil,
	shaderBaseline={}, shaderEnabled=false,
}
local _orbs = {}
_nvL.sitWalkOriginals = nil
_nvL.spasmTrack = nil
_nvL.spasmAnim = nil
_nvL.walktoActive = false
local teleportService = game:GetService("TeleportService")
_G._nv_serverCtx = _G._nv_serverCtx or {}
_G._nv_serverCtx.pid = game.PlaceId
_G._nv_serverCtx.jid = game.JobId

local function stopOrbit()
	if _orbs[1] then _orbs[1]:Disconnect()  _orbs[1] = nil end
	if _orbs[2] then _orbs[2]:Disconnect()  _orbs[2] = nil end
	if _orbs[3] then _orbs[3]:Disconnect()  _orbs[3] = nil end
	if _orbs[4] then _orbs[4]:Disconnect()  _orbs[4] = nil end
	_nvL.orbitTarget = nil
end

_cs.fbActive = false
_cs.fbTarget = nil
_cs.fbHead = nil
_cs.fbHeartConn = nil
_cs.FB_FOLLOW = -0.7
_cs.FB_HEIGHT = 0.8
_cs.FB_SPEED = 0.1
_cs.FB_DIST = 1.9

_cs.fbDisableAnims = function(char)
	if not char then return end
	pcall(function()
		local an = char:FindFirstChild("Animate") ; if an then an.Disabled = true end
	end)
	pcall(function()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			for _, tr in hum:GetPlayingAnimationTracks() do tr:Stop() ; tr:Destroy() end
			hum.PlatformStand = true ; hum.AutoRotate = false
			hum:ChangeState(Enum.HumanoidStateType.Physics)
		end
	end)
	workspace.Gravity = 0
end
_cs.fbEnableAnims = function(char)
	if not char then return end
	pcall(function()
		local an = char:FindFirstChild("Animate") ; if an then an.Disabled = false end
	end)
	pcall(function()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false ; hum.AutoRotate = true
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
	workspace.Gravity = 192.2
end
_cs.fbFindNearest = function()
	local best, closest = nil, math.huge
	for _, p in players:GetPlayers() do
		if p ~= _nvL.lp and p.Character and p.Character:FindFirstChild("Head") then
			local myRoot = getRootPart(_nvL.lp.Character)
			if myRoot then
				local dist = (myRoot.Position - p.Character.Head.Position).Magnitude
				if dist < closest then closest = dist  best = p end
			end
		end
	end
	if best then _cs.fbTarget = best  return best.Character.Head end
	return nil
end
_cs.fbEase = function(t) return -(math.cos(math.pi * t) - 1) / 2 end
_cs.fbStopAnims = function()
	if not _nvL.lp.Character then return end
	local hum = _nvL.lp.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		for _, tr in hum:GetPlayingAnimationTracks() do tr:Stop() end
		hum.PlatformStand = true  hum:ChangeState(Enum.HumanoidStateType.Physics)
	end
end
_cs.fbLoop = function(head)
	while _cs.fbActive do
		if not head or not head:IsDescendantOf(workspace) then
			if _cs.fbTarget and _cs.fbTarget.Character then
				head = _cs.fbTarget.Character:WaitForChild("Head")
			else
				head = _cs.fbFindNearest()
				if not head then task.wait(1) end
			end
		end
		_cs.fbDisableAnims(_nvL.lp.Character)
		local hrp = getRootPart(_nvL.lp.Character)
		if not hrp then task.wait(0.1)  continue end
		if (head.Position - hrp.Position).Magnitude > 10 then
			hrp.CFrame = head.CFrame * CFrame.new(0, _cs.FB_HEIGHT, _cs.FB_FOLLOW+1) * CFrame.Angles(0, math.rad(180), 0)
			runService.RenderStepped:Wait()
		end
		local spd = math.max(_cs.FB_SPEED,  0.01)
		local dist = _cs.FB_DIST
		local ht = _cs.FB_HEIGHT
		local t0 = tick()
		while (tick()-t0) < spd and _cs.fbActive do
			local base = head.CFrame * CFrame.new(0, ht, _cs.FB_FOLLOW)      * CFrame.Angles(0, math.rad(180), 0)
			local thrust = head.CFrame * CFrame.new(0, ht, _cs.FB_FOLLOW-dist) * CFrame.Angles(0, math.rad(180), 0)
			hrp.CFrame = base:Lerp(thrust, _cs.fbEase(math.min((tick()-t0)/spd, 1)))
			runService.RenderStepped:Wait()
		end
		local t1 = tick()
		while (tick()-t1) < spd and _cs.fbActive do
			local base = head.CFrame * CFrame.new(0, ht, _cs.FB_FOLLOW)      * CFrame.Angles(0, math.rad(180), 0)
			local thrust = head.CFrame * CFrame.new(0, ht, _cs.FB_FOLLOW-dist) * CFrame.Angles(0, math.rad(180), 0)
			hrp.CFrame = thrust:Lerp(base, _cs.fbEase(math.min((tick()-t1)/spd, 1)))
			runService.RenderStepped:Wait()
		end
	end
	if not _cs.bangActive then
		_cs.fbEnableAnims(_nvL.lp.Character)
	end
end

_cs.bangActive = false
_cs.bangTarget = nil
_cs.bangHeartConn = nil
_cs.BANG_FOLLOW = 1.05
_cs.BANG_HEIGHT = 0.25
_cs.BANG_SPEED = 0.1
_cs.BANG_DIST = 1.9

_cs.bangFindNearest = function()
	local best, closest = nil, math.huge
	for _, p in players:GetPlayers() do
		if p ~= _nvL.lp and p.Character and getRootPart(p.Character) then
			local myRoot = getRootPart(_nvL.lp.Character)
			if myRoot then
				local dist = (myRoot.Position - getRootPart(p.Character).Position).Magnitude
				if dist < closest then closest = dist  best = p end
			end
		end
	end
	if best then _cs.bangTarget = best  return getRootPart(best.Character) end
	return nil
end

_cs.stopBang = function()
	_cs.bangActive = false
	_cs.bangTarget = nil
	pcall(function()
		if _cs.bangHeartConn then _cs.bangHeartConn:Disconnect() end
	end)
	_cs.bangHeartConn = nil
	if not _cs.fbActive then
		pcall(_cs.fbEnableAnims, _nvL.lp.Character)
	end
	if _cs.bangPaint then pcall(_cs.bangPaint, false) end
end

_cs.bangLoop = function(root)
	while _cs.bangActive do
		local alive = false
		pcall(function()
			alive = root and root.Parent and root:IsDescendantOf(workspace)
		end)
		if not alive then
			if _cs.bangTarget and _cs.bangTarget.Character then
				root = getRootPart(_cs.bangTarget.Character)
			else
				root = _cs.bangFindNearest()
				if not root then task.wait(1) end
			end
		end
		pcall(_cs.fbDisableAnims, _nvL.lp.Character)
		local hrp = getRootPart(_nvL.lp.Character)
		if not hrp or not root then task.wait(0.1)  continue end
		pcall(function()
			if (root.Position - hrp.Position).Magnitude > 10 then
				hrp.CFrame = root.CFrame * CFrame.new(0, _cs.BANG_HEIGHT, _cs.BANG_FOLLOW + 1)
			end
		end)
		local spd = math.max(_cs.BANG_SPEED, 0.01)
		local dist = _cs.BANG_DIST
		local ht = _cs.BANG_HEIGHT
		local fol = _cs.BANG_FOLLOW
		local t0 = tick()
		while (tick()-t0) < spd and _cs.bangActive do
			pcall(function()
				local base = root.CFrame * CFrame.new(0, ht, fol)
				local thrust = root.CFrame * CFrame.new(0, ht, fol + dist)
				hrp.CFrame = base:Lerp(thrust, _cs.fbEase(math.min((tick()-t0)/spd, 1)))
			end)
			runService.RenderStepped:Wait()
		end
		local t1 = tick()
		while (tick()-t1) < spd and _cs.bangActive do
			pcall(function()
				local base = root.CFrame * CFrame.new(0, ht, fol)
				local thrust = root.CFrame * CFrame.new(0, ht, fol + dist)
				hrp.CFrame = thrust:Lerp(base, _cs.fbEase(math.min((tick()-t1)/spd, 1)))
			end)
			runService.RenderStepped:Wait()
		end
	end
	if not _cs.fbActive then
		pcall(_cs.fbEnableAnims, _nvL.lp.Character)
	end
end

_G._nvFB2 = {active=false,target=nil,head=nil,hconn=nil,follow=-0.7,height=0.8,speed=0.1,dist=1.9}
_G._nvBG2 = {active=false,target=nil,root=nil,hconn=nil,follow=1.05,height=0.25,speed=0.1,dist=1.9}
_G._nvHS2 = false  _G._nvBP2 = false
task.spawn(function()
	local st = _G._nvFB2
	local RS = runService

	local function disableAnims(char)
		if not char then return end
		pcall(function() local a=char:FindFirstChild("Animate"); if a then a.Disabled=true end end)
		pcall(function()
			local h=char:FindFirstChildOfClass("Humanoid"); if not h then return end
			for _,t in h:GetPlayingAnimationTracks() do t:Stop();t:Destroy() end
			h.PlatformStand=true; h.AutoRotate=false; h:ChangeState(Enum.HumanoidStateType.Physics)
		end)
		workspace.Gravity=0
	end
	local function enableAnims(char)
		if not char then return end
		pcall(function() local a=char:FindFirstChild("Animate"); if a then a.Disabled=false end end)
		pcall(function()
			local h=char:FindFirstChildOfClass("Humanoid"); if not h then return end
			h.PlatformStand=false; h.AutoRotate=true; h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
		workspace.Gravity=192.2
	end
	local function findNearest()
		local best,closest=nil,math.huge
		for _,p in players:GetPlayers() do
			if p~=_nvL.lp and p.Character and p.Character:FindFirstChild("Head") then
				local r=getRootPart(_nvL.lp.Character)
				if r then local d=(r.Position-p.Character.Head.Position).Magnitude; if d<closest then closest=d;best=p end end
			end
		end
		if best then st.target=best; return best.Character.Head end
	return end
	local function ease(t) return -(math.cos(math.pi*t)-1)/2 end
	local function stopAnims()
		if not _nvL.lp.Character then return end
		local h=_nvL.lp.Character:FindFirstChildOfClass("Humanoid")
		if h then for _,t in h:GetPlayingAnimationTracks() do t:Stop() end; h.PlatformStand=true; h:ChangeState(Enum.HumanoidStateType.Physics) end
	end
	local function fb2Loop(head)
		pcall(function()
			if st.physConn then st.physConn:Disconnect() end
		end)
		pcall(function()
			if st.followConn then st.followConn:Disconnect() end
		end)
		st.physConn = nil
		st.followConn = nil
		local going = true
		local t0 = tick()
		local lastChar = nil
		st.physConn = RS.Heartbeat:Connect(function()
			if not st.active then return end
			pcall(function()
				local my = getRootPart(_nvL.lp.Character)
				local tp = st.target and st.target.Character and getRootPart(st.target.Character)
				if tp and my and my.Parent and typeof(sethiddenproperty) == "function" then
					_G._nv_setRepRoot(my, tp)
				end
			end)
		end)
		st.followConn = RS.PreSimulation:Connect(function()
			if not st.active then return end
			pcall(function()
				local hd = head
				if not hd or not hd.Parent then
					if st.target and st.target.Character then
						hd = st.target.Character:FindFirstChild("Head")
					else
						hd = findNearest()
					end
					head = hd
				end
				local hrp = getRootPart(_nvL.lp.Character)
				if not hrp or not hd then return end
				if _nvL.lp.Character ~= lastChar then
					lastChar = _nvL.lp.Character
					disableAnims(lastChar)
				end
				local spd = math.max(st.speed, 0.01)
				local ht = st.height
				local dist = st.dist
				local follow = st.follow
				local rot = CFrame.Angles(0, math.rad(180), 0)
				if (hd.Position - hrp.Position).Magnitude > 10 then
					hrp.CFrame = hd.CFrame * CFrame.new(0, ht, follow) * rot
					t0 = tick()
				end
				local alpha = math.min((tick() - t0) / spd, 1)
				local base = hd.CFrame * CFrame.new(0, ht, follow) * rot
				local thr = hd.CFrame * CFrame.new(0, ht, follow - dist) * rot
				if going then
					hrp.CFrame = base:Lerp(thr, ease(alpha))
				else
					hrp.CFrame = thr:Lerp(base, ease(alpha))
				end
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				if alpha >= 1 then
					going = not going
					t0 = tick()
				end
			end)
		end)
		while st.active do
			task.wait()
		end
		pcall(function()
			if st.physConn then st.physConn:Disconnect() end
		end)
		pcall(function()
			if st.followConn then st.followConn:Disconnect() end
		end)
		st.physConn = nil
		st.followConn = nil
		pcall(function()
			local hrp = getRootPart(_nvL.lp.Character)
			if hrp and hrp.Parent and typeof(sethiddenproperty) == "function" then
				_G._nv_setRepRoot(hrp, nil)
			end
		end)
		pcall(enableAnims, _nvL.lp.Character)
	end

	_G._nvFB2.enableAnims = enableAnims
	_G._nvFB2.stopAnims = stopAnims
	_G._nvFB2.findNearest = findNearest
	_G._nvFB2.loop = fb2Loop
end)

task.spawn(function()
	local st = _G._nvBG2
	local RS = runService

	local function disableAnims(char)
		if not char then return end
		pcall(function() local a=char:FindFirstChild("Animate"); if a then a.Disabled=true end end)
		pcall(function()
			local h=char:FindFirstChildOfClass("Humanoid"); if not h then return end
			for _,t in h:GetPlayingAnimationTracks() do t:Stop();t:Destroy() end
			h.PlatformStand=true; h.AutoRotate=false; h:ChangeState(Enum.HumanoidStateType.Physics)
		end)
		pcall(function() workspace.Gravity=0 end)
	end
	local function enableAnims(char)
		if not char then return end
		pcall(function() local a=char:FindFirstChild("Animate"); if a then a.Disabled=false end end)
		pcall(function()
			local h=char:FindFirstChildOfClass("Humanoid"); if not h then return end
			h.PlatformStand=false; h.AutoRotate=true; h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
		pcall(function() workspace.Gravity=192.2 end)
	end
	local function findNearest()
		local best,closest=nil,math.huge
		pcall(function()
			for _,p in players:GetPlayers() do
				if p~=_nvL.lp and p.Character and getRootPart(p.Character) then
					local r=getRootPart(_nvL.lp.Character)
					if r then local d=(r.Position-getRootPart(p.Character).Position).Magnitude; if d<closest then closest=d;best=p end end
				end
			end
		end)
		if best then st.target=best; return getRootPart(best.Character) end
	return end
	local function ease(t) return -(math.cos(math.pi*t)-1)/2 end
	local function stopAnims()
		pcall(function()
			if not _nvL.lp.Character then return end
			local h=_nvL.lp.Character:FindFirstChildOfClass("Humanoid")
			if h then for _,t in h:GetPlayingAnimationTracks() do t:Stop() end; h.PlatformStand=true; h:ChangeState(Enum.HumanoidStateType.Physics) end
		end)
	end
	local function bg2Loop(root)
		pcall(function()
			if st.physConn then st.physConn:Disconnect() end
		end)
		pcall(function()
			if st.followConn then st.followConn:Disconnect() end
		end)
		st.physConn = nil
		st.followConn = nil
		local going = true
		local t0 = tick()
		local lastChar = nil
		st.physConn = RS.Heartbeat:Connect(function()
			if not st.active then return end
			pcall(function()
				local my = getRootPart(_nvL.lp.Character)
				local tp = st.target and st.target.Character and getRootPart(st.target.Character)
				if not tp and root and root.Parent then tp = root end
				if tp and my and my.Parent and typeof(sethiddenproperty) == "function" then
					_G._nv_setRepRoot(my, tp)
				end
			end)
		end)
		st.followConn = RS.PreSimulation:Connect(function()
			if not st.active then return end
			pcall(function()
				local tgt = st.target and st.target.Character and getRootPart(st.target.Character)
				if not tgt then
					tgt = findNearest()
				end
				local hrp = getRootPart(_nvL.lp.Character)
				if not hrp or not tgt then return end
				if _nvL.lp.Character ~= lastChar then
					lastChar = _nvL.lp.Character
					disableAnims(lastChar)
				end
				local spd = math.max(st.speed, 0.01)
				local ht = st.height
				local dist = st.dist
				local follow = st.follow
				if (tgt.Position - hrp.Position).Magnitude > 10 then
					hrp.CFrame = tgt.CFrame * CFrame.new(0, ht, follow)
					t0 = tick()
				end
				local alpha = math.min((tick() - t0) / spd, 1)
				local base = tgt.CFrame * CFrame.new(0, ht, follow)
				local thr = tgt.CFrame * CFrame.new(0, ht, follow + dist)
				if going then
					hrp.CFrame = base:Lerp(thr, ease(alpha))
				else
					hrp.CFrame = thr:Lerp(base, ease(alpha))
				end
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				if alpha >= 1 then
					going = not going
					t0 = tick()
				end
			end)
		end)
		while st.active do
			task.wait()
		end
		pcall(function()
			if st.physConn then st.physConn:Disconnect() end
		end)
		pcall(function()
			if st.followConn then st.followConn:Disconnect() end
		end)
		st.physConn = nil
		st.followConn = nil
		pcall(function()
			local hrp = getRootPart(_nvL.lp.Character)
			if hrp and hrp.Parent and typeof(sethiddenproperty) == "function" then
				_G._nv_setRepRoot(hrp, nil)
			end
		end)
		pcall(enableAnims, _nvL.lp.Character)
	end

	_G._nvBG2.enableAnims = enableAnims
	_G._nvBG2.stopAnims = stopAnims
	_G._nvBG2.findNearest = findNearest
	_G._nvBG2.loop = bg2Loop
end)

;(function()
return require("./ui/notifications")({
	C = C,
	_isMobile = _isMobile,
	_nvL = _nvL,
	_nvN = _nvN,
	createInstance = createInstance,
	players = players,
	screen = screen,
	sfx = sfx,
	tween = tween,
})
end)()

;(function()
return require("./ui/gameDetection")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	screen = screen,
	sfx = sfx,
	tween = tween,
})
end)()

_cs._nvDragOwner = nil

_G._nv_csRef = _cs
_cs.makePanelDraggable = function(pnl, bar, onMove, onDragStart, onDragEnd)
return require("./ui/panelDrag")({
	_cs = _cs,
	runService = runService,
	userInputService = userInputService,
}, pnl, bar, onMove, onDragStart, onDragEnd)
end

_cs.fbPanel = nil
_cs.bangPanel = nil
_cs.vcbPanel = nil
_cs.fbpToggleBtn = nil
_cs.bangToggleBtn = nil
_cs.invisPanel = nil

_cs.nvPop = (function()
return require("./ui/nvPop")({
	C = C,
	createInstance = createInstance,
	tween = tween,
})
end)()

;(function()
return require("./panels/facebang")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	runService = runService,
})
end)()

;(function()
return require("./panels/bang")({
	_cs = _cs,
	_nvL = _nvL,
	getRootPart = getRootPart,
	runService = runService,
})
end)()

;(function()
return require("./panels/vcBypass")({
	C = C,
	_cs = _cs,
	_isMobile = _isMobile,
	_nvFloatCloseRest = _nvFloatCloseRest,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	tween = tween,
})
end)()

;(function()
return require("./panels/invisible")({
	C = C,
	_cs = _cs,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	userInputService = userInputService,
})
end)()

;(function()
return require("./panels/gamepass")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	tween = tween,
})
end)()

;(function()
return require("./panels/serverhop")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	_nvN = _nvN,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	tween = tween,
})
end)()



_G._reanimAPI = nil
_G._reanimLoaded = false
_G._reanimPanel = nil
_G._reanimSpeedPanel = nil
_G._touchFlingPanel = nil
_G._espPanel = nil
_G._fakelagPanel = nil
_G._radarPanel = nil
_G._rewindPanel = nil
_G._zipPanel = nil
_G._shadersPanel = nil
_G._ibpPanel = nil

do
	local function ensurePanel(panelKey, initFn)
		if panelKey == "_reanimPanel" and _G._reanimPanel ~= nil and _G._reanimSpeedPanel == nil then
			pcall(function() _G._reanimPanel:Destroy() end)
			_G._reanimPanel = nil
		end
		if _G[panelKey] ~= nil then return _G[panelKey] end
		local fn = initFn
		if type(fn) ~= "function" and type(_G[initFn]) == "function" then
			fn = _G[initFn]
		end
		if type(fn) == "function" then
			local ok, err = pcall(fn)
			if not ok then
				warn("Novoline: ensurePanel failed:", panelKey, err)
				if panelKey == "_reanimPanel" then
					if _G._reanimPanel then pcall(function() _G._reanimPanel:Destroy() end) end
					_G._reanimPanel = nil
					_G._reanimSpeedPanel = nil
				end
			end
		end
		return _G[panelKey]
	end
	_G._nvEnsurePanel = ensurePanel
end

_G._nvEffectPanels = _G._nvEffectPanels or {}
_G._nvEffectPanelInternal = false
_G._nvPanelEnable = _G._nvPanelEnable or {}

_G._nvMarkCmdToggle = function(cmdName, on)
	local prof = _G._nv_profileRuntime
	if not (prof and prof.update) then return end
	if on then
		pcall(function() prof:update(cmdName, {cmdName}) end)
	else
		local inv = prof.getInverse and prof:getInverse(cmdName)
		if inv then
			pcall(function() prof:update(inv, {inv}) end)
		elseif prof.remove then
			pcall(function() prof:remove(cmdName) end)
		end
	end
	if _G._nv_syncCmdRowToggles then
		task.defer(_G._nv_syncCmdRowToggles)
	end
end

_G._nvBindPanelEnable = function(cmdName, panelKey, initKey, setterKey)
	_G._nvPanelEnable = _G._nvPanelEnable or {}
	_G._nvPanelEnable[cmdName] = {
		ensure = function(force)
			local init = _G[initKey]
			if type(init) ~= "function" then return end
			_G._nvEnsurePanel(panelKey, init)
			local pnl = _G[panelKey]
			if pnl and (force or _G._nv_autoOpenPanels ~= false) then pnl.Visible = true end
		end,
		setOn = function(on, fire)
			local fn = _G[setterKey]
			if type(fn) == "function" then
				fn(on, fire ~= false)
			end
		end,
	}
end

_G._nv_runWithPanelHint = function(cmdName, fn, ...)
	local open = _G._nvCmdPanels and _G._nvCmdPanels[cmdName]
	if not open or _G._nv_autoOpenPanels ~= false then return fn(...) end
	local action = {icon = "settings", onClick = function() pcall(open) end}
	local seq = _G._nv_notifySeq or 0
	local brief = _G._nv_featureBrief and _G._nv_featureBrief[cmdName]
	local text
	if type(brief) == "function" then
		local ok, out = pcall(brief)
		if ok and type(out) == "string" and out ~= "" then text = out end
	end
	if not text and type(_nvL._nv_binds) == "table" then
		for key, cmd in _nvL._nv_binds do
			if cmd == cmdName then
				text = "Toggle with " .. _G._nv_keyLabel(key)
				break
			end
		end
	end
	_G._nv_notifyAction, _G._nv_notifyBrief = action, text
	local res = table.pack(pcall(fn, ...))
	_G._nv_notifyAction, _G._nv_notifyBrief = nil, nil
	if res[1] and res[2] ~= false and (_G._nv_notifySeq or 0) == seq and _nvL.notifEnabled then
		local label = cmdName:sub(1, 1):upper() .. cmdName:sub(2)
		_G._nv_notifyAction = action
		pcall(_nvL.notify, label, text or "Turned on")
		_G._nv_notifyAction = nil
	end
	if not res[1] then error(res[2], 0) end
	return table.unpack(res, 2, res.n)
end

_G._nvApplyPanelEnable = function(cmdName, on)
	on = on and true or false
	local spec = _G._nvPanelEnable and _G._nvPanelEnable[cmdName]
	if spec then
		if spec.ensure then pcall(spec.ensure) end
		if spec.setOn then
			if on then
				pcall(_G._nv_runWithPanelHint, cmdName, spec.setOn, on, true)
			else
				pcall(spec.setOn, on, true)
			end
		end
		return true
	end
	local api = _G._nvEffectPanels and _G._nvEffectPanels[cmdName]
	if api and api.setEnabled then
		if on and api.show and _G._nv_autoOpenPanels ~= false then pcall(api.show) end
		if on then
			pcall(_G._nv_runWithPanelHint, cmdName, api.setEnabled, on, true)
		else
			pcall(api.setEnabled, on, true)
		end
		return true
	end
	return false
end

_G._nvInlineToggleDeny = {
	antikick = true,
	texturebp = true, untexturebp = true,
	tptool = true, jerk = true, wear = true, copyemote = true,
	gravity = true, volume = true, skybox = true,
	gamepass = true, chat = true, ugc = true, ugc2 = true,
	friends = true, automate = true, animbundle = true, reanim = true,
	vcbypasser = true, chatedit = true, serverhop = true,
	facebang = true, facebang2 = true, bang = true, bang2 = true, player = true,
	speed = true, jump = true, fov = true, hipheight = true,
	flyspeed = true, time = true, anim = true,
}

_G._nvCmdIsToggle = function(cOrName)
	local c = cOrName
	if type(cOrName) == "string" then
		local prof = _G._nv_profileRuntime
		c = prof and prof.find and prof:find(cOrName:lower())
	end
	if not c or type(c.name) ~= "string" then return false end
	if _G._nvInlineToggleDeny and _G._nvInlineToggleDeny[c.name] then return false end
	if c.name ~= "unlockcam" and type(c.name) == "string" and c.name:sub(1, 2) == "un" then return false end
	local a = type(c.args) == "string" and c.args or ""
	if a:find("<p>", 1, true) then return false end
	if a:find("<t>", 1, true) then return false end
	if a:find("<n>", 1, true) and c.name ~= "fly" then return false end
	local prof = _G._nv_profileRuntime
	local inv = prof and prof.getInverse and prof:getInverse(c.name)
	if type(inv) ~= "string" or inv == "" then return false end
	local skip = _G._nvSkipPanel
	if skip and skip[c.name] then
		if c.name == "unlockcam" then return true end
		if not (_G._nvPanelEnable and _G._nvPanelEnable[c.name]) then
			return false
		end
	end
	return true
end

local _nvToggleBusy = {}
_G._nvToggleCmd = function(cname)
	if type(cname) ~= "string" or cname == "" then return false end
	cname = cname:lower()
	if not _G._nvCmdIsToggle(cname) then return false end
	if _nvToggleBusy[cname] then return true end
	_nvToggleBusy[cname] = true
	local prof = _G._nv_profileRuntime
	local inv = prof and prof.getInverse and prof:getInverse(cname)
	local on = prof and prof.activeArgs and prof.activeArgs[cname] ~= nil
	if on then
		if type(_G._nv_execCmd) == "function" then
			pcall(_G._nv_execCmd, inv, false)
		end
		if prof and prof.remove then
			pcall(function() prof:remove(cname) end)
		end
	else
		local hooked = type(_G._nvApplyPanelEnable) == "function" and _G._nvApplyPanelEnable(cname, true)
		if hooked then
			if prof and prof.update then
				pcall(function() prof:update(cname, {cname}) end)
			end
		elseif type(_G._nv_execCmd) == "function" then
			_G._nvEffectPanelInternal = true
			pcall(_G._nv_execCmd, cname, false)
			_G._nvEffectPanelInternal = false
			local api = _G._nvEffectPanels and _G._nvEffectPanels[cname]
			if api then
				if api.show then pcall(api.show) end
				if api.setEnabled then pcall(api.setEnabled, true, false) end
			end
		end
	end
	if _G._nv_syncEffectPanels then task.defer(_G._nv_syncEffectPanels) end
	if _G._nv_syncCmdRowToggles then task.defer(_G._nv_syncCmdRowToggles) end
	_nvToggleBusy[cname] = nil
	return true
end

_G._nvFireBoundCmd = function(cmd)
	if type(cmd) ~= "string" or cmd == "" then return end
	local cname = cmd:match("^(%S+)") or cmd
	if type(_G._nvToggleCmd) == "function" and _G._nvToggleCmd(cname) then return end
	if type(_G._nv_execCmd) == "function" then
		pcall(_G._nv_execCmd, cmd, false)
	end
end

do
	require("./panels/effects")({
		C = C,
		_cs = _cs,
		_nvL = _nvL,
		createInstance = createInstance,
		makeFloatingPanel = makeFloatingPanel,
		makePanelTitleBar = makePanelTitleBar,
		tween = tween,
	})
end

;(function()
return require("./features/reanimation")({
	_nvAny = _nvAny,
	_nvL = _nvL,
	_safeLoadstring = _safeLoadstring,
	createInstance = createInstance,
})
end)()

_initReanimPanel = function()
return require("./panels/reanim")({
	C = C,
	_cs = _cs,
	_nvAny = _nvAny,
	_nvL = _nvL,
	_nvMakeSliderSwitch = _nvMakeSliderSwitch,
	_nv_accentColorSequence = _nv_accentColorSequence,
	_safeLoadstring = _safeLoadstring,
	createInstance = createInstance,
	font = font,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	runService = runService,
	sfx = sfx,
	tween = tween,
	tweenService = tweenService,
	userInputService = userInputService,
})
end
_G._initReanimPanel = _initReanimPanel

_G._nv_popKit = (function()
return require("./ui/popKit")({
	C = C,
	createInstance = createInstance,
	tween = tween,
})
end)()

require("./ui/suggested")({
	_nvL = _nvL,
	_safeHttpGet = _safeHttpGet,
	_safeLoadstring = _safeLoadstring,
})
require("./ui/updateLog")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	_safeHttpGet = _safeHttpGet,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
})

_initTouchFlingPanel = function()
return require("./panels/touchFling")({
	_cs = _cs,
	_nvL = _nvL,
	bgWallpaper = bgWallpaper,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	runService = runService,
})
end
_G._initTouchFlingPanel = _initTouchFlingPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("touchfling", "_touchFlingPanel", "_initTouchFlingPanel", "_nvTouchFlingSetEnable")
end

_initAsseatPanel = function()
return require("./panels/asseat")({
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	getRootPart = getRootPart,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	runService = runService,
	userInputService = userInputService,
})
end
_G._initAsseatPanel = _initAsseatPanel
_G._nvPanelEnable = _G._nvPanelEnable or {}
_G._nvPanelEnable.asseat = {
	ensure = function()
		_G._nvEnsurePanel("_asseatPanel", _G._initAsseatPanel or _initAsseatPanel)
		if _G._asseatPanel then _G._asseatPanel.Visible = true end
	end,
	setOn = function(on, fire)
		local st = _G._nvAsseat
		if st and st.setToggle then st.setToggle(on, fire ~= false) end
	end,
}

_initAsseat2Panel = function()
return require("./panels/asseat2")({
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	getRootPart = getRootPart,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	runService = runService,
	userInputService = userInputService,
})
end
_G._initAsseat2Panel = _initAsseat2Panel
_G._nvPanelEnable = _G._nvPanelEnable or {}
_G._nvPanelEnable.asseat2 = {
	ensure = function()
		_G._nvEnsurePanel("_asseat2Panel", _G._initAsseat2Panel or _initAsseat2Panel)
		if _G._asseat2Panel then _G._asseat2Panel.Visible = true end
	end,
	setOn = function(on, fire)
		local st = _G._nvAsseat2
		if st and st.setToggle then st.setToggle(on, fire ~= false) end
	end,
}

_initFlyPanel = function()
return require("./panels/fly")({
	_cs = _cs,
	_isMobile = _isMobile,
	_mv = _mv,
	_nvL = _nvL,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
})
end
_G._initFlyPanel = _initFlyPanel
_G._nvPanelEnable = _G._nvPanelEnable or {}
_G._nvPanelEnable.superfly = {
	ensure = function()
		_G._nvEnsurePanel("_flyPanel", _G._initFlyPanel or _initFlyPanel)
		if _G._flyPanel then _G._flyPanel.Visible = true end
	end,
	setOn = function(on, fire)
		if _G._flyToggleSet then _G._flyToggleSet(on, fire ~= false) end
	end,
}

_initRaknetPanel = function()
return require("./panels/raknet")({
	_cs = _cs,
	_nvL = _nvL,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
})
end
_G._initRaknetPanel = _initRaknetPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("raknet", "_raknetPanel", "_initRaknetPanel", "_nvRaknetSetEnable")
end

_G._timestopConns = {}

_initTimestopPanel = function()
return require("./panels/timestop")({
	_cs = _cs,
	_nvL = _nvL,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
})
end
_G._initTimestopPanel = _initTimestopPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("timestop", "_timestopPanel", "_initTimestopPanel", "_nvTimestopSetEnable")
end

_initZipPanel = function()
return require("./panels/zip")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	userInputService = userInputService,
})
end
_G._initZipPanel = _initZipPanel

_G._nvEspTeam = _G._nvEspTeam or {
	useTeamColor = false,
	hidden = {},
}
_G._nvEspTeamHidden = function(p)
	local cfg = _G._nvEspTeam
	if not (cfg and p) then return false end
	local t = p.Team
	if not t then return cfg.hidden["__none"] == true end
	return cfg.hidden[t.Name] == true
end
_G._nvEspColor = function(p, fallback)
	local cfg = _G._nvEspTeam
	if cfg and cfg.useTeamColor and p then
		local ok, col = pcall(function() return p.TeamColor.Color end)
		if ok and typeof(col) == "Color3" then return col end
		local t = p.Team
		if t then
			ok, col = pcall(function() return t.TeamColor.Color end)
			if ok and typeof(col) == "Color3" then return col end
		end
	end
	return fallback or C.ACCENT
end
_G._nvEspTeamPing = function()
	if _G._visRefresh then pcall(_G._visRefresh) end
end

_G._nvMakeTeamHideDropdown = function(parent, yOff, zBase, onHeight)
return require("./ui/teamDropdown")({
	C = C,
	createInstance = createInstance,
	tween = tween,
}, parent, yOff, zBase, onHeight)
end

_G._nvMakeSelectDropdown = function(parent, yOff, zBase, opts)
return require("./ui/selectDropdown")({
	C = C,
	createInstance = createInstance,
	tween = tween,
}, parent, yOff, zBase, opts)
end

_initEspPanel = function()
return require("./panels/esp")({
	_cs = _cs,
	_nvL = _nvL,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	tween = tween,
})
end
_G._initEspPanel = _initEspPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("esp", "_espPanel", "_initEspPanel", "_nvEspSetEnable")
end

_G._aimbotPanel = nil
_initAimbotPanel = function()
return require("./panels/aimbot")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makeKeybind = makeKeybind,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	runService = runService,
	screen = screen,
	tween = tween,
	userInputService = userInputService,
})
end
_G._initAimbotPanel = _initAimbotPanel

do
	require("./features/targetHud")({
		_cs = _cs,
		_nvL = _nvL,
		createInstance = createInstance,
		screen = screen,
		tween = tween,
	})
end
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("aimbot", "_aimbotPanel", "_initAimbotPanel", "_nvAimbotSetEnable")
end

_G._nv_popC = (function()
return require("./ui/panelKit")({
	C = C,
	createInstance = createInstance,
	tween = tween,
})
end)()
_initUGCPanel = function()
return require("./panels/ugc")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
})
end
_G._initUGCPanel = _initUGCPanel

_initFriendsPanel = function()
return require("./panels/friends")({
	C = C,
	_cs = _cs,
	_genv = _genv,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	tween = tween,
})
end
_G._initFriendsPanel = _initFriendsPanel

_initAutomatePanel = function()
return require("./panels/automate")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	getRootPart = getRootPart,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	runService = runService,
})
end
_G._initAutomatePanel = _initAutomatePanel

_initAnimBundlePanel = function()
return require("./panels/animBundle")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	tween = tween,
})
end
_G._initAnimBundlePanel = _initAnimBundlePanel

_initFakelagPanel = function()
return require("./panels/fakelag")({
	_cs = _cs,
	_nvL = _nvL,
	bgWallpaper = bgWallpaper,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
})
end
_G._initFakelagPanel = _initFakelagPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("fakelag", "_fakelagPanel", "_initFakelagPanel", "_nvFakelagSetEnable")
end

_initRadarPanel = function()
return require("./panels/radar")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	players = players,
	runService = runService,
	screen = screen,
})
end
_G._initRadarPanel = _initRadarPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("radar", "_radarPanel", "_initRadarPanel", "_nvRadarSetEnable")
end

local function _initSpotifyPanel()
return require("./panels/spotify")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
})
end
_G._initSpotifyPanel = _initSpotifyPanel
_G._nv_openSpotify = function()
	local pnl = _G._nvEnsurePanel and _G._nvEnsurePanel("_spotifyPanel", "_initSpotifyPanel")
	if pnl then
		if _G._nv_spotifyPanelRefresh then pcall(_G._nv_spotifyPanelRefresh) end
		pnl.Visible = true
	end
end

local function _initPlayerPanel()
return require("./panels/player")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	runService = runService,
	tween = tween,
	userInputService = userInputService,
})
end
_G._initPlayerPanel = _initPlayerPanel
_G._nv_openPlayer = function(show)
	local pnl = _G._nvEnsurePanel and _G._nvEnsurePanel("_playerPanel", "_initPlayerPanel")
	if not pnl then return end
	local closing = pnl:GetAttribute("_nvClosing") == true
	if show == nil then show = not pnl.Visible or closing end
	if show then
		if not pnl.Visible then pnl.Visible = true end
		return
	end
	if not pnl.Visible or closing then return end
	local close = _G._nv_panelClosers and _G._nv_panelClosers[pnl]
	if close then close() else pnl.Visible = false end
end


_initRewindPanel = function()
return require("./panels/rewind")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	runService = runService,
	tween = tween,
	userInputService = userInputService,
})
end
_G._initRewindPanel = _initRewindPanel
if _G._nvBindPanelEnable then
	_G._nvBindPanelEnable("rewind", "_rewindPanel", "_initRewindPanel", "_nvRewindSetEnable")
end

;(function()
    local MicUpFolders = {"click_the_player", "input", "map", "picture_to_avatar", "vr"}
    local playerGui = _nvL.lp:WaitForChild("PlayerGui")

    local micupStorage = _nvL.coreGui:FindFirstChild("NovMicUpStorage")
    if not micupStorage then
        micupStorage = createInstance("Folder", { Name = "NovMicUpStorage", Parent = _nvL.coreGui })
    end

    for _, child in playerGui:GetChildren() do
        if child:IsA("Folder") and table.find(MicUpFolders, child.Name) then
            if not micupStorage:FindFirstChild(child.Name) then
                child:Clone().Parent = micupStorage
            end
        end
    end

    playerGui.ChildAdded:Connect(function(child)
        if child:IsA("Folder") and table.find(MicUpFolders, child.Name) then
            if not micupStorage:FindFirstChild(child.Name) then
                child:Clone().Parent = micupStorage
            end
        end
    end)

    playerGui.ChildRemoved:Connect(function(child)
        if child:IsA("Folder") and table.find(MicUpFolders, child.Name) then
            local stored = micupStorage:FindFirstChild(child.Name)
            if stored then stored:Clone().Parent = playerGui end
        end
    end)
end)()


builders[2] = function(panel)
return require("./tabs/commands")({
	C = C,
	_cs = _cs,
	_isMobile = _isMobile,
	_mv = _mv,
	_nvClear = _nvClear,
	_nvL = _nvL,
	_nvMakeSliderSwitch = _nvMakeSliderSwitch,
	_nvN = _nvN,
	_nv_env = _nv_env,
	_nv_profileStore = _nv_profileStore,
	_nv_safety = _nv_safety,
	_orbs = _orbs,
	_request = _request,
	_safeHttpGet = _safeHttpGet,
	_safeLoadstring = _safeLoadstring,
	createInstance = createInstance,
	font = font,
	getRootPart = getRootPart,
	hiddenMap = hiddenMap,
	makeFloatingPanel = makeFloatingPanel,
	makePanelTitleBar = makePanelTitleBar,
	mouse = mouse,
	players = players,
	runService = runService,
	saveAutoExec = saveAutoExec,
	saveBinds = saveBinds,
	saveSettings = saveSettings,
	screen = screen,
	sfx = sfx,
	sg = sg,
	spec = spec,
	startSpatialShield = startSpatialShield,
	stopOrbit = stopOrbit,
	stopSpatialShield = stopSpatialShield,
	teleportService = teleportService,
	tween = tween,
	tweenService = tweenService,
	userInputService = userInputService,
}, panel)
end

builders[3] = (function()
return require("./tabs/playerlist")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	getRootPart = getRootPart,
	players = players,
	runService = runService,
	tween = tween,
	userInputService = userInputService,
})
end)()

builders[4] = function(panel)
return require("./tabs/music")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	_request = _request,
	createInstance = createInstance,
	font = font,
	hideMusicCover = hideMusicCover,
	musicIslandCover = musicIslandCover,
	runService = runService,
	tween = tween,
	userInputService = userInputService,
}, panel)
end

;(function()
return require("./ui/themes")({
	C = C,
	_nvClear = _nvClear,
	_nvL = _nvL,
	logo = logo,
	main = main,
	screen = screen,
	tabWindows = tabWindows,
	tween = tween,
})
end)()

function buildSettingsPrefixRow(generalCard)
	local row = createInstance("Frame", { Parent = generalCard, BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 0, 36), ZIndex = 13 })

	local lbl = createInstance("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.new(0.55, -18, 1, 0),
		Font = font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TEXT,
		Text = "Prefix",
		ZIndex = 14,
	})

	local inputBg = createInstance("Frame", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 52, 0, 24),
		BackgroundColor3 = C.CARD,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 14,
		ClipsDescendants = true,
	})
	createInstance("UICorner", { Parent = inputBg, CornerRadius = UDim.new(0, 10) })

	local inputStroke = createInstance("UIStroke", { Parent = inputBg, Color = C.STROKE, Thickness = 1, Transparency = 0.3 })

	local prefixBox = createInstance("TextBox", {
		Parent = inputBg,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Font = font,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = C.SUB,
		PlaceholderColor3 = C.DIM,
		PlaceholderText = ";",
		Text = _nvL.commandPrefix,
		ClearTextOnFocus = true,
		MultiLine = false,
		ZIndex = 15,
	})

	prefixBox.Focused:Connect(function()
		tween(inputStroke, TweenInfo.new(0.15), {Color = C.ACCENT, Transparency = 0})
		tween(prefixBox,   TweenInfo.new(0.15), {TextColor3 = C.TEXT})
	end)
	prefixBox.FocusLost:Connect(function()
		tween(inputStroke, TweenInfo.new(0.15), {Color = C.STROKE, Transparency = 0.3})
		tween(prefixBox,   TweenInfo.new(0.15), {TextColor3 = C.SUB})
	end)

	prefixBox:GetPropertyChangedSignal("Text"):Connect(function()
		local t = prefixBox.Text
		if #t == 0 then return end
		local ch = t:sub(-1)
		if ch:match("[%p]") then
			if prefixBox.Text ~= ch then prefixBox.Text = ch end
			_nvL.commandPrefix = ch
			_G._nv_commandPrefix = ch
			saveSettings()
		else
			prefixBox.Text = _nvL.commandPrefix
		end
	end)

	local div = createInstance("Frame", {
		Parent = row,
		BackgroundColor3 = C.DIV,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -1),
		Size = UDim2.new(1, -28, 0, 1),
		Visible = false,
		BackgroundTransparency = 0,
		ZIndex = 14,
	})
end

function buildSettingsSoundThemeRows(generalCard, yShift)
	yShift = tonumber(yShift) or 0
	local themeVal = makeRow(generalCard, 288 + yShift, "Theme", (_nvL.currentThemeName == "Modern") and "Modern" or "Fluent", false)
	local themeBtn = createInstance("TextButton", { Parent = themeVal.Parent, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Text = "", ZIndex = 15 })
	themeBtn.MouseButton1Click:Connect(function()
		local nextName = (_nvL.currentThemeName == "Modern") and "Fluent" or "Modern"
		pcall(_nvL.applyTheme, nextName)
		themeVal.Text = nextName
		pcall(function()
			if not isfolder("Novoline") then makefolder("Novoline") end
			writefile("Novoline/theme.txt", nextName)
		end)
		saveSettings()
		if sfx.scroll then sfx.scroll() end
	end)
end

function buildSettingsAkWallpaperSections(scroll, startY)
return require("./tabs/settingsWallpaper")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	font = font,
	makeCard = makeCard,
	makeRow = makeRow,
	sfx = sfx,
}, scroll, startY)
end



builders[5] = function(panel)
return require("./tabs/scripts")({
	C = C,
	_genv = _genv,
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
}, panel)
end

builders[6] = function(panel)
return require("./tabs/settings")({
	C = C,
	_isMobile = _isMobile,
	_nvL = _nvL,
	_nv_env = _nv_env,
	_nv_safety = _nv_safety,
	createInstance = createInstance,
	font = font,
	hookWebhooks = hookWebhooks,
	makeCard = makeCard,
	makeKeybind = makeKeybind,
	makeToggle = makeToggle,
	saveSettings = saveSettings,
	spamGuard = spamGuard,
	startSpatialShield = startSpatialShield,
	stopSpatialShield = stopSpatialShield,
	tween = tween,
}, panel)
end

_lighting = game:GetService("Lighting")

;(function()
return require("./features/fakeBan")({
	_nvL = _nvL,
	createInstance = createInstance,
	runService = runService,
	tweenService = tweenService,
	userInputService = userInputService,
})
end)()

;(function()
	local _pendingCmds = {}
	local _chatHooked = false

	local function _dispatchChat(msg)
		local pfx = (type(_G._nv_commandPrefix) == "string" and _G._nv_commandPrefix ~= "")
			and _G._nv_commandPrefix or _nvL.commandPrefix
		if msg:sub(1, #pfx) ~= pfx then return end
		local body = msg:sub(#pfx + 1):match("^%s*(.-)%s*$")
		if not body or body == "" then return end
		if _G._nv_execCmd then
			_G._nv_execCmd(body, true)
		else
			table.insert(_pendingCmds, body)
		end
	end

	task.spawn(function()
		while not _G._nv_execCmd do task.wait(0.5) end
		for _, body in _pendingCmds do
			pcall(_G._nv_execCmd, body, true)
		end
		_pendingCmds = {}
	end)

	local _hookedModern = false
	pcall(function()
		local tcs = game:GetService("TextChatService")
		if tcs.ChatVersion == Enum.ChatVersion.TextChatService then
			tcs.SendingMessage:Connect(function(msg)
				_dispatchChat(msg.Text or "")
			end)
			_hookedModern = true
		end
	end)
	if not _hookedModern then
		_nvL.lp.Chatted:Connect(_dispatchChat)
	end
end)()



pcall(function()
    local saved
    if isfile and isfile("Novoline/theme.txt") then
        saved = readfile("Novoline/theme.txt"):match("^%s*(.-)%s*$")
    end
    if saved == "Dark" then saved = "Fluent" end
    local migrated = false
    pcall(function()
        migrated = isfile and isfile("Novoline/theme_default_modern.txt")
    end)
    if not migrated then
        saved = "Modern"
        pcall(function()
            if type(makefolder) == "function" and not isfolder("Novoline") then makefolder("Novoline") end
            if type(writefile) == "function" then
                writefile("Novoline/theme.txt", "Modern")
                writefile("Novoline/theme_default_modern.txt", "1")
            end
        end)
    elseif saved ~= "Fluent" and saved ~= "Modern" then
        saved = "Modern"
    end
    _nvL.currentThemeName = saved
    _G._nvThemeName = saved
end)
pcall(_nvL.applyTheme, _nvL.currentThemeName)
_G._nvAfterBoot(function()
	local DISCORD = "discord.gg/prismsoftworks"

	if type(_nvL.xnotify) ~= "function" then return end
	task.wait(_G._nvBoot.firstRun and 5.5 or 9.5)
	_nvL.xnotify("Join the Discord", "Click to copy " .. DISCORD, {
		persistKey = "discord_invite",
		onClick = function()
			local cb = setclipboard or toclipboard
			if cb then pcall(cb, DISCORD) end
		end,
		clickedText = "Copied to clipboard!",
	})
end)

local function runIntro(replay)
return require("./ui/intro")({
	C = C,
	_isMobile = _isMobile,
	_nvL = _nvL,
	_nv_version = _nv_version,
	createInstance = createInstance,
	players = players,
	saveSettings = saveSettings,
	sg = sg,
	tween = tween,
	userInputService = userInputService,
}, replay)
end
_G._nv_replayIntro = function()
    if _G._nv_introOpen then return end
    task.spawn(runIntro, true)
end
_nvL.BOOT_SOUND = "rbxassetid://6958727243"
function _nvL.bootFx()
	local snd = Instance.new("Sound")
	snd.Name = "NovolineBoot"
	snd.SoundId = _nvL.BOOT_SOUND
	snd.Volume = 1
	snd.Parent = game:GetService("SoundService")
	snd:Play()
	game:GetService("Debris"):AddItem(snd, 8)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local fov = cam.FieldOfView
	local zoomIn = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local zoomOut = TweenInfo.new(1.2, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
	local active
	local function stop()
		_nvL.bootZoomStop = nil
		if active then pcall(active.Cancel, active) end
	end
	_nvL.bootZoomStop = stop
	active = tween(cam, zoomIn, {FieldOfView = math.max(20, fov - 22)})
	task.delay(0.9, function()
		if _nvL.bootZoomStop ~= stop then return end
		if cam.Parent then active = tween(cam, zoomOut, {FieldOfView = fov}) end
		task.delay(1.2, function()
			if _nvL.bootZoomStop == stop then _nvL.bootZoomStop = nil end
		end)
	end)
end
task.spawn(function()
	local t0 = os.clock()
	while not _G._nv_bootDone and os.clock() - t0 < 20 do
		task.wait(0.05)
	end
	pcall(_nvL.bootFx)
	pcall(function() if _G._nv_ls_fade then _G._nv_ls_fade() end end)
	runIntro()
end)

;(function()
return require("./tabs/plus")({
	C = C,
	_nvL = _nvL,
	builders = builders,
	contentFrames = contentFrames,
	createInstance = createInstance,
	font = font,
	makeCard = makeCard,
	players = players,
	runService = runService,
	tween = tween,
})
end)()

_G._nv_autoexecRun = function(cmd)
    local wins = _G._nv_windows
    if wins and wins.runQuiet then
        return wins.runQuiet(function() return _G._nv_execCmd(cmd, false) end)
    end
    return _G._nv_execCmd(cmd, false)
end

_G._nvAfterBoot(1.2, function()
    if #_nvL._nv_autoexec == 0 then return end
    local spins = 0
    while not _G._nv_execCmd and spins < 400 do
        spins = spins + 1
        task.wait(0.05)
    end
    if not _G._nv_execCmd then return end
    local queue = table.clone(_nvL._nv_autoexec)
    local card = _G._nv_islandAutoexec and _G._nv_islandAutoexec(queue) or nil
    for i, cmd in queue do
        if card then card.run(i, cmd) else pcall(_G._nv_autoexecRun, cmd) end
        task.wait(0.08)
    end
    if card then card.finish() end
end)


do (function()
return require("./decks/music")({
	C = C,
	_cs = _cs,
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
})
end)() end
end

do (function()
return require("./decks/scripts")({
	C = C,
	_genv = _genv,
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
})
end)() end

do (function()
return require("./decks/settings")({
	C = C,
	_isMobile = _isMobile,
	_nvL = _nvL,
	_nv_env = _nv_env,
	_nv_safety = _nv_safety,
	createInstance = createInstance,
	hookWebhooks = hookWebhooks,
	players = players,
	saveSettings = saveSettings,
	spamGuard = spamGuard,
	startSpatialShield = startSpatialShield,
	stopSpatialShield = stopSpatialShield,
	tween = tween,
})
end)() end

do (function()
return require("./decks/plus")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	players = players,
	tween = tween,
})
end)() end

do (function()
return require("./decks/players")({
	C = C,
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
})
end)() end


do (function()
return require("./features/coverColor")({})
end)() end

pcall(function()
	require("./ui/hideRobloxUi")({
		_nvL = _nvL,
	})
end)

pcall(function()
	require("./ui/robloxUi")({
		_nvL = _nvL,
	})
end)

do (function()
return require("./ui/dynamicIsland")({
	_nvL = _nvL,
	createInstance = createInstance,
	tween = tween,
})
end)() end

do (function()
return require("./ui/promo")({
	_nvL = _nvL,
	createInstance = createInstance,
})
end)() end

do (function()
return require("./features/avatar")({
	_nvAny = _nvAny,
	_nvL = _nvL,
	createInstance = createInstance,
	saveSettings = saveSettings,
})
end)() end

do
	require("./core/boot")({
		C = C,
		_fab = _fab,
		_fabIcon = _fabIcon,
		_genv = _genv,
		_isMobile = _isMobile,
		_nvL = _nvL,
		_nv_createTabFrame = _nv_createTabFrame,
		_nv_ensureTabBuilt = _nv_ensureTabBuilt,
		contentFrames = contentFrames,
		createInstance = createInstance,
	})
end

end)(...)
