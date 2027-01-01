-- PolarisPath's main window: its pages, the trees, and the settings.
local _, ns = ...

local ipairs, unpack = ipairs, unpack
local CreateFrame = CreateFrame
local UI, Tree, Builds, Dialogs, Theme = ns.UI, ns.Tree, ns.Builds, ns.Dialogs, ns.Theme
local C = UI.C

local WIDTH, HEIGHT = 950, 592
local SIDE = 250

-- What's on show: the followed build, its steps and ranks, and whether it's being edited.
ns.view = { ranks = {}, steps = {}, editing = false }

local window, drawTrees

local function updateView()
    local view = ns.view
    local build = Builds.Active()
    if build ~= view.build then
        view.editing = false
    end
    view.build = build
    view.steps = build and Builds.Steps(build) or {}
    view.ranks = build and Tree.Ranks(ns.tree, build.picks) or {}
end

function ns.StopEditing()
    local view = ns.view
    -- Once it's changed, a guide's build is the player's own.
    if view.editing and view.before and view.build
        and table.concat(view.before.picks, ",") ~= table.concat(view.build.picks, ",") then
        view.build.guide = nil
    end
    view.editing = false
    view.before = nil
end

---A short message along the bottom of the window. Once it's gone, window.idle shows instead.
local function showIdle()
    window.noticeID = nil
    window.notice:SetText(window.idle or "")
    window.notice:SetTextColor(unpack(C.muted))
end

local notices = 0
function ns.Notice(text, color)
    if not window then
        return
    end
    notices = notices + 1
    local id = notices
    window.noticeID = id
    window.notice:SetText(text)
    window.notice:SetTextColor(unpack(C[color or "text"]))
    C_Timer.After(5, function()
        if window.noticeID == id then
            showIdle()
        end
    end)
end

-- Parts -------------------------------------------------------------------------------------------------

local function makeHeader(page)
    window.picker = UI.Picker(page, 284, function()
        return window:GetFrameLevel() + 40
    end)
    window.picker:SetPoint("TOPLEFT", 86, -34)
    window.subtitle = UI.Text(page, "strong", "accent")
    window.emblem = Theme.Emblem(page, 34, "ARTWORK")
    window.emblem:SetPoint("LEFT", window.picker, "RIGHT", 14, 0)
    window.subtitle:SetPoint("LEFT", window.emblem, "RIGHT", 8, 0)
    Theme.Watch(function()
        window.subtitle:SetTextColor(unpack(C.accent))
    end)
    window.import = UI.Button(page, "Import build", function()
        Dialogs.Import()
    end)
    window.import:SetPoint("TOPRIGHT", -14, -37)
end

local function makeFooter(page)
    window.notice = UI.Text(page, "body")
    window.notice:SetPoint("BOTTOMLEFT", 18, 17)
    window.notice:SetPoint("BOTTOMRIGHT", -430, 17)
    window.link = UI.Button(page, "Copy link", function()
        Dialogs.Copy(ns.view.build)
    end)
    window.link:SetPoint("BOTTOMRIGHT", -14, 11)
    window.rename = UI.Button(page, "Rename", function()
        Dialogs.Rename(ns.view.build)
    end)
    window.rename:SetPoint("RIGHT", window.link, "LEFT", -4, 0)
    window.edit = UI.Button(page, "Edit build", function()
        local view = ns.view
        if view.editing then
            ns.StopEditing()
            ns.Notice("Build saved.", "green")
        else
            view.editing = true
            view.before = { order = view.build.order, picks = { unpack(view.build.picks) } }
            ns.Notice("Left-click a talent to add a point, right-click to remove one.")
        end
        ns.RefreshNow()
    end)
    window.edit:SetPoint("RIGHT", window.rename, "LEFT", -4, 0)
    window.undo = UI.Button(page, "Undo changes", function()
        local view = ns.view
        if view.before and view.build then
            view.build.picks, view.build.order = view.before.picks, view.before.order
        end
        ns.StopEditing()
        ns.RefreshNow()
    end)
    window.undo:SetPoint("RIGHT", window.edit, "LEFT", -4, 0)
end

-- Drawing -------------------------------------------------------------------------------------------------

---What to say about points that were learned outside the build, if any.
function ns.ExtraNote(view)
    local extra = view.build and not view.editing and view.steps.extra or 0
    return extra > 0 and "You've learned " .. extra .. (extra == 1 and " point that isn't" or " points that aren't")
        .. " in this build" or nil
end

---The player's level, main tree and class.
function ns.Subtitle()
    return "Level " .. ns.player.level .. " " .. (Theme.tree and ns.tree.tabs[Theme.tree].name .. " " or "")
        .. UnitClass("player")
end

local function draw()
    if not window or not window:IsShown() then
        return
    end
    local page = window.pages[window.page]
    if page.Draw then
        page:Draw()
    end
    local view = ns.view
    drawTrees(view)
    window.next:Draw(view)
    window.path:Draw(view)
    window.picker:Draw(view)

    local build = view.build
    window.subtitle:SetText(ns.Subtitle())
    Theme.DrawEmblem(window.emblem, Theme.tree)
    window.path.count:SetText(build and (#build.picks .. " of 51 points") or "")
    window.path.empty:SetShown(not build or #build.picks == 0)
    window.path.empty:SetText(build and "Points appear here in the order you'll learn them."
        or "1.  Choose a build from the menu at the top.\n\n"
        .. "2.  Or copy a link from a talent calculator and choose Import build.\n\n"
        .. "3.  Follow the star as you level.")
    for _, key in ipairs({ "link", "rename", "edit" }) do
        window[key]:SetShown(build ~= nil)
    end
    window.link:SetReady(build ~= nil and #build.picks > 0)
    window.edit:SetLabel(view.editing and "Done" or "Edit build")
    window.undo:SetShown(view.editing and view.before ~= nil)
    local extra = ns.ExtraNote(view)
    window.idle = extra and extra .. ", framed in red." or ""
    if not window.noticeID then
        showIdle()
    end
end

-- Settings page -------------------------------------------------------------------------------------------

---The list of settings, for the page here and the one in the game's options.
function UI.SettingsList(parent)
    local rows = {}
    local function check(key, label)
        local row = UI.Check(parent, label, function()
            return ns.db[key]
        end, function(on)
            ns.db[key] = on
            ns.Refresh()
        end)
        row:SetPoint("TOPLEFT", 0, -#rows * 29)
        rows[#rows + 1] = row
    end
    check("panel", "Show my path beside the game's talent window")
    check("paint", "Colour the game's talent window to match my build")
    check("glow", "Mark my next talent in the game's talent window")
    check("card", "Show the next point card on screen")
    check("cardOnlyReady", "Only show the card when I have a point to spend")
    check("cardLocked", "Lock the card in place")
    check("toast", "Show a banner when I earn a talent point")
    check("minimap", "Show the minimap button")
    return function()
        for _, row in ipairs(rows) do
            row:Update()
        end
    end
end

local function makeSettings(page)
    local panel = UI.Inset(page, 0.72)
    panel:SetPoint("TOPLEFT", 14, -84)
    panel:SetPoint("BOTTOMRIGHT", -14, 14)
    local function heading(text, y)
        local label = UI.Text(panel, "strong", "gold", "CENTER")
        label:SetPoint("TOP", 0, y)
        label:SetText(text)
        UI.Divider(panel, 560):SetPoint("TOP", 0, y + 8)
    end
    heading("What to show", -18)
    local list = CreateFrame("Frame", nil, panel)
    list:SetPoint("TOP", 0, -56)
    list:SetSize(380, 240)
    page.Update = UI.SettingsList(list)

    heading("Theme", -314)
    local note = UI.Text(panel, "body", "muted", "CENTER")
    note:SetPoint("TOP", 0, -352)
    note:SetText("The colours follow your build's main tree, or you can choose one for this character.")
    local names, buttons, left = { "Match my build" }, {}, 0
    for t, tab in ipairs(ns.tree.tabs) do
        names[t + 1] = tab.name
    end
    local row = CreateFrame("Frame", nil, panel)
    row:SetPoint("TOP", 0, -380)
    for i, name in ipairs(names) do
        local button = UI.Button(row, name, function()
            ns.char.theme = i - 1
            ns.RefreshNow()
        end)
        button:SetPoint("TOPLEFT", left, 0)
        button.star = UI.Art(button, "Star", 20, "OVERLAY")
        button.star:SetPoint("CENTER", button, "TOPLEFT", 5, -4)
        left = left + button:GetWidth() + 6
        buttons[i] = button
    end
    row:SetSize(left - 6, 24)
    function page:Draw()
        self.Update()
        for i, button in ipairs(buttons) do
            button.star:SetShown(i - 1 == (ns.char.theme or 0))
        end
    end
    local version = UI.Text(panel, "small", "dim", "CENTER")
    version:SetPoint("BOTTOM", 0, 16)
    version:SetText("PolarisPath " .. ns.VERSION)
end

-- The window ------------------------------------------------------------------------------------------------

local PAGES = { { "talents", "Talents" }, { "guide", "Guide" }, { "settings", "Settings" } }

local function showPage(name)
    window.picker.menu:Hide()
    Dialogs.Close()
    UI.HideTip()
    window.page = name
    for key, page in pairs(window.pages) do
        page:SetShown(key == name)
        if key == name then
            PanelTemplates_SelectTab(page.tab)
        else
            PanelTemplates_DeselectTab(page.tab)
        end
    end
end

---Turns the window to a page: "talents", "guide" or "settings".
function ns.Page(name)
    if window then
        showPage(name)
        ns.RefreshNow()
    end
end

local function makeWindow()
    window = UI.Window(UIParent, "PolarisPath", WIDTH, HEIGHT, function()
        window:Hide()
    end)
    ns.window = window
    _G.PolarisPathWindow = window -- named so that Escape closes it
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:Hide()
    window:Layer(window:GetFrameLevel())
    UI.Place(window, ns.db.window, "CENTER", UIParent, "CENTER", 0, 20)
    UI.Movable(window, window, function(place)
        ns.db.window = place
    end)
    -- The emblem sits over the corner, where the game's windows have their portrait.
    local logo = UI.Art(window.top, "Logo", 104, "OVERLAY")
    logo:SetPoint("CENTER", window, "TOPLEFT", 32, -28)

    window.pages = {}
    window.tabPadding = 12 -- read by the game's tabs when they size themselves
    local before
    for _, info in ipairs(PAGES) do
        local key = info[1]
        local page = CreateFrame("Frame", nil, window)
        page:SetAllPoints()
        page:Hide()
        window.pages[key] = page
        local tab = CreateFrame("Button", nil, window, "PanelTabButtonTemplate")
        tab:SetText(info[2])
        PanelTemplates_TabResize(tab, window.tabPadding)
        if before then
            tab:SetPoint("TOPLEFT", before, "TOPRIGHT", 3, 0)
        else
            tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 16, 1)
        end
        tab:SetScript("OnClick", ns.Guard(function()
            UI.Click()
            ns.Page(key)
        end))
        page.tab, before = tab, tab
    end

    local talents = window.pages.talents
    makeHeader(talents)
    local body = CreateFrame("Frame", nil, talents)
    body:SetPoint("TOPLEFT", 14, -78)
    body:SetSize(654, 470)
    drawTrees = UI.Trees(body)
    local side = CreateFrame("Frame", nil, talents)
    side:SetPoint("TOPRIGHT", -14, -78)
    side:SetSize(SIDE, 470)
    window.next = UI.NextPoint(side, SIDE)
    window.next:SetPoint("TOPLEFT")
    window.path = UI.PathList(side, SIDE, 348, "Your path")
    window.path:SetPoint("TOPLEFT", 0, -122)
    makeFooter(talents)
    ns.MakeGuide(window.pages.guide)
    makeSettings(window.pages.settings)
    window:SetScript("OnHide", ns.Guard(function()
        window.picker.menu:Hide()
        Dialogs.Close()
        ns.StopEditing()
        UI.HideTip()
    end))
    tinsert(UISpecialFrames, "PolarisPathWindow")
end

ns.OnRefresh(updateView)
ns.OnRefresh(draw)

---Opens (true), closes (false) or flips the window, on a page if one is named. The guide greets a new player.
function ns.Open(show, page)
    if not ns.tree then
        ns.Print("PolarisPath doesn't know this class's talents yet.")
        return
    end
    if not window then
        makeWindow()
        showPage("talents")
    end
    if show == nil then
        show = not window:IsShown()
    end
    window:SetShown(show)
    if show then
        if not ns.db.greeted then
            ns.db.greeted = true
            page = page or "guide"
        end
        window.noticeID = nil
        window.path.key = nil
        ns.Page(page or window.page)
    end
end
