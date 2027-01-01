-- PolarisPath: shared helpers, the error guard, and saved settings.
local ADDON, ns = ...

local type, pairs, tostring = type, pairs, tostring
local xpcall, select = xpcall, select

ns.NAME = "PolarisPath"
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "1.0.0"
ns.errors = {}

local ICON = "|T" .. ns.MEDIA .. "Icon:16:16|t "

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage(ICON .. "|cffffd100PolarisPath|r  " .. text)
end

-- Problems are noted here for /polaris report instead of opening the game's error window.
local told = false
local function onError(err)
    local errors = ns.errors
    err = tostring(err)
    for _, old in pairs(errors) do
        if old == err then
            return
        end
    end
    if #errors < 20 then
        errors[#errors + 1] = err
    end
    if not told then
        told = true
        ns.Print("Something didn't work as expected. Type |cffffd100/polaris report|r to see the details.")
    end
end

---Wraps a function so that an error in it is noted once and never interrupts play.
function ns.Guard(fn)
    return function(...)
        local n, args = select("#", ...), { ... }
        local ok, a, b = xpcall(function()
            return fn(unpack(args, 1, n))
        end, onError)
        if ok then
            return a, b
        end
    end
end

-- Values the game hides from addons can't be compared, so they're treated as missing.
function ns.Readable(value)
    if value ~= nil and issecretvalue and issecretvalue(value) then
        return nil
    end
    return value
end

local DEFAULTS = {
    card = true, -- the small next-point card
    cardOnlyReady = false, -- ...only while there's a point to spend
    cardLocked = false,
    toast = true, -- the level-up banner
    glow = true, -- the star and glow in the game's talent window
    panel = true, -- the path beside the game's talent window
    paint = true, -- the theme on the game's talent window
    minimap = true,
    minimapAngle = 215,
}

function ns.LoadSettings()
    if type(PolarisPathDB) ~= "table" then
        PolarisPathDB = {}
    end
    if type(PolarisPathCharDB) ~= "table" then
        PolarisPathCharDB = {}
    end
    ns.db, ns.char = PolarisPathDB, PolarisPathCharDB
    for key, value in pairs(DEFAULTS) do
        if type(ns.db[key]) ~= type(value) then
            ns.db[key] = value
        end
    end
    if type(ns.char.builds) ~= "table" then
        ns.char.builds = {}
    end
    if type(ns.char.active) ~= "table" then
        ns.char.active = {}
    end
    if type(ns.char.offered) ~= "table" then
        ns.char.offered = {}
    end
    if type(ns.char.theme) ~= "number" then
        ns.char.theme = 0
    end
end

-- Anything that shows the build redraws through here. Requests close together become one.
local views, due = {}, nil

function ns.OnRefresh(fn)
    views[#views + 1] = ns.Guard(fn)
end

ns.RefreshNow = ns.Guard(function()
    due = nil
    ns.ReadPlayer()
    for i = 1, #views do
        views[i]()
    end
end)

function ns.Refresh(delay)
    if due then
        return
    end
    due = true
    C_Timer.After(delay or 0, function()
        if due then
            ns.RefreshNow()
        end
    end)
end
