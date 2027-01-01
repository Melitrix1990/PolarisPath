-- Starts PolarisPath, listens for talent and level changes, and handles /polaris.
local ADDON, ns = ...

local frame = CreateFrame("Frame")
local events = {}

function events.ADDON_LOADED(name)
    if name == ADDON then
        frame:UnregisterEvent("ADDON_LOADED")
        ns.LoadSettings()
    end
end

function events.PLAYER_LOGIN()
    ns.LoadTree()
    if not ns.tree then
        return
    end
    ns.AddOptionsPage()
    ns.WatchTalentWindow()
    -- Talents can take a moment to arrive after logging in.
    ns.RefreshNow()
    C_Timer.After(5, function()
        ns.treeChecked = true
        ns.Refresh()
    end)
end

local function changed()
    if ns.tree then
        ns.Refresh(0.1)
    end
end
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
    "ACTIVE_COMBAT_CONFIG_CHANGED", "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "TRAIT_NODE_CHANGED",
    "TRAIT_TREE_CURRENCY_INFO_UPDATED" }) do
    events[event] = changed
end

-- The point comes a moment after the level does.
function events.PLAYER_LEVEL_UP()
    if ns.tree then
        C_Timer.After(1, ns.Refresh)
    end
end

frame:SetScript("OnEvent", ns.Guard(function(_, event, ...)
    events[event](...)
end))
for event in pairs(events) do
    -- An event this client doesn't have raises an error, and PolarisPath can do without any one of them.
    pcall(frame.RegisterEvent, frame, event)
end

SLASH_POLARISPATH1 = "/polaris"
SLASH_POLARISPATH2 = "/polarispath"
local COMMANDS = {
    [""] = ns.Open,
    import = function()
        ns.Dialogs.Import()
    end,
    guide = function()
        ns.Open(true, "guide")
    end,
    settings = function()
        ns.Open(true, "settings")
    end,
    reset = function()
        ns.db.window, ns.db.cardPlace = nil, nil
        ns.Print("The window and card will be back in their usual places after you type |cffffd100/reload|r.")
    end,
    report = function()
        if #ns.errors == 0 then
            ns.Print("No problems noted.")
        end
        for _, err in ipairs(ns.errors) do
            ns.Print(err)
        end
    end,
}
SlashCmdList.POLARISPATH = ns.Guard(function(text)
    if not ns.tree then
        ns.Open()
        return
    end
    local command = COMMANDS[strtrim(text or ""):lower()]
    if command then
        command()
    else
        ns.Print("Try |cffffd100/polaris guide|r to see everything PolarisPath can do.")
    end
end)

-- The key binding in Bindings.xml, and its names in the game's keybinding list.
BINDING_HEADER_POLARISPATH = "PolarisPath"
BINDING_NAME_POLARISPATH_TOGGLE = "Open or close PolarisPath"
PolarisPath_Toggle = ns.Guard(function()
    ns.Open()
end)
