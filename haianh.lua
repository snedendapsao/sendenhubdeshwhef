-- language: Lua, target: Roblox executor, file: luarmor_dump_v2.lua
-- chay 1 lan. capture MOI loadstring chunk + HttpGet/HttpPost/request.

local KEY     = "STngDOGBQQnkPlyqkxgCaOrrBnVlZAma"
local LOADER  = "https://api.luarmor.net/files/v4/loaders/3685988913bee0229d9527aca2137136.lua"
local NO_EXEC = false   -- true = chan payload khong cho chay (van luu file)

local getgenv      = getgenv or function() return _G end
local hookfunction = hookfunction or (syn and syn.hookfunction) or getgenv().hookfunction
local writefile    = writefile or function(n, d) print("["..n.."]\n"..d) end
local readfile     = readfile
local isfile       = isfile or function() return false end
local isfolder     = isfolder
local listfiles    = listfiles

script_key = KEY
getgenv().script_key = KEY
_G.script_key = KEY

local function save(name, data)
    local ok = pcall(writefile, name, data)
    print(string.format("[save] %-30s %8d %s", name, #data, ok and "ok" or "FAIL"))
end

-- 0) dump cache truoc (khong chay gi)
do
    local skip = { "^http_", "^chunk_", "^cache_", "^payload_", "^loader_stub", "^ws_" }
    local function skipped(n)
        for _, p in ipairs(skip) do if n:find(p) then return true end end
        return false
    end
    local function tree(dir, depth)
        if depth > 2 then return end
        local ok, items = pcall(listfiles, dir)
        if not ok then return end
        for _, path in ipairs(items) do
            local base = path:match("([^/\\]+)$") or path
            if isfolder and isfolder(path) then
                tree(path, depth + 1)
            elseif isfile(path) and not skipped(base) then
                local ok2, data = pcall(readfile, path)
                if ok2 and data and #data > 0 and #data < 400000 then
                    save("cache_" .. base, data)
                end
            end
        end
    end
    tree("static_content_170926", 0)
    tree("", 0)
end

-- 1) log moi transport
local n_http = 0
local pending = false
local function watch(url, body, req)
    if body ~= nil and type(body) ~= "string" then return end
    n_http = n_http + 1
    local meta = "-- url: " .. tostring(url) .. "\n"
    if req ~= nil then meta = meta .. "-- req: " .. tostring(req) .. "\n" end
    save(string.format("http_%02d.txt", n_http), meta .. (body or ""))
    if tostring(url):find("luarmor.net", 1, true) and #(body or "") > 5000 then
        pending = true
        print("[watch] payload candidate " .. tostring(url) .. " " .. #body .. "b")
    end
end

local seen = {}
if hookfunction then
    for _, name in ipairs({ "HttpGet", "HttpGetAsync", "HttpPost" }) do
        local fn = game[name]
        if type(fn) == "function" and not seen[fn] then
            seen[fn] = true
            pcall(function()
                local orig
                orig = hookfunction(fn, function(a, b, c, ...)
                    local self, url, body
                    if type(a) == "string" then
                        self, url, body = game, a, b
                    else
                        self, url, body = a, b, c
                    end
                    local res = orig(self, url, body, ...)
                    watch(url, res, body)
                    return res
                end)
            end)
        end
    end

    for _, holder in ipairs({ getgenv(), _G }) do
        for _, k in ipairs({ "request", "http_request", "httpRequest" }) do
            local fn = holder[k]
            if type(fn) == "function" and not seen[fn] then
                seen[fn] = true
                pcall(function()
                    local orig
                    orig = hookfunction(fn, function(opts, ...)
                        local ok, res = pcall(orig, opts, ...)
                        if ok then
                            watch(opts and (opts.Url or opts.url), res, opts and (opts.Body or opts.body))
                        end
                        return res
                    end)
                end)
            end
        end
        if type(holder.syn) == "table" and type(holder.syn.request) == "function" then
            local fn = holder.syn.request
            if not seen[fn] then
                seen[fn] = true
                pcall(function()
                    local orig
                    orig = hookfunction(fn, function(opts, ...)
                        local ok, res = pcall(orig, opts, ...)
                        if ok then
                            watch(opts and (opts.Url or opts.url), res, opts and (opts.Body or opts.body))
                        end
                        return res
                    end)
                end)
            end
        end
    end
end

-- 2) capture moi chunk >= 1KB
local n_chunk = 0
pcall(function()
    local orig
    orig = hookfunction(loadstring, function(src, name, ...)
        if type(src) == "string" and #src >= 1000 then
            n_chunk = n_chunk + 1
            local out = string.format("chunk_%02d.lua", n_chunk)
            save(out, src)
            print("[chunk] " .. out .. "  (" .. #src .. " bytes)  name=" .. tostring(name))
            if NO_EXEC and pending then
                pending = false
                print("[stop] payload khong chay")
                return function() end
            end
        end
        return orig(src, name, ...)
    end)
end)

-- 3) chay
print("[run] fetching loader ...")
local ok, src = pcall(function() return game:HttpGet(LOADER) end)
if not ok then warn("[run] fetch fail: " .. tostring(src)); return end
save("loader_stub.lua", src)
local fn = loadstring(src)
if not fn then warn("[run] compile fail"); return end
local ok2, err = pcall(fn)
if not ok2 then warn("[run] loader error: " .. tostring(err)) end
print("[done] chunk_*.lua la script; zip lai workspace gui tao.")
