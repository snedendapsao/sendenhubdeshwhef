local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local Lighting     = game:GetService("Lighting")
local lp           = Players.LocalPlayer

local UI_NAME = "SendenHub_UI"

-- =========================================================
-- 1. NẠP ẢNH (Ưu tiên file local trong workspace, chưa có thì tải)
-- =========================================================
local function loadImg(fileName, url)
	local ok, id = pcall(function()
		local getAsset = getcustomasset or getsynasset
		if not getAsset then return nil end
		if not (isfile and isfile(fileName)) and url and url ~= "" then
			local body = game:HttpGet(url)
			if writefile and type(body) == "string" and #body > 64 then
				writefile(fileName, body)
			end
		end
		if isfile and isfile(fileName) then
			return getAsset(fileName)
		end
	end)
	return (ok and id) or ""
end

local CAR_ASSET  = loadImg("senden_car_bg.jpg", "") -- điền link raw ảnh xe nếu chưa có file local
local LOGO_ASSET = loadImg("senden_logo.png",   "") -- điền link raw logo SENDEN HUB

-- Dọn UI cũ khi execute lại
pcall(function()
	local parent = (gethui and gethui()) or game:GetService("CoreGui")
	if parent:FindFirstChild(UI_NAME) then parent[UI_NAME]:Destroy() end
	if Lighting:FindFirstChild("Senden_Blur") then Lighting.Senden_Blur:Destroy() end
end)

-- =========================================================
-- 2. HELPERS & THEME ĐỎ-ĐEN GLASSMORPHISM
-- =========================================================
local WHITE = Color3.new(1, 1, 1)
local TXT   = Color3.fromRGB(246, 246, 250)
local DIM   = Color3.fromRGB(162, 152, 158)
local RED   = Color3.fromRGB(255, 48, 62)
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
		Thickness = thick, Transparency = transp,
		Color = col or Color3.fromRGB(255, 85, 95),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, p)
end
local function seq2(a, b)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local function seq3(a, b, c)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.6, b), NumberSequenceKeypoint.new(1, c),
	})
end
local function tw(obj, t, props, style)
	local tween = TweenService:Create(obj, TweenInfo.new(t, style or QUINT, Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end
local function glass(parent, x, y, w, h, r, stCol)
	local f = new("Frame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0, BorderSizePixel = 0,
	}, parent)
	corner(f, r or 16)
	stroke(f, 1.4, 0.65, stCol or Color3.fromRGB(255, 110, 120))
	new("UIGradient", { Rotation = 90, Transparency = seq2(0.88, 0.97) }, f)
	return f
end
local function frost(f)
	f.BackgroundColor3 = Color3.fromRGB(20, 14, 16)
	local g = f:FindFirstChildOfClass("UIGradient")
	if g then g.Transparency = seq2(0.28, 0.45) end
end
local function isPress(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function v2(pos) return Vector2.new(pos.X, pos.Y) end
local function track(startInput, onMove, onEnd)
	local isTouch = startInput.UserInputType == Enum.UserInputType.Touch
	local c1, c2, finished, lastPos = nil, nil, false, v2(startInput.Position)
	local function finish()
		if finished then return end
		finished = true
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

-- =========================================================
-- 3. SCREENGUI, BLUR, SHELL & DUAL CONTAINER (flat / win)
-- =========================================================
local gui = new("ScreenGui", {
	Name = UI_NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end

local dimmer = new("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0, Active = false,
}, gui)
local blurFx = new("BlurEffect", { Name = "Senden_Blur", Size = 0 }, Lighting)

local BW, BH, PAGE_W = 846, 476, 732
local LOGO = 82
local function vp()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local V = vp()
local curScale = math.clamp(math.min(V.X / (BW + 40), V.Y / (BH + 40)), 0.35, 1.45)
local winX = (V.X - BW * curScale) / 2
local winY = (V.Y - BH * curScale) / 2
local lcx, lcy = LOGO / 2 + 18, V.Y - LOGO / 2 - 18

local minimized, busy, expanding = true, false, false
local uiWind = { w = 0, v = 0, pull = 0 }

local shell = new("Frame", {
	Name = "shell", Size = UDim2.fromOffset(BW, BH), Position = UDim2.fromOffset(winX, winY),
	BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 5,
}, gui)
local uiScale = new("UIScale", { Scale = curScale }, shell)

local bg = new("Frame", {
	Name = "bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(14, 10, 12),
	BorderSizePixel = 0, Active = true,
}, shell)
local bgCorner = corner(bg, 30)
local bgStroke = stroke(bg, 1.5, 0.25, RED)

-- Nền động Siêu xe + Tàn lửa
local art = new("CanvasGroup", {
	Name = "art", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
}, bg)
local artCorner = corner(art, 30)

local ZOOM = 1.12
local carImg = new("ImageLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(ZOOM, ZOOM),
	BackgroundTransparency = 1, Image = CAR_ASSET, ScaleType = Enum.ScaleType.Crop,
	ImageColor3 = Color3.fromRGB(220, 220, 220), ZIndex = 1,
}, art)
-- Phủ tối nhẹ giữ độ tương phản chữ
new("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 4, 6),
	BackgroundTransparency = 0.42, BorderSizePixel = 0, ZIndex = 2,
}, art)

local shardLayer = new("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3,
}, art)
local embers = {}
for i = 1, 22 do
	local depth = 0.35 + math.random() * 0.65
	local sz = math.floor(3 + depth * 5)
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(sz, sz),
		BackgroundColor3 = (i % 4 == 0) and WHITE or RED, BorderSizePixel = 0,
	}, shardLayer)
	corner(f, 99)
	embers[i] = {
		f = f, depth = depth, x = math.random(0, BW), y = math.random(0, BH),
		vx = math.random(10, 32), vy = -math.random(8, 24),
	}
end

-- Dual container: flat (sắc nét) <-> win (fade khi morph)
local flat = new("Frame", { Name = "flat", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, shell)
local win  = new("CanvasGroup", { Name = "win", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, shell)
local chrome = new("Frame", { Name = "chrome", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10 }, shell)
local content = new("Frame", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset((BW - PAGE_W) / 2, 14), Size = UDim2.fromOffset(PAGE_W, 432),
}, flat)

-- =========================================================
-- 4. THANH LÒ XO (SPRING PILL) GIỐNG DXZ HUB
-- =========================================================
local Pill, activePills = {}, {}
Pill.__index = Pill
function Pill.new(frame, o)
	o = o or {}
	return setmetatable({
		f = frame, a = { x = 0, v = 0, t = 0 }, b = { x = 0, v = 0, t = 0 },
		ka = 200, kb = 200, base = o.base or 0, thick = o.thick or 0, on = false,
	}, Pill)
end
function Pill:to(s, e, snap)
	local fwd = e > self.b.t or s > self.a.t
	self.a.t, self.b.t = s, e
	self.ka = fwd and 150 or 320
	self.kb = fwd and 320 or 150
	if snap then self.a.x, self.b.x, self.a.v, self.b.v = s, e, 0, 0; self:draw(); return end
	if not self.on then self.on = true; activePills[#activePills + 1] = self end
end
function Pill:draw()
	local w = math.max(4, self.b.x - self.a.x)
	local ext = math.max(0, w - (self.b.t - self.a.t))
	local thick = self.thick * (1 + math.min(0.16, ext / 260))
	local base = self.base - (thick - self.thick) / 2
	self.f.Position = UDim2.fromOffset(self.a.x, base)
	self.f.Size = UDim2.fromOffset(w, thick)
end
function Pill:step(dt)
	local done = true
	for _, pair in ipairs({ { self.a, self.ka }, { self.b, self.kb } }) do
		local o, k = pair[1], pair[2]
		o.v = o.v + (k * (o.t - o.x) - 2 * math.sqrt(k) * 0.6 * o.v) * dt
		o.x = o.x + o.v * dt
		if math.abs(o.t - o.x) > 0.2 or math.abs(o.v) > 3 then done = false end
	end
	if done then self.a.x, self.b.x = self.a.t, self.b.t end
	self:draw()
	return done
end

-- =========================================================
-- 5. NỘI DUNG 3 TAB TRỐNG (GIỐNG LAYOUT MẪU)
-- =========================================================
local pages = {}
local order = { home = 0, mod = 1, set = 2 }
for id in pairs(order) do
	pages[id] = new("CanvasGroup", {
		Name = id, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 74),
		Size = UDim2.fromOffset(PAGE_W, 356), Visible = (id == "home"), GroupTransparency = 0,
	}, content)
end

-- TAB 1: HOME (Hero Profile + 6 Glass Stat Cards)
do
	local home = pages.home
	local hero = glass(home, 0, 0, PAGE_W, 122, 22)
	hero.ClipsDescendants = true
	new("TextLabel", {
		BackgroundTransparency = 1, Text = "SENDEN", Font = FONTB, TextSize = 96, TextColor3 = RED, TextTransparency = 0.88,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 6), Size = UDim2.fromOffset(380, 120), Rotation = -6, ZIndex = 2,
	}, hero)

	local av = glass(hero, 20, 17, 88, 88, 99, RED)
	av.ZIndex = 3
	local avImg = new("ImageLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), ZIndex = 4,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. lp.UserId .. "&w=150&h=150",
	}, av)
	corner(avImg, 99)

	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(124, 18), Size = UDim2.fromOffset(470, 42),
		Text = lp.DisplayName, Font = FONTB, TextSize = 34, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5,
	}, hero)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(124, 62), Size = UDim2.fromOffset(470, 20),
		Text = "@" .. lp.Name, Font = FONT, TextSize = 15, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5,
	}, hero)
	local badge = new("Frame", {
		Position = UDim2.fromOffset(124, 88), Size = UDim2.fromOffset(168, 22),
		BackgroundColor3 = RED, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 5,
	}, hero)
	corner(badge, 99)
	stroke(badge, 1, 0.45, RED)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Text = "● SENDEN HUB · UI", Font = FONT, TextSize = 12, TextColor3 = TXT, ZIndex = 6,
	}, badge)

	local chips = {
		{ "PRESTIGE", "0",  RED },
		{ "LEVEL",    "0",  Color3.fromRGB(240, 240, 246) },
		{ "RANK",     "-",  Color3.fromRGB(255, 110, 120) },
		{ "GOLD",     "0",  RED },
		{ "GEMS",     "0",  Color3.fromRGB(240, 240, 246) },
		{ "MISSIONS", "0",  Color3.fromRGB(255, 110, 120) },
	}
	local cw = { 237, 237, 238 }
	for i, c in ipairs(chips) do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local x = 0; for k = 1, col do x = x + cw[k] + 10 end
		local W = cw[col + 1]
		local card = glass(home, x, 134 + row * 116, W, 106, 20, c[3])
		card.ClipsDescendants = true
		local tint = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = c[3], BorderSizePixel = 0, ZIndex = 1 }, card)
		corner(tint, 20)
		new("UIGradient", { Rotation = 35, Transparency = seq3(0.75, 0.94, 1) }, tint)
		new("TextLabel", {
			BackgroundTransparency = 1, Text = string.sub(c[1], 1, 1), Font = FONTB, TextSize = 110, TextColor3 = c[3], TextTransparency = 0.86,
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 4, 1, 28), Size = UDim2.fromOffset(110, 110), Rotation = -8, ZIndex = 2,
		}, card)
		local bar = new("Frame", { Position = UDim2.fromOffset(16, 17), Size = UDim2.fromOffset(4, 16), BackgroundColor3 = c[3], BorderSizePixel = 0, ZIndex = 3 }, card)
		corner(bar, 99)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 14), Size = UDim2.fromOffset(W - 44, 22),
			Text = c[1], Font = FONT, TextSize = 13, TextColor3 = c[3], TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		}, card)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 44), Size = UDim2.fromOffset(W - 32, 46),
			Text = c[2], Font = FONTB, TextSize = 32, TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		}, card)
	end
end

-- TAB 2 & TAB 3: Placeholder trống sẵn để bạn tự nhét nút sau
for _, info in ipairs({ { "mod", "MODULE TAB (UI SẴN)" }, { "set", "SETTING CONFIG TAB (UI SẴN)" } }) do
	local card = glass(pages[info[1]], 0, 0, PAGE_W, 350, 22, RED)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Text = info[2], Font = FONTB, TextSize = 22, TextColor3 = DIM,
	}, card)
end

-- THANH NAV BAR + PILL LÒ XO
local navBar = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(PAGE_W, 62), Active = true }, content)
local navDefs = {
	{ id = "home", text = "SENDEN HUB",      x = 0,   w = 365, size = 23, col = RED },
	{ id = "mod",  text = "Module",          x = 375, w = 173, size = 19, col = WHITE },
	{ id = "set",  text = "Setting\nconfig", x = 558, w = 174, size = 14, col = Color3.fromRGB(255, 130, 140) },
}
local navs = {}
for i, d in ipairs(navDefs) do
	local f = glass(navBar, d.x, 0, d.w, 62, 18)
	frost(f)
	d.lbl = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = d.text, TextSize = d.size, Font = FONTB, TextColor3 = TXT, ZIndex = 2,
	}, f)
	local nb = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.fromOffset(30, 3),
		BackgroundColor3 = d.col, BorderSizePixel = 0, ZIndex = 2,
	}, f)
	corner(nb, 99)
	navs[i] = d
end

local navPillF = new("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 4 }, navBar)
corner(navPillF, 99)
new("UIGradient", { Rotation = 90, Transparency = seq2(0.76, 0.93) }, navPillF)
stroke(navPillF, 1, 0.25, RED)
local navPill = Pill.new(navPillF, { base = -4, thick = 70 })

local curTab = "home"
navPill:to(navs[1].x, navs[1].x + navs[1].w, true)

local TI = TweenInfo.new(0.45, QUINT, Enum.EasingDirection.Out)
local function showTab(id)
	if id == curTab then return end
	local oldId, o, n = curTab, pages[curTab], pages[id]
	local d = order[id] > order[curTab] and 1 or -1
	uiWind.v = uiWind.v + d * 9 -- Bơm gió khi đổi tab
	TweenService:Create(o, TI, { Position = UDim2.fromOffset(-d * 46, 74), GroupTransparency = 1 }):Play()
	task.delay(0.45, function() if curTab ~= oldId then o.Visible = false end end)
	n.Position = UDim2.fromOffset(d * 46, 74)
	n.GroupTransparency = 1
	n.Visible = true
	TweenService:Create(n, TI, { Position = UDim2.fromOffset(0, 74), GroupTransparency = 0 }):Play()
	curTab = id
	local target = navs[order[id] + 1]
	navPill:to(target.x, target.x + target.w)
	for _, nd in ipairs(navs) do
		tw(nd.lbl, 0.3, { TextColor3 = (nd == target) and WHITE or DIM })
	end
end

navBar.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local startX, hov = input.Position.X, nil
	local function pick(pos)
		uiWind.pull = math.clamp((pos.X - startX) / 160, -1, 1)
		local sc = navBar.AbsoluteSize.X / PAGE_W
		local x = (pos.X - navBar.AbsolutePosition.X) / (sc > 0 and sc or 1)
		local best, bd = navs[1], math.huge
		for _, d in ipairs(navs) do
			local dist = (x >= d.x and x <= d.x + d.w) and 0 or math.min(math.abs(x - d.x), math.abs(x - (d.x + d.w)))
			if dist < bd then bd, best = dist, d end
		end
		if best ~= hov then hov = best; navPill:to(best.x, best.x + best.w) end
	end
	pick(input.Position)
	track(input, pick, function()
		uiWind.pull = 0
		if hov then showTab(hov.id) else local t = navs[order[curTab] + 1]; navPill:to(t.x, t.x + t.w) end
	end)
end)

-- =========================================================
-- 6. THANH KÉO ĐÁY (DRAG BAR), NÚT X & ICON LOGO TRÒN
-- =========================================================
local barPill = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(BW / 2, 461), Size = UDim2.fromOffset(140, 8),
	BackgroundColor3 = WHITE, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 4,
}, chrome)
corner(barPill, 99)
stroke(barPill, 1.2, 0.2, RED)
local barHit = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(BW / 2, 461), Size = UDim2.fromOffset(220, 34),
	BackgroundTransparency = 1, Active = true, ZIndex = 6,
}, chrome)
barHit.MouseEnter:Connect(function() tw(barPill, 0.2, { Size = UDim2.fromOffset(180, 10), BackgroundTransparency = 0 }) end)
barHit.MouseLeave:Connect(function() tw(barPill, 0.2, { Size = UDim2.fromOffset(140, 8), BackgroundTransparency = 0.15 }) end)
barHit.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local p0, x0, y0 = v2(input.Position), winX, winY
	track(input, function(pos)
		local d = v2(pos) - p0
		local v = vp()
		winX = math.clamp(x0 + d.X, 70 - BW * curScale, v.X - 70)
		winY = math.clamp(y0 + d.Y, 0, v.Y - 50)
		shell.Position = UDim2.fromOffset(winX, winY)
	end, function() end)
end)

local closeBox = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(BW - 2, 2), Size = UDim2.fromOffset(40, 40),
	BackgroundColor3 = Color3.fromRGB(16, 12, 14), BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 6,
}, chrome)
corner(closeBox, 99)
stroke(closeBox, 1.5, 0.25, RED)
local closeBtn = new("TextButton", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
	Text = "X", TextSize = 19, Font = FONTB, TextColor3 = TXT, AutoButtonColor = false, ZIndex = 7,
}, closeBox)

-- Nút logo tròn SENDEN HUB
local logo = new("Frame", {
	Name = "logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(lcx, lcy), Size = UDim2.fromOffset(LOGO, LOGO),
	BackgroundColor3 = Color3.fromRGB(14, 8, 10), BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = true, Active = true, ZIndex = 40,
}, gui)
corner(logo, 99)
local logoStroke = stroke(logo, 2, 0.15, RED)
local logoScale = new("UIScale", { Scale = 1 }, logo)
local logoImg = new("ImageLabel", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = LOGO_ASSET, ScaleType = Enum.ScaleType.Fit,
}, logo)
corner(logoImg, 99)

-- =========================================================
-- 7. MỞ / ĐÓNG MORPH MƯỢT (EXPAND / COLLAPSE)
-- =========================================================
local function collapse()
	if minimized or busy then return end
	busy, minimized = true, true
	chrome.Visible = false
	content.Parent = win
	win.GroupTransparency = 0
	win.Visible = true

	tw(shell, 0.45, { Size = UDim2.fromOffset(BW, BW), Position = UDim2.fromOffset(lcx - LOGO / 2, lcy - LOGO / 2) })
	tw(uiScale, 0.45, { Scale = LOGO / BW })
	tw(bgCorner, 0.45, { CornerRadius = UDim.new(0, 200) })
	tw(artCorner, 0.45, { CornerRadius = UDim.new(0, 200) })
	tw(win, 0.18, { GroupTransparency = 1 })

	task.delay(0.22, function()
		logo.Position = UDim2.fromOffset(lcx, lcy)
		logoScale.Scale = 0.85
		logo.Visible = true
		tw(logoImg, 0.18, { ImageTransparency = 0 })
		tw(logoScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	task.delay(0.5, function()
		shell.Visible = false
		busy = false
	end)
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

	tw(shell, 0.5, { Size = UDim2.fromOffset(BW, BH), Position = UDim2.fromOffset(winX, winY) })
	tw(uiScale, 0.5, { Scale = curScale })
	tw(bgCorner, 0.5, { CornerRadius = UDim.new(0, 30) })
	tw(artCorner, 0.5, { CornerRadius = UDim.new(0, 30) })

	task.delay(0.2, function() tw(win, 0.3, { GroupTransparency = 0 }) end)
	task.delay(0.53, function()
		content.Parent = flat
		win.Visible = false
		win.GroupTransparency = 0
		chrome.Visible = true
		minimized, busy, expanding = false, false, false
	end)
end

closeBtn.Activated:Connect(collapse)

logo.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local p0, x0, y0, moved = v2(input.Position), lcx, lcy, false
	tw(logoScale, 0.12, { Scale = 0.92 })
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
	if not gp and input.KeyCode == Enum.KeyCode.RightShift then
		if minimized then expand() else collapse() end
	end
end)

-- =========================================================
-- 8. VÒNG LẶP RENDERSTEPPED: PILL + BLUR + PARALLAX XE + TÀN LỬA
-- =========================================================
local t, dimK = 0, 0
conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
	local sDt = math.min(dt, 0.03)
	t = t + math.min(dt, 0.05)

	-- Step lò xo Pill
	local i = 1
	while i <= #activePills do
		if activePills[i]:step(sDt) then activePills[i].on = false; table.remove(activePills, i) else i = i + 1 end
	end

	-- Blur & Dimmer mượt
	local want = (gui.Enabled and (expanding or not minimized)) and 1 or 0
	dimK = dimK + (want - dimK) * math.min(1, dt * 7)
	dimmer.BackgroundTransparency = 1 - (0.52 * dimK)
	blurFx.Size = 14 * dimK

	-- Nền siêu xe parallax + tàn lửa đỏ
	if shell.Visible then
		local m, v = UIS:GetMouseLocation(), vp()
		local nx = ((m.X / v.X) - 0.5) * 2
		local ny = ((m.Y / v.Y) - 0.5) * 2
		local breath = math.sin(t * 1.45) * 0.012
		carImg.Size = UDim2.fromScale(ZOOM + breath, ZOOM + breath)
		carImg.Position = UDim2.new(0.5, -nx * 12, 0.5, -ny * 8 + math.cos(t * 1.45) * 3)

		uiWind.v = uiWind.v + (36 * (uiWind.pull - uiWind.w) - 12 * uiWind.v) * sDt
		uiWind.w = uiWind.w + uiWind.v * sDt
		for _, o in ipairs(embers) do
			o.x = (o.x + (o.vx + uiWind.w * 550 * o.depth) * sDt + 30) % (BW + 60) - 30
			o.y = (o.y + o.vy * o.depth * sDt + 30) % (BH + 60) - 30
			o.f.Position = UDim2.fromOffset(o.x, o.y)
			o.f.BackgroundTransparency = math.clamp(0.65 - 0.45 * o.depth, 0.08, 0.85)
		end
	end

	if logo.Visible then
		logoStroke.Transparency = 0.25 + 0.2 * math.sin(t * 3)
	end
end)

-- Tự động bung menu mượt lúc khởi chạy (y hệt DxZ_AutoSkip = true)
task.delay(0.15, expand)
