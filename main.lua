
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local TweenService    = game:GetService("TweenService")
local UIS             = game:GetService("UserInputService")
local Stats           = game:GetService("Stats")
local Lighting        = game:GetService("Lighting")
local ContentProvider = game:GetService("ContentProvider")
local lp              = Players.LocalPlayer

local UI_NAME   = "SendenCockpit_UI"
local AUTO_SKIP = false -- false = full Intro Sét Dài + Vụ Nổ + Vỡ Kính; true = morph mở thẳng từ logo

-- =========================================================
-- 1. PREFETCH & CACHE 12 TÀI NGUYÊN TỪ GITHUB (ĐÃ TÁCH PHÔNG)
-- =========================================================
local BASE_URL = "https://raw.githubusercontent.com/snedendapsao/sendenhubdeshwhef/main/images/"
local FILES = {
	car        = "0ff0fcb3-0e6c-4ade-8efa-b695551f6c46.jpg",
	car_lights = "car_lights.png",
	car_studio = "car_studio.png",
	logo       = "1aac27b2-15eb-4438-956b-18960c2c883f.jpg",
	magic_03   = "magic_03.png",
	muzzle_01  = "muzzle_01.png",
	muzzle_05  = "muzzle_05.png",
	scorch_01  = "scorch_01.png",
	spark_02   = "spark_02.png",
	spark_06   = "spark_06.png",
	spark_07   = "spark_07.png",
	star_02    = "star_02.png",
	star_08    = "star_08.png",
	twirl_03   = "twirl_03.png",
}

local Asset, WaitCoreAssets
do
	local CACHE_VER = "senden_v7"
	local env = (getgenv and getgenv()) or _G
	local mem = env.Senden_AssetMem7 or {}
	env.Senden_AssetMem7 = mem
	local resolved = {}

	local function validImg(b)
		return type(b) == "string" and #b > 64 and (b:sub(1, 4) == "\137PNG" or b:sub(1, 2) == "\255\216")
	end
	local function fetchKey(key)
		if mem[key] then return mem[key] end
		local fn = FILES[key]
		if not fn then return nil end
		local cf = CACHE_VER .. "_" .. fn
		local okc, data = pcall(function()
			if isfile and readfile and isfile(cf) then return readfile(cf) end
		end)
		if okc and validImg(data) then mem[key] = data; return data end
		local okh, body = pcall(function() return game:HttpGet(BASE_URL .. fn) end)
		if okh and validImg(body) then
			mem[key] = body
			pcall(function() if writefile then writefile(cf, body) end end)
			return body
		end
		return nil
	end
	function Asset(key)
		if resolved[key] ~= nil then return resolved[key] end
		local ok, id = pcall(function()
			local getA = getcustomasset or getsynasset
			if not getA then return nil end
			local cf = CACHE_VER .. "_" .. FILES[key]
			if not (isfile and isfile(cf)) then
				if not fetchKey(key) then return nil end
			end
			return getA(cf)
		end)
		resolved[key] = (ok and id) or ""
		return resolved[key]
	end
	local keys, qi = {}, 0
	for k in pairs(FILES) do keys[#keys + 1] = k end
	for _ = 1, 4 do
		task.spawn(function()
			while true do
				qi = qi + 1
				local k = keys[qi]
				if not k then return end
				pcall(fetchKey, k)
			end
		end)
	end
	function WaitCoreAssets(timeout)
		local t0 = os.clock()
		while os.clock() - t0 < (timeout or 4.5) do
			if mem.car and mem.logo and mem.car_lights and mem.car_studio then break end
			task.wait(0.05)
		end
	end
end

pcall(function()
	local p = (gethui and gethui()) or game:GetService("CoreGui")
	if p:FindFirstChild(UI_NAME) then p[UI_NAME]:Destroy() end
	if Lighting:FindFirstChild("Senden_Blur") then Lighting.Senden_Blur:Destroy() end
end)

-- =========================================================
-- 2. HELPERS & THEME RACING CARBON-RED
-- =========================================================
local WHITE    = Color3.new(1, 1, 1)
local BLACK    = Color3.new(0, 0, 0)
local TXT      = Color3.fromRGB(246, 246, 250)
local DIM      = Color3.fromRGB(152, 144, 150)
local RED      = Color3.fromRGB(255, 40, 56)
local RED_HOT  = Color3.fromRGB(255, 118, 128)
local CARBON   = Color3.fromRGB(13, 10, 12)
local FONT, FONTB = Enum.Font.GothamBold, Enum.Font.GothamBlack
local QUINT = Enum.EasingStyle.Quint

local conns = {}
local function new(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(p, r)
	return new("UICorner", { CornerRadius = (r >= 99) and UDim.new(1, 0) or UDim.new(0, r) }, p)
end
local function stroke(p, thick, transp, col)
	return new("UIStroke", {
		Thickness = thick, Transparency = transp, Color = col or RED, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, p)
end
local function seq2(a, b)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local function tw(obj, t, props, style)
	local tween = TweenService:Create(obj, TweenInfo.new(t, style or QUINT, Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end
local function panel(parent, x, y, w, h, r, stCol)
	local f = new("Frame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = CARBON, BackgroundTransparency = 0.24, BorderSizePixel = 0,
	}, parent)
	corner(f, r or 14)
	stroke(f, 1.2, 0.55, stCol or Color3.fromRGB(255, 72, 84))
	new("UIGradient", {
		Rotation = 120, Color = ColorSequence.new(Color3.fromRGB(34, 16, 20), Color3.fromRGB(9, 9, 11)),
	}, f)
	return f
end
local function isPress(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function v2(pos) return Vector2.new(pos.X, pos.Y) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function sm(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function eo(x) x = math.clamp(x, 0, 1); return 1 - (1 - x) ^ 3 end
local function track(startInput, onMove, onEnd)
	local isTouch = startInput.UserInputType == Enum.UserInputType.Touch
	local c1, c2, done, lastPos = nil, nil, false, v2(startInput.Position)
	local function finish()
		if done then return end
		done = true
		if c1 then c1:Disconnect() end
		if c2 then c2:Disconnect() end
		onEnd(lastPos)
	end
	c1 = UIS.InputChanged:Connect(function(i)
		local ok = isTouch and (i == startInput) or (i.UserInputType == Enum.UserInputType.MouseMovement)
		if ok then lastPos = v2(i.Position); onMove(i.Position) end
	end)
	c2 = UIS.InputEnded:Connect(function(i)
		if i == startInput or ((not isTouch) and i.UserInputType == Enum.UserInputType.MouseButton1) then finish() end
	end)
end

-- Vẽ tia sét vector jag() sắc nét rẽ nhánh toàn màn hình
local function setSeg(f, a, b, w)
	local d = b - a
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude + 1, w)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
end
local function seg(parent, a, b, w, col, tr, z)
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = col, BackgroundTransparency = tr,
		BorderSizePixel = 0, Active = false, ZIndex = z or 1,
	}, parent)
	setSeg(f, a, b, w)
	return f
end
local function jag(a, b, r, n)
	local p = { a, b }
	for _ = 1, n do
		local m = { p[1] }
		for i = 2, #p do
			local u1, v1 = p[i - 1], p[i]
			local d = v1 - u1
			if d.Magnitude > 22 then
				local kk, f = (math.random() * 2 - 1) * r, 0.3 + 0.4 * math.random()
				m[#m + 1] = Vector2.new(u1.X + d.X * f - d.Y * kk, u1.Y + d.Y * f + d.X * kk)
			end
			m[#m + 1] = v1
		end
		p = m
	end
	return p
end
local function drawBolt(parent, pts, width, depth, targetPos)
	for i = 1, #pts - 1 do
		seg(parent, pts[i], pts[i + 1], width * 3.0, RED, 0.72, 10)
		seg(parent, pts[i], pts[i + 1], width, WHITE, 0, 11)
	end
	if depth > 0 then
		for _ = 1, depth * 2 do
			local from = pts[math.random(math.max(1, math.floor(#pts * 0.1)), math.max(2, math.floor(#pts * 0.85)))]
			local ang = math.atan2(targetPos.Y - from.Y, targetPos.X - from.X) + (math.random() < 0.5 and -1 or 1) * rnd(0.35, 1.05)
			local len = rnd(90, 220 + depth * 70)
			drawBolt(parent, jag(from, from + Vector2.new(math.cos(ang), math.sin(ang)) * len, 0.28, 3), math.max(1.4, width * 0.42), depth - 1, targetPos)
		end
	end
end

-- =========================================================
-- 3. SCREENGUI, BLUR & KHUNG CHÍNH COCKPIT
-- =========================================================
WaitCoreAssets(4.0)

local gui = new("ScreenGui", {
	Name = UI_NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end

local dimmer = new("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BackgroundTransparency = 1,
	BorderSizePixel = 0, ZIndex = 0, Active = false,
}, gui)
local blurFx = new("BlurEffect", { Name = "Senden_Blur", Size = 0 }, Lighting)

local BW, BH, SIDE_W, LOGO = 860, 490, 204, 58
local function vp()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local V = vp()
local curScale = math.clamp(math.min(V.X / (BW + 40), V.Y / (BH + 40)), 0.35, 1.45)
local winX = (V.X - BW * curScale) / 2
local winY = (V.Y - BH * curScale) / 2
local lcx, lcy = LOGO / 2 + 24, V.Y - LOGO / 2 - 24

local minimized, busy, expanding = true, true, false
local introDim, dimK, introActive = nil, 0, false
local uiWind = { w = 0, v = 0, pull = 0 }

local shell = new("Frame", {
	Name = "shell", Size = UDim2.fromOffset(BW, BH), Position = UDim2.fromOffset(winX, winY),
	BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 5,
}, gui)
local uiScale = new("UIScale", { Scale = curScale }, shell)

local bg = new("Frame", {
	Name = "bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(5, 3, 4),
	BorderSizePixel = 0, Active = true,
}, shell)
local bgCorner = corner(bg, 18)
local bgStroke = stroke(bg, 1.4, 0.25, RED)

-- Nền Studio Tối: Chữ khổng lồ SENDEN (ZIndex 1) -> Thân xe Studio (ZIndex 2) -> Đèn LED chữ Y (ZIndex 3)
local art = new("CanvasGroup", {
	Name = "art", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
}, bg)
local artCorner = corner(art, 18)

local giantWord = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.55, 0.24), Size = UDim2.fromScale(1.1, 0.45),
	BackgroundTransparency = 1, Text = "SENDEN", Font = FONTB, TextSize = 158,
	TextColor3 = Color3.fromRGB(165, 16, 26), TextTransparency = 0.72, ZIndex = 1,
}, art)

local ZOOM = 1.12
local studioSrc = Asset("car_studio")
local lightsSrc = Asset("car_lights")
local carImg = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.54, 0.5), Size = UDim2.fromScale(ZOOM, ZOOM),
	BackgroundTransparency = 1, Image = (studioSrc ~= "" and studioSrc or Asset("car")), ScaleType = Enum.ScaleType.Crop,
	ImageColor3 = Color3.fromRGB(238, 238, 238), ZIndex = 2,
}, art)
local carLights = new("ImageLabel", {
	Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	Image = lightsSrc, ScaleType = Enum.ScaleType.Crop,
	ImageColor3 = WHITE, ImageTransparency = 0.15, ZIndex = 3,
}, carImg)

-- 2 Lens-Flare gắn thẳng vào 2 đèn pha chữ Y của Lamborghini
local hlRight = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.375, 0.67), Size = UDim2.fromOffset(190, 190),
	BackgroundTransparency = 1, Image = Asset("star_08"), ImageColor3 = WHITE, ImageTransparency = 0.28,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 4,
}, carImg)
local hlRightGlow = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.375, 0.67), Size = UDim2.fromOffset(250, 250),
	BackgroundTransparency = 1, Image = Asset("star_02"), ImageColor3 = RED, ImageTransparency = 0.45,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
}, carImg)
local hlLeft = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.055, 0.66), Size = UDim2.fromOffset(120, 120),
	BackgroundTransparency = 1, Image = Asset("star_08"), ImageColor3 = RED_HOT, ImageTransparency = 0.35,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 4,
}, carImg)

local artMask = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 4, 5), BorderSizePixel = 0, ZIndex = 3 }, art)
new("UIGradient", {
	Rotation = 0,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.36, 0.3),
		NumberSequenceKeypoint.new(1, 0.65),
	}),
}, artMask)

local bgVortex = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.76, 0.46), Size = UDim2.fromOffset(480, 480),
	BackgroundTransparency = 1, Image = Asset("twirl_03"), ImageColor3 = RED, ImageTransparency = 0.82,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
}, art)

local sweep = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.6, 1.6),
	BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = 24, ZIndex = 4,
}, art)
local sweepGrad = new("UIGradient", {
	Offset = Vector2.new(-1.2, 0), Color = ColorSequence.new(RED, WHITE, RED),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(0.5, 0.76), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
	}),
}, sweep)

local fxLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 5 }, art)
local embers, streaks = {}, {}
for i = 1, 18 do
	local depth = 0.35 + math.random() * 0.65
	local sz = math.floor(12 + depth * 18)
	local f = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(sz, sz),
		BackgroundTransparency = 1, Image = Asset("star_02"),
		ImageColor3 = (i % 4 == 0) and WHITE or RED, ScaleType = Enum.ScaleType.Fit,
	}, fxLayer)
	embers[i] = {
		f = f, depth = depth, x = math.random(0, BW), y = math.random(0, BH),
		vx = rnd(8, 26), vy = -rnd(8, 22), r = math.random(0, 359), vr = rnd(-35, 35),
	}
end
for i = 1, 10 do
	local depth = 0.45 + math.random() * 0.55
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(math.floor(40 + depth * 90), 2),
		BackgroundColor3 = (i % 3 == 0) and WHITE or RED, BorderSizePixel = 0,
	}, fxLayer)
	corner(f, 99)
	new("UIGradient", { Transparency = seq2(1, 0.25) }, f)
	streaks[i] = { f = f, depth = depth, x = math.random(0, BW), y = math.random(40, BH - 20), vx = 210 + depth * 320 }
end

local flat = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, shell)
local win  = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, shell)
local content = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, flat)

-- =========================================================
-- 4. SIDEBAR + HEADER + CÁC TRANG COCKPIT
-- =========================================================
local MAIN_X = SIDE_W + 24
local MAIN_W = BW - MAIN_X - 12
local tabList = {
	{ id = "dash", text = "Dashboard",      tag = "HUD" },
	{ id = "farm", text = "Auto Farm",      tag = "01" },
	{ id = "raid", text = "Boss & Raid",    tag = "02" },
	{ id = "kait", text = "Kaitun Mode",    tag = "03" },
	{ id = "cfg",  text = "Config & Theme", tag = "04" },
}
local pages, pageOrder = {}, {}
local vBar, navBtns, headerTitle, minBtn, fpsLbl, pingLbl
local vPill = { y = 8, v = 0, target = 8, active = false }

do
	local sidebar = new("Frame", {
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(SIDE_W, BH - 24),
		BackgroundColor3 = Color3.fromRGB(12, 10, 12), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 6,
	}, content)
	corner(sidebar, 14)
	stroke(sidebar, 1.2, 0.5, Color3.fromRGB(255, 65, 75))

	local brandLogo = new("ImageLabel", {
		Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 1, Image = Asset("logo"), ScaleType = Enum.ScaleType.Crop,
	}, sidebar)
	corner(brandLogo, 99)
	stroke(brandLogo, 1.5, 0.15, RED)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(64, 14), Size = UDim2.fromOffset(128, 22),
		Text = "SENDEN HUB", Font = FONTB, TextSize = 15, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left,
	}, sidebar)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(64, 34), Size = UDim2.fromOffset(128, 16),
		Text = "● COCKPIT EDITION", Font = FONT, TextSize = 10, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left,
	}, sidebar)
	new("Frame", {
		Position = UDim2.fromOffset(14, 68), Size = UDim2.fromOffset(SIDE_W - 28, 1),
		BackgroundColor3 = RED, BackgroundTransparency = 0.65, BorderSizePixel = 0,
	}, sidebar)

	local TAB_Y0, TAB_STEP = 82, 46
	local navHolder = new("Frame", {
		Position = UDim2.fromOffset(10, TAB_Y0), Size = UDim2.fromOffset(SIDE_W - 20, #tabList * TAB_STEP),
		BackgroundTransparency = 1,
	}, sidebar)
	vBar = new("Frame", {
		Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(4, 24),
		BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 9,
	}, navHolder)
	corner(vBar, 99)

	local function setIndicator(idx, snap)
		local tgt = (idx - 1) * TAB_STEP + 8
		vPill.target = tgt
		if snap then vPill.y, vPill.v = tgt, 0; vBar.Position = UDim2.fromOffset(0, tgt) else vPill.active = true end
	end

	local miniProf = panel(sidebar, 10, BH - 24 - 66, SIDE_W - 20, 56, 12, Color3.fromRGB(255, 65, 75))
	local mAv = new("ImageLabel", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. lp.UserId .. "&w=150&h=150",
	}, miniProf)
	corner(mAv, 99)
	stroke(mAv, 1.3, 0.2, RED)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 10), Size = UDim2.fromOffset(SIDE_W - 84, 18),
		Text = lp.DisplayName, Font = FONTB, TextSize = 13, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, miniProf)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 28), Size = UDim2.fromOffset(SIDE_W - 84, 16),
		Text = "@" .. lp.Name, Font = FONT, TextSize = 11, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, miniProf)

	local header = panel(content, MAIN_X, 12, MAIN_W, 44, 12)
	headerTitle = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(MAIN_W - 140, 44),
		Text = "DASHBOARD  //  SENDEN HUB", Font = FONTB, TextSize = 13, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left,
	}, header)
	minBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(30, 28),
		BackgroundColor3 = Color3.fromRGB(35, 16, 20), Text = "—", Font = FONTB, TextSize = 16, TextColor3 = TXT,
		AutoButtonColor = false, ZIndex = 8,
	}, header)
	corner(minBtn, 8)
	stroke(minBtn, 1, 0.35, RED)
	header.InputBegan:Connect(function(input)
		if not isPress(input) then return end
		local p0, x0, y0 = v2(input.Position), winX, winY
		track(input, function(pos)
			local d, v = v2(pos) - p0, vp()
			winX = math.clamp(x0 + d.X, 80 - BW * curScale, v.X - 80)
			winY = math.clamp(y0 + d.Y, 0, v.Y - 50)
			shell.Position = UDim2.fromOffset(winX, winY)
		end, function() end)
	end)

	for idx, tInfo in ipairs(tabList) do
		pageOrder[tInfo.id] = idx
		pages[tInfo.id] = new("CanvasGroup", {
			Name = tInfo.id, BackgroundTransparency = 1,
			Position = UDim2.fromOffset(MAIN_X, 66), Size = UDim2.fromOffset(MAIN_W, BH - 78),
			Visible = (idx == 1), GroupTransparency = 0,
		}, content)
	end

	local dash = pages.dash
	local showcase = new("Frame", { Size = UDim2.fromOffset(MAIN_W, 186), BackgroundTransparency = 1, BorderSizePixel = 0 }, dash)
	corner(showcase, 16)
	stroke(showcase, 1.2, 0.55, Color3.fromRGB(255, 70, 82))
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(320, 28),
		Text = "SENDEN SUPERCAR UI", Font = FONTB, TextSize = 20, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
	}, showcase)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 44), Size = UDim2.fromOffset(320, 18),
		Text = "Live Parallax · Transparent VFX · Cockpit HUD", Font = FONT, TextSize = 12, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left,
	}, showcase)

	local teleBar = panel(showcase, 18, 136, 224, 34, 10, RED)
	fpsLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(96, 34),
		Text = "FPS: 60", Font = FONTB, TextSize = 12, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left,
	}, teleBar)
	pingLbl = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(112, 0), Size = UDim2.fromOffset(100, 34),
		Text = "PING: 0ms", Font = FONTB, TextSize = 12, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Right,
	}, teleBar)

	local gauges = {
		{ title = "PRESTIGE",    val = "0 / 5",   pct = 0.0,  col = RED },
		{ title = "LEVEL",       val = "0",       pct = 0.25, col = WHITE },
		{ title = "RANK",        val = "-",       pct = 0.0,  col = RED_HOT },
		{ title = "GOLD / GEMS", val = "0  ·  0", pct = 0.5,  col = RED },
	}
	local gw = math.floor((MAIN_W - 12) / 2)
	for i, g in ipairs(gauges) do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local card = panel(dash, col * (gw + 12), 198 + row * 106, gw, 94, 14, g.col)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(gw - 32, 16),
			Text = g.title, Font = FONT, TextSize = 11, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 32), Size = UDim2.fromOffset(gw - 32, 34),
			Text = g.val, Font = FONTB, TextSize = 24, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		local trackBg = new("Frame", {
			Position = UDim2.fromOffset(16, 74), Size = UDim2.fromOffset(gw - 32, 5),
			BackgroundColor3 = Color3.fromRGB(40, 28, 32), BorderSizePixel = 0,
		}, card)
		corner(trackBg, 99)
		local fill = new("Frame", {
			Size = UDim2.fromScale(math.clamp(g.pct, 0.04, 1), 1), BackgroundColor3 = g.col, BorderSizePixel = 0,
		}, trackBg)
		corner(fill, 99)
	end

	for i = 2, #tabList do
		local tInfo = tabList[i]
		local box = panel(pages[tInfo.id], 0, 0, MAIN_W, BH - 78, 16, RED)
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Text = string.upper(tInfo.text) .. "  —  CHỜ GẮN CHỨC NĂNG", Font = FONTB, TextSize = 18, TextColor3 = DIM,
		}, box)
	end

	navBtns = {}
	local curTab = "dash"
	local TI = TweenInfo.new(0.42, QUINT, Enum.EasingDirection.Out)
	local function switchTab(id)
		if id == curTab then return end
		local oldIdx, newIdx = pageOrder[curTab], pageOrder[id]
		local dir = newIdx > oldIdx and 1 or -1
		local oldP, newP, oldId = pages[curTab], pages[id], curTab
		uiWind.v = uiWind.v + dir * 7
		TweenService:Create(oldP, TI, { Position = UDim2.fromOffset(MAIN_X, 66 - dir * 32), GroupTransparency = 1 }):Play()
		task.delay(0.42, function() if curTab ~= oldId then oldP.Visible = false end end)
		newP.Position = UDim2.fromOffset(MAIN_X, 66 + dir * 32)
		newP.GroupTransparency = 1
		newP.Visible = true
		TweenService:Create(newP, TI, { Position = UDim2.fromOffset(MAIN_X, 66), GroupTransparency = 0 }):Play()
		curTab = id
		setIndicator(newIdx)
		headerTitle.Text = string.upper(tabList[newIdx].text) .. "  //  SENDEN HUB"
		for i, b in ipairs(navBtns) do
			local on = (i == newIdx)
			tw(b.bg, 0.25, { BackgroundTransparency = on and 0.35 or 1 })
			tw(b.lbl, 0.25, { TextColor3 = on and WHITE or DIM })
			tw(b.tag, 0.25, { TextColor3 = on and RED or Color3.fromRGB(95, 88, 92) })
		end
	end
	for i, tInfo in ipairs(tabList) do
		local row = new("TextButton", {
			Position = UDim2.fromOffset(10, (i - 1) * TAB_STEP), Size = UDim2.fromOffset(SIDE_W - 30, 40),
			BackgroundColor3 = Color3.fromRGB(48, 16, 22), BackgroundTransparency = (i == 1) and 0.35 or 1,
			Text = "", AutoButtonColor = false, ZIndex = 7,
		}, navHolder)
		corner(row, 10)
		local lbl = new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(115, 40),
			Text = tInfo.text, Font = FONTB, TextSize = 13, TextColor3 = (i == 1) and WHITE or DIM,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8,
		}, row)
		local tag = new("TextLabel", {
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(32, 20),
			Text = tInfo.tag, Font = FONT, TextSize = 10, TextColor3 = (i == 1) and RED or Color3.fromRGB(95, 88, 92),
			TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 8,
		}, row)
		navBtns[i] = { bg = row, lbl = lbl, tag = tag }
		row.Activated:Connect(function() switchTab(tInfo.id) end)
	end
	setIndicator(1, true)
end

-- =========================================================
-- 5. NÚT LOGO NHỎ GỌN (ĐỨNG YÊN KHÔNG XOAY) & MORPH
-- =========================================================
local logo = new("Frame", {
	Name = "logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(lcx, lcy), Size = UDim2.fromOffset(LOGO, LOGO),
	BackgroundColor3 = Color3.fromRGB(14, 6, 8), BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false, Active = true, ZIndex = 40,
}, gui)
corner(logo, 99)
local logoScale = new("UIScale", { Scale = 1 }, logo)
stroke(logo, 1.6, 0.15, RED)
local logoGlow = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(LOGO * 1.45, LOGO * 1.45),
	BackgroundTransparency = 1, Image = Asset("star_02"), ImageColor3 = RED, ImageTransparency = 0.45, ScaleType = Enum.ScaleType.Fit, ZIndex = 38,
}, logo)
local logoImg = new("ImageLabel", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Asset("logo"), ScaleType = Enum.ScaleType.Crop, ZIndex = 41,
}, logo)
corner(logoImg, 99)

local function triggerSweep()
	sweepGrad.Offset = Vector2.new(-1.2, 0)
	tw(sweepGrad, 0.75, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
	tw(hlRight, 0.2, { Size = UDim2.fromOffset(250, 250), ImageTransparency = 0 })
	task.delay(0.22, function() tw(hlRight, 0.5, { Size = UDim2.fromOffset(190, 190), ImageTransparency = 0.22 }) end)
end

local function spawnRimSparks()
	task.spawn(function()
		pcall(function()
			local fxg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 31, Active = false }, gui)
			local sx, sy, sw, sh = winX, winY, BW * curScale, BH * curScale
			local sp = {}
			-- Đặt spark_07 (tia sét ngang) ở mép trên/dưới và spark_06 (tia sét dọc) ở mép trái/phải
			for i = 1, 4 do
				local onTB = i <= 2
				sp[i] = new("ImageLabel", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(sx + (onTB and rnd(0.25, 0.75) * sw or (i == 3 and 0 or sw)), sy + (onTB and (i == 1 and 0 or sh) or rnd(0.25, 0.75) * sh)),
					Size = UDim2.fromOffset(onTB and 240 or 90, onTB and 90 or 240),
					BackgroundTransparency = 1, Image = Asset(onTB and "spark_07" or "spark_06"),
					ImageColor3 = (i % 2 == 0) and WHITE or RED, ImageTransparency = 0.15, ScaleType = Enum.ScaleType.Stretch,
				}, fxg)
			end
			local emb = {}
			for i = 1, 24 do
				emb[i] = {
					f = new("ImageLabel", {
						AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1,
						Image = Asset("star_02"), ImageColor3 = (i % 3 == 0) and WHITE or RED, ScaleType = Enum.ScaleType.Fit,
					}, fxg),
					x = sx + rnd(0, sw), y = sy + rnd(0, sh), vx = rnd(-55, 55), vy = rnd(-85, 30),
				}
			end
			local t0, last = os.clock(), os.clock()
			while gui.Parent do
				local n = os.clock()
				local s = n - t0
				local dt = math.min(0.05, n - last)
				last = n
				if s > 1.1 then break end
				for _, img in ipairs(sp) do
					img.ImageTransparency = 0.15 + 0.85 * sm(s / 0.85)
					if math.random() < 0.25 then img.ImageColor3 = (math.random() < 0.5) and WHITE or RED end
				end
				for _, p in ipairs(emb) do
					p.vy = p.vy + 210 * dt
					p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
					p.f.Position = UDim2.fromOffset(p.x, p.y)
					p.f.ImageTransparency = sm(s / 1.1)
				end
				RunService.RenderStepped:Wait()
			end
			fxg:Destroy()
		end)
	end)
end

local function collapse()
	if minimized or busy then return end
	busy, minimized = true, true
	content.Parent = win
	win.GroupTransparency = 0
	win.Visible = true
	tw(shell, 0.42, { Size = UDim2.fromOffset(BW, BW), Position = UDim2.fromOffset(lcx - LOGO / 2, lcy - LOGO / 2) })
	tw(uiScale, 0.42, { Scale = LOGO / BW })
	tw(bgCorner, 0.42, { CornerRadius = UDim.new(0, 200) })
	tw(artCorner, 0.42, { CornerRadius = UDim.new(0, 200) })
	tw(win, 0.16, { GroupTransparency = 1 })
	task.delay(0.2, function()
		logo.Position = UDim2.fromOffset(lcx, lcy)
		logoScale.Scale = 0.82
		logo.Visible = true
		tw(logoImg, 0.18, { ImageTransparency = 0 })
		tw(logoGlow, 0.18, { ImageTransparency = 0.45 })
		tw(logoScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	task.delay(0.46, function() shell.Visible = false; busy = false end)
end

local function expand()
	if (not minimized) or busy then return end
	busy, expanding = true, true
	shell.Size = UDim2.fromOffset(BW, BW)
	uiScale.Scale = LOGO / BW
	shell.Position = UDim2.fromOffset(lcx - LOGO / 2, lcy - LOGO / 2)
	bgCorner.CornerRadius = UDim.new(0, 200)
	artCorner.CornerRadius = UDim.new(0, 200)
	win.GroupTransparency = 1
	win.Visible = true
	content.Parent = win
	shell.Visible = true
	tw(logoImg, 0.12, { ImageTransparency = 1 })
	tw(logoGlow, 0.12, { ImageTransparency = 1 })
	task.delay(0.14, function() logo.Visible = false end)
	tw(shell, 0.48, { Size = UDim2.fromOffset(BW, BH), Position = UDim2.fromOffset(winX, winY) })
	tw(uiScale, 0.48, { Scale = curScale })
	tw(bgCorner, 0.48, { CornerRadius = UDim.new(0, 18) })
	tw(artCorner, 0.48, { CornerRadius = UDim.new(0, 18) })
	task.delay(0.18, function() tw(win, 0.28, { GroupTransparency = 0 }) end)
	task.delay(0.32, triggerSweep)
	task.delay(0.5, function()
		content.Parent = flat
		win.Visible = false
		win.GroupTransparency = 0
		minimized, busy, expanding = false, false, false
	end)
end

minBtn.Activated:Connect(collapse)
logo.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local p0, x0, y0, moved = v2(input.Position), lcx, lcy, false
	tw(logoScale, 0.12, { Scale = 0.9 })
	track(input, function(pos)
		local d = v2(pos) - p0
		if not moved and d.Magnitude > 6 then moved = true end
		if moved then
			local v = vp()
			lcx = math.clamp(x0 + d.X, LOGO / 2, v.X - LOGO / 2)
			lcy = math.clamp(y0 + d.Y, LOGO / 2, v.Y - LOGO / 2)
			logo.Position = UDim2.fromOffset(lcx, lcy)
		end
	end, function()
		tw(logoScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		if not moved then expand() end
	end)
end)

conns[#conns + 1] = UIS.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == Enum.KeyCode.RightShift and not busy then
		if minimized then expand() else collapse() end
	end
end)

-- =========================================================
-- 6. INTRO SIÊU XE TỪ BÓNG TỐI (BẬT ĐÈN PHA -> LỘ XE -> CHỮ SENDEN -> HIỆN UI)
-- =========================================================
local function runIntro()
	local V0 = vp()
	local k = math.min(V0.X / 960, V0.Y / 540)
	introActive = true

	local L = new("Frame", { Name = "intro", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 30, Active = false }, gui)
	local stage = new("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(V0.X / 2, V0.Y / 2),
		Size = UDim2.fromOffset(960, 540), ZIndex = 3,
	}, L)
	new("UIScale", { Scale = k }, stage)

	local skipped = false
	local skipBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(118, 36),
		BackgroundColor3 = Color3.fromRGB(16, 10, 12), BackgroundTransparency = 0.25, AutoButtonColor = false,
		Text = "Bỏ qua  »", Font = FONTB, TextSize = 13, TextColor3 = WHITE, ZIndex = 70,
	}, gui)
	corner(skipBtn, 10)
	stroke(skipBtn, 1.3, 0.3, RED)
	skipBtn.Activated:Connect(function() skipped = true end)

	-- PHA 0: LOADING TỐI GIẢN (LOGO NHỎ ĐỨNG YÊN + THANH TIẾN TRÌNH MẢNH)
	local ldGlow = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(275, 270), Size = UDim2.fromOffset(175, 175),
		BackgroundTransparency = 1, Image = Asset("star_02"), ImageColor3 = RED, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
	}, stage)
	local ldLogo = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(275, 270), Size = UDim2.fromOffset(112, 112),
		BackgroundTransparency = 1, Image = Asset("logo"), ImageTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 4,
	}, stage)
	corner(ldLogo, 99)
	local ldStroke = stroke(ldLogo, 1.6, 1, RED)

	local ldTitle = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(415, 195), Size = UDim2.fromOffset(420, 56),
		Text = 'SENDEN <font color="rgb(255,42,58)">HUB</font>', RichText = true, Font = FONTB, TextSize = 46,
		TextColor3 = WHITE, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldTrack = new("Frame", {
		Position = UDim2.fromOffset(415, 268), Size = UDim2.fromOffset(330, 5),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3,
	}, stage)
	corner(ldTrack, 99)
	local ldFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4 }, ldTrack)
	corner(ldFill, 99)
	local ldPct = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(415, 282), Size = UDim2.fromOffset(330, 18),
		Text = "INITIALIZING  ·  0%", Font = FONT, TextSize = 11, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)

	pcall(function() ContentProvider:PreloadAsync({ ldLogo, carImg, carLights }) end)

	-- Chuẩn bị sẵn shell ở trạng thái đen tuyền (đèn tắt, xe ẩn, UI ẩn) để chuyển cảnh LIỀN MẠCH
	shell.Size = UDim2.fromOffset(BW, BH)
	shell.Position = UDim2.fromOffset(winX, winY)
	uiScale.Scale = curScale * 0.92
	bgCorner.CornerRadius = UDim.new(0, 18)
	artCorner.CornerRadius = UDim.new(0, 18)
	bg.BackgroundTransparency = 1
	bgStroke.Transparency = 1
	carImg.ImageTransparency = 1
	carLights.ImageTransparency = 1
	hlRight.ImageTransparency = 1
	hlRightGlow.ImageTransparency = 1
	hlLeft.ImageTransparency = 1
	giantWord.TextTransparency = 1
	bgVortex.ImageTransparency = 1
	artMask.Visible = false
	fxLayer.Visible = false
	content.Parent = win
	win.GroupTransparency = 1
	win.Visible = true
	shell.Visible = false

	local T_LOAD   = 1.65 -- Pha 0: Loading nhanh gọn
	local T_LIGHTS = 2.95 -- Pha 1: Màn đen + bật đèn pha LED chữ Y
	local T_BODY   = 4.35 -- Pha 2: Siêu xe lộ diện + pan + chữ SENDEN khổng lồ
	local T_END    = 5.15 -- Pha 3: Toàn bộ UI hiện mượt ngay trên xe

	local t0 = os.clock()
	local swept = false

	while gui.Parent do
		if skipped then break end
		local t = os.clock() - t0
		introDim = sm(t / 0.45)

		-- PHA 0: LOADING
		if t < T_LOAD then
			local pu = math.clamp(t / (T_LOAD - 0.3), 0, 1)
			local pg = 100 * sm(pu)
			local al = sm(t / 0.35) * (1 - sm((t - (T_LOAD - 0.35)) / 0.35))
			ldLogo.ImageTransparency = 1 - al
			ldStroke.Transparency = 1 - 0.85 * al
			ldGlow.ImageTransparency = 1 - 0.55 * al
			ldTitle.TextTransparency = 1 - al
			ldTrack.BackgroundTransparency = 1 - 0.2 * al
			ldFill.BackgroundTransparency = 1 - al
			ldFill.Size = UDim2.fromScale(pg / 100, 1)
			ldPct.TextTransparency = 1 - 0.85 * al
			ldPct.Text = string.format("IGNITION  ·  %d%%", math.floor(pg))
		else
			stage.Visible = false
		end

		-- PHA 1 -> 3: KHUNG ĐEN TUYỀN -> BẬT ĐÈN LED -> LỘ THÂN XE -> HIỆN UI
		if t >= T_LOAD - 0.15 then
			shell.Visible = true
			local kShell = sm((t - (T_LOAD - 0.15)) / 0.4)
			bg.BackgroundTransparency = 1 - kShell
			uiScale.Scale = curScale * (0.94 + 0.06 * eo(math.clamp((t - (T_LOAD - 0.15)) / 1.4, 0, 1)))

			-- PHA 1: Bật Đèn Pha LED chữ Y trắng trong bóng đêm (hệt Ảnh 2)
			local lt = t - T_LOAD
			local lAlpha = 0
			if lt > 0 then
				if lt < 0.25 then
					lAlpha = sm(lt / 0.25)
				elseif lt < 0.42 then
					lAlpha = 1 - 0.55 * math.sin(((lt - 0.25) / 0.17) * math.pi)
				else
					lAlpha = 1
				end
			end
			carLights.ImageTransparency = 1 - lAlpha
			hlRight.ImageTransparency = 1 - 0.72 * lAlpha
			hlRightGlow.ImageTransparency = 1 - 0.52 * lAlpha
			hlLeft.ImageTransparency = 1 - 0.65 * lAlpha

			-- PHA 2: Thân xe đỏ-đen lộ dần + lia nhẹ camera + chữ khổng lồ SENDEN (hệt Ảnh 3 & 4)
			local bt = t - T_LIGHTS
			local bProg = sm(bt / (T_BODY - T_LIGHTS))
			local zNow = 1.20 - 0.08 * bProg
			local xNow = 0.48 + 0.06 * bProg
			carImg.Size = UDim2.fromScale(zNow, zNow)
			carImg.Position = UDim2.fromScale(xNow, 0.5)
			carImg.ImageTransparency = 1 - bProg

			giantWord.TextTransparency = 1 - 0.28 * sm((bt - 0.2) / 0.9)
			giantWord.Position = UDim2.fromScale(0.55, 0.27 - 0.03 * bProg)
			bgVortex.ImageTransparency = 1 - 0.18 * bProg
			bgStroke.Transparency = 1 - 0.75 * bProg

			if bt > 0.25 and not swept then
				swept = true
				triggerSweep()
			end

			-- PHA 3: UI Cockpit hiện mượt ngay lên trên chiếc xe đang đứng đó (hệt Ảnh 5)
			local ut = t - T_BODY
			if ut >= 0 then
				artMask.Visible = true
				fxLayer.Visible = true
				local uProg = eo(ut / (T_END - T_BODY))
				win.GroupTransparency = 1 - uProg
				content.Position = UDim2.fromOffset(0, math.floor(14 * (1 - uProg)))
			end
		end

		if t >= T_END then break end
		RunService.RenderStepped:Wait()
	end

	pcall(function() skipBtn:Destroy() end)
	pcall(function() L:Destroy() end)
	introDim = nil
	introActive = false
	artMask.Visible = true
	fxLayer.Visible = true
	bg.BackgroundTransparency = 0
	bgStroke.Transparency = 0.25
	carImg.ImageTransparency = 0
	carImg.Size = UDim2.fromScale(ZOOM, ZOOM)
	carImg.Position = UDim2.fromScale(0.54, 0.5)
	carLights.ImageTransparency = 0.15
	giantWord.TextTransparency = 0.72
	bgVortex.ImageTransparency = 0.82
	uiScale.Scale = curScale
	content.Position = UDim2.new()

	if skipped then
		content.Parent = flat
		win.Visible = false
		shell.Visible = false
		minimized, busy, expanding = true, false, false
		logo.Position = UDim2.fromOffset(lcx, lcy)
		logoScale.Scale = 1
		logoImg.ImageTransparency = 0
		logoGlow.ImageTransparency = 0.45
		logo.Visible = true
		expand()
	else
		content.Parent = flat
		win.Visible = false
		win.GroupTransparency = 0
		shell.Visible = true
		minimized, busy, expanding = false, false, false
		dimK = 1
	end
end

-- =========================================================
-- 7. VÒNG LẶP RENDERSTEPPED: BLUR, SPRING, PARALLAX & VORTEX
-- =========================================================
local t, fpsAcc, fpsCnt, nextSweep = 0, 0, 0, 5
conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
	local sDt = math.min(dt, 0.03)
	t = t + math.min(dt, 0.05)

	local want = introDim
	if want == nil then want = (gui.Enabled and (expanding or not minimized)) and 1 or 0 end
	dimK = dimK + (want - dimK) * math.min(1, dt * 7)
	dimmer.BackgroundTransparency = 1 - (0.5 * dimK)
	blurFx.Size = 14 * dimK

	if vPill.active then
		local k = 260
		vPill.v = vPill.v + (k * (vPill.target - vPill.y) - 2 * math.sqrt(k) * 0.7 * vPill.v) * sDt
		vPill.y = vPill.y + vPill.v * sDt
		local stretch = math.min(14, math.abs(vPill.v) * 0.018)
		vBar.Position = UDim2.fromOffset(0, vPill.y - stretch * 0.5)
		vBar.Size = UDim2.fromOffset(4, 24 + stretch)
		if math.abs(vPill.target - vPill.y) < 0.2 and math.abs(vPill.v) < 3 then
			vPill.y, vPill.v, vPill.active = vPill.target, 0, false
			vBar.Position = UDim2.fromOffset(0, vPill.target)
			vBar.Size = UDim2.fromOffset(4, 24)
		end
	end

	if shell.Visible and not introActive then
		local m, v = UIS:GetMouseLocation(), vp()
		local nx, ny = ((m.X / v.X) - 0.5) * 2, ((m.Y / v.Y) - 0.5) * 2
		local br = math.sin(t * 1.45)
		carImg.Size = UDim2.fromScale(ZOOM + br * 0.01, ZOOM + br * 0.01)
		carImg.Position = UDim2.new(0.54, -nx * 12, 0.5, -ny * 8 + math.cos(t * 1.45) * 2.5)

		hlRight.Rotation = (t * 12) % 360
		hlRightGlow.ImageTransparency = 0.42 - 0.14 * br
		hlLeft.ImageTransparency = 0.32 - 0.1 * br
		bgVortex.Rotation = (t * 26) % 360

		uiWind.v = uiWind.v + (36 * (uiWind.pull - uiWind.w) - 12 * uiWind.v) * sDt
		uiWind.w = uiWind.w + uiWind.v * sDt
		for _, o in ipairs(embers) do
			o.x = (o.x + (o.vx + uiWind.w * 480 * o.depth) * sDt + 30) % (BW + 60) - 30
			o.y = (o.y + o.vy * o.depth * sDt + 30) % (BH + 60) - 30
			o.r = o.r + o.vr * sDt
			o.f.Position = UDim2.fromOffset(o.x, o.y)
			o.f.Rotation = o.r
			o.f.ImageTransparency = math.clamp(0.7 - 0.45 * o.depth, 0.1, 0.85)
		end
		for _, s in ipairs(streaks) do
			s.x = s.x + (s.vx + uiWind.w * 350) * sDt
			if s.x > BW + 140 then s.x = -140; s.y = math.random(40, BH - 20) end
			s.f.Position = UDim2.fromOffset(s.x, s.y)
			s.f.BackgroundTransparency = math.clamp(0.86 - 0.45 * s.depth, 0.25, 0.9)
		end

		if t > nextSweep then nextSweep = t + math.random(5, 8); triggerSweep() end
		fpsAcc = fpsAcc + dt; fpsCnt = fpsCnt + 1
		if fpsAcc >= 0.5 and fpsLbl then
			local fps = math.floor(fpsCnt / fpsAcc + 0.5)
			local ping = 0
			pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
			fpsLbl.Text = "FPS: " .. fps
			pingLbl.Text = "PING: " .. ping .. "ms"
			fpsAcc, fpsCnt = 0, 0
		end
	end

	if logo.Visible then
		logoGlow.ImageTransparency = 0.45 + 0.12 * math.sin(t * 2.6)
	end
end)

if AUTO_SKIP then
	busy = false
	logo.Visible = true
	task.delay(0.15, expand)
else
	task.spawn(runIntro)
end
