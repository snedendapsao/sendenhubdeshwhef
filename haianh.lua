-- language: Lua, target: Roblox executor, file: map.lua
-- chay 1 lan trong game. hook string/buffer + HttpGet/Post + remote, roi chay loader.
-- bat feature 1-2 phut -> zip workspace.

local KEY    = "STngDOGBQQnkPlyqkxgCaOrrBnVlZAma"
local LOADER = "https://api.luarmor.net/files/v4/loaders/3685988913bee0229d9527aca2137136.lua"

local TRACE_STRINGS = true
local TRACE_HTTP    = true
local TRACE_REMOTES = true   -- hook __namecall; neu anti-tamper soi, dat false

local getgenv         = getgenv or function() return _G end
local hookfunction    = hookfunction or (syn and syn.hookfunction) or getgenv().hookfunction
local hookmetamethod  = hookmetamethod or (syn and syn.hookmetamethod)
local getnamecallmethod = getnamecallmethod or (syn and syn.getnamecallmethod)
local writefile       = writefile or function() end

assert(hookfunction, "executor khong co hookfunction")

-- ---------- strings ----------
local s_seen, s_out, s_n = {}, {}, 0
local function add_str(s)
    if type(s) ~= "string" or #s < 2 or #s > 2000 then return end
    if s:find("^[%z\1-\8\11\12\14-\31\127]+$") then return end
    if s_seen[s] then return end
    s_seen[s] = true
    s_n = s_n + 1
    if s_n <= 30000 then s_out[s_n] = s end
end

-- ---------- http ----------
local h_seen, h_out, h_n, h_body = {}, {}, 0, 0
local function add_http(url, body)
    url = tostring(url)
    if #url > 500 then url = url:sub(1, 500) .. "..." end
    if h_seen[url] then return end
    h_seen[url] = true
    h_n = h_n + 1
    local blen = (type(body) == "string") and #body or 0
    h_out[h_n] = string.format("%6d  %s", blen, url)
    if type(body) == "string" and blen > 200 and blen < 300000 then
        h_body = h_body + 1
        pcall(writefile, string.format("body_%02d.lua", h_body), "-- " .. url .. "\n" .. body)
    end
end

-- ---------- remotes ----------
local r_seen, r_out, r_n = {}, {}, 0
local REMOTE_METHODS = { FireServer = true, InvokeServer = true, Fire = true, Invoke = true }
local function add_remote(self, method, ...)
    local name = "?"
    pcall(function() name = tostring(self) end)
    local args = select("#", ...)
    local parts = {}
    for i = 1, math.min(args, 4) do
        local v = select(i, ...)
        local t = type(v)
        local sv = tostring(v)
        if #sv > 60 then sv = sv:sub(1, 60) .. "~" end
        parts[i] = t .. ":" .. sv
    end
    local sig = name .. "|" .. method .. "|" .. table.concat(parts, ",")
    if r_seen[sig] then
        r_seen[sig] = r_seen[sig] + 1
        return
    end
    r_seen[sig] = 1
    r_n = r_n + 1
    r_out[r_n] = string.format("%s  %-13s %s", name, method, table.concat(parts, " ; "))
end

-- ---------- hooks ----------
local function flush()
    pcall(writefile, "map_strings.txt", table.concat(s_out, "\n"))
    pcall(writefile, "map_http.txt", table.concat(h_out, "\n"))
    pcall(writefile, "map_remotes.txt", table.concat(r_out, "\n"))
    print(string.format("[map] strings=%d http=%d remotes=%d", s_n, h_n, r_n))
end

task.spawn(function()
    while true do
        task.wait(5)
        flush()
    end
end)

if TRACE_STRINGS then
    local SH = {
        { string, "char" }, { utf8, "char" },
        { buffer, "writestring" }, { buffer, "readstring" }, { buffer, "tostring" },
    }
    for _, pair in ipairs(SH) do
        local tbl, k = pair[1], pair[2]
        if type(tbl) == "table" or type(tbl) == "userdata" then
            local fn = tbl[k]
            if type(fn) == "function" then
                pcall(function()
                    local orig
                    orig = hookfunction(fn, function(...)
                        local r = orig(...)
                        add_str(r)
                        return r
                    end)
                end)
            end
        end
    end
end

if TRACE_HTTP and hookfunction then
    for _, name in ipairs({ "HttpGet", "HttpGetAsync", "HttpPost" }) do
        local fn = game[name]
        if type(fn) == "function" then
            pcall(function()
                local orig
                orig = hookfunction(fn, function(a, b, c, ...)
                    local self, url, body
                    if type(a) == "string" then self, url, body = game, a, b
                    else self, url, body = a, b, c end
                    local r = orig(self, url, body, ...)
                    add_http(url, r)
                    return r
                end)
            end)
        end
    end
end

if TRACE_REMOTES and hookmetamethod and getnamecallmethod then
    pcall(function()
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            local m = getnamecallmethod()
            if REMOTE_METHODS[m] then
                pcall(add_remote, self, m, ...)
            end
            return old(self, ...)
        end)
    end)
end

-- ---------- run ----------
script_key = KEY
getgenv().script_key = KEY
_G.script_key = KEY

print("[map] fetching loader ...")
local ok, src = pcall(function() return game:HttpGet(LOADER) end)
if not ok then warn("[map] loader fetch fail: " .. tostring(src)); return end
local fn = loadstring(src)
if not fn then warn("[map] compile fail"); return end
print("[map] running loader ...")
local ok2, err = pcall(fn)
if not ok2 then warn("[map] loader error: " .. tostring(err)) end
flush()
print("[map] done. mo UI, bat tung feature, roi zip workspace.")
