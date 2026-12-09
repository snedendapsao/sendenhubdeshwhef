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
	car              = "0ff0fcb3-0e6c-4ade-8efa-b695551f6c46.jpg",
	car_front        = "car_front.png",
	car_front_lights = "car_front_lights.png",
	logo             = "1aac27b2-15eb-4438-956b-18960c2c883f.jpg",
	magic_03         = "magic_03.png",
	muzzle_01        = "muzzle_01.png",
	muzzle_05        = "muzzle_05.png",
	scorch_01        = "scorch_01.png",
	spark_02         = "spark_02.png", -- Mây điện plasma
	spark_06         = "spark_06.png", -- Tia sét DỌC thẳng
	spark_07         = "spark_07.png", -- Tia sét NGANG
	star_02          = "star_02.png",  -- Quầng sáng 4 cánh mềm + halo
	star_08          = "star_08.png",  -- Lens flare 8 cánh sắc
	twirl_03         = "twirl_03.png", -- Vòng xoáy năng lượng
}

local Asset, WaitCoreAssets
do
	local CACHE_VER = "senden_v9"
	local env = (getgenv and getgenv()) or _G
	local mem = env.Senden_AssetMem9 or {}
	env.Senden_AssetMem9 = mem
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
		if resolved[key] and resolved[key] ~= "" then return resolved[key] end
		local ok, id = pcall(function()
			local getA = getcustomasset or getsynasset
			if not getA then return nil end
			local cf = CACHE_VER .. "_" .. FILES[key]
			if not (isfile and isfile(cf)) then
				if not fetchKey(key) then return nil end
			end
			return getA(cf)
		end)
		local out = (ok and id) or ""
		if out ~= "" then resolved[key] = out end
		return out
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
			if mem.car and mem.logo and mem.spark_06 and mem.scorch_01 and mem.muzzle_01 and mem.twirl_03 then break end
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
	Name = "bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 8, 10),
	BorderSizePixel = 0, Active = true,
}, shell)
local bgCorner = corner(bg, 18)
local bgStroke = stroke(bg, 1.6, 0.2, RED)

-- Nền Siêu Xe đỏ-đen (bản gốc menu cũ) + Đèn Pha + Vortex + Laser Sweep
local art = new("Frame", {
	Name = "art", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, BorderSizePixel = 0, ZIndex = 1,
}, bg)
local artCorner = corner(art, 18)

local ZOOM = 1
local carImg = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(ZOOM, ZOOM),
	BackgroundTransparency = 1, Image = Asset("car"), ScaleType = Enum.ScaleType.Crop,
	ImageColor3 = Color3.fromRGB(235, 235, 235), ZIndex = 1,
}, art)
corner(carImg, 18)

-- 2 Lens-Flare gắn thẳng vào 2 đèn pha chữ Y của Lamborghini
local hlRight = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.375, 0.67), Size = UDim2.fromOffset(190, 190),
	BackgroundTransparency = 1, Image = Asset("star_08"), ImageColor3 = WHITE, ImageTransparency = 0.22,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
}, carImg)
local hlRightGlow = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.375, 0.67), Size = UDim2.fromOffset(250, 250),
	BackgroundTransparency = 1, Image = Asset("star_02"), ImageColor3 = RED, ImageTransparency = 0.42,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
}, carImg)
local hlLeft = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.055, 0.66), Size = UDim2.fromOffset(120, 120),
	BackgroundTransparency = 1, Image = Asset("star_08"), ImageColor3 = RED_HOT, ImageTransparency = 0.32,
	ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
}, carImg)
local artMask = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 5, 7), BorderSizePixel = 0, ZIndex = 2 }, art)
corner(artMask, 18)
new("UIGradient", {
	Rotation = 0,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.36, 0.26),
		NumberSequenceKeypoint.new(1, 0.56),
	}),
}, artMask)

local bgVortex = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.76, 0.46), Size = UDim2.fromOffset(480, 480),
	BackgroundTransparency = 1, Image = Asset("twirl_03"), ImageColor3 = RED, ImageTransparency = 0.8,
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
for i = 1, 6 do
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
for i = 1, 4 do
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
local pages, pageOrder, dashCards, scrollPages = {}, {}, {}, {}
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
		pages[tInfo.id] = new("Frame", {
			Name = tInfo.id, BackgroundTransparency = 1, ClipsDescendants = true,
			Position = UDim2.fromOffset(MAIN_X, 66), Size = UDim2.fromOffset(MAIN_W, BH - 78),
			Visible = (idx == 1),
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
		{ key = "PRESTIGE",    title = "PRESTIGE",    val = "0 / 5",   pct = 0.0,  col = RED },
		{ key = "LEVEL",       title = "LEVEL",       val = "0",       pct = 0.25, col = WHITE },
		{ key = "RANK",        title = "RANK",        val = "-",       pct = 0.0,  col = RED_HOT },
		{ key = "GOLD / GEMS", title = "GOLD / GEMS", val = "0  ·  0", pct = 0.5,  col = RED },
	}
	local gw = math.floor((MAIN_W - 12) / 2)
	for i, g in ipairs(gauges) do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local card = panel(dash, col * (gw + 12), 198 + row * 106, gw, 94, 14, g.col)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(gw - 32, 16),
			Text = g.title, Font = FONT, TextSize = 11, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		local valLbl = new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 32), Size = UDim2.fromOffset(gw - 32, 34),
			Text = g.val, Font = FONTB, TextSize = 22, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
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
		dashCards[g.key] = { val = valLbl, fill = fill }
	end

	for i = 2, #tabList do
		local tInfo = tabList[i]
		local sf = new("ScrollingFrame", {
			Name = "scroll_" .. tInfo.id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = RED,
			CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.None,
		}, pages[tInfo.id])
		local lay = new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
		new("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, sf)
		lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			sf.CanvasSize = UDim2.fromOffset(0, math.ceil(lay.AbsoluteContentSize.Y / math.max(0.25, uiScale.Scale)) + 16)
		end)
		scrollPages[tInfo.id] = sf
	end

	navBtns = {}
	local curTab = "dash"
	local TI = TweenInfo.new(0.22, QUINT, Enum.EasingDirection.Out)
	local function switchTab(id)
		if id == curTab then return end
		local oldIdx, newIdx = pageOrder[curTab], pageOrder[id]
		local dir = newIdx > oldIdx and 1 or -1
		local oldP, newP = pages[curTab], pages[id]
		uiWind.v = uiWind.v + dir * 7
		oldP.Visible = false
		newP.Position = UDim2.fromOffset(MAIN_X, 66 + dir * 24)
		newP.Visible = true
		TweenService:Create(newP, TI, { Position = UDim2.fromOffset(MAIN_X, 66) }):Play()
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
-- 5. NÚT LOGO NHỎ (ĐỨNG YÊN BÊN TRONG, VIỀN TWIRL_03 + MAGIC_03 XOAY NGOÀI)
-- =========================================================
local logo = new("Frame", {
	Name = "logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(lcx, lcy), Size = UDim2.fromOffset(LOGO, LOGO),
	BackgroundColor3 = Color3.fromRGB(14, 6, 8), BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false, Active = true, ZIndex = 40,
}, gui)
corner(logo, 99)
local logoScale = new("UIScale", { Scale = 1 }, logo)
stroke(logo, 1.8, 0.15, RED)
local logoTwirl = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(LOGO * 1.65, LOGO * 1.65),
	BackgroundTransparency = 1, Image = Asset("twirl_03"), ImageColor3 = RED, ImageTransparency = 0.22, ScaleType = Enum.ScaleType.Fit, ZIndex = 38,
}, logo)
local logoMagic = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(LOGO * 1.38, LOGO * 1.38),
	BackgroundTransparency = 1, Image = Asset("magic_03"), ImageColor3 = WHITE, ImageTransparency = 0.45, ScaleType = Enum.ScaleType.Fit, ZIndex = 39,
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
				local stepDt = RunService.RenderStepped:Wait()
		        t = t + math.min(stepDt, 0.04)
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
		tw(logoTwirl, 0.18, { ImageTransparency = 0.22 })
		tw(logoMagic, 0.18, { ImageTransparency = 0.45 })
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
	tw(logoTwirl, 0.12, { ImageTransparency = 1 })
	tw(logoMagic, 0.12, { ImageTransparency = 1 })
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
local minimizeKey = Enum.KeyCode.RightShift
conns[#conns + 1] = UIS.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == minimizeKey and not busy then
		if minimized then expand() else collapse() end
	end
end)
-- =========================================================
-- 6. INTRO: LOADING (LOGO ĐỨNG YÊN + VIỀN XOAY) -> ĐÈN PHA & REVUELTO -> SÉT FULL MÀN HÌNH -> VỤ NỔ VỠ KÍNH -> VỀ MENU CŨ
-- =========================================================
local function runIntro()
	local V0 = vp()
	local k = math.min(V0.X / 960, V0.Y / 540)
	local M = math.max(V0.X, V0.Y)
	local X0, Y0 = V0.X / 2, V0.Y * 0.5
	introActive = true

	local L = new("Frame", { Name = "intro", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 30, Active = false }, gui)
	local stage = new("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(V0.X / 2, V0.Y / 2),
		Size = UDim2.fromOffset(960, 540), ZIndex = 3,
	}, L)
	new("UIScale", { Scale = k }, stage)

	local skipped = false
	local skipBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(124, 38),
		BackgroundColor3 = Color3.fromRGB(16, 10, 12), BackgroundTransparency = 0.25, AutoButtonColor = false,
		Text = "Bỏ qua  »", Font = FONTB, TextSize = 14, TextColor3 = WHITE, ZIndex = 70,
	}, gui)
	corner(skipBtn, 10)
	stroke(skipBtn, 1.4, 0.25, RED)
	skipBtn.Activated:Connect(function() skipped = true end)

	-- PHA 1: LOADING (LOGO ĐỨNG YÊN BÊN TRONG + VIỀN TWIRL_03 & MAGIC_03 XOAY NGOÀI)
	local ldTwirl = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(250, 270), Size = UDim2.fromOffset(220, 220),
		BackgroundTransparency = 1, Image = Asset("twirl_03"), ImageColor3 = RED, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 1,
	}, stage)
	local ldMagic = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(250, 270), Size = UDim2.fromOffset(182, 182),
		BackgroundTransparency = 1, Image = Asset("magic_03"), ImageColor3 = WHITE, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
	}, stage)
	local ldLogo = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(250, 270), Size = UDim2.fromOffset(124, 124),
		BackgroundTransparency = 1, Image = Asset("logo"), ImageTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 4,
	}, stage)
	corner(ldLogo, 99)
	local ldStroke = stroke(ldLogo, 2.0, 1, RED)

	local ldTitle = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(415, 175), Size = UDim2.fromOffset(460, 68),
		Text = 'SENDEN <font color="rgb(255,42,58)">HUB</font>', RichText = true, Font = FONTB, TextSize = 54,
		TextColor3 = WHITE, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldSub = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(415, 246), Size = UDim2.fromOffset(440, 22),
		Text = "L O A D I N G", Font = FONT, TextSize = 14, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldTrack = new("Frame", {
		Position = UDim2.fromOffset(415, 290), Size = UDim2.fromOffset(380, 7),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3,
	}, stage)
	corner(ldTrack, 99)
	local ldFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4 }, ldTrack)
	corner(ldFill, 99)
	local ldMsg = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(415, 306), Size = UDim2.fromOffset(260, 20),
		Text = "Khởi tạo", Font = FONT, TextSize = 13, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldPct = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(705, 305), Size = UDim2.fromOffset(100, 20),
		Text = "0%", Font = FONTB, TextSize = 15, TextColor3 = WHITE, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
	}, stage)

	-- Thẻ Siêu Xe Chính Diện Revuelto (KHÔNG VIỀN HỘP NHỰA - TÁCH MỜ STUDIO + ĐÈN PHA BẬT TRƯỚC)
	local fw = math.floor(math.min(V0.X * 0.84, V0.Y * 0.78 * 2.03))
	local fh = math.floor(fw / 2.03)
	local fx, fy = math.floor((V0.X - fw) / 2), math.floor((V0.Y - fh) / 2)
	local frontSrc = Asset("car_front")
	local frontLightsSrc = Asset("car_front_lights")

	local carCard = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx + fw / 2, fy + fh / 2), Size = UDim2.fromOffset(fw, fh),
		BackgroundTransparency = 1, GroupTransparency = 0, BorderSizePixel = 0, ZIndex = 5, Visible = false,
	}, L)
	local carPop = new("UIScale", { Scale = 0.90 }, carCard)
	local carArt = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, carCard)
	local frontBody = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Image = (frontSrc ~= "" and frontSrc or Asset("car")), ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
	}, carArt)
	local frontLights = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Image = frontLightsSrc, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4,
	}, carCard)
	local plasmaWeb = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.15, 1.15),
		BackgroundTransparency = 1, Image = Asset("spark_02"), ImageColor3 = RED_HOT, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 6,
	}, carCard)

	local blk = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BorderSizePixel = 0, Visible = false, ZIndex = 2, Active = false }, L)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 12, Active = false }, L)

	-- Cột Sét Đánh Xuyên Suốt Toàn Màn Hình (-40 -> V0.Y + 40) + Nhánh Vector jag()
	local boltLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Active = false }, L)
	local boltCore = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(X0, -40), Size = UDim2.fromOffset(220, V0.Y + 80),
		BackgroundTransparency = 1, Image = Asset("spark_06"), ImageColor3 = WHITE, ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch, ZIndex = 11,
	}, L)
	local boltAura = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(X0, -40), Size = UDim2.fromOffset(420, V0.Y + 80),
		BackgroundTransparency = 1, Image = Asset("spark_06"), ImageColor3 = RED, ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch, ZIndex = 10,
	}, L)
	local boltSide1 = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(X0 - fw * 0.28, -40), Size = UDim2.fromOffset(140, V0.Y + 80),
		BackgroundTransparency = 1, Image = Asset("spark_06"), ImageColor3 = RED_HOT, ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch, ZIndex = 10,
	}, L)
	local boltSide2 = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(X0 + fw * 0.28, -40), Size = UDim2.fromOffset(140, V0.Y + 80),
		BackgroundTransparency = 1, Image = Asset("spark_06"), ImageColor3 = RED_HOT, ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch, ZIndex = 10,
	}, L)

	-- Cụm Vụ Nổ (scorch_01 + muzzle_01 + muzzle_05 + magic_03 + star_08 + star_02)
	local blastScorch = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), Size = UDim2.fromOffset(M * 0.6, M * 0.6),
		BackgroundTransparency = 1, Image = Asset("scorch_01"), ImageColor3 = RED, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 7,
	}, L)
	local blastMuzzle1 = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.8), Position = UDim2.fromOffset(X0, Y0 + 70), Size = UDim2.fromOffset(M * 0.62, M * 0.62),
		BackgroundTransparency = 1, Image = Asset("muzzle_01"), ImageColor3 = WHITE, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 8,
	}, L)
	local blastMuzzle5 = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.8), Position = UDim2.fromOffset(X0, Y0 + 50), Size = UDim2.fromOffset(M * 0.54, M * 0.54),
		BackgroundTransparency = 1, Image = Asset("muzzle_05"), ImageColor3 = RED_HOT, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 8,
	}, L)
	local blastRing = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), Size = UDim2.fromOffset(M * 0.3, M * 0.3),
		BackgroundTransparency = 1, Image = Asset("magic_03"), ImageColor3 = RED_HOT, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 9,
	}, L)
	local blastStar = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), Size = UDim2.fromOffset(M * 0.45, M * 0.45),
		BackgroundTransparency = 1, Image = Asset("star_08"), ImageColor3 = WHITE, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 9,
	}, L)
	local blastCore = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), Size = UDim2.fromOffset(M * 0.35, M * 0.35),
		BackgroundTransparency = 1, Image = Asset("star_02"), ImageColor3 = RED, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 7,
	}, L)

	local tiles, pts = nil, {}
	for i = 1, 44 do
		pts[i] = {
			f = new("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = Asset("star_02"),
				ImageColor3 = (i % 3 == 0) and WHITE or RED, ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 14,
			}, L),
		}
	end

	local function shatterCar(s)
		if not tiles then
			tiles = {}
			carCard.Visible = false
			local cols, rows = 4, 2
			local P = Vector2.new(X0 - fx, Y0 - fy)
			local D = math.sqrt(fw * fw + fh * fh)
			for i = 0, cols - 1 do
				for j = 0, rows - 1 do
					local x1, y1 = math.floor(i * fw / cols), math.floor(j * fh / rows)
					local x2, y2 = math.floor((i + 1) * fw / cols), math.floor((j + 1) * fh / rows)
					local tw_, th_ = x2 - x1, y2 - y1
					local cx, cy = x1 + tw_ / 2, y1 + th_ / 2
					local dx, dy = cx - P.X, cy - P.Y
					local d = math.max(1, math.sqrt(dx * dx + dy * dy))
					local sp = (460 + 1250 * (1 - math.min(1, d / D))) * rnd(0.75, 1.25)
					local tg = new("CanvasGroup", {
						AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx + cx, fy + cy),
						Size = UDim2.fromOffset(tw_ + 1, th_ + 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 11,
					}, L)
					local ts = new("UIScale", { Scale = 1 }, tg)
					local cl = carArt:Clone()
					cl.Position = UDim2.fromOffset(-x1, -y1)
					cl.Size = UDim2.fromOffset(fw, fh)
					cl.Parent = tg
					local imCl = cl:FindFirstChildOfClass("ImageLabel")
					if imCl then imCl.ImageTransparency = 0 end
					stroke(tg, 0.8, 0.72, WHITE)
					tiles[#tiles + 1] = { g = tg, sc = ts, cx = cx, cy = cy, vx = dx / d * sp, vy = dy / d * sp - 110, rot = rnd(-5.5, 5.5) }
				end
			end
		end
		local al = 1 - sm((s - 0.4) / 1.15)
		for _, o in ipairs(tiles) do
			if al <= 0 then o.g.Visible = false
			else
				o.g.Position = UDim2.fromOffset(fx + o.cx + o.vx * s, fy + o.cy + o.vy * s + 440 * s * s)
				o.g.Rotation = math.deg(o.rot * s)
				o.sc.Scale = 1 + 0.16 * s
				o.g.GroupTransparency = 1 - al
			end
		end
	end

	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync({ ldLogo, ldTwirl, ldMagic, frontBody, frontLights, boltCore, blastScorch, blastMuzzle1, blastMuzzle5, blastRing }) end)
	end)

	local TL, LIGHT_T, BODY_T, BOLT_T = 2.5, 0.65, 1.0, 1.15
	local T_CARD = TL + LIGHT_T + BODY_T
	local TH = T_CARD + BOLT_T
	local msgs = { { 0, "Khởi tạo" }, { 30, "Nạp sprite VFX" }, { 65, "Nạp Cockpit UI" }, { 92, "Sẵn sàng" } }
	local t, lastBolt, ptsInit, frontRefreshed = 0, -1, false, false

	while gui.Parent do
		if skipped then break end

		-- PHA 1: LOADING
		if t < TL + 0.4 then
			local pu = math.clamp((t - 0.2) / (TL - 0.2), 0, 1)
			local pg = 100 * (0.85 * pu + 0.15 * sm(pu))
			local al = sm(t / 0.45) * (1 - sm((t - TL) / 0.35))
			ldLogo.ImageTransparency = 1 - al
			ldStroke.Transparency = 1 - 0.85 * al
			ldTwirl.ImageTransparency = 1 - 0.78 * al
			ldTwirl.Rotation = (t * 95) % 360
			ldMagic.ImageTransparency = 1 - 0.55 * al
			ldMagic.Rotation = -(t * 50) % 360
			ldTitle.TextTransparency = 1 - al
			ldSub.TextTransparency = 1 - 0.8 * al
			ldSub.Text = "L O A D I N G " .. string.rep(".", math.floor(t * 3) % 4)
			ldTrack.BackgroundTransparency = 1 - 0.2 * al
			ldFill.BackgroundTransparency = 1 - al
			ldFill.Size = UDim2.fromScale(pg / 100, 1)
			ldMsg.TextTransparency = 1 - 0.8 * al
			ldPct.TextTransparency = 1 - al
			ldPct.Text = math.floor(pg) .. "%"
			for _, m in ipairs(msgs) do if pg >= m[1] then ldMsg.Text = m[2] end end
		else
			stage.Visible = false
		end

		local ct = t - TL
		local bt = t - T_CARD
		local s  = t - TH
		introDim = (s < 0) and sm(t / 0.5) or 1

		-- PHA 2: BẬT ĐÈN PHA CHỮ Y TRONG BÓNG TỐI -> LỘ XE CHÍNH DIỆN REVUELTO (MƯỢT, KHÔNG VIỀN NHỰA)
		if ct >= 0 and s < 0 then
			if not frontRefreshed then
				frontRefreshed = true
				local cf = Asset("car_front")
				local cl = Asset("car_front_lights")
				if cf ~= "" then frontBody.Image = cf end
				if cl ~= "" then frontLightsSrc = cl; frontLights.Image = cl end
			end
			carCard.Visible = true
			-- Đèn LED bật nháy 2 nhịp trước khi thân xe lộ ra
			local lA = sm(ct / 0.22)
			if ct > 0.22 and ct < 0.42 then
				lA = 1 - 0.5 * math.sin(((ct - 0.22) / 0.2) * math.pi)
			end
			local bA = sm((ct - LIGHT_T * 0.6) / BODY_T)
			frontLights.ImageTransparency = (frontLightsSrc ~= "") and (1 - lA * (1 - 0.5 * bA)) or 1
			frontBody.ImageTransparency = 1 - bA
			carPop.Scale = 0.90 + 0.12 * eo(math.clamp(ct / (LIGHT_T + BODY_T), 0, 1))

			local intens = (bt > 0) and math.clamp(bt / BOLT_T, 0, 1) or 0
			plasmaWeb.ImageTransparency = 1 - 0.55 * intens * (0.5 + 0.5 * math.sin(t * 28))
			plasmaWeb.Rotation = (t * 75) % 360
		end

		-- PHA 3: SÉT DỌC FULL MÀN HÌNH ĐÁNH XUỐNG
		if bt >= 0 and s < 0.14 then
			local reach = eo(math.min(1, bt / 0.12))
			local fullH = (V0.Y + 80) * reach
			local jitX = rnd(-10, 10)
			boltCore.Position = UDim2.fromOffset(X0 + jitX, -40)
			boltAura.Position = boltCore.Position
			boltCore.Size = UDim2.fromOffset(220 + 60 * math.sin(bt * 38), fullH)
			boltAura.Size = UDim2.fromOffset(440 + 90 * math.cos(bt * 30), fullH)
			boltCore.ImageTransparency = (math.random() < 0.15) and 0.25 or 0
			boltAura.ImageTransparency = 0.15 + 0.2 * math.sin(bt * 26)

			boltSide1.Size = UDim2.fromOffset(150, fullH)
			boltSide2.Size = UDim2.fromOffset(150, fullH)
			if bt - lastBolt > 0.055 then
				lastBolt = bt
				boltSide1.Position = UDim2.fromOffset(X0 - fw * rnd(0.2, 0.42), -40)
				boltSide2.Position = UDim2.fromOffset(X0 + fw * rnd(0.2, 0.42), -40)
				boltSide1.ImageTransparency = (bt > 0.22 and math.random() < 0.7) and rnd(0.1, 0.45) or 1
				boltSide2.ImageTransparency = (bt > 0.35 and math.random() < 0.7) and rnd(0.1, 0.45) or 1
				boltLayer:ClearAllChildren()
				local endY = -40 + fullH
				local mainPts = jag(Vector2.new(X0 + rnd(-30, 30), -40), Vector2.new(X0 + rnd(-25, 25), endY), 0.18, 4)
				drawBolt(boltLayer, mainPts, 4.5, 2, Vector2.new(X0, V0.Y))
				if reach > 0.65 then
					local sideEdge = (math.random() < 0.5) and 0 or V0.X
					local branch = jag(Vector2.new(X0, rnd(Y0 * 0.4, Y0 * 1.2)), Vector2.new(sideEdge, rnd(0, V0.Y)), 0.25, 3)
					drawBolt(boltLayer, branch, 2.5, 1, Vector2.new(sideEdge, Y0))
				end
			end
			local amp = 8 + 16 * math.clamp(bt / BOLT_T, 0, 1)
			L.Position = UDim2.fromOffset(rnd(-amp, amp), rnd(-amp, amp))
		else
			boltCore.ImageTransparency = 1
			boltAura.ImageTransparency = 1
			boltSide1.ImageTransparency = 1
			boltSide2.ImageTransparency = 1
			if #boltLayer:GetChildren() > 0 then boltLayer:ClearAllChildren() end
		end

		-- PHA 4: VỤ NỔ + VỠ 32 MẢNH KÍNH XE REVUELTO -> TỤ VỀ MENU CŨ
		if s >= 0 then
			if s < 1.9 then
				blk.Visible = true
				blk.BackgroundTransparency = s > 1.35 and sm((s - 1.35) / 0.55) or 0.18
			else
				blk.Visible = false
			end
			if s < 0.24 then
				local fk = s / 0.24
				flash.Visible = true
				flash.BackgroundColor3 = WHITE:Lerp(RED, fk * 0.4)
				flash.BackgroundTransparency = 0.25 + 0.75 * fk
			else
				flash.Visible = false
			end

			if s < 1.55 then
				shatterCar(s)
			elseif tiles then
				for _, o in ipairs(tiles) do o.g:Destroy() end
				tiles = nil
			end

			if s < 1.65 then
				local kIn = eo(math.min(1, s / 0.25))
				local kOut = sm((s - 0.35) / 1.1)

				blastScorch.Size = UDim2.fromOffset(M * (0.28 + 0.85 * kIn), M * (0.28 + 0.85 * kIn))
				blastScorch.Rotation = s * 45
				blastScorch.ImageTransparency = 0.15 + 0.85 * kOut

				blastMuzzle1.Size = UDim2.fromOffset(M * (0.28 + 0.62 * kIn), M * (0.28 + 0.62 * kIn))
				blastMuzzle1.ImageTransparency = 0.22 + 0.78 * sm((s - 0.25) / 0.9)

				blastMuzzle5.Size = UDim2.fromOffset(M * (0.22 + 0.52 * kIn), M * (0.22 + 0.52 * kIn))
				blastMuzzle5.ImageTransparency = 0.2 + 0.8 * sm((s - 0.2) / 0.85)

				local rSize = M * (0.18 + 1.25 * eo(math.min(1, s / 0.9)))
				blastRing.Size = UDim2.fromOffset(rSize, rSize)
				blastRing.Rotation = -s * 80
				blastRing.ImageTransparency = 0.15 + 0.85 * sm(s / 0.95)

				blastStar.Size = UDim2.fromOffset(M * (0.25 + 0.55 * kIn), M * (0.25 + 0.55 * kIn))
				blastStar.Rotation = s * 32
				blastStar.ImageTransparency = 0.15 + 0.85 * sm((s - 0.15) / 0.75)

				blastCore.Size = UDim2.fromOffset(M * (0.22 + 0.55 * kIn), M * (0.22 + 0.55 * kIn))
				blastCore.ImageTransparency = 0.18 + 0.82 * kOut

				local amp = 24 * (1 - kOut) * (1 - kOut)
				L.Position = UDim2.fromOffset(rnd(-amp, amp), rnd(-amp, amp))
			else
				blastScorch.ImageTransparency = 1
				blastMuzzle1.ImageTransparency = 1
				blastMuzzle5.ImageTransparency = 1
				blastRing.ImageTransparency = 1
				blastStar.ImageTransparency = 1
				blastCore.ImageTransparency = 1
				L.Position = UDim2.new()
			end

			if s >= 0.95 then
				if not ptsInit then
					ptsInit = true
					shell.Size = UDim2.fromOffset(BW, BH)
					uiScale.Scale = curScale
					shell.Position = UDim2.fromOffset(winX, winY)
					bgCorner.CornerRadius = UDim.new(0, 18)
					artCorner.CornerRadius = UDim.new(0, 18)
					content.Parent = win
					win.GroupTransparency = 1
					win.Visible = true
					shell.Visible = true
					tw(win, 0.85, { GroupTransparency = 0 })

					local sx, sy, sw, sh = winX, winY, BW * curScale, BH * curScale
					for _, p in ipairs(pts) do
						p.sx, p.sy = X0 + rnd(-50, 50), Y0 + rnd(-50, 50)
						p.tx, p.ty = sx + rnd(0, sw), sy + rnd(0, sh)
						p.cx, p.cy = rnd(0, V0.X), rnd(0, V0.Y)
						p.sz = rnd(16, 34)
						p.dur = rnd(0.55, 0.88)
					end
				end
				local a = s - 0.95
				for _, p in ipairs(pts) do
					local kq = math.clamp(a / p.dur, 0, 1)
					local e = sm(kq)
					local uu = 1 - e
					p.f.Visible = kq < 1
					p.f.Position = UDim2.fromOffset(
						uu * uu * p.sx + 2 * uu * e * p.cx + e * e * p.tx,
						uu * uu * p.sy + 2 * uu * e * p.cy + e * e * p.ty
					)
					local z = p.sz * (1.2 - 0.6 * e)
					p.f.Size = UDim2.fromOffset(z, z)
					p.f.ImageTransparency = 0.15 + 0.85 * e
				end
				if a >= 0.98 then break end
			end
		end

		local stepDt = RunService.RenderStepped:Wait()
		t = t + math.min(stepDt, 0.04)
	end

	pcall(function() skipBtn:Destroy() end)
	pcall(function() L:Destroy() end)
	introDim = nil
	introActive = false

	if skipped then
		content.Parent = flat
		win.Visible = false
		shell.Visible = false
		minimized, busy, expanding = true, false, false
		logo.Position = UDim2.fromOffset(lcx, lcy)
		logoScale.Scale = 1
		logoImg.ImageTransparency = 0
		logoTwirl.ImageTransparency = 0.22
		logoMagic.ImageTransparency = 0.45
		logo.Visible = true
		expand()
	else
		content.Parent = flat
		win.Visible = false
		win.GroupTransparency = 0
		shell.Visible = true
		minimized, busy, expanding = false, false, false
		dimK = 1
		triggerSweep()
		spawnRimSparks()
	end
end

-- =========================================================
-- 7. VÒNG LẶP RENDERSTEPPED: BLUR, SPRING, PARALLAX & VIỀN LOGO XOAY
-- =========================================================
local t, fpsAcc, fpsCnt, nextSweep, vfxAcc = 0, 0, 0, 5, 0
blurFx.Enabled = false
conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
	local sDt = math.min(dt, 0.03)
	t = t + math.min(dt, 0.05)

	local want = introDim
	if want == nil then want = (gui.Enabled and (expanding or not minimized)) and 1 or 0 end
	if math.abs(want - dimK) > 0.002 then
		dimK = dimK + (want - dimK) * math.min(1, dt * 7)
		if math.abs(want - dimK) <= 0.002 then dimK = want end
		dimmer.BackgroundTransparency = 1 - (0.5 * dimK)
		blurFx.Enabled = false
	end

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
		vfxAcc = vfxAcc + dt
		if vfxAcc >= 0.033 then
			local vDt = math.min(vfxAcc, 0.05)
			vfxAcc = 0
			local br = math.sin(t * 1.45)
			hlRight.Rotation = (t * 12) % 360
			hlRightGlow.ImageTransparency = 0.42 - 0.14 * br
			hlLeft.ImageTransparency = 0.32 - 0.1 * br
			bgVortex.Rotation = (t * 26) % 360

			uiWind.v = uiWind.v + (36 * (uiWind.pull - uiWind.w) - 12 * uiWind.v) * vDt
			uiWind.w = uiWind.w + uiWind.v * vDt
			for _, o in ipairs(embers) do
				o.x = (o.x + (o.vx + uiWind.w * 480 * o.depth) * vDt + 30) % (BW + 60) - 30
				o.y = (o.y + o.vy * o.depth * vDt + 30) % (BH + 60) - 30
				o.r = o.r + o.vr * vDt
				o.f.Position = UDim2.fromOffset(o.x, o.y)
				o.f.Rotation = o.r
				o.f.ImageTransparency = math.clamp(0.7 - 0.45 * o.depth, 0.1, 0.85)
			end
			for _, s in ipairs(streaks) do
				s.x = s.x + (s.vx + uiWind.w * 350) * vDt
				if s.x > BW + 140 then s.x = -140; s.y = math.random(40, BH - 20) end
				s.f.Position = UDim2.fromOffset(s.x, s.y)
				s.f.BackgroundTransparency = math.clamp(0.86 - 0.45 * s.depth, 0.25, 0.9)
			end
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
		logoTwirl.Rotation = (t * 90) % 360
		logoMagic.Rotation = -(t * 42) % 360
	end
end)
local Lib = setmetatable({ ThemeName = "Cockpit Red" }, {
	__index = function(_, k)
		if k == "IntroBusy" then return introActive end
	end,
})
do
	local unloadFns = {}
	local notifyHolder = new("Frame", {
		Name = "NotifyHolder", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.fromOffset(310, 420), BackgroundTransparency = 1, ZIndex = 80,
	}, gui)
	new("UIListLayout", {
		Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder,
	}, notifyHolder)

	function Lib:Notify(cfg)
		cfg = type(cfg) == "table" and cfg or { Content = tostring(cfg) }
		pcall(function()
			local card = new("Frame", {
				Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = CARBON, BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 81,
			}, notifyHolder)
			corner(card, 12)
			stroke(card, 1.2, 0.2, RED)
			new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, card)
			new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, card)
			new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = tostring(cfg.Title or "SendenHub"),
				Font = FONTB, TextSize = 13, TextColor3 = RED_HOT, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1,
			}, card)
			new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
				Text = tostring(cfg.Content or cfg.Description or ""), Font = FONT, TextSize = 12,
				TextColor3 = TXT, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2,
			}, card)
			task.delay(tonumber(cfg.Duration or cfg.Time) or 4, function()
				pcall(function() card:Destroy() end)
			end)
		end)
	end

	function Lib:OnUnload(fn)
		if type(fn) == "function" then unloadFns[#unloadFns + 1] = fn end
	end

	function Lib:Destroy()
		for _, fn in ipairs(unloadFns) do pcall(fn) end
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		pcall(function() if blurFx then blurFx:Destroy() end end)
		pcall(function() if gui then gui:Destroy() end end)
	end

	function Lib:GetThemes() return { "Cockpit Red" } end
	function Lib:SetTheme(t) self.ThemeName = tostring(t or "Cockpit Red") end

	local function mapPageId(title, icon)
		local ic = tostring(icon or ""):lower()
		if ic == "house" or ic == "play" or ic == "waves" then return "farm" end
		if ic == "shield" then return "raid" end
		if ic == "star" or ic == "crown" then return "kait" end
		if ic == "activity" or ic == "shuffle" or ic == "settings" then return "cfg" end
		local tl = tostring(title or ""):lower()
		if tl:find("raid", 1, true) or tl:find("skill", 1, true) or tl:find("kỹ năng", 1, true) then return "raid" end
		if tl:find("kaitun", 1, true) or tl:find("prestige", 1, true) then return "kait" end
		if tl:find("stat", 1, true) or tl:find("webhook", 1, true) or tl:find("roll", 1, true) or tl:find("setting", 1, true) or tl:find("config", 1, true) or tl:find("cài đặt", 1, true) or tl:find("thống kê", 1, true) then return "cfg" end
		return "farm"
	end

	local function attachCommon(el, row, titleLbl)
		local cbs = {}
		if type(el._initCb) == "function" then cbs[#cbs + 1] = el._initCb end
		function el:_emit(...)
			for _, fn in ipairs(cbs) do pcall(fn, ...) end
		end
		function el:OnChanged(fn)
			if type(fn) == "function" then cbs[#cbs + 1] = fn end
			return self
		end
		function el:SetTitle(t)
			if titleLbl then titleLbl.Text = tostring(t or "") end
		end
		function el:SetVisible(v)
			row.Visible = (v == true)
		end
		return el
	end

	local function makeSection(parentSf, title)
		local card = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = CARBON, BackgroundTransparency = 0.22, BorderSizePixel = 0, ZIndex = 7,
		}, parentSf)
		corner(card, 12)
		stroke(card, 1, 0.55, Color3.fromRGB(255, 65, 75))
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, card)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, card)
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = tostring(title or ""),
			Font = FONTB, TextSize = 13, TextColor3 = RED_HOT, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0,
		}, card)
		local sec, order = {}, 0
		local function nextOrder() order = order + 1; return order end

		function sec:AddToggle(idx, info)
			info = info or {}
			local row = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Color3.fromRGB(22, 14, 18), BackgroundTransparency = 0.25,
				AutoButtonColor = false, Text = "", LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			corner(row, 8)
			local lbl = new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -64, 1, 0),
				Text = tostring(info.Title or idx or "Toggle"), Font = FONT, TextSize = 12, TextColor3 = TXT,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 9,
			}, row)
			local pill = new("Frame", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(38, 20),
				BackgroundColor3 = Color3.fromRGB(48, 36, 40), BorderSizePixel = 0, ZIndex = 9,
			}, row)
			corner(pill, 99)
			local knob = new("Frame", {
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(14, 14),
				BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 10,
			}, pill)
			corner(knob, 99)
			local el = { Type = "Toggle", Value = (info.Default == true), _initCb = info.Callback }
			attachCommon(el, row, lbl)
			local function render()
				pill.BackgroundColor3 = el.Value and RED or Color3.fromRGB(48, 36, 40)
				knob.Position = el.Value and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
			end
			function el:SetValue(v)
				local b = (v == true)
				self.Value = b
				render()
				self:_emit(b)
			end
			render()
			row.Activated:Connect(function() el:SetValue(not el.Value) end)
			return el
		end

		function sec:AddSlider(idx, info)
			info = info or {}
			local mn, mx = tonumber(info.Min) or 0, tonumber(info.Max) or 100
			local inc = tonumber(info.Increment) or 1
			local rndDec = tonumber(info.Rounding) or 0
			local suf = tostring(info.Suffix or "")
			local row = new("Frame", {
				Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = Color3.fromRGB(22, 14, 18), BackgroundTransparency = 0.25,
				BorderSizePixel = 0, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			corner(row, 8)
			local lbl = new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -90, 0, 18),
				Text = tostring(info.Title or idx or "Slider"), Font = FONT, TextSize = 12, TextColor3 = TXT,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 9,
			}, row)
			local valTxt = new("TextLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4), Size = UDim2.fromOffset(75, 18),
				Text = "0", Font = FONTB, TextSize = 12, TextColor3 = RED_HOT, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 9,
			}, row)
			local barBg = new("Frame", {
				Position = UDim2.new(0, 10, 0, 28), Size = UDim2.new(1, -20, 0, 8),
				BackgroundColor3 = Color3.fromRGB(48, 34, 38), BorderSizePixel = 0, Active = true, ZIndex = 9,
			}, row)
			corner(barBg, 99)
			local barFill = new("Frame", {
				Size = UDim2.fromScale(0, 1), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 10,
			}, barBg)
			corner(barFill, 99)
			local el = { Type = "Slider", Value = tonumber(info.Default) or mn, _initCb = info.Callback }
			attachCommon(el, row, lbl)
			local function snap(v)
				v = math.clamp(tonumber(v) or mn, mn, mx)
				if inc > 0 then v = mn + math.floor((v - mn) / inc + 0.5) * inc end
				local pow = 10 ^ rndDec
				v = math.floor(v * pow + 0.5) / pow
				return math.clamp(v, mn, mx)
			end
			local function render()
				local pct = (mx > mn) and math.clamp((el.Value - mn) / (mx - mn), 0, 1) or 0
				barFill.Size = UDim2.fromScale(pct, 1)
				valTxt.Text = tostring(el.Value) .. suf
			end
			function el:SetValue(v)
				self.Value = snap(v)
				render()
				self:_emit(self.Value)
			end
			function el:SetMax(newMx)
				mx = tonumber(newMx) or mx
				self:SetValue(self.Value)
			end
			el.Value = snap(el.Value)
			render()
			local function applyX(px)
				local w = math.max(1, barBg.AbsoluteSize.X)
				local pct = math.clamp((px - barBg.AbsolutePosition.X) / w, 0, 1)
				el:SetValue(mn + (mx - mn) * pct)
			end
			barBg.InputBegan:Connect(function(inp)
				if not isPress(inp) then return end
				applyX(inp.Position.X)
				track(inp, function(p) applyX(p.X) end, function() end)
			end)
			return el
		end

		function sec:AddDropdown(idx, info)
			info = info or {}
			local multi = (info.Multi == true)
			local wrap = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = Color3.fromRGB(22, 14, 18), BackgroundTransparency = 0.25, BorderSizePixel = 0, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			corner(wrap, 8)
			new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, wrap)
			local headBtn = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", LayoutOrder = 1, ZIndex = 9,
			}, wrap)
			local lbl = new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.55, -10, 1, 0),
				Text = tostring(info.Title or idx or "Dropdown"), Font = FONT, TextSize = 12, TextColor3 = TXT,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 10,
			}, headBtn)
			local selLbl = new("TextLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.new(0.45, -10, 1, 0),
				Text = "-", Font = FONTB, TextSize = 11, TextColor3 = RED_HOT,
				TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 10,
			}, headBtn)
			local listFrame = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1, Visible = false, LayoutOrder = 2, ZIndex = 9,
			}, wrap)
			new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
			new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 6) }, listFrame)

			local el = { Type = "Dropdown", Multi = multi, Values = info.Values or {}, Value = multi and {} or nil, _initCb = info.Callback }
			attachCommon(el, wrap, lbl)
			local optBtns = {}
			local function renderText()
				if multi then
					local picked = {}
					for _, v in ipairs(el.Values) do if el.Value[v] then picked[#picked + 1] = v end end
					selLbl.Text = (#picked > 0) and table.concat(picked, ", ") or "None"
				else
					selLbl.Text = tostring(el.Value ~= nil and el.Value or "None")
				end
				for v, b in pairs(optBtns) do
					local on = multi and (el.Value[v] == true) or (el.Value == v)
					b.BackgroundColor3 = on and Color3.fromRGB(68, 20, 28) or Color3.fromRGB(30, 20, 24)
					b.TextColor3 = on and WHITE or DIM
				end
			end
			local function rebuild()
				for _, c in ipairs(listFrame:GetChildren()) do
					if c:IsA("TextButton") then c:Destroy() end
				end
				optBtns = {}
				for i, v in ipairs(el.Values) do
					local sv = tostring(v)
					local ob = new("TextButton", {
						Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = Color3.fromRGB(30, 20, 24),
						Text = "  " .. sv, Font = FONT, TextSize = 11, TextColor3 = DIM,
						TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, LayoutOrder = i, ZIndex = 10,
					}, listFrame)
					corner(ob, 6)
					optBtns[sv] = ob
					ob.Activated:Connect(function()
						if multi then
							local m = {}
							for k, x in pairs(el.Value) do if x then m[k] = true end end
							m[sv] = not m[sv]
							el:SetValue(m)
						else
							el:SetValue(sv)
							listFrame.Visible = false
						end
					end)
				end
				renderText()
			end
			function el:SetValue(v)
				if multi then
					self.Value = type(v) == "table" and v or {}
				else
					if type(v) == "number" and self.Values[v] ~= nil then v = self.Values[v] end
					self.Value = v
				end
				renderText()
				self:_emit(self.Value)
			end
			function el:SetValues(nv)
				self.Values = type(nv) == "table" and nv or {}
				rebuild()
			end
			rebuild()
			if info.Default ~= nil then
				if multi then
					el.Value = type(info.Default) == "table" and info.Default or {}
				else
					local d = info.Default
					if type(d) == "number" and el.Values[d] ~= nil then d = el.Values[d] end
					el.Value = d
				end
				renderText()
			end
			headBtn.Activated:Connect(function() listFrame.Visible = not listFrame.Visible end)
			return el
		end

		function sec:AddInput(idx, info)
			info = info or {}
			local row = new("Frame", {
				Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Color3.fromRGB(22, 14, 18), BackgroundTransparency = 0.25,
				BorderSizePixel = 0, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			corner(row, 8)
			local lbl = new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.42, -10, 1, 0),
				Text = tostring(info.Title or idx or "Input"), Font = FONT, TextSize = 12, TextColor3 = TXT,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 9,
			}, row)
			local box = new("TextBox", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0.56, -8, 0, 24),
				BackgroundColor3 = Color3.fromRGB(14, 10, 12), Text = tostring(info.Default or ""),
				PlaceholderText = tostring(info.Placeholder or ""), Font = FONT, TextSize = 11, TextColor3 = WHITE,
				PlaceholderColor3 = DIM, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
			}, row)
			corner(box, 6)
			new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, box)
			local el = { Type = "Input", Value = tostring(info.Default or ""), _initCb = info.Callback }
			attachCommon(el, row, lbl)
			function el:SetValue(v)
				self.Value = tostring(v or "")
				if box.Text ~= self.Value then box.Text = self.Value end
				self:_emit(self.Value)
			end
			if info.Finished then
				box.FocusLost:Connect(function() el:SetValue(box.Text) end)
			else
				box:GetPropertyChangedSignal("Text"):Connect(function()
					if box.Text ~= el.Value then el:SetValue(box.Text) end
				end)
			end
			return el
		end

		function sec:AddButton(info)
			info = info or {}
			local btn = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Color3.fromRGB(58, 18, 26), BackgroundTransparency = 0.15,
				Text = tostring(info.Title or info.Text or "Button"), Font = FONTB, TextSize = 12, TextColor3 = WHITE,
				AutoButtonColor = false, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			corner(btn, 8)
			stroke(btn, 1, 0.45, RED)
			btn.Activated:Connect(function()
				if type(info.Callback) == "function" then pcall(info.Callback) end
			end)
			local obj = {}
			function obj:SetTitle(t) btn.Text = tostring(t or "") end
			function obj:SetVisible(v) btn.Visible = (v == true) end
			return obj
		end

		function sec:AddParagraph(info)
			info = info or {}
			local p = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
				Text = tostring(info.Content or info.Title or ""), Font = FONT, TextSize = 12, TextColor3 = DIM,
				TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			local obj = {}
			function obj:SetContent(t) local s = tostring(t or ""); if p.Text ~= s then p.Text = s end end
			function obj:SetTitle(t) if t and t ~= "" then p.Text = tostring(t) end end
			function obj:SetVisible(v) p.Visible = (v == true) end
			function obj:Destroy() pcall(function() p:Destroy() end) end
			return obj
		end

		function sec:AddLabel(info)
			info = type(info) == "table" and info or { Title = tostring(info or "") }
			local p = new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
				Text = tostring(info.Title or "") .. (info.Value ~= nil and (": " .. tostring(info.Value)) or ""),
				Font = FONT, TextSize = 12, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			local curT, curV = tostring(info.Title or ""), tostring(info.Value or "")
			local obj = {}
			function obj:SetTitle(t) curT = tostring(t or ""); p.Text = curT .. (curV ~= "" and (": " .. curV) or "") end
			function obj:SetValue(v) curV = tostring(v or ""); p.Text = curT .. (curV ~= "" and (": " .. curV) or "") end
			function obj:SetVisible(v) p.Visible = (v == true) end
			return obj
		end

		function sec:AddKeybind(idx, info)
			info = info or {}
			local row = new("Frame", {
				Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Color3.fromRGB(22, 14, 18), BackgroundTransparency = 0.25,
				BorderSizePixel = 0, LayoutOrder = nextOrder(), ZIndex = 8,
			}, card)
			corner(row, 8)
			local lbl = new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -100, 1, 0),
				Text = tostring(info.Title or idx or "Keybind"), Font = FONT, TextSize = 12, TextColor3 = TXT,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
			}, row)
			local kBtn = new("TextButton", {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(82, 22),
				BackgroundColor3 = Color3.fromRGB(35, 16, 20), Text = tostring(info.Default or "RightShift"),
				Font = FONTB, TextSize = 11, TextColor3 = RED_HOT, AutoButtonColor = false, ZIndex = 9,
			}, row)
			corner(kBtn, 6)
			local el = { Type = "Keybind", Value = tostring(info.Default or "RightShift"), _initCb = info.ChangedCallback }
			attachCommon(el, row, lbl)
			function el:SetValue(v)
				self.Value = tostring(v or "RightShift")
				kBtn.Text = self.Value
				self:_emit(self.Value)
			end
			local listening = false
			kBtn.Activated:Connect(function()
				if listening then return end
				listening = true
				kBtn.Text = "..."
				local c
				c = UIS.InputBegan:Connect(function(inp)
					if inp.KeyCode ~= Enum.KeyCode.Unknown then
						c:Disconnect()
						listening = false
						el:SetValue(inp.KeyCode.Name)
					end
				end)
			end)
			return el
		end

		return sec
	end

	function Lib:CreateWindow(cfg)
		local dashState = { gold = "0", gems = "0" }
		local dashTab = {}
		function dashTab:AddSection(_)
			local s = {}
			function s:AddLabel(info)
				local curT = tostring(type(info) == "table" and info.Title or "")
				local curV = tostring(type(info) == "table" and info.Value or "")
				local o = {}
				local function sync()
					local low = curT:lower()
					if low:find("prestige", 1, true) and dashCards["PRESTIGE"] then
						local n = tonumber(curV:match("%d+")) or 0
						dashCards["PRESTIGE"].val.Text = tostring(n) .. " / 5"
						dashCards["PRESTIGE"].fill.Size = UDim2.fromScale(math.clamp(n / 5, 0.04, 1), 1)
					elseif low:find("level", 1, true) and dashCards["LEVEL"] then
						dashCards["LEVEL"].val.Text = curV
					elseif low:find("rank", 1, true) and dashCards["RANK"] then
						dashCards["RANK"].val.Text = curV
					elseif (low:find("gold", 1, true) or low:find("vàng", 1, true)) and dashCards["GOLD / GEMS"] then
						dashState.gold = curV
						dashCards["GOLD / GEMS"].val.Text = dashState.gold .. "  ·  " .. dashState.gems
					elseif low:find("gem", 1, true) and dashCards["GOLD / GEMS"] then
						dashState.gems = curV
						dashCards["GOLD / GEMS"].val.Text = dashState.gold .. "  ·  " .. dashState.gems
					end
				end
				function o:SetTitle(t) curT = tostring(t or ""); sync() end
				function o:SetValue(v) curV = tostring(v or ""); sync() end
				function o:SetVisible(_) end
				sync()
				return o
			end
			return s
		end

		local win = setmetatable({
			ScreenGui = gui,
			Tabs = { dashTab },
		}, {
			__index = function(_, k)
				if k == "Shown" then return not minimized end
				if k == "Minimized" then return minimized end
			end,
		})
		function win:Toggle()
			if minimized then expand() else collapse() end
		end
		function win:SetMinimizeKey(kc)
			if typeof(kc) == "EnumItem" then minimizeKey = kc end
		end
		function win:AddTab(info)
			info = info or {}
			local pageId = mapPageId(info.Title, info.Icon)
			local sf = scrollPages[pageId] or scrollPages.farm
			local t = {}
			function t:AddSection(sInfo)
				local title = type(sInfo) == "table" and sInfo.Title or tostring(sInfo or "")
				return makeSection(sf, title)
			end
			return t
		end
		return win
	end
end
if AUTO_SKIP then
	busy = false
	logo.Visible = true
	task.delay(0.15, expand)
else
	task.spawn(runIntro)
end
return Lib