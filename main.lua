local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local Stats        = game:GetService("Stats")
local Lighting     = game:GetService("Lighting")
local lp           = Players.LocalPlayer

local UI_NAME   = "SendenCockpit_UI"
local AUTO_SKIP = false -- false = full Intro Sét Thẳng + Vỡ Kính; true = morph mở thẳng

-- =========================================================
-- 1. TẢI & CACHE 2 ẢNH CHÍNH TỪ GITHUB (KHÔNG DÙNG VFX NỀN ĐEN)
-- =========================================================
local BASE_URL = "https://raw.githubusercontent.com/snedendapsao/sendenhubdeshwhef/main/images/"
local FILES = {
	car  = "0ff0fcb3-0e6c-4ade-8efa-b695551f6c46.jpg",
	logo = "1aac27b2-15eb-4438-956b-18960c2c885f.jpg",
}

local Asset, WaitCoreAssets
do
	local CACHE_VER = "senden_pro_v3"
	local env = (getgenv and getgenv()) or _G
	local mem = env.Senden_ProMem or {}
	env.Senden_ProMem = mem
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
	for k in pairs(FILES) do task.spawn(fetchKey, k) end
	function WaitCoreAssets(timeout)
		local t0 = os.clock()
		while os.clock() - t0 < (timeout or 3.5) do
			if mem.car and mem.logo then break end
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
-- 2. HELPERS & VECTOR VFX (100% TRONG SUỐT, SẮC NÉT)
-- =========================================================
local WHITE    = Color3.new(1, 1, 1)
local BLACK    = Color3.new(0, 0, 0)
local TXT      = Color3.fromRGB(246, 246, 250)
local DIM      = Color3.fromRGB(152, 144, 150)
local RED      = Color3.fromRGB(255, 40, 56)
local RED_HOT  = Color3.fromRGB(255, 115, 125)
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

-- Vòng xoay Orbital chuẩn trong suốt (UIStroke + UIGradient, không nền đen)
local function makeOrbitRing(parent, sizePx, thick, col, transpPeak, z)
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(sizePx, sizePx), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = z or 2,
	}, parent)
	corner(f, 99)
	local st = stroke(f, thick, 0, col)
	local gr = new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, transpPeak or 0.1),
			NumberSequenceKeypoint.new(0.32, 0.92),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(0.68, 0.92),
			NumberSequenceKeypoint.new(1, transpPeak or 0.1),
		}),
	}, st)
	return f, st, gr
end

-- Optical Lens Flare tinh khiết (không PNG đen)
local function makeOpticalFlare(parent, posScale, wCore, colGlow, z)
	local wrap = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = posScale, Size = UDim2.fromOffset(wCore, wCore),
		BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = z or 3,
	}, parent)
	-- 4 vòng tròn đồng tâm mềm
	for _, d in ipairs({ { 1.0, 0.9, colGlow }, { 0.68, 0.82, colGlow }, { 0.38, 0.68, RED_HOT }, { 0.14, 0.2, WHITE } }) do
		local c = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(d[1], d[1]), BackgroundColor3 = d[3], BackgroundTransparency = d[2], BorderSizePixel = 0,
		}, wrap)
		corner(c, 99)
	end
	-- Thanh anamorphic ngang + dọc sắc nét
	local hRay = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(wCore * 1.4, 3), BackgroundColor3 = WHITE, BackgroundTransparency = 0.25, BorderSizePixel = 0,
	}, wrap)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, hRay)
	local vRay = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(2, wCore * 0.55), BackgroundColor3 = RED_HOT, BackgroundTransparency = 0.35, BorderSizePixel = 0,
	}, wrap)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, vRay)
	return wrap
end

-- Helper vẽ tia sét Vector đa tầng (Lõi trắng + Quầng đỏ)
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
local function drawLightningTree(parent, pts, width, depth, targetPos, glow)
	for i = 1, #pts - 1 do
		if glow then
			seg(parent, pts[i], pts[i + 1], width * 3.4, RED, 0.78, 9)
			seg(parent, pts[i], pts[i + 1], width * 1.8, RED_HOT, 0.45, 9)
		end
		seg(parent, pts[i], pts[i + 1], width, WHITE, 0, 10)
	end
	if depth > 0 then
		for _ = 1, depth * 2 do
			local from = pts[math.random(math.max(1, math.floor(#pts * 0.12)), math.max(2, math.floor(#pts * 0.85)))]
			local ang = math.atan2(targetPos.Y - from.Y, targetPos.X - from.X) + (math.random() < 0.5 and -1 or 1) * rnd(0.35, 0.95)
			local len = rnd(70, 160 + depth * 60)
			local branchPts = jag(from, from + Vector2.new(math.cos(ang), math.sin(ang)) * len, 0.28, 3)
			drawLightningTree(parent, branchPts, math.max(1.5, width * 0.42), depth - 1, targetPos, true)
		end
	end
end

-- =========================================================
-- 3. SCREENGUI, BLUR & KHUNG CHÍNH COCKPIT
-- =========================================================
WaitCoreAssets(3.5)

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

local BW, BH, SIDE_W, LOGO = 860, 490, 204, 78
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
local introDim, dimK = nil, 0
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

-- Nền Siêu Xe + Đèn Pha Optical Flare + Laser Sweep + Embers/Speedlines
local art = new("CanvasGroup", {
	Name = "art", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
}, bg)
local artCorner = corner(art, 18)

local ZOOM = 1.12
local carImg = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.54, 0.5), Size = UDim2.fromScale(ZOOM, ZOOM),
	BackgroundTransparency = 1, Image = Asset("car"), ScaleType = Enum.ScaleType.Crop,
	ImageColor3 = Color3.fromRGB(235, 235, 235), ZIndex = 1,
}, art)

-- 2 Đèn Pha Optical Flare gắn chặt vào mũi xe
local hlRight = makeOpticalFlare(carImg, UDim2.fromScale(0.375, 0.67), 125, RED, 3)
local hlLeft  = makeOpticalFlare(carImg, UDim2.fromScale(0.055, 0.66), 75, RED_HOT, 3)

local artMask = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 5, 7), BorderSizePixel = 0, ZIndex = 2 }, art)
new("UIGradient", {
	Rotation = 0,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.36, 0.26),
		NumberSequenceKeypoint.new(1, 0.56),
	}),
}, artMask)

local sweep = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.6, 1.6),
	BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = 24, ZIndex = 4,
}, art)
local sweepGrad = new("UIGradient", {
	Offset = Vector2.new(-1.2, 0), Color = ColorSequence.new(RED, WHITE, RED),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
	}),
}, sweep)

local fxLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 5 }, art)
local embers, streaks = {}, {}
for i = 1, 20 do
	local depth = 0.35 + math.random() * 0.65
	local sz = math.floor(3 + depth * 5)
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(sz, sz),
		BackgroundColor3 = (i % 4 == 0) and WHITE or RED, BorderSizePixel = 0,
	}, fxLayer)
	corner(f, 99)
	embers[i] = { f = f, depth = depth, x = math.random(0, BW), y = math.random(0, BH), vx = rnd(8, 26), vy = -rnd(8, 22) }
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
		Text = "Live Parallax · Optical Flare · Cockpit HUD", Font = FONT, TextSize = 12, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left,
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
-- 5. NÚT LOGO TRÒN VỚI 2 VÒNG ORBITAL SẠCH 100% + MORPH
-- =========================================================
local logo = new("Frame", {
	Name = "logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(lcx, lcy), Size = UDim2.fromOffset(LOGO, LOGO),
	BackgroundColor3 = Color3.fromRGB(16, 8, 10), BackgroundTransparency = 0.08, BorderSizePixel = 0, Visible = false, Active = true, ZIndex = 40,
}, gui)
corner(logo, 99)
local logoScale = new("UIScale", { Scale = 1 }, logo)
local _, _, logoGrad1 = makeOrbitRing(logo, LOGO + 10, 2.4, RED, 0.05, 39)
local _, _, logoGrad2 = makeOrbitRing(logo, LOGO + 20, 1.4, WHITE, 0.35, 38)
local logoImg = new("ImageLabel", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = Asset("logo"), ScaleType = Enum.ScaleType.Crop, ZIndex = 41,
}, logo)
corner(logoImg, 99)

local function triggerSweep()
	sweepGrad.Offset = Vector2.new(-1.2, 0)
	tw(sweepGrad, 0.75, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
	tw(hlRight, 0.2, { Size = UDim2.fromOffset(170, 170) })
	task.delay(0.22, function() tw(hlRight, 0.5, { Size = UDim2.fromOffset(125, 125) }) end)
end

local function spawnRimSparks()
	task.spawn(function()
		pcall(function()
			local fxg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 31, Active = false }, gui)
			local sx, sy, sw, sh = winX, winY, BW * curScale, BH * curScale
			local emb = {}
			for i = 1, 30 do
				local f = new("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = (i % 3 == 0) and WHITE or RED, BorderSizePixel = 0 }, fxg)
				corner(f, 99)
				emb[i] = { f = f, x = sx + rnd(0, sw), y = sy + rnd(0, sh), vx = rnd(-55, 55), vy = rnd(-80, 30) }
			end
			local arcs, nx, last, s0 = {}, 0, os.clock(), os.clock()
			while gui.Parent do
				local n = os.clock()
				local s = n - s0
				local dt = math.min(0.05, n - last)
				last = n
				if s > 1.2 then break end
				if s > nx then
					nx = s + 0.06
					for _, f in ipairs(arcs) do f:Destroy() end
					arcs = {}
					for _ = 1, 5 do
						local top, a, e = math.random() < 0.6, rnd(0, 0.85), math.random() < 0.5 and 0 or 1
						local prev
						for i = 0, 10 do
							local kq = a + i * 0.015
							local p = Vector2.new(sx + (top and kq * sw or e * sw) + rnd(-8, 8), sy + (top and e * sh or kq * sh) + rnd(-8, 8))
							if prev then arcs[#arcs + 1] = seg(fxg, prev, p, 1.5, RED_HOT, 0, 1) end
							prev = p
						end
					end
				end
				for _, f in ipairs(arcs) do f.BackgroundTransparency = s / 1.2 end
				for _, p in ipairs(emb) do
					p.vy = p.vy + 210 * dt
					p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
					p.f.Position = UDim2.fromOffset(p.x, p.y)
					p.f.BackgroundTransparency = s / 1.2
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
-- 6. INTRO SÉT DÀI ĐÁNH THẲNG XUỐNG + VỠ 24 MẢNH KÍNH (ZERO BLACK BOX)
-- =========================================================
local function runIntro()
	local V0 = vp()
	local k = math.min(V0.X / 960, V0.Y / 540)
	local M = math.max(V0.X, V0.Y)
	local X0, Y0 = V0.X / 2, V0.Y * 0.5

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

	-- PHA 1: LOADING SẠCH SẼ (LOGO TRÒN + 2 VÒNG ORBITAL + 12 MẢNH KÍNH TRÔI)
	local ldWrap = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(250, 270), Size = UDim2.fromOffset(180, 180),
		BackgroundTransparency = 1, ZIndex = 4,
	}, stage)
	local _, ldSt1, ldGr1 = makeOrbitRing(ldWrap, 212, 3, RED, 0.05, 3)
	local _, ldSt2, ldGr2 = makeOrbitRing(ldWrap, 246, 1.5, WHITE, 0.35, 2)
	local ldLogo = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = Asset("logo"), ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Crop, ZIndex = 4,
	}, ldWrap)
	corner(ldLogo, 99)
	local ldStroke = stroke(ldLogo, 2.2, 1, RED)

	local ldTitle = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(425, 175), Size = UDim2.fromOffset(460, 68),
		Text = 'SENDEN <font color="rgb(255,42,58)">HUB</font>', RichText = true, Font = FONTB, TextSize = 54,
		TextColor3 = WHITE, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldSub = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(425, 246), Size = UDim2.fromOffset(440, 22),
		Text = "L O A D I N G", Font = FONT, TextSize = 14, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldTrack = new("Frame", {
		Position = UDim2.fromOffset(425, 290), Size = UDim2.fromOffset(380, 7),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3,
	}, stage)
	corner(ldTrack, 99)
	local ldFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4 }, ldTrack)
	corner(ldFill, 99)
	local ldMsg = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(425, 306), Size = UDim2.fromOffset(260, 20),
		Text = "Khởi tạo", Font = FONT, TextSize = 13, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldPct = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(705, 305), Size = UDim2.fromOffset(100, 20),
		Text = "0%", Font = FONTB, TextSize = 15, TextColor3 = WHITE, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
	}, stage)

	-- Thẻ Siêu Xe trung tâm
	local fw = math.floor(math.min(V0.X * 0.82, V0.Y * 0.76 * 16 / 9))
	local fh = math.floor(fw * 9 / 16)
	local fx, fy = math.floor((V0.X - fw) / 2), math.floor((V0.Y - fh) / 2)
	local carCard = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx + fw / 2, fy + fh / 2), Size = UDim2.fromOffset(fw, fh),
		BackgroundTransparency = 1, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 5, Visible = false,
	}, L)
	local carPop = new("UIScale", { Scale = 0.92 }, carCard)
	corner(carCard, 20)
	local carEdge = stroke(carCard, 2.2, 0.4, RED)
	local carArt = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(14, 8, 10), BorderSizePixel = 0 }, carCard)
	new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = Asset("car"), ScaleType = Enum.ScaleType.Crop }, carArt)

	-- Lớp sét Vector riêng biệt (xóa sạch và vẽ lại mỗi 0.055s)
	local boltLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Active = false }, L)
	local blk = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BorderSizePixel = 0, Visible = false, ZIndex = 2, Active = false }, L)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 12, Active = false }, L)

	-- 2 Vòng Sóng Xung Kích + Tia Nổ Vector + Quả Cầu Năng Lượng
	local wave1 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), BackgroundTransparency = 1, Visible = false, ZIndex = 11 }, L)
	corner(wave1, 99)
	local wave1St = stroke(wave1, 8, 0, WHITE)
	local wave2 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), BackgroundTransparency = 1, Visible = false, ZIndex = 11 }, L)
	corner(wave2, 99)
	local wave2St = stroke(wave2, 5, 0, RED)

	local spikes = {}
	for i = 1, 28 do
		spikes[i] = seg(L, Vector2.new(), Vector2.new(10, 0), 5, (i % 2 == 0) and WHITE or RED, 0, 8)
		spikes[i].Visible = false
	end

	local nova = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 7 }, L)
	local gc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), Size = UDim2.fromOffset(2, 2), BackgroundTransparency = 1 }, nova)
	local gcS = new("UIScale", { Scale = 1 }, gc)
	for i, d in ipairs({
		{ 0.65, Color3.fromRGB(140, 12, 24), 0.35 },
		{ 0.42, Color3.fromRGB(255, 42, 58), 0.08 },
		{ 0.25, Color3.fromRGB(255, 165, 130), 0 },
		{ 0.13, Color3.fromRGB(255, 250, 245), 0 },
	}) do
		local c = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(1, 1),
			Size = UDim2.fromOffset(d[1] * 2 * M, d[1] * 2 * M), BackgroundColor3 = d[2], BackgroundTransparency = d[3], BorderSizePixel = 0, ZIndex = i,
		}, gc)
		corner(c, 99)
	end

	local tiles, glassShards, pts = nil, nil, {}
	for i = 1, 42 do
		local f = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = (i % 3 == 0) and WHITE or RED,
			BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 14,
		}, L)
		corner(f, 99)
		pts[i] = { f = f }
	end

	local function shatterCar(s)
		if not tiles then
			tiles = {}
			carCard.Visible = false
			local cols, rows = 6, 4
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
					local sp = (440 + 1180 * (1 - math.min(1, d / D))) * rnd(0.75, 1.25)
					local tg = new("CanvasGroup", {
						AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx + cx, fy + cy),
						Size = UDim2.fromOffset(tw_ + 1, th_ + 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 9,
					}, L)
					local ts = new("UIScale", { Scale = 1 }, tg)
					local cl = carArt:Clone()
					cl.Position = UDim2.fromOffset(-x1, -y1)
					cl.Size = UDim2.fromOffset(fw, fh)
					cl.Parent = tg
					stroke(tg, 1.4, 0.25, WHITE)
					tiles[#tiles + 1] = { g = tg, sc = ts, cx = cx, cy = cy, vx = dx / d * sp, vy = dy / d * sp - 90, rot = rnd(-5, 5) }
				end
			end
		end
		local al = 1 - sm((s - 0.3) / 1.15)
		for _, o in ipairs(tiles) do
			if al <= 0 then o.g.Visible = false
			else
				o.g.Position = UDim2.fromOffset(fx + o.cx + o.vx * s, fy + o.cy + o.vy * s + 460 * s * s)
				o.g.Rotation = math.deg(o.rot * s)
				o.sc.Scale = 1 + 0.18 * s
				o.g.GroupTransparency = 1 - al
			end
		end
	end

	local TL, CARD_T, BOLT_T = 2.8, 1.35, 1.15
	local TH = TL + CARD_T + BOLT_T
	local msgs = { { 0, "Khởi tạo" }, { 35, "Nạp giao diện" }, { 70, "Chuẩn bị hiệu ứng" }, { 95, "Sẵn sàng" } }
	local t0, lastBolt, lastStar, ptsInit = os.clock(), -1, -1, false

	while gui.Parent do
		if skipped then break end
		local t = os.clock() - t0

		-- PHA 1: LOADING
		if t < TL + 0.4 then
			local pu = math.clamp((t - 0.2) / (TL - 0.2), 0, 1)
			local pg = 100 * (0.85 * pu + 0.15 * sm(pu))
			local al = sm(t / 0.45) * (1 - sm((t - TL) / 0.35))
			ldLogo.ImageTransparency = 1 - al
			ldWrap.Size = UDim2.fromOffset(180 + math.sin(t * 2.8) * 5, 180 + math.sin(t * 2.8) * 5)
			ldStroke.Transparency = 1 - 0.85 * al
			ldSt1.Transparency = 1 - 0.9 * al
			ldSt2.Transparency = 1 - 0.7 * al
			ldGr1.Rotation = (t * 110) % 360
			ldGr2.Rotation = -(t * 65) % 360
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
		local bt = t - (TL + CARD_T)
		local s  = t - TH
		introDim = (s < 0) and sm(t / 0.5) or 1

		-- PHA 2: THẺ SIÊU XE + CỘT SÉT THẲNG TỪ TRỜI ĐÁNH XUỐNG
		if ct >= 0 and s < 0.18 then
			local ca = sm(ct / 0.4)
			carCard.Visible = true
			carCard.GroupTransparency = 1 - ca
			carPop.Scale = 0.92 + 0.08 * ca
			local intens = (bt > 0) and math.clamp(bt / BOLT_T, 0, 1) or 0
			carEdge.Transparency = 0.45 - 0.4 * intens
		end

		if bt >= 0 and s < 0.18 then
			if bt - lastBolt > 0.055 then
				lastBolt = bt
				boltLayer:ClearAllChildren()
				local reach = eo(math.min(1, bt / 0.16))
				local endY = -30 + (Y0 + 30) * reach
				-- 1) Tia sét chính đánh thẳng đứng từ đỉnh màn hình xuống tâm xe
				local mainPts = jag(Vector2.new(X0 + rnd(-22, 22), -30), Vector2.new(X0 + rnd(-10, 10), endY), 0.16, 4)
				drawLightningTree(boltLayer, mainPts, 7, 2, Vector2.new(X0, Y0), true)
				-- 2) Tia sét phụ song song đánh chéo nhẹ xuống viền xe
				if reach > 0.5 then
					local sidePts = jag(Vector2.new(X0 + (math.random() < 0.5 and -1 or 1) * rnd(90, 220), -30), Vector2.new(X0, Y0), 0.2, 4)
					drawLightningTree(boltLayer, sidePts, 3.5, 1, Vector2.new(X0, Y0), true)
				end
			end
			local amp = 8 + 16 * math.clamp(bt / BOLT_T, 0, 1)
			L.Position = UDim2.fromOffset(rnd(-amp, amp), rnd(-amp, amp))
		elseif #boltLayer:GetChildren() > 0 then
			boltLayer:ClearAllChildren()
		end

		-- PHA 3: BÙNG NỔ & VỠ 24 MẢNH KÍNH
		if s >= 0 then
			if s < 2.0 then
				blk.Visible = true
				blk.BackgroundTransparency = s > 1.5 and sm((s - 1.5) / 0.5) or 0.12
			else
				blk.Visible = false
			end
			if s < 0.34 then
				local fk = s / 0.34
				flash.Visible = true
				flash.BackgroundColor3 = WHITE:Lerp(RED, fk * 0.45)
				flash.BackgroundTransparency = fk * 0.92
				if s - lastStar > 0.06 then
					lastStar = s
					local R = M * (0.18 + 0.52 * fk)
					for i, sp in ipairs(spikes) do
						local a = i / #spikes * 6.283 + rnd(-0.04, 0.04)
						local len = R * ((i % 2 == 0) and rnd(0.75, 1.35) or rnd(0.35, 0.6))
						sp.Visible = true
						setSeg(sp, Vector2.new(X0, Y0), Vector2.new(X0 + math.cos(a) * len, Y0 + math.sin(a) * len * 0.75), R * 0.032)
					end
				end
			else
				flash.Visible = false
				for _, sp in ipairs(spikes) do sp.Visible = false end
			end

			-- 2 Sóng xung kích tròn phóng to
			if s < 1.1 then
				local p1 = eo(math.min(1, s / 0.85))
				wave1.Visible = true
				wave1.Size = UDim2.fromOffset(40 + M * 1.15 * p1, 40 + M * 1.15 * p1)
				wave1St.Transparency = sm(s / 0.85)
				wave1St.Thickness = 9 * (1 - p1) + 1
				if s > 0.12 then
					local p2 = eo(math.min(1, (s - 0.12) / 0.9))
					wave2.Visible = true
					wave2.Size = UDim2.fromOffset(40 + M * 1.0 * p2, 40 + M * 1.0 * p2)
					wave2St.Transparency = sm((s - 0.12) / 0.9)
					wave2St.Thickness = 6 * (1 - p2) + 1
				end
			else
				wave1.Visible = false
				wave2.Visible = false
			end

			if s < 1.55 then
				shatterCar(s)
			elseif tiles then
				for _, o in ipairs(tiles) do o.g:Destroy() end
				tiles = nil
			end

			if s < 1.75 then
				local die = sm((s - 0.65) / 1.1)
				nova.Visible = true
				nova.GroupTransparency = die
				gcS.Scale = 0.25 + 0.9 * eo(math.min(1, s / 0.3)) - 0.7 * die
				local j = 14 * (1 - die)
				gc.Position = UDim2.fromOffset(X0 + rnd(-j, j), Y0 + rnd(-j, j))
				if not glassShards then
					glassShards = {}
					for i = 1, 34 do
						local sz = rnd(8, 26)
						local f = new("Frame", {
							AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = (i % 2 == 0) and RED or WHITE,
							BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 13,
							Size = UDim2.fromOffset(sz, sz * rnd(0.35, 0.9)), Position = UDim2.fromOffset(X0, Y0), Rotation = rnd(0, 360),
						}, L)
						stroke(f, 1.2, 0.25, WHITE)
						local a, sp = rnd(0, 6.283), rnd(450, 1300) * (M / 800)
						glassShards[i] = { f = f, r = f.Rotation, vx = math.cos(a) * sp, vy = math.sin(a) * sp - 180, vr = rnd(-550, 550) }
					end
				end
				for _, o in ipairs(glassShards) do
					o.f.Position = UDim2.fromOffset(X0 + o.vx * s, Y0 + o.vy * s + 480 * s * s)
					o.f.Rotation = o.r + o.vr * s
					o.f.BackgroundTransparency = 0.45 + 0.55 * sm(s / 1.45)
				end
				local amp = 26 * (1 - die) * (1 - die)
				L.Position = UDim2.fromOffset(rnd(-amp, amp), rnd(-amp, amp))
			else
				nova.Visible = false
				L.Position = UDim2.new()
			end

			-- PHA 4: HỘI TỤ HẠT BEZIER -> HIỆN COCKPIT MENU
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
						p.sz = rnd(6, 14)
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
					p.f.BackgroundTransparency = 0.2 + 0.8 * e
				end
				if a >= 0.98 then break end
			end
		end

		RunService.RenderStepped:Wait()
	end

	pcall(function() skipBtn:Destroy() end)
	pcall(function() L:Destroy() end)
	introDim = nil

	if skipped then
		content.Parent = flat
		win.Visible = false
		shell.Visible = false
		minimized, busy, expanding = true, false, false
		logo.Position = UDim2.fromOffset(lcx, lcy)
		logoScale.Scale = 1
		logoImg.ImageTransparency = 0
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
-- 7. VÒNG LẶP RENDERSTEPPED: BLUR, SPRING, PARALLAX & ORBIT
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

	if shell.Visible then
		local m, v = UIS:GetMouseLocation(), vp()
		local nx, ny = ((m.X / v.X) - 0.5) * 2, ((m.Y / v.Y) - 0.5) * 2
		local br = math.sin(t * 1.45)
		carImg.Size = UDim2.fromScale(ZOOM + br * 0.01, ZOOM + br * 0.01)
		carImg.Position = UDim2.new(0.54, -nx * 12, 0.5, -ny * 8 + math.cos(t * 1.45) * 2.5)

		hlRight.Rotation = math.sin(t * 0.8) * 4
		hlLeft.Rotation = -math.sin(t * 0.8) * 4

		uiWind.v = uiWind.v + (36 * (uiWind.pull - uiWind.w) - 12 * uiWind.v) * sDt
		uiWind.w = uiWind.w + uiWind.v * sDt
		for _, o in ipairs(embers) do
			o.x = (o.x + (o.vx + uiWind.w * 480 * o.depth) * sDt + 30) % (BW + 60) - 30
			o.y = (o.y + o.vy * o.depth * sDt + 30) % (BH + 60) - 30
			o.f.Position = UDim2.fromOffset(o.x, o.y)
			o.f.BackgroundTransparency = math.clamp(0.72 - 0.45 * o.depth, 0.1, 0.85)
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
		logoGrad1.Rotation = (t * 115) % 360
		logoGrad2.Rotation = -(t * 65) % 360
	end
end)

if AUTO_SKIP then
	busy = false
	logo.Visible = true
	task.delay(0.15, expand)
else
	task.spawn(runIntro)
end
