--[=[
	AOTR Waves / HQ / Build / Rank-S / Telemetry Collector (.jsonl)
	Mục tiêu: Thu thập dữ liệu runtime sạch (không cần UI Spy nặng), xuất JSONL vào thư mục SendenSpy/
	để analyze_aotr.py phân tách chuẩn xác:
	  1. ATTACK_COMBAT (Remote đánh + Tool.Activated + M1/Skill correlation)
	  2. WAVES_HQ_BUILD (Nâng HQ, Vote/Skip Wave, Perk/Blessing/Skill/Gear, UI Paths, Snapshot)
	  3. MATCHMAKING_RANKS (Tạo phòng, Rank-S, Retry, Lobby)
	  4. REPORT_TELEMETRY (Remote chạy nền/IDLE_BG, calling_script, tách khỏi Attack/Matchmaking)
	Khuyến nghị: Test trên acc phụ để thu mẫu 1-2 ván rồi đưa thư mục SendenSpy về PC chạy analyze_aotr.py.
]=]

local getgenvFn = type(getgenv) == "function" and getgenv or function() return _G end
local gEnv = getgenvFn()

if type(gEnv.__AOTR_WAVES_SPY_STOP) == "function" then
	pcall(gEnv.__AOTR_WAVES_SPY_STOP)
end

local cloneRefFn = type(cloneref) == "function" and cloneref or function(inst) return inst end
local function svc(name)
	local ok, s = pcall(function() return cloneRefFn(game:GetService(name)) end)
	return ok and s or nil
end

local Players = svc("Players")
local RS = svc("ReplicatedStorage")
local RF = svc("ReplicatedFirst")
local CoreGui = svc("CoreGui")
local HttpService = svc("HttpService")
local UIS = svc("UserInputService")
local RunService = svc("RunService")
local StarterGui = svc("StarterGui")
local StarterPack = svc("StarterPack")
local StarterPlayer = svc("StarterPlayer")
local Lighting = svc("Lighting")
local SoundService = svc("SoundService")
local Workspace = cloneRefFn(workspace)

local LP = Players and Players.LocalPlayer
local PlayerGui = LP and (LP:FindFirstChildOfClass("PlayerGui") or LP:WaitForChild("PlayerGui", 5))

local Caps = {
	hookmetamethod = type(hookmetamethod) == "function" and hookmetamethod or nil,
	hookfunction = type(hookfunction) == "function" and hookfunction or nil,
	getnamecallmethod = type(getnamecallmethod) == "function" and getnamecallmethod or nil,
	newcclosure = type(newcclosure) == "function" and newcclosure or function(f) return f end,
	checkcaller = type(checkcaller) == "function" and checkcaller or nil,
	getcallingscript = type(getcallingscript) == "function" and getcallingscript or nil,
	getactors = type(getactors) == "function" and getactors or (syn and type(syn.getactors) == "function" and syn.getactors) or nil,
	run_on_actor = type(run_on_actor) == "function" and run_on_actor or (syn and type(syn.run_on_actor) == "function" and syn.run_on_actor) or nil,
	gethui = type(gethui) == "function" and gethui or nil,
	makefolder = type(makefolder) == "function" and makefolder or nil,
	isfolder = type(isfolder) == "function" and isfolder or nil,
	writefile = type(writefile) == "function" and writefile or nil,
	appendfile = type(appendfile) == "function" and appendfile or nil,
	readfile = type(readfile) == "function" and readfile or nil,
	isfile = type(isfile) == "function" and isfile or nil,
}

local typeofFn = typeof or type
local unpackFn = table.unpack or unpack

local DIR_NAME = "SendenSpy"
local SESSION_ID = tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
local LOG_PATH = string.format("%s/capture_%s_%s.jsonl", DIR_NAME, tostring(game.PlaceId), SESSION_ID)
local BRIDGE_NAME = "__AOTR_WavesSpyBridge"

local State = {
	running = true,
	paused = false,
	wavesOnly = true,
	tag = "IDLE_BG",
	eventCount = 0,
	droppedCount = 0,
	lastEventDesc = "Chua co su kien",
	lastWaveSeen = nil,
	inWavesCached = false,
	wavesNotified = false,
	inCollector = false,
	actorsInjected = 0,
	actorsAcked = 0,
	actorSeq = 0,
	actorErr = nil,
	hookedActors = setmetatable({}, { __mode = "k" }),
	lastBridgeHost = "?",
	lastInput = nil,
	lastUiClick = nil,
	lastTool = nil,
	activeTools = {},
	conns = {},
	boundIncoming = setmetatable({}, { __mode = "k" }),
	boundTools = setmetatable({}, { __mode = "k" }),
	boundButtons = setmetatable({}, { __mode = "k" }),
	buffer = {},
	fullTextFallback = {},
}

local function isInWaves()
	local ok, yes = pcall(function()
		if not Workspace then return false end
		if Workspace:FindFirstChild("Waves") then return true end
		local ty = tostring(Workspace:GetAttribute("Type") or "")
		local md = tostring(Workspace:GetAttribute("Mode") or "")
		return ty == "Waves" or md == "Waves"
	end)
	return ok and yes == true
end

local function shouldRecord()
	if not State.running or State.paused then return false end
	if State.wavesOnly then return isInWaves() end
	return true
end

local function trackConn(c)
	if c then State.conns[#State.conns + 1] = c end
	return c
end

local function ensureDir()
	pcall(function()
		if Caps.makefolder and Caps.isfolder and not Caps.isfolder(DIR_NAME) then
			Caps.makefolder(DIR_NAME)
		end
	end)
end

local function safeFullName(inst)
	if typeofFn(inst) ~= "Instance" then return tostring(inst) end
	local ok, p = pcall(function() return inst:GetFullName() end)
	return ok and p or tostring(inst.Name)
end

local function cleanText(s)
	return tostring(s or ""):gsub("<[^>]*>", ""):gsub("^%s*(.-)%s*$", "%1")
end

local function getMatchContext()
	local wave, gold, mtype = nil, nil, nil
	pcall(function()
		if Workspace then
			mtype = Workspace:GetAttribute("Type") or Workspace:GetAttribute("Mode")
			wave = Workspace:GetAttribute("Wave") or Workspace:GetAttribute("CurrentWave")
			local wf = Workspace:FindFirstChild("Waves")
			if wf and not wave then
				wave = wf:GetAttribute("Wave") or wf:GetAttribute("CurrentWave")
			end
		end
		if LP then
			gold = LP:GetAttribute("Gold") or LP:GetAttribute("Cash") or LP:GetAttribute("Currency")
		end
	end)
	return {
		placeId = game.PlaceId,
		jobId = tostring(game.JobId or ""),
		matchType = mtype and tostring(mtype) or nil,
		wave = wave,
		gold = gold,
	}
end

local function sanitizeVal(v, depth, seen)
	depth = depth or 0
	local tv = typeofFn(v)
	if v == nil then
		return { _t = "nil" }
	elseif tv == "boolean" or tv == "string" then
		if tv == "string" and #v > 512 then
			return v:sub(1, 512) .. "...(" .. tostring(#v) .. ")"
		end
		return v
	elseif tv == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return { _t = "number", raw = tostring(v) }
		end
		return v
	elseif tv == "EnumItem" then
		return { _t = "EnumItem", v = tostring(v) }
	elseif tv == "Vector3" then
		return { _t = "Vector3", x = math.floor(v.X * 1000 + 0.5) / 1000, y = math.floor(v.Y * 1000 + 0.5) / 1000, z = math.floor(v.Z * 1000 + 0.5) / 1000 }
	elseif tv == "Vector2" then
		return { _t = "Vector2", x = math.floor(v.X * 1000 + 0.5) / 1000, y = math.floor(v.Y * 1000 + 0.5) / 1000 }
	elseif tv == "CFrame" then
		local p = v.Position
		return { _t = "CFrame", x = math.floor(p.X * 1000 + 0.5) / 1000, y = math.floor(p.Y * 1000 + 0.5) / 1000, z = math.floor(p.Z * 1000 + 0.5) / 1000 }
	elseif tv == "Color3" then
		return { _t = "Color3", r = math.floor(v.R * 255 + 0.5), g = math.floor(v.G * 255 + 0.5), b = math.floor(v.B * 255 + 0.5) }
	elseif tv == "UDim2" then
		return { _t = "UDim2", v = tostring(v) }
	elseif tv == "Instance" then
		return { _t = "Instance", class = v.ClassName, name = v.Name, path = safeFullName(v) }
	elseif tv == "table" then
		if depth >= 5 then return { _t = "table_max_depth" } end
		seen = seen or {}
		if seen[v] then return { _t = "cycle" } end
		seen[v] = true
		local out, isArr, idx, cnt = {}, true, 1, 0
		for k, vv in next, v do
			cnt = cnt + 1
			if cnt > 80 then out["__truncated"] = true; break end
			if k ~= idx then isArr = false end
			idx = idx + 1
			local sk = (type(k) == "string" or type(k) == "number") and tostring(k) or ("[" .. typeofFn(k) .. ":" .. tostring(k) .. "]")
			out[sk] = sanitizeVal(vv, depth + 1, seen)
		end
		seen[v] = nil
		if isArr and cnt > 0 and cnt <= 80 then
			local arr = {}
			for i = 1, cnt do arr[i] = sanitizeVal(v[i], depth + 1, seen) end
			return arr
		end
		return out
	end
	return { _t = tv, v = tostring(v) }
end

local function buildArgsList(argsTbl, count)
	local out, typesList = {}, {}
	for i = 1, math.min(count or 0, 24) do
		local v = argsTbl[i]
		local tv = typeofFn(v)
		typesList[i] = (tv == "Instance") and ("Instance:" .. v.ClassName) or tv
		out[i] = sanitizeVal(v, 0, {})
	end
	return out, typesList
end

local function buildArgsSig(remoteName, argsTbl, count)
	local parts = { tostring(remoteName) }
	if count >= 1 and type(argsTbl[1]) == "string" then
		parts[#parts + 1] = argsTbl[1]:sub(1, 48)
		if count >= 2 and type(argsTbl[2]) == "string" then
			parts[#parts + 1] = argsTbl[2]:sub(1, 48)
		end
	end
	return table.concat(parts, "::")
end

local function emitEvent(kind, payload, forceWrite)
	if not State.running then return end
	if not forceWrite and not shouldRecord() then return end
	local now = os.clock()
	local ctx = getMatchContext()
	local row = {
		kind = kind,
		ts_unix = os.time(),
		t = math.floor(now * 1000 + 0.5) / 1000,
		session = SESSION_ID,
		tag = State.tag,
		ctx = ctx,
	}
	if type(payload) == "table" then
		for k, v in pairs(payload) do row[k] = v end
	end
	if State.lastInput and (now - State.lastInput.t) <= 0.3 then
		row.corr_input = {
			kind = State.lastInput.kind,
			key = State.lastInput.key,
			dt_ms = math.floor((now - State.lastInput.t) * 1000),
		}
	end
	if State.lastTool and (now - State.lastTool.t) <= 0.3 then
		row.corr_tool = {
			name = State.lastTool.name,
			path = State.lastTool.path,
			ev = State.lastTool.ev,
			dt_ms = math.floor((now - State.lastTool.t) * 1000),
		}
	end
	if State.lastUiClick and (now - State.lastUiClick.t) <= 0.6 then
		row.corr_ui = {
			path = State.lastUiClick.path,
			text = State.lastUiClick.text,
			dt_ms = math.floor((now - State.lastUiClick.t) * 1000),
		}
	end

	local okJ, line = pcall(function() return HttpService:JSONEncode(row) end)
	if okJ and type(line) == "string" then
		State.eventCount = State.eventCount + 1
		State.buffer[#State.buffer + 1] = line
		if kind == "remote_out" then
			State.lastEventDesc = tostring(row.sig or row.remote or "remote_out")
		elseif kind == "ui_click" then
			local lbl = (row.text and row.text ~= "") and row.text or tostring(row.name or "Button")
			State.lastEventDesc = "UI: " .. lbl
		elseif kind == "tool_event" then
			State.lastEventDesc = "Tool: " .. tostring(row.name) .. " (" .. tostring(row.ev) .. ")"
		elseif kind == "snapshot" then
			State.lastEventDesc = "Snapshot (" .. tostring(row.reason) .. ")"
		end
	else
		State.droppedCount = State.droppedCount + 1
	end
end

local function flushBuffer(force)
	if #State.buffer == 0 then return end
	if not force and #State.buffer < 12 then return end
	local chunk = table.concat(State.buffer, "\n") .. "\n"
	State.buffer = {}
	ensureDir()
	local okW = false
	if Caps.appendfile then
		okW = pcall(Caps.appendfile, LOG_PATH, chunk)
	end
	if not okW and Caps.writefile then
		State.fullTextFallback[#State.fullTextFallback + 1] = chunk
		pcall(Caps.writefile, LOG_PATH, table.concat(State.fullTextFallback))
	end
end

-- Periodic flush loop
task.spawn(function()
	ensureDir()
	if Caps.writefile then
		local hdr = HttpService:JSONEncode({
			kind = "session_start",
			ts_unix = os.time(),
			session = SESSION_ID,
			placeId = game.PlaceId,
			caps = {
				hookmetamethod = Caps.hookmetamethod ~= nil,
				hookfunction = Caps.hookfunction ~= nil,
				getactors = Caps.getactors ~= nil,
				run_on_actor = Caps.run_on_actor ~= nil,
				appendfile = Caps.appendfile ~= nil,
				writefile = Caps.writefile ~= nil,
			},
		}) .. "\n"
		pcall(Caps.writefile, LOG_PATH, hdr)
	end
	while State.running do
		task.wait(0.3)
		flushBuffer(true)
	end
end)

-- =====================================================================
-- 1. INPUT / TOOL / UI CORRELATION TRACKERS
-- =====================================================================
local spyScreenGui = nil
local function isOurGui(inst)
	return spyScreenGui and typeofFn(inst) == "Instance" and inst:IsDescendantOf(spyScreenGui)
end

if UIS then
	trackConn(UIS.InputBegan:Connect(function(input, gp)
		if not State.running then return end
		local ut = tostring(input.UserInputType)
		local kc = tostring(input.KeyCode)
		if ut == "Enum.UserInputType.MouseButton1" or ut == "Enum.UserInputType.Touch" then
			if not gp then
				State.lastInput = { kind = ut, key = "M1", t = os.clock() }
			end
		elseif kc ~= "Enum.KeyCode.Unknown" then
			State.lastInput = { kind = "KeyCode", key = kc:gsub("Enum%.KeyCode%.", ""), t = os.clock() }
		end
	end))
end

local function bindTool(tool)
	if not (typeofFn(tool) == "Instance" and tool:IsA("Tool")) or State.boundTools[tool] then return end
	State.boundTools[tool] = true
	local tPath = safeFullName(tool)
	trackConn(tool.Equipped:Connect(function()
		State.activeTools[tool] = tool.Name
		State.lastTool = { name = tool.Name, path = tPath, ev = "Equipped", t = os.clock() }
		emitEvent("tool_event", { ev = "Equipped", name = tool.Name, path = tPath })
	end))
	trackConn(tool.Unequipped:Connect(function()
		State.activeTools[tool] = nil
		emitEvent("tool_event", { ev = "Unequipped", name = tool.Name, path = tPath })
	end))
	trackConn(tool.Activated:Connect(function()
		State.lastTool = { name = tool.Name, path = tPath, ev = "Activated", t = os.clock() }
		emitEvent("tool_event", { ev = "Activated", name = tool.Name, path = tPath, canActivate = true })
	end))
end

local function scanToolsIn(container)
	if not container then return end
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("Tool") then bindTool(ch) end
	end
	trackConn(container.ChildAdded:Connect(function(ch)
		if ch:IsA("Tool") then bindTool(ch) end
	end))
end

if LP then
	scanToolsIn(LP:FindFirstChildOfClass("Backpack"))
	if LP.Character then scanToolsIn(LP.Character) end
	trackConn(LP.CharacterAdded:Connect(function(ch)
		task.defer(scanToolsIn, ch)
		task.defer(scanToolsIn, LP:FindFirstChildOfClass("Backpack"))
		task.delay(1, function()
			if State.running and injectActors then pcall(injectActors) end
		end)
	end))
	trackConn(LP.ChildAdded:Connect(function(ch)
		if ch:IsA("Backpack") then scanToolsIn(ch) end
	end))
end

local function bindGuiButton(btn)
	if not (typeofFn(btn) == "Instance" and btn:IsA("GuiButton")) or State.boundButtons[btn] or isOurGui(btn) then return end
	State.boundButtons[btn] = true
	local function onClick()
		if not State.running or isOurGui(btn) then return end
		local txt = ""
		pcall(function()
			if btn:IsA("TextButton") and cleanText(btn.Text) ~= "" then
				txt = cleanText(btn.Text)
			else
				for _, d in ipairs(btn:GetDescendants()) do
					if d:IsA("TextLabel") and cleanText(d.Text) ~= "" then
						txt = cleanText(d.Text)
						break
					end
				end
			end
		end)
		local p = safeFullName(btn)
		State.lastUiClick = { path = p, text = txt, t = os.clock() }
		emitEvent("ui_click", { path = p, name = btn.Name, text = txt })
	end
	trackConn(btn.Activated:Connect(onClick))
end

if PlayerGui then
	for _, d in ipairs(PlayerGui:GetDescendants()) do
		if d:IsA("GuiButton") then bindGuiButton(d) end
	end
	trackConn(PlayerGui.DescendantAdded:Connect(function(d)
		if d:IsA("GuiButton") then task.defer(bindGuiButton, d) end
	end))
end

-- =====================================================================
-- 2. SNAPSHOTTER (WAVES, HQ, UI, TOOLS, ATTRIBUTES, REMOTES)
-- =====================================================================
local injectActors
local function takeSnapshot(reason)
	local snap = {
		reason = reason or "manual",
		wavesTree = {},
		uiVisibleButtons = {},
		uiScreens = {},
		tools = {},
		remotes = {},
		playerAttrs = {},
		charAttrs = {},
	}
	pcall(function()
		local wf = Workspace and Workspace:FindFirstChild("Waves")
		if wf then
			for i, d in ipairs(wf:GetDescendants()) do
				if i > 400 then break end
				if d:IsA("Model") or d:IsA("Folder") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
					snap.wavesTree[#snap.wavesTree + 1] = {
						class = d.ClassName,
						name = d.Name,
						path = safeFullName(d),
						attrs = sanitizeVal(d:GetAttributes(), 0, {}),
					}
				end
			end
		end
	end)
	pcall(function()
		local iface = PlayerGui and PlayerGui:FindFirstChild("Interface")
		if iface then
			for _, c in ipairs(iface:GetChildren()) do
				if c:IsA("GuiObject") and c.Visible then
					snap.uiScreens[#snap.uiScreens + 1] = c.Name
				end
			end
			local bCount = 0
			for _, d in ipairs(iface:GetDescendants()) do
				if d:IsA("GuiButton") and d.Visible then
					local cur, okVis = d, true
					while cur and cur ~= iface do
						if cur:IsA("GuiObject") and not cur.Visible then okVis = false break end
						cur = cur.Parent
					end
					if okVis then
						bCount = bCount + 1
						if bCount <= 120 then
							local txt = d:IsA("TextButton") and cleanText(d.Text) or ""
							snap.uiVisibleButtons[#snap.uiVisibleButtons + 1] = {
								name = d.Name,
								path = safeFullName(d),
								text = txt,
							}
						end
					end
				end
			end
		end
	end)
	pcall(function()
		local bp = LP and LP:FindFirstChildOfClass("Backpack")
		for _, root in ipairs({ LP and LP.Character, bp }) do
			if root then
				for _, ch in ipairs(root:GetChildren()) do
					if ch:IsA("Tool") then
						snap.tools[#snap.tools + 1] = {
							name = ch.Name,
							where = root.Name,
							path = safeFullName(ch),
							attrs = sanitizeVal(ch:GetAttributes(), 0, {}),
						}
					end
				end
			end
		end
	end)
	pcall(function()
		if RS then
			for _, d in ipairs(RS:GetDescendants()) do
				if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") or d:IsA("RemoteFunction") then
					snap.remotes[#snap.remotes + 1] = { class = d.ClassName, name = d.Name, path = safeFullName(d) }
				end
			end
		end
	end)
	pcall(function()
		if LP then snap.playerAttrs = sanitizeVal(LP:GetAttributes(), 0, {}) end
		if LP and LP.Character then snap.charAttrs = sanitizeVal(LP.Character:GetAttributes(), 0, {}) end
	end)
	if injectActors then pcall(injectActors) end
	emitEvent("snapshot", snap)
	flushBuffer(true)
end

-- =====================================================================
-- 3. REMOTE HOOKS (OUT + RETURN + IN + ACTOR BRIDGE)
-- =====================================================================
local Persistent = gEnv.__AOTR_WAVES_SPY_PERSIST
if not Persistent then
	Persistent = { installed = {}, handlers = {} }
	gEnv.__AOTR_WAVES_SPY_PERSIST = Persistent
end

local function getCallerPath()
	if not Caps.getcallingscript then return "Unknown" end
	local ok, scr = pcall(Caps.getcallingscript)
	if ok and typeofFn(scr) == "Instance" then
		return safeFullName(scr)
	end
	return "ExecutorOrC"
end

local function isRemoteInstance(obj)
	return typeofFn(obj) == "Instance" and (obj:IsA("RemoteEvent") or obj:IsA("UnreliableRemoteEvent") or obj:IsA("RemoteFunction"))
end

local function logRemoteOut(srcKind, method, remote, argsTbl, argN, retTbl, retN, callerStr, inActor)
	local rName, rPath = "?", "?"
	pcall(function() rName = remote.Name; rPath = remote:GetFullName() end)
	local sArgs, typesList = buildArgsList(argsTbl, argN)
	local sRets = nil
	if retN and retN > 0 then
		sRets = (buildArgsList(retTbl, retN))
	end
	emitEvent("remote_out", {
		src = srcKind,
		method = method,
		remote = rName,
		path = rPath,
		sig = buildArgsSig(rName, argsTbl, argN),
		argTypes = typesList,
		args = sArgs,
		ret = sRets,
		caller = callerStr or getCallerPath(),
		inActor = inActor == true,
	})
end

local function bindIncomingRemote(r)
	if not isRemoteInstance(r) or State.boundIncoming[r] then return end
	State.boundIncoming[r] = true
	local rName, rPath = "?", "?"
	pcall(function() rName = r.Name; rPath = r:GetFullName() end)
	if r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent") then
		trackConn(r.OnClientEvent:Connect(function(...)
			if not State.running then return end
			local n = select("#", ...)
			local a = { ... }
			local sArgs, typesList = buildArgsList(a, n)
			emitEvent("remote_in", {
				method = "OnClientEvent",
				remote = rName,
				path = rPath,
				sig = buildArgsSig(rName, a, n),
				argTypes = typesList,
				args = sArgs,
			})
		end))
	end
end

local function ensureActorBridge()
	if State.actorBridge and State.actorBridge.Parent then
		return State.actorBridge
	end
	local host = SoundService or CoreGui or (Caps.gethui and select(2, pcall(Caps.gethui)))
	if not host then return nil end
	State.lastBridgeHost = host.Name
	local existing = host:FindFirstChild(BRIDGE_NAME)
	if not (existing and existing:IsA("BindableEvent")) then
		existing = Instance.new("BindableEvent")
		existing.Name = BRIDGE_NAME
		existing.Parent = host
	end
	State.actorBridge = existing
	trackConn(existing.Event:Connect(function(payloadJson)
		if not State.running or type(payloadJson) ~= "string" then return end
		local okD, ev = pcall(function() return HttpService:JSONDecode(payloadJson) end)
		if okD and type(ev) == "table" then
			if ev.kind_override == "actor_debug" then
				State.actorsAcked = State.actorsAcked + 1
				emitEvent("actor_debug", ev, true)
			else
				emitEvent("remote_out", ev)
			end
		end
	end))
	return existing
end

injectActors = function()
	if not Caps.run_on_actor then
		State.actorErr = "no run_on_actor"
		return 0
	end
	local bridge = ensureActorBridge()
	if not bridge then
		State.actorErr = "no bridge host"
		return 0
	end

	local cands, seen = {}, {}
	local function pushAct(inst)
		if typeofFn(inst) == "Instance" and inst:IsA("Actor") and inst.Parent and not seen[inst] then
			seen[inst] = true
			cands[#cands + 1] = inst
		end
	end
	if Caps.getactors then
		local okA, actors = pcall(Caps.getactors)
		if okA and type(actors) == "table" then
			for _, a in ipairs(actors) do pushAct(a) end
		end
	end
	local chars = Workspace and Workspace:FindFirstChild("Characters")
	local lc = (chars and LP and chars:FindFirstChild(LP.Name)) or (LP and LP.Character)
	for _, root in ipairs({ LP and LP:FindFirstChild("PlayerScripts"), PlayerGui, lc, RS, RF }) do
		if root then
			pcall(function()
				pushAct(root)
				for _, d in ipairs(root:GetDescendants()) do
					if d:IsA("Actor") then pushAct(d) end
				end
			end)
		end
	end

	local ACTOR_SPY_SRC = [===[
		local g = _G
		if g["__ACT_KEY__"] then return end
		g["__ACT_KEY__"] = true

		local HttpSvc = game:GetService("HttpService")
		local okSS, SoundSvc = pcall(function() return game:GetService("SoundService") end)
		local okCG, CoreGui = pcall(function() return game:GetService("CoreGui") end)
		local function getBridge()
			if okSS and SoundSvc then
				local okB, b = pcall(SoundSvc.FindFirstChild, SoundSvc, "__AOTR_WavesSpyBridge")
				if okB and b then return b end
			end
			if okCG and CoreGui then
				local okB, b = pcall(CoreGui.FindFirstChild, CoreGui, "__AOTR_WavesSpyBridge")
				if okB and b then return b end
			end
			if type(gethui) == "function" then
				local okH, h = pcall(gethui)
				if okH and h then
					local okB, b = pcall(h.FindFirstChild, h, "__AOTR_WavesSpyBridge")
					if okB and b then return b end
				end
			end
			return nil
		end
		local wrapC = type(newcclosure) == "function" and newcclosure or function(f) return f end
		local typeofFn = typeof or type
		local unpackFn = table.unpack or unpack

		local function ser(v, d, seen)
			d = d or 0
			local tv = typeofFn(v)
			if v == nil then return { _t = "nil" }
			elseif tv == "boolean" or tv == "string" then return (tv == "string" and #v > 300) and (v:sub(1, 300) .. "...") or v
			elseif tv == "number" then return (v ~= v or v == math.huge or v == -math.huge) and tostring(v) or v
			elseif tv == "EnumItem" then return tostring(v)
			elseif tv == "Vector3" then return { _t = "Vector3", x = v.X, y = v.Y, z = v.Z }
			elseif tv == "CFrame" then return { _t = "CFrame", x = v.Position.X, y = v.Position.Y, z = v.Position.Z }
			elseif tv == "Instance" then
				local okF, p = pcall(function() return v:GetFullName() end)
				return { _t = "Instance", class = v.ClassName, name = v.Name, path = okF and p or v.Name }
			elseif tv == "table" then
				if d >= 4 then return { _t = "table_depth" } end
				seen = seen or {}
				if seen[v] then return { _t = "cycle" } end
				seen[v] = true
				local out, cnt = {}, 0
				for k, vv in next, v do
					cnt = cnt + 1
					if cnt > 40 then out["__trunc"] = true break end
					out[tostring(k)] = ser(vv, d + 1, seen)
				end
				seen[v] = nil
				return out
			end
			return tostring(v)
		end

		local inSelf = false
		local dispatch = {}
		local function handleCall(srcKind, m, oldFn, self, ...)
			if inSelf then return oldFn(self, ...) end
			local co = coroutine.running() or "A"
			if srcKind == "FN" then
				local d = dispatch[co]
				if d and d.r == self and d.m == m and (os.clock() - d.t) < 0.005 then
					dispatch[co] = nil
					return oldFn(self, ...)
				end
			end
			if typeofFn(self) == "Instance" and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent") or self:IsA("RemoteFunction")) then
				local n = select("#", ...)
				local args = { ... }
				local caller = "Actor"
				pcall(function()
					local s = getcallingscript and getcallingscript()
					if s then caller = s:GetFullName() end
				end)
				local sArgs, types = {}, {}
				for i = 1, math.min(n, 20) do
					local tv = typeofFn(args[i])
					types[i] = (tv == "Instance") and ("Instance:" .. args[i].ClassName) or tv
					sArgs[i] = ser(args[i], 0, {})
				end
				local rName, rPath = self.Name, "?"
				pcall(function() rPath = self:GetFullName() end)
				local sigParts = { rName }
				if n >= 1 and type(args[1]) == "string" then sigParts[2] = args[1]:sub(1, 48) end
				if n >= 2 and type(args[2]) == "string" then sigParts[3] = args[2]:sub(1, 48) end
				local sig = table.concat(sigParts, "::")

				if m == "FireServer" then
					inSelf = true
					local b = getBridge()
					if b then
						pcall(function()
							b:Fire(HttpSvc:JSONEncode({
								src = srcKind, method = m, remote = rName, path = rPath,
								sig = sig, argTypes = types, args = sArgs, caller = caller, inActor = true,
							}))
						end)
					end
					inSelf = false
					if srcKind == "NC" then dispatch[co] = { r = self, m = m, t = os.clock() } end
					oldFn(self, ...)
					dispatch[co] = nil
					return
				else
					if srcKind == "NC" then dispatch[co] = { r = self, m = m, t = os.clock() } end
					local function onRet(...)
						dispatch[co] = nil
						local rn = select("#", ...)
						local rt = { ... }
						local sRets = {}
						for i = 1, math.min(rn, 12) do sRets[i] = ser(rt[i], 0, {}) end
						inSelf = true
						local b = getBridge()
						if b then
							pcall(function()
								b:Fire(HttpSvc:JSONEncode({
									src = srcKind, method = m, remote = rName, path = rPath,
									sig = sig, argTypes = types, args = sArgs, ret = sRets, caller = caller, inActor = true,
								}))
							end)
						end
						inSelf = false
						return unpackFn(rt, 1, rn)
					end
					return onRet(oldFn(self, ...))
				end
			end
			return oldFn(self, ...)
		end

		local ncOk, ncErr = false, nil
		if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
			ncOk, ncErr = pcall(function()
				local oldNC
				oldNC = hookmetamethod(game, "__namecall", wrapC(function(self, ...)
					if inSelf then return oldNC(self, ...) end
					local m = getnamecallmethod()
					if m == "FireServer" or m == "InvokeServer" then
						return handleCall("NC", m, oldNC, self, ...)
					end
					return oldNC(self, ...)
				end))
			end)
		end
		local fnCnt = 0
		if type(hookfunction) == "function" then
			for _, pair in ipairs({ { "RemoteEvent", "FireServer" }, { "UnreliableRemoteEvent", "FireServer" }, { "RemoteFunction", "InvokeServer" } }) do
				local okH = pcall(function()
					local tmp = Instance.new(pair[1])
					local oldF
					oldF = hookfunction(tmp[pair[2]], wrapC(function(self, ...)
						return handleCall("FN", pair[2], oldF, self, ...)
					end))
					tmp:Destroy()
				end)
				if okH then fnCnt = fnCnt + 1 end
			end
		end
		local bAck = getBridge()
		if bAck then
			pcall(function()
				bAck:Fire(HttpSvc:JSONEncode({
					kind_override = "actor_debug",
					actorKey = "__ACT_KEY__",
					actorPath = "__ACT_PATH__",
					ncOk = ncOk,
					ncErr = ncErr and tostring(ncErr) or nil,
					fnCnt = fnCnt,
				}))
			end)
		end
	]===]

	for _, act in ipairs(cands) do
		if not State.hookedActors[act] then
			State.actorSeq = State.actorSeq + 1
			local actKey = "__AW_ACT_" .. tostring(State.actorSeq)
			local actPath = safeFullName(act):gsub('"', "'")
			local srcAct = ACTOR_SPY_SRC:gsub("__ACT_KEY__", actKey):gsub("__ACT_PATH__", actPath)
			local okR, errR = pcall(Caps.run_on_actor, act, srcAct)
			if okR then
				State.hookedActors[act] = true
				State.actorsInjected = State.actorsInjected + 1
			else
				State.actorErr = tostring(errR)
				emitEvent("actor_debug", { actorPath = actPath, runOk = false, err = State.actorErr }, true)
			end
		end
	end
	return State.actorsInjected
end

local mainDispatch = {}
Persistent.handlers.onNamecall = function(oldNC, self, ...)
	if not State.running or State.inCollector then return oldNC(self, ...) end
	local m = Caps.getnamecallmethod()
	if (m == "FireServer" or m == "InvokeServer") and isRemoteInstance(self) then
		local co = coroutine.running() or "M"
		local caller = getCallerPath()
		local n = select("#", ...)
		local args = { ... }
		State.inCollector = true
		if m == "FireServer" then
			pcall(logRemoteOut, "NC", m, self, args, n, nil, 0, caller, false)
			State.inCollector = false
			mainDispatch[co] = { r = self, m = m, t = os.clock() }
			oldNC(self, ...)
			mainDispatch[co] = nil
			return
		else
			State.inCollector = false
			mainDispatch[co] = { r = self, m = m, t = os.clock() }
			local function onRet(...)
				mainDispatch[co] = nil
				local rn = select("#", ...)
				local rt = { ... }
				State.inCollector = true
				pcall(logRemoteOut, "NC", m, self, args, n, rt, rn, caller, false)
				State.inCollector = false
				return unpackFn(rt, 1, rn)
			end
			return onRet(oldNC(self, ...))
		end
	end
	return oldNC(self, ...)
end

Persistent.handlers.onDirect = function(m, oldFn, self, ...)
	if not State.running or State.inCollector then return oldFn(self, ...) end
	if isRemoteInstance(self) then
		local co = coroutine.running() or "M"
		local d = mainDispatch[co]
		if d and d.r == self and d.m == m and (os.clock() - d.t) < 0.005 then
			mainDispatch[co] = nil
			return oldFn(self, ...)
		end
		local caller = getCallerPath()
		local n = select("#", ...)
		local args = { ... }
		if m == "FireServer" then
			State.inCollector = true
			pcall(logRemoteOut, "FN", m, self, args, n, nil, 0, caller, false)
			State.inCollector = false
			return oldFn(self, ...)
		else
			local function onRet(...)
				local rn = select("#", ...)
				local rt = { ... }
				State.inCollector = true
				pcall(logRemoteOut, "FN", m, self, args, n, rt, rn, caller, false)
				State.inCollector = false
				return unpackFn(rt, 1, rn)
			end
			return onRet(oldFn(self, ...))
		end
	end
	return oldFn(self, ...)
end

if not Persistent.installed.namecall and Caps.hookmetamethod and Caps.getnamecallmethod then
	pcall(function()
		local oldNC
		oldNC = Caps.hookmetamethod(game, "__namecall", Caps.newcclosure(function(self, ...)
			local h = Persistent.handlers.onNamecall
			if h then return h(oldNC, self, ...) end
			return oldNC(self, ...)
		end))
		Persistent.installed.namecall = true
	end)
end

if not Persistent.installed.direct and Caps.hookfunction then
	for _, pair in ipairs({ { "RemoteEvent", "FireServer" }, { "UnreliableRemoteEvent", "FireServer" }, { "RemoteFunction", "InvokeServer" } }) do
		pcall(function()
			local tmp = Instance.new(pair[1])
			local oldF
			oldF = Caps.hookfunction(tmp[pair[2]], Caps.newcclosure(function(self, ...)
				local h = Persistent.handlers.onDirect
				if h then return h(pair[2], oldF, self, ...) end
				return oldF(self, ...)
			end))
			tmp:Destroy()
		end)
	end
	Persistent.installed.direct = true
end

task.spawn(function()
	for _, root in ipairs({ RS, RF, Workspace, Players, Lighting, SoundService, StarterGui, StarterPack, StarterPlayer }) do
		if root and State.running then
			pcall(function()
				for i, d in ipairs(root:GetDescendants()) do
					if i % 800 == 0 then task.wait() end
					if isRemoteInstance(d) then bindIncomingRemote(d) end
				end
				trackConn(root.DescendantAdded:Connect(function(d)
					if isRemoteInstance(d) then task.defer(bindIncomingRemote, d) end
				end))
			end)
		end
	end
	pcall(injectActors)
end)

-- =====================================================================
-- 4. THÔNG BÁO + MINI-HUD (CHỈ GHI WAVES + XEM TRỰC TIẾP EVENT)
-- =====================================================================
local function resolveGuiHost()
	if Caps.gethui then
		local okH, h = pcall(Caps.gethui)
		if okH and typeofFn(h) == "Instance" then return h end
	end
	if PlayerGui then return PlayerGui end
	return CoreGui
end

local function showToast(titleText, subText, accentColor)
	pcall(function()
		if StarterGui then
			pcall(StarterGui.SetCore, StarterGui, "SendNotification", {
				Title = tostring(titleText),
				Text = tostring(subText),
				Duration = 4,
			})
		end
	end)
	pcall(function()
		local host = spyScreenGui or resolveGuiHost()
		if not host then return end
		local toast = Instance.new("Frame")
		toast.Size = UDim2.new(0, 320, 0, 52)
		toast.Position = UDim2.new(0.5, -160, 0, 14)
		toast.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
		toast.BorderSizePixel = 0
		toast.ZIndex = 50
		toast.Parent = host
		Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)
		local st = Instance.new("UIStroke", toast)
		st.Color = accentColor or Color3.fromRGB(60, 210, 110)
		st.Thickness = 1.6

		local t1 = Instance.new("TextLabel")
		t1.Size = UDim2.new(1, -16, 0, 22)
		t1.Position = UDim2.new(0, 8, 0, 4)
		t1.BackgroundTransparency = 1
		t1.Font = Enum.Font.GothamBold
		t1.TextSize = 12
		t1.TextColor3 = accentColor or Color3.fromRGB(90, 235, 130)
		t1.TextXAlignment = Enum.TextXAlignment.Left
		t1.Text = tostring(titleText)
		t1.ZIndex = 51
		t1.Parent = toast

		local t2 = Instance.new("TextLabel")
		t2.Size = UDim2.new(1, -16, 0, 20)
		t2.Position = UDim2.new(0, 8, 0, 26)
		t2.BackgroundTransparency = 1
		t2.Font = Enum.Font.Code
		t2.TextSize = 11
		t2.TextColor3 = Color3.fromRGB(230, 235, 245)
		t2.TextXAlignment = Enum.TextXAlignment.Left
		t2.TextTruncate = Enum.TextTruncate.AtEnd
		t2.Text = tostring(subText)
		t2.ZIndex = 51
		t2.Parent = toast

		task.delay(4.5, function()
			if toast and toast.Parent then pcall(function() toast:Destroy() end) end
		end)
	end)
end

local function buildMiniHud()
	local hosts = {}
	if Caps.gethui then
		local okH, h = pcall(Caps.gethui)
		if okH and typeofFn(h) == "Instance" then hosts[#hosts + 1] = h end
	end
	if PlayerGui then hosts[#hosts + 1] = PlayerGui end
	if CoreGui then hosts[#hosts + 1] = CoreGui end
	if #hosts == 0 then return end

	for _, h in ipairs(hosts) do
		local old = h:FindFirstChild("AOTR_Waves_Spy_HUD")
		if old then pcall(function() old:Destroy() end) end
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "AOTR_Waves_Spy_HUD"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 999
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local mounted = false
	for _, h in ipairs(hosts) do
		local okP = pcall(function() sg.Parent = h end)
		if okP and sg.Parent == h then mounted = true break end
	end
	if not mounted then return end
	spyScreenGui = sg

	local collapsed = false
	local panel = Instance.new("Frame")
	panel.Size = UDim2.new(0, 356, 0, 204)
	panel.Position = UDim2.new(0, 14, 0, 76)
	panel.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.Draggable = true
	panel.Parent = sg
	Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new("UIStroke", panel)
	stroke.Color = Color3.fromRGB(70, 210, 120)
	stroke.Thickness = 1.4

	local dot = Instance.new("Frame")
	dot.Size = UDim2.new(0, 10, 0, 10)
	dot.Position = UDim2.new(0, 10, 0, 9)
	dot.BackgroundColor3 = Color3.fromRGB(70, 220, 110)
	dot.BorderSizePixel = 0
	dot.Parent = panel
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -60, 0, 22)
	title.Position = UDim2.new(0, 26, 0, 3)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 12
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(245, 245, 250)
	title.Text = "AOTR Waves Collector (.jsonl)"
	title.Parent = panel

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 28, 0, 20)
	minBtn.Position = UDim2.new(1, -34, 0, 4)
	minBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 64)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 12
	minBtn.TextColor3 = Color3.new(1, 1, 1)
	minBtn.Text = "-"
	minBtn.Parent = panel
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 4)

	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, 0, 1, -26)
	body.Position = UDim2.new(0, 0, 0, 26)
	body.BackgroundTransparency = 1
	body.Parent = panel

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, -16, 0, 18)
	statusLbl.Position = UDim2.new(0, 8, 0, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextSize = 11
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextColor3 = Color3.fromRGB(110, 240, 150)
	statusLbl.Text = "Init..."
	statusLbl.Parent = body

	local lastLbl = Instance.new("TextLabel")
	lastLbl.Size = UDim2.new(1, -16, 0, 18)
	lastLbl.Position = UDim2.new(0, 8, 0, 18)
	lastLbl.BackgroundTransparency = 1
	lastLbl.Font = Enum.Font.Code
	lastLbl.TextSize = 11
	lastLbl.TextXAlignment = Enum.TextXAlignment.Left
	lastLbl.TextTruncate = Enum.TextTruncate.AtEnd
	lastLbl.TextColor3 = Color3.fromRGB(170, 210, 255)
	lastLbl.Text = "Last: Chua co su kien"
	lastLbl.Parent = body

	local TAGS = {
		{ id = "IDLE_BG", lbl = "IDLE_BG" },
		{ id = "COMBAT", lbl = "COMBAT" },
		{ id = "WAVES_HQ", lbl = "WAVES_HQ" },
		{ id = "BUILD", lbl = "BUILD" },
		{ id = "END_CHEST", lbl = "CHEST" },
		{ id = "MATCH_RANKS", lbl = "MATCH_S" },
	}
	local tagBtns = {}
	local wavesBtn

	local function refreshHud()
		local inW = isInWaves()
		local rec = shouldRecord()
		local ctx = getMatchContext()
		local modeTxt
		if State.paused then
			modeTxt = "TAM DUNG"
			dot.BackgroundColor3 = Color3.fromRGB(235, 145, 50)
			stroke.Color = Color3.fromRGB(235, 145, 50)
			statusLbl.TextColor3 = Color3.fromRGB(255, 195, 110)
		elseif rec then
			modeTxt = inW and "DANG GHI WAVES" or "DANG GHI (ALL)"
			dot.BackgroundColor3 = Color3.fromRGB(70, 230, 115)
			stroke.Color = Color3.fromRGB(70, 230, 115)
			statusLbl.TextColor3 = Color3.fromRGB(110, 245, 150)
		else
			modeTxt = "CHO VAO WAVES"
			dot.BackgroundColor3 = Color3.fromRGB(240, 200, 60)
			stroke.Color = Color3.fromRGB(240, 200, 60)
			statusLbl.TextColor3 = Color3.fromRGB(255, 225, 110)
		end

		for id, b in pairs(tagBtns) do
			local active = (State.tag == id)
			b.BackgroundColor3 = active and Color3.fromRGB(205, 55, 55) or Color3.fromRGB(34, 38, 48)
			b.TextColor3 = active and Color3.new(1, 1, 1) or Color3.fromRGB(205, 210, 220)
		end
		if wavesBtn then
			wavesBtn.Text = State.wavesOnly and "Chi Waves: ON" or "Chi Waves: OFF"
			wavesBtn.BackgroundColor3 = State.wavesOnly and Color3.fromRGB(45, 130, 85) or Color3.fromRGB(85, 90, 110)
		end
		statusLbl.Text = string.format("%s | W:%s | Ev:%d | Act:%d/%d",
			modeTxt, tostring(ctx.wave or "-"), State.eventCount, State.actorsAcked, State.actorsInjected)
		lastLbl.Text = "Last: " .. tostring(State.lastEventDesc)
	end

	for idx, info in ipairs(TAGS) do
		local col = (idx - 1) % 3
		local row = math.floor((idx - 1) / 3)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0, 108, 0, 26)
		btn.Position = UDim2.new(0, 8 + col * 116, 0, 42 + row * 32)
		btn.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 11
		btn.Text = info.lbl
		btn.Parent = body
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
		btn.MouseButton1Click:Connect(function()
			State.tag = info.id
			emitEvent("phase_marker", { new_tag = info.id }, true)
			flushBuffer(true)
			refreshHud()
		end)
		tagBtns[info.id] = btn
	end

	local snapBtn = Instance.new("TextButton")
	snapBtn.Size = UDim2.new(0, 166, 0, 26)
	snapBtn.Position = UDim2.new(0, 8, 0, 108)
	snapBtn.BackgroundColor3 = Color3.fromRGB(45, 110, 185)
	snapBtn.Font = Enum.Font.GothamBold
	snapBtn.TextSize = 11
	snapBtn.TextColor3 = Color3.new(1, 1, 1)
	snapBtn.Text = "Snapshot HQ / UI"
	snapBtn.Parent = body
	Instance.new("UICorner", snapBtn).CornerRadius = UDim.new(0, 5)
	snapBtn.MouseButton1Click:Connect(function()
		takeSnapshot("hud_button")
		refreshHud()
	end)

	wavesBtn = Instance.new("TextButton")
	wavesBtn.Size = UDim2.new(0, 166, 0, 26)
	wavesBtn.Position = UDim2.new(0, 182, 0, 108)
	wavesBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 85)
	wavesBtn.Font = Enum.Font.GothamBold
	wavesBtn.TextSize = 11
	wavesBtn.TextColor3 = Color3.new(1, 1, 1)
	wavesBtn.Text = "Chi Waves: ON"
	wavesBtn.Parent = body
	Instance.new("UICorner", wavesBtn).CornerRadius = UDim.new(0, 5)
	wavesBtn.MouseButton1Click:Connect(function()
		State.wavesOnly = not State.wavesOnly
		refreshHud()
	end)

	local pauseBtn = Instance.new("TextButton")
	pauseBtn.Size = UDim2.new(0, 166, 0, 26)
	pauseBtn.Position = UDim2.new(0, 8, 0, 140)
	pauseBtn.BackgroundColor3 = Color3.fromRGB(70, 75, 90)
	pauseBtn.Font = Enum.Font.GothamBold
	pauseBtn.TextSize = 11
	pauseBtn.TextColor3 = Color3.new(1, 1, 1)
	pauseBtn.Text = "Tam dung / Tiep tuc"
	pauseBtn.Parent = body
	Instance.new("UICorner", pauseBtn).CornerRadius = UDim.new(0, 5)
	pauseBtn.MouseButton1Click:Connect(function()
		State.paused = not State.paused
		flushBuffer(true)
		refreshHud()
	end)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(0, 166, 0, 26)
	stopBtn.Position = UDim2.new(0, 182, 0, 140)
	stopBtn.BackgroundColor3 = Color3.fromRGB(130, 45, 45)
	stopBtn.Font = Enum.Font.GothamBold
	stopBtn.TextSize = 11
	stopBtn.TextColor3 = Color3.new(1, 1, 1)
	stopBtn.Text = "Luu file & Dung"
	stopBtn.Parent = body
	Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 5)
	stopBtn.MouseButton1Click:Connect(function()
		if type(gEnv.__AOTR_WAVES_SPY_STOP) == "function" then
			gEnv.__AOTR_WAVES_SPY_STOP()
		end
	end)

	minBtn.MouseButton1Click:Connect(function()
		collapsed = not collapsed
		body.Visible = not collapsed
		panel.Size = collapsed and UDim2.new(0, 230, 0, 28) or UDim2.new(0, 356, 0, 204)
		minBtn.Text = collapsed and "+" or "-"
	end)

	refreshHud()
	task.spawn(function()
		local blink, tickN = false, 0
		while State.running and sg.Parent do
			task.wait(0.5)
			blink = not blink
			tickN = tickN + 1
			local inW = isInWaves()
			if inW and not State.wavesNotified then
				State.wavesNotified = true
				pcall(injectActors)
				pcall(takeSnapshot, "entered_waves")
				showToast("AOTR Collector: DANG GHI WAVES", "Actors: " .. tostring(State.actorsAcked) .. "/" .. tostring(State.actorsInjected) .. " | Luu: " .. LOG_PATH, Color3.fromRGB(70, 230, 115))
			elseif inW and tickN % 8 == 0 then
				pcall(injectActors)
			end
			local ctx = getMatchContext()
			if inW and ctx.wave ~= nil and ctx.wave ~= State.lastWaveSeen then
				State.lastWaveSeen = ctx.wave
				pcall(takeSnapshot, "wave_" .. tostring(ctx.wave))
			end
			pcall(refreshHud)
			if shouldRecord() then
				dot.BackgroundTransparency = blink and 0.45 or 0
			else
				dot.BackgroundTransparency = 0
			end
		end
	end)
end

buildMiniHud()
if isInWaves() then
	State.wavesNotified = true
	showToast("AOTR Waves Collector DANG CHAY", "Actors: " .. tostring(State.actorsInjected) .. " | " .. LOG_PATH, Color3.fromRGB(70, 230, 115))
else
	showToast("AOTR Collector: CHO VAO WAVES", "Chi ghi o Waves = ON (vao Waves tu bat)", Color3.fromRGB(240, 200, 60))
end
task.delay(2, function()
	if State.running and shouldRecord() then
		pcall(takeSnapshot, "initial_auto")
	end
end)

gEnv.__AOTR_WAVES_SPY_STOP = function()
	if not State.running then return end
	State.running = false
	flushBuffer(true)
	for _, c in ipairs(State.conns) do
		pcall(function() c:Disconnect() end)
	end
	State.conns = {}
	if spyScreenGui and spyScreenGui.Parent then
		pcall(function() spyScreenGui:Destroy() end)
	end
	print("[AOTR Collector] Stopped. Saved -> " .. LOG_PATH)
end

print("[AOTR Collector] Ready -> " .. LOG_PATH .. " | Actors hooked: " .. tostring(State.actorsInjected))

