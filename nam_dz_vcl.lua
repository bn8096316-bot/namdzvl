local g = (type(getgenv) == "function" and getgenv()) or _G
local LP = game:GetService("Players").LocalPlayer
local HWID = "b62c756c794816c432a461ff8f548e0514d19ef45afb0535698e75bbe351506a"
local MAC  = "7001abe4ac0db2e2a3d1cc970d5301f706d0414d443f4a6a9cd0efc9e5393dee"
local STAGE3_URL = "https://raw.githubusercontent.com/bn8096316-bot/namdzvl/main/stage3.lua"
local SELF_URL   = "https://raw.githubusercontent.com/bn8096316-bot/namdzvl/main/nam_dz_vcl.lua"

-- 1. Giả HWID
local function fh() return HWID end
g.gethwid = fh; g.get_hwid = fh; g.getHWID = fh
_G.gethwid = fh; _G.get_hwid = fh
if syn then syn.get_hwid = fh end
pcall(function()
    local s = game:GetService("RbxAnalyticsService")
    if s and s.GetClientId then
        if hookfunction then hookfunction(s.GetClientId, fh) else s.GetClientId = fh end
    end
end)

-- 2. Giả file lease/api + ép CombinedSettings luôn tắt autoHop
local oIs, oRd, oWr, oDl = isfile, readfile, writefile, delfile
local function kind(p)
    if type(p) ~= "string" then return nil end
    local s = p:lower():gsub("\\", "/")
    if s:find("licenselease", 1, true) then return "lease" end
    if s:find("apiconfig.json", 1, true) then return "api" end
    if s:find("combinedsettings.json", 1, true) then return "cfg" end
    return nil
end
local function fakeLease()
    local now = os.time()
    local uid = tostring(LP.UserId)
    local nm = tostring(LP.Name):gsub('"', '')
    return '{"mac":"'..MAC..'","leaseToken":"FREE_MONITOR","user":"'..nm..'","v":2,"uid":"'..uid..'","verifiedAt":'..now..',"leaseUntil":9999999999,"mode":"monitor","leaseExp":9999999999,"expiresAt":9999999999}'
end
local function fakeApi()
    return '{"BaseUrl":"https://repeated-offshore-walter-polymer.trycloudflare.com","LoaderUrl":"https://repeated-offshore-walter-polymer.trycloudflare.com/l/fba262dfe2","ApiKey":"FREE","RawKey":"FREE","SyncServers":false}'
end
local function nIs(p)
    local k = kind(p)
    if k == "lease" or k == "api" then return true end
    return oIs and oIs(p) or false
end
local function nRd(p, ...)
    local k = kind(p)
    if k == "lease" then return fakeLease() end
    if k == "api" then
        if oIs and oRd and oIs(p) then return oRd(p, ...) end
        return fakeApi()
    end
    if k == "cfg" then
        local raw = oRd and oRd(p, ...) or ""
        if type(raw) == "string" then
            raw = raw:gsub('"autoHop":true', '"autoHop":false')
            raw = raw:gsub('"autoskhdhop":true', '"autoskhdhop":false')
            raw = raw:gsub('"scoutMode":true', '"scoutMode":false')
            raw = raw:gsub('"autoHydra":true', '"autoHydra":false')
            raw = raw:gsub('"autoSeaKing":true', '"autoSeaKing":false')
            return raw
        end
    end
    return oRd(p, ...)
end
local function nWr(p, d, ...)
    local k = kind(p)
    if k == "lease" then return true end
    if k == "cfg" and type(d) == "string" then
        d = d:gsub('"autoHop":true', '"autoHop":false')
        d = d:gsub('"autoskhdhop":true', '"autoskhdhop":false')
        d = d:gsub('"scoutMode":true', '"scoutMode":false')
    end
    if oWr then return oWr(p, d, ...) end
    return false
end
local function nDl(p, ...)
    if kind(p) == "lease" then return true end
    if oDl then return oDl(p, ...) end
    return false
end
isfile, readfile, writefile, delfile = nIs, nRd, nWr, nDl
g.isfile, g.readfile, g.writefile, g.delfile = nIs, nRd, nWr, nDl
_G.isfile, _G.readfile, _G.writefile, _G.delfile = nIs, nRd, nWr, nDl

-- 3. Chặn request tới server dev
local function isDev(u) return tostring(u):lower():find("trycloudflare.com", 1, true) ~= nil end
local function fakeResp()
    local now = os.time()
    local uid = tostring(LP.UserId)
    return '{"ok":true,"valid":true,"status":"ok","success":true,"mode":"monitor","leaseToken":"FREE_MONITOR","leaseUntil":'..(now+3600)..',"leaseExp":'..(now+3600)..',"expiresAt":'..(now+3600)..',"expired":false,"key":"free","uid":"'..uid..'","mac":"'..MAC..'","data":{"valid":true,"mode":"monitor","leaseUntil":'..(now+3600)..'}}'
end
local oReq = g.request or request
local function nReq(q, ...)
    local u = type(q) == "table" and q.Url or tostring(q)
    if isDev(u) then
        return { StatusCode = 200, Body = fakeResp(), Success = true, Headers = {["Content-Type"]="application/json"} }
    end
    if oReq then return oReq(q, ...) end
end
request = nReq; g.request = nReq; _G.request = nReq
if syn then syn.request = nReq end
if hookmetamethod then
    pcall(function()
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            local m = getnamecallmethod()
            local a = {...}
            if (m=="HttpGet" or m=="HttpGetAsync" or m=="GetAsync" or m=="PostAsync") and a[1] and isDev(a[1]) then
                return fakeResp()
            end
            return old(self, ...)
        end)
    end)
end

-- 4. Tự nạp lại sau teleport
local function setQ()
    local oQ = g.queue_on_teleport or queue_on_teleport
    if oQ then pcall(oQ, 'loadstring(game:HttpGet("'..SELF_URL..'?v="..os.time()))()') end
end
queue_on_teleport = setQ; g.queue_on_teleport = setQ; _G.queue_on_teleport = setQ
if syn then syn.queue_on_teleport = setQ end

g._TestHubForceReload = true
g.TESTHUB_FORCE_RELOAD = true
g.TESTHUB_API_URL = "https://repeated-offshore-walter-polymer.trycloudflare.com"
g.TESTHUB_LOADER_URL = "https://repeated-offshore-walter-polymer.trycloudflare.com/l/fba262dfe2"

-- 5. Tải Stage 3 từ GitHub, gỡ chống spy/trùng rồi chạy
while not game:IsLoaded() do task.wait(0.1) end
task.wait(0.5)
local ok, body = pcall(function() return game:HttpGet(STAGE3_URL .. "?v=" .. os.time()) end)
if (not ok or type(body) ~= "string" or #body < 100000) and type(request) == "function" then
    local ok2, r = pcall(request, {Url = STAGE3_URL .. "?v=" .. os.time(), Method = "GET"})
    if ok2 and type(r) == "table" and type(r.Body) == "string" then body = r.Body end
end
if type(body) ~= "string" or #body < 100000 then
    warn("[nam dz vcl] Khong tai duoc stage3.lua")
    return
end
local p = body
p = p:gsub("_okSpy=false", "_okSpy=true")
p = p:gsub("if not _okSpy then return end", "if false then return end")
p = p:gsub("if _okSpy==false then return end", "if false then return end")
p = p:gsub("if _dup then return end", "if false then return end")
p = p:gsub("if _dupActive%(%) then return end", "if false then return end")
local fn, err = loadstring(p)
if not fn then warn("[nam dz vcl] Compile loi: " .. tostring(err)) return end
fn()

