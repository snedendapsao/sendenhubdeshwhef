local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local Stats        = game:GetService("Stats")
local Lighting     = game:GetService("Lighting")
local lp           = Players.LocalPlayer

local UI_NAME   = "SendenCockpit_UI"
local AUTO_SKIP = false -- false = chạy full intro tia sét + vỡ kính; true = bỏ qua intro, morph mở thẳng

-- =========================================================
-- 1. TẢI & CACHE ẢNH TỪ GITHUB REPO CỦA BẠN (KIỂU DXZ)
-- =========================================================
local BASE_URL = "https://raw.githubusercontent.com/snedendapsao/sendenhubdeshwhef/main/"
local IMG_FILES = {
	car  = "0ff0fcb3-0e6c-4ade-8efa-b695551f6c46.jpg",
	logo = "1aac27b2-15eb-4438-956b-18960c2c885f.jpg",
}

local SendenAsset
do
	local CACHE_VER = "v1"
	local env = (getgenv and getgenv()) or _G
	local mem = env.Senden_ImgMem or {}
	env.Senden_ImgMem = mem

	local function validImg(b)
		return type(b) == "string" and #b > 64 and (b:sub(1, 4) == "\137PNG" or b:sub(1, 2) == "\255\216")
	end
	local function fetchBytes(key, filename)
		if mem[key] then return mem[key] end
		local cf = "Senden_c_" .. CACHE_VER .. "_" .. key .. ".jpg"
		local okc, d = pcall(function()
			if isfile and readfile and isfile(cf) then return readfile(cf) end
		end)
		if okc and validImg(d) then mem[key] = d; return d end
		local okh, body = pcall(function() return game:HttpGet(BASE_URL .. filename) end)
		if okh and validImg(body) then
			mem[key] = body
			pcall(function() if writefile then writefile(cf, body) end end)
			return body
		end
		return nil
	end
	function SendenAsset(key)
		local ok, id = pcall(function()
			local getA = getcustomasset or getsynasset
			if not getA then return nil end
			local cf = "Senden_c_" .. CACHE_VER .. "_" .. key .. ".jpg"
			if not (isfile and isfile(cf)) then
				local b = fetchBytes(key, IMG_FILES[key])
				if not b then return nil end
			end
			return getA(cf)
		end)
		return (ok and id) or ""
	end
	-- Prefetch song song ngay lúc vừa execute
	for k, fn in pairs(IMG_FILES) do
		task.spawn(fetchBytes, k, fn)
	end
end

local CAR_ASSET  = SendenAsset("car")
local LOGO_ASSET = SendenAsset("logo")

-- Dọn UI cũ
pcall(function()
	local p = (gethui and gethui()) or game:GetService("CoreGui")
	if p:FindFirstChild(UI_NAME) then p[UI_NAME]:Destroy() end
	if Lighting:FindFirstChild("Senden_Blur") then Lighting.Senden_Blur:Destroy() end
end)

-- =========================================================
-- 2. HELPERS & THEME RACING CARBON-RED
-- =========================================================
local WHITE  = Color3.new(1, 1, 1)
local BLACK  = Color3.new(0, 0, 0)
local TXT    = Color3.fromRGB(245, 245, 248)
local DIM    = Color3.fromRGB(145, 140, 148)
local RED    = Color3.fromRGB(255, 42, 58)
local CARBON = Color3.fromRGB(14, 12, 14)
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
	stroke(f, 1.2, 0.55, stCol or Color3.fromRGB(255, 70, 82))
	new("UIGradient", {
		Rotation = 115, Color = ColorSequence.new(Color3.fromRGB(32, 18, 22), Color3.fromRGB(10, 10, 12)),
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

-- Helper vẽ đoạn thẳng & tia sét ziczac jag()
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

-- =========================================================
-- 3. SCREENGUI, BLUR & SHELL CHÍNH
-- =========================================================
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

local BW, BH, SIDE_W, LOGO = 860, 490, 204, 76
local function vp()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local V = vp()
local curScale = math.clamp(math.min(V.X / (BW + 40), V.Y / (BH + 40)), 0.35, 1.45)
local winX = (V.X - BW * curScale) / 2
local winY = (V.Y - BH * curScale) / 2
local lcx, lcy = LOGO / 2 + 22, V.Y - LOGO / 2 - 22

local minimized, busy, expanding = true, true, false
local introDim, dimK = nil, 0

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

local art = new("CanvasGroup", {
	Name = "art", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
}, bg)
local artCorner = corner(art, 18)

local ZOOM = 1.12
local carImg = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.54, 0.5), Size = UDim2.fromScale(ZOOM, ZOOM),
	BackgroundTransparency = 1, Image = CAR_ASSET, ScaleType = Enum.ScaleType.Crop,
	ImageColor3 = Color3.fromRGB(235, 235, 235), ZIndex = 1,
}, art)

local artMask = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 6, 8), BorderSizePixel = 0, ZIndex = 2 }, art)
new("UIGradient", {
	Rotation = 0,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.35, 0.25),
		NumberSequenceKeypoint.new(1, 0.58),
	}),
}, artMask)

local sweep = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.6, 1.6),
	BackgroundColor3 = WHITE, BackgroundTransparency = 0, BorderSizePixel = 0, Rotation = 25, ZIndex = 3,
}, art)
local sweepGrad = new("UIGradient", {
	Offset = Vector2.new(-1.2, 0),
	Color = ColorSequence.new(RED, WHITE, RED),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(0.5, 0.78), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
	}),
}, sweep)

local speedLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 4 }, art)
local streaks = {}
for i = 1, 14 do
	local depth = 0.4 + math.random() * 0.6
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(math.floor(35 + depth * 95), math.max(1, math.floor(depth * 2))),
		BackgroundColor3 = (i % 3 == 0) and WHITE or RED, BorderSizePixel = 0,
	}, speedLayer)
	corner(f, 99)
	new("UIGradient", { Transparency = seq2(1, 0.2) }, f)
	streaks[i] = { f = f, depth = depth, x = math.random(0, BW), y = math.random(40, BH - 20), vx = 180 + depth * 340 }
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
		BackgroundColor3 = Color3.fromRGB(12, 10, 12), BackgroundTransparency = 0.18, BorderSizePixel = 0, ZIndex = 6,
	}, content)
	corner(sidebar, 14)
	stroke(sidebar, 1.2, 0.5, Color3.fromRGB(255, 65, 75))

	local brandLogo = new("ImageLabel", {
		Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Color3.fromRGB(24, 12, 14), BackgroundTransparency = (LOGO_ASSET ~= "" and 1 or 0),
		Image = LOGO_ASSET, ScaleType = Enum.ScaleType.Fit,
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

	-- Trang Dashboard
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
		Text = "Smooth Morph Shell · Cockpit Layout", Font = FONT, TextSize = 12, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left,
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
		{ title = "RANK",        val = "-",       pct = 0.0,  col = Color3.fromRGB(255, 105, 115) },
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
-- 5. NÚT LOGO RADAR + EXPAND / COLLAPSE MORPH + SWEEP + SPARKS
-- =========================================================
local logo = new("Frame", {
	Name = "logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(lcx, lcy), Size = UDim2.fromOffset(LOGO, LOGO),
	BackgroundColor3 = Color3.fromRGB(16, 8, 10), BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false, Active = true, ZIndex = 40,
}, gui)
corner(logo, 99)
local logoScale = new("UIScale", { Scale = 1 }, logo)
local radarStroke = stroke(logo, 2.2, 0.05, WHITE)
local radarGrad = new("UIGradient", {
	Color = ColorSequence.new(RED, Color3.fromRGB(40, 10, 14), RED),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 0) }),
}, radarStroke)
local logoImg = new("ImageLabel", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = LOGO_ASSET, ScaleType = Enum.ScaleType.Fit,
}, logo)
corner(logoImg, 99)

local function triggerSweep()
	sweepGrad.Offset = Vector2.new(-1.2, 0)
	tw(sweepGrad, 0.75, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
end

local function spawnRimSparks()
	task.spawn(function()
		pcall(function()
			local fxg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 31, Active = false }, gui)
			local sx, sy, sw, sh = winX, winY, BW * curScale, BH * curScale
			local emb = {}
			for i = 1, 32 do
				emb[i] = {
					f = new("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = (i % 3 == 0) and WHITE or RED, BorderSizePixel = 0 }, fxg),
					x = sx + rnd(0, sw), y = sy + rnd(0, sh), vx = rnd(-55, 55), vy = rnd(-80, 35),
				}
				corner(emb[i].f, 99)
			end
			local arcs, nx, last, s0 = {}, 0, os.clock(), os.clock()
			while gui.Parent do
				local n = os.clock()
				local s = n - s0
				local dt = math.min(0.05, n - last)
				last = n
				if s > 1.25 then break end
				if s > nx then
					nx = s + 0.065
					for _, f in ipairs(arcs) do f:Destroy() end
					arcs = {}
					for _ = 1, 5 do
						local top, a, e = math.random() < 0.6, rnd(0, 0.85), math.random() < 0.5 and 0 or 1
						local prev
						for i = 0, 10 do
							local kq = a + i * 0.015
							local p = Vector2.new(sx + (top and kq * sw or e * sw) + rnd(-8, 8), sy + (top and e * sh or kq * sh) + rnd(-8, 8))
							if prev then arcs[#arcs + 1] = seg(fxg, prev, p, 1.6, Color3.fromRGB(255, 130, 140), 0, 1) end
							prev = p
						end
					end
				end
				for _, f in ipairs(arcs) do f.BackgroundTransparency = s / 1.25 end
				for _, p in ipairs(emb) do
					p.vy = p.vy + 220 * dt
					p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
					p.f.Position = UDim2.fromOffset(p.x, p.y)
					p.f.BackgroundTransparency = s / 1.25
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
-- 6. INTRO TIA SÉT & VỠ KÍNH BÙNG NỔ (KHI AUTO_SKIP = false)
-- =========================================================
local function runIntro()
	local V0 = vp()
	local k = math.min(V0.X / 960, V0.Y / 540)
	local M = math.max(V0.X, V0.Y)
	local X0, Y0 = V0.X / 2, V0.Y * 0.52

	-- Cập nhật lại asset nếu prefetch vừa xong
	if CAR_ASSET == "" then CAR_ASSET = SendenAsset("car"); carImg.Image = CAR_ASSET end
	if LOGO_ASSET == "" then LOGO_ASSET = SendenAsset("logo"); logoImg.Image = LOGO_ASSET end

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

	-- Loading Screen (Logo tròn bên trái + Thanh % bên phải)
	local glows = {}
	for i, s in ipairs({ 360, 270, 190 }) do
		local g = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(250, 270), Size = UDim2.fromOffset(s, s),
			BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
		}, stage)
		corner(g, 99)
		glows[i] = g
	end
	local ldLogo = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(250, 270), Size = UDim2.fromOffset(180, 180),
		BackgroundColor3 = Color3.fromRGB(18, 10, 12), BackgroundTransparency = 1, Image = LOGO_ASSET, ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Fit, ZIndex = 4,
	}, stage)
	corner(ldLogo, 99)
	local ldStroke = stroke(ldLogo, 2.5, 1, RED)

	local ldTitle = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(420, 175), Size = UDim2.fromOffset(440, 68),
		Text = 'SENDEN <font color="rgb(255,42,58)">HUB</font>', RichText = true, Font = FONTB, TextSize = 54,
		TextColor3 = WHITE, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldSub = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(420, 246), Size = UDim2.fromOffset(440, 22),
		Text = "L O A D I N G", Font = FONT, TextSize = 14, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldTrack = new("Frame", {
		Position = UDim2.fromOffset(420, 290), Size = UDim2.fromOffset(380, 7),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3,
	}, stage)
	corner(ldTrack, 99)
	local ldFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4 }, ldTrack)
	corner(ldFill, 99)
	local ldMsg = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(420, 306), Size = UDim2.fromOffset(260, 20),
		Text = "Khởi tạo", Font = FONT, TextSize = 13, TextColor3 = DIM, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, stage)
	local ldPct = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(700, 305), Size = UDim2.fromOffset(100, 20),
		Text = "0%", Font = FONTB, TextSize = 15, TextColor3 = WHITE, TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3,
	}, stage)

	-- Thẻ Siêu xe ở giữa màn hình chuẩn bị bị sét đánh vỡ
	local fw = math.floor(math.min(V0.X * 0.84, V0.Y * 0.78 * 16 / 9))
	local fh = math.floor(fw * 9 / 16)
	local fx, fy = math.floor((V0.X - fw) / 2), math.floor((V0.Y - fh) / 2)
	local carCard = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx + fw / 2, fy + fh / 2), Size = UDim2.fromOffset(fw, fh),
		BackgroundTransparency = 1, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 5, Visible = false,
	}, L)
	local carPop = new("UIScale", { Scale = 0.92 }, carCard)
	corner(carCard, 22)
	local carEdge = stroke(carCard, 2, 0.4, RED)
	local carArt = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(14, 8, 10), BorderSizePixel = 0 }, carCard)
	new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = CAR_ASSET, ScaleType = Enum.ScaleType.Crop }, carArt)
	local redFlashOverlay = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 6 }, carCard)

	-- Lớp sét, chớp, tia nổ & 24 mảnh vỡ kính
	local blk = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BorderSizePixel = 0, Visible = false, ZIndex = 2, Active = false }, L)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 11, Active = false }, L)
	local BS, BR, ARC = {}, {}, {}
	for i = 1, 20 do BS[i] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 9 }, L) end
	for i = 1, 10 do
		BR[i] = {}
		for n = 1, 4 do BR[i][n] = seg(L, Vector2.new(), Vector2.new(10, 0), 3, WHITE, 0, 9); BR[i][n].Visible = false end
	end
	for i = 1, 8 do
		ARC[i] = {}
		for n = 1, 7 do ARC[i][n] = seg(L, Vector2.new(), Vector2.new(10, 0), 4, (n % 2 == 0) and WHITE or RED, 0, 12); ARC[i][n].Visible = false end
	end
	local spikes = {}
	for i = 1, 36 do spikes[i] = seg(L, Vector2.new(), Vector2.new(10, 0), 6, (i % 2 == 0) and WHITE or RED, 0, 8); spikes[i].Visible = false end

	-- Quả cầu năng lượng đỏ-cam-trắng (Supernova)
	local nova = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 7 }, L)
	local gc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(X0, Y0), Size = UDim2.fromOffset(2, 2), BackgroundTransparency = 1 }, nova)
	local gcS = new("UIScale", { Scale = 1 }, gc)
	for i, d in ipairs({
		{ 0.72, Color3.fromRGB(130, 12, 24), 0.35 },
		{ 0.48, Color3.fromRGB(255, 42, 58), 0.1 },
		{ 0.30, Color3.fromRGB(255, 160, 120), 0 },
		{ 0.16, Color3.fromRGB(255, 250, 245), 0 },
	}) do
		local c = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(1, 1),
			Size = UDim2.fromOffset(d[1] * 2 * M, d[1] * 2 * M), BackgroundColor3 = d[2], BackgroundTransparency = d[3], BorderSizePixel = 0, ZIndex = i,
		}, gc)
		corner(c, 99)
	end

	-- Mảnh kính vỡ 6x4 của carCard + hạt hội tụ Bezier
	local tiles, glassShards, pts = nil, nil, {}
	for i = 1, 48 do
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
					local sp = (420 + 1150 * (1 - math.min(1, d / D))) * rnd(0.75, 1.25)
					local tg = new("CanvasGroup", {
						AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx + cx, fy + cy),
						Size = UDim2.fromOffset(tw_ + 1, th_ + 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 9,
					}, L)
					local ts = new("UIScale", { Scale = 1 }, tg)
					local cl = carArt:Clone()
					cl.Position = UDim2.fromOffset(-x1, -y1)
					cl.Size = UDim2.fromOffset(fw, fh)
					cl.Parent = tg
					stroke(tg, 1.4, 0.3, RED)
					tiles[#tiles + 1] = { g = tg, sc = ts, cx = cx, cy = cy, vx = dx / d * sp, vy = dy / d * sp - 90, rot = rnd(-5, 5) }
				end
			end
		end
		local al = 1 - sm((s - 0.35) / 1.15)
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

	-- Mốc thời gian Intro
	local TL, CARD_T, BOLT_T = 3.2, 1.7, 1.35
	local TH = TL + CARD_T + BOLT_T
	local msgs = { { 0, "Khởi tạo" }, { 30, "Nạp giao diện" }, { 65, "Tải tài nguyên" }, { 92, "Sẵn sàng" } }
	local t0, lastBr, lastArc, lastStar, ptsInit, assembling = os.clock(), -1, -1, -1, false, false

	while gui.Parent do
		if skipped then break end
		local t = os.clock() - t0

		-- Pha 1: Loading
		if t < TL + 0.4 then
			local pu = math.clamp((t - 0.2) / (TL - 0.2), 0, 1)
			local pg = 100 * (0.85 * pu + 0.15 * sm(pu))
			local al = sm(t / 0.45) * (1 - sm((t - TL) / 0.35))
			ldLogo.ImageTransparency = 1 - al
			ldLogo.Size = UDim2.fromOffset(180 + math.sin(t * 2.5) * 6, 180 + math.sin(t * 2.5) * 6)
			ldStroke.Transparency = 1 - 0.85 * al
			for i, g in ipairs(glows) do g.BackgroundTransparency = 1 - (0.04 + 0.02 * i) * al end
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

		-- Pha 2: Thẻ Siêu xe hiện lên + Sét đánh
		if ct >= 0 and s < 0.25 then
			local ca = sm(ct / 0.4)
			carCard.Visible = true
			carCard.GroupTransparency = 1 - ca
			carPop.Scale = 0.92 + 0.08 * ca
			local intens = (bt > 0) and math.clamp(bt / BOLT_T, 0, 1) or 0
			carEdge.Transparency = 0.45 - 0.4 * intens
			redFlashOverlay.BackgroundTransparency = 1 - 0.28 * intens * (0.5 + 0.5 * math.sin(t * 28))
		end

		if bt >= 0 and s < 0.25 then
			local grow = sm(bt / 0.14)
			local bh = fy + fh + 16
			local sh = bh * grow / #BS
			for n, f in ipairs(BS) do
				f.Visible = true
				f.BackgroundColor3 = WHITE:Lerp(RED, 0.35 + 0.4 * math.sin(bt * 24 + n))
				f.Position = UDim2.fromOffset(X0, (n - 1) * sh)
				f.Size = UDim2.fromOffset(fw * 0.9 * rnd(0.92, 1.08), sh + 2)
			end
			if bt - lastBr > 0.12 then
				lastBr = bt
				for bi, br in ipairs(BR) do
					local side = (bi % 2 == 0) and -1 or 1
					local a0 = Vector2.new(X0 + side * fw * 0.42 * rnd(0.7, 1.0), rnd(0, bh) * grow)
					local b0 = a0 + Vector2.new(side * V0.X * rnd(0.1, 0.38), rnd(-0.1, 0.25) * V0.Y)
					local ptsJ = jag(a0, b0, 0.45, 2)
					for n, f in ipairs(br) do
						if ptsJ[n + 1] then f.Visible = true; setSeg(f, ptsJ[n], ptsJ[n + 1], rnd(2.5, 5)) else f.Visible = false end
					end
				end
			end
			local amp = 8 + 14 * math.clamp(bt / BOLT_T, 0, 1)
			L.Position = UDim2.fromOffset(rnd(-amp, amp), rnd(-amp, amp))
		else
			for _, f in ipairs(BS) do f.Visible = false end
			for _, br in ipairs(BR) do for _, f in ipairs(br) do f.Visible = false end end
		end

		-- Pha 3: Vụ nổ + 24 mảnh vỡ siêu xe + Tia sét nổ
		if s >= 0 then
			if s < 2.2 then
				blk.Visible = true
				blk.BackgroundTransparency = s > 1.7 and sm((s - 1.7) / 0.5) or 0.15
			else
				blk.Visible = false
			end
			if s < 0.38 then
				local fk = s / 0.38
				flash.Visible = true
				flash.BackgroundColor3 = WHITE:Lerp(RED, fk * 0.45)
				flash.BackgroundTransparency = fk * 0.92
				if s - lastStar > 0.07 then
					lastStar = s
					local R = M * (0.16 + 0.5 * fk)
					for i, sp in ipairs(spikes) do
						local a = i / #spikes * 6.283 + rnd(-0.05, 0.05)
						local len = R * ((i % 2 == 0) and rnd(0.7, 1.4) or rnd(0.35, 0.6))
						sp.Visible = true
						setSeg(sp, Vector2.new(X0, Y0), Vector2.new(X0 + math.cos(a) * len, Y0 + math.sin(a) * len * 0.75), R * 0.06)
					end
				end
			else
				flash.Visible = false
				for _, sp in ipairs(spikes) do sp.Visible = false end
			end

			if s >= 0.05 and s < 1.65 then
				shatterCar(s - 0.05)
			elseif s >= 1.65 and tiles then
				for _, o in ipairs(tiles) do o.g:Destroy() end
				tiles = nil
			end

			if s < 1.85 then
				local die = sm((s - 0.7) / 1.15)
				nova.Visible = true
				nova.GroupTransparency = die
				gcS.Scale = 0.3 + 0.9 * eo(math.min(1, s / 0.35)) - 0.7 * die
				local j = 14 * (1 - die)
				gc.Position = UDim2.fromOffset(X0 + rnd(-j, j), Y0 + rnd(-j, j))
				if s - lastArc > 0.07 and s < 1.4 then
					lastArc = s
					for _, arc in ipairs(ARC) do
						local a, len = rnd(0, 6.283), M * rnd(0.35, 0.85)
						local ptsJ = jag(Vector2.new(X0, Y0), Vector2.new(X0 + math.cos(a) * len, Y0 + math.sin(a) * len * 0.75), 0.45, 3)
						for n, f in ipairs(arc) do
							if ptsJ[n + 1] then f.Visible = true; setSeg(f, ptsJ[n], ptsJ[n + 1], rnd(3, 7)) else f.Visible = false end
						end
					end
				elseif s >= 1.4 then
					for _, arc in ipairs(ARC) do for _, f in ipairs(arc) do f.Visible = false end end
				end
				if not glassShards then
					glassShards = {}
					for i = 1, 32 do
						local sz = rnd(8, 26)
						local f = new("Frame", {
							AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = (i % 2 == 0) and RED or WHITE,
							BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 13,
							Size = UDim2.fromOffset(sz, sz * rnd(0.35, 0.9)), Position = UDim2.fromOffset(X0, Y0), Rotation = rnd(0, 360),
						}, L)
						local a, sp = rnd(0, 6.283), rnd(450, 1300) * (M / 800)
						glassShards[i] = { f = f, r = f.Rotation, vx = math.cos(a) * sp, vy = math.sin(a) * sp - 180, vr = rnd(-550, 550) }
					end
				end
				for _, o in ipairs(glassShards) do
					o.f.Position = UDim2.fromOffset(X0 + o.vx * s, Y0 + o.vy * s + 480 * s * s)
					o.f.Rotation = o.r + o.vr * s
					o.f.BackgroundTransparency = 0.45 + 0.55 * sm(s / 1.5)
				end
				local amp = 26 * (1 - die) * (1 - die)
				L.Position = UDim2.fromOffset(rnd(-amp, amp), rnd(-amp, amp))
			else
				nova.Visible = false
				for _, arc in ipairs(ARC) do for _, f in ipairs(arc) do f.Visible = false end end
				L.Position = UDim2.new()
			end

			-- Pha 4: Hạt tụ lại + Menu hiện dần ra
			if s >= 1.15 then
				if not ptsInit then
					ptsInit, assembling = true, true
					shell.Size = UDim2.fromOffset(BW, BH)
					uiScale.Scale = curScale
					shell.Position = UDim2.fromOffset(winX, winY)
					bgCorner.CornerRadius = UDim.new(0, 18)
					artCorner.CornerRadius = UDim.new(0, 18)
					content.Parent = win
					win.GroupTransparency = 1
					win.Visible = true
					shell.Visible = true
					tw(win, 0.9, { GroupTransparency = 0 })

					local sx, sy, sw, sh = winX, winY, BW * curScale, BH * curScale
					for _, p in ipairs(pts) do
						p.sx, p.sy = X0 + rnd(-50, 50), Y0 + rnd(-50, 50)
						p.tx, p.ty = sx + rnd(0, sw), sy + rnd(0, sh)
						p.cx, p.cy = rnd(0, V0.X), rnd(0, V0.Y)
						p.sz = rnd(5, 13)
						p.dur = rnd(0.55, 0.9)
					end
				end
				local a = s - 1.15
				for _, p in ipairs(pts) do
					local kq = math.clamp(a / p.dur, 0, 1)
					local e = sm(kq)
					local uu = 1 - e
					p.f.Visible = kq < 1
					p.f.Position = UDim2.fromOffset(
						uu * uu * p.sx + 2 * uu * e * p.cx + e * e * p.tx,
						uu * uu * p.sy + 2 * uu * e * p.cy + e * e * p.ty
					)
					p.f.Size = UDim2.fromOffset(p.sz * (1.2 - 0.6 * e), p.sz * (1.2 - 0.6 * e))
					p.f.BackgroundTransparency = 0.25 + 0.75 * e
				end
				if a >= 1.05 then break end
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
-- 7. RENDERSTEPPED CHÍNH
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
		carImg.Size = UDim2.fromScale(ZOOM + math.sin(t * 1.4) * 0.01, ZOOM + math.sin(t * 1.4) * 0.01)
		carImg.Position = UDim2.new(0.54, -nx * 12, 0.5, -ny * 8 + math.cos(t * 1.4) * 2.5)
		for _, s in ipairs(streaks) do
			s.x = s.x + s.vx * sDt
			if s.x > BW + 140 then s.x = -140; s.y = math.random(40, BH - 20) end
			s.f.Position = UDim2.fromOffset(s.x, s.y)
			s.f.BackgroundTransparency = math.clamp(0.85 - 0.45 * s.depth, 0.25, 0.9)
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

	if logo.Visible then radarGrad.Rotation = (t * 95) % 360 end
end)

-- Khởi chạy
if AUTO_SKIP then
	busy = false
	logo.Visible = true
	task.delay(0.15, expand)
else
	task.spawn(runIntro)
end
