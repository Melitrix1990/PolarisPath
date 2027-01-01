-- PolarisPath in the game's own talent window: the star on the next talent, the path beside it, and the theme.
-- Everything here is PolarisPath's own, laid over or beside the game's. The game's window is only recoloured
-- and, on a narrow screen, moved over, so learning talents works as it always does.
local _, ns = ...

local ipairs, min, unpack = ipairs, math.min, unpack
local CreateFrame, UIParent = CreateFrame, UIParent
local UI, Builds, Dialogs, Theme = ns.UI, ns.Builds, ns.Dialogs, ns.Theme
local C = UI.C

local WIDTH, GAP = 268, 10

local watcher, marker, panel, opener

local function talentsFrame()
    return PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame
end

local function inspecting(frame)
    return frame.IsInspecting and frame:IsInspecting()
end

---The game's talent window while it's open on the player's own talents.
function ns.TalentWindow()
    local frame = talentsFrame()
    return frame and frame:IsVisible() and not inspecting(frame) and PlayerSpellsFrame or nil
end

-- Star and glow on the next talent ---------------------------------------------------------------

local function makeMarker()
    marker = CreateFrame("Frame", nil, watcher)
    marker:SetFrameStrata("HIGH")
    marker.glow = UI.Art(marker, "Glow", 70, "BACKGROUND")
    marker.glow:SetBlendMode("ADD")
    marker.glow:SetPoint("CENTER")
    Theme.Watch(function()
        UI.Tint(marker.glow, C.accent)
    end)
    UI.Pulse(marker.glow)
    local star = UI.Art(marker, "Star", 28, "OVERLAY")
    star:SetPoint("CENTER", marker, "TOPRIGHT", -1, -1)
end

local function placeMarker()
    local frame, step = talentsFrame(), ns.view.steps[ns.view.steps.next or 0]
    local button
    if ns.db.glow and step and ns.TalentWindow() and frame.GetTalentButtonByNodeID
        and not (frame.IsActiveTabSelected and not frame:IsActiveTabSelected()) then
        button = frame:GetTalentButtonByNodeID(step.id)
    end
    if not (button and button:IsVisible()) then
        marker:Hide()
        return
    end
    if marker.button ~= button then
        marker.button = button
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", button, "CENTER")
    end
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    marker:SetSize(button:GetWidth() * scale, button:GetHeight() * scale)
    marker.glow:SetSize(button:GetWidth() * scale * 1.9, button:GetHeight() * scale * 1.9)
    marker:Show()
end

-- Theme on the game's window ------------------------------------------------------------------------

-- The game's own pieces that take the theme's colour.
local LINES = { "DividerHorizontalLeft", "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight" }
local paint, painted

local function makePaint(frame)
    paint = { emblems = {}, lifts = {} }
    local art = frame.ClassBackground
    local width = art:GetWidth() / 3
    for t = 1, 3 do
        local tex = frame:CreateTexture(nil, "BACKGROUND", nil, 4)
        tex:SetPoint("TOPLEFT", art, "TOPLEFT", width * (t - 1), 0)
        tex:SetPoint("BOTTOMRIGHT", art, "BOTTOMLEFT", width * t, 0)
        paint[t] = tex
        -- The same painting again, as light, for the build's main tree.
        local lift = frame:CreateTexture(nil, "BACKGROUND", nil, 5)
        lift:SetAllPoints(tex)
        lift:SetBlendMode("ADD")
        paint.lifts[t] = lift
        paint.emblems[t] = Theme.Emblem(frame, width * 0.78, "BACKGROUND", 6)
        paint.emblems[t]:SetPoint("CENTER", tex, "CENTER", 0, -20)
    end
    paint.haze = frame:CreateTexture(nil, "BACKGROUND", nil, 5)
    paint.haze:SetAllPoints(art)
    paint.haze:SetColorTexture(1, 1, 1, 1)
    paint.haze:SetBlendMode("ADD")
end

local function drawPaint()
    local frame = talentsFrame()
    if not (frame.ClassBackground and frame.ClassBackground:GetWidth() > 0) then
        return
    end
    local on = ns.db.paint and ns.TalentWindow() ~= nil
    if not on and not painted then
        return
    end
    if not paint then
        makePaint(frame)
    end
    for t = 1, 3 do
        -- The build's main tree is lit, the other two stand back.
        local light = (not Theme.tree and 0.8) or t == Theme.tree and 1 or 0.5
        local main = t == Theme.tree
        paint[t]:SetShown(on and Theme.Third(paint[t], t, light))
        paint.lifts[t]:SetShown(on and main and Theme.Third(paint.lifts[t], t, 0.45))
        Theme.DrawEmblem(paint.emblems[t], t, main and 0.32 or 0.08)
        paint.emblems[t]:SetShown(on)
    end
    paint.haze:SetShown(on)
    UI.Tint(paint.haze, C.accent, 0.07)
    for _, key in ipairs(LINES) do
        local line = frame[key]
        if line then
            line:SetDesaturated(on)
            UI.Tint(line, on and C.accent or C.text)
        end
    end
    if frame.Background then
        UI.Tint(frame.Background, on and Theme.wash or C.text)
    end
    painted = on
end

-- The path beside the window ------------------------------------------------------------------------

local CHOICES = 6 -- the most guides shown here

local function makeChoices(parent)
    local box = UI.Inset(parent, 0.72)
    local head = UI.Text(box, "strong", "gold")
    head:SetPoint("TOPLEFT", 14, -14)
    box.text = UI.Text(box, "body")
    box.text:SetPoint("TOPLEFT", 14, -42)
    box.text:SetPoint("TOPRIGHT", -14, -42)
    box.text:SetWordWrap(true)
    box.text:SetSpacing(3)
    box.rows = {}
    for i = 1, CHOICES do
        local row = CreateFrame("Button", nil, box)
        row:SetPoint("TOPLEFT", 8, -98 - (i - 1) * 44)
        row:SetPoint("TOPRIGHT", -8, -98 - (i - 1) * 44)
        row:SetHeight(42)
        row.back = UI.Atlas(row:CreateTexture(nil, "BACKGROUND"), "common-button-list-small-selected", 8)
        row.back:SetAllPoints()
        row.back:SetAlpha(0.55)
        row.icon = UI.Ring(row, 24)
        row.icon:SetPoint("CENTER", row, "LEFT", 26, 0)
        row.label = UI.Text(row, "body")
        row.label:SetPoint("LEFT", 50, 0)
        row.label:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnEnter", function(self)
            self.back:SetAlpha(1)
        end)
        row:SetScript("OnLeave", function(self)
            self.back:SetAlpha(0.55)
        end)
        row:SetScript("OnClick", ns.Guard(function(self)
            UI.Click()
            Builds.UseGuide(self.guide)
        end))
        box.rows[i] = row
    end
    function box:Draw()
        local n, level, sixty = 0, math.max(ns.player.level, ns.FIRST_LEVEL), Builds.AtLast()
        head:SetText(sixty and "Raids and dungeons" or "How will you level?")
        local guides = Builds.Guides(sixty)
        for _, guide in ipairs(guides) do
            if guide.from == guides[1].from and (sixty or level <= guide.last and level >= guide.first) and n < CHOICES then
                n = n + 1
                local row = self.rows[n]
                row.guide = guide
                row.label:SetText(guide.name)
                local tab = ns.tree.tabs[guide.tab]
                row.icon:SetTexture(tab.icon or tab[1].icon)
                UI.Recolor(row.back, Theme.Tree(guide.tab))
                row:Show()
            end
        end
        for i = n + 1, CHOICES do
            self.rows[i]:Hide()
        end
        self.text:SetText(n > 0 and "Pick one of these " .. (sixty and "level 60" or "levelling") .. " builds from "
            .. self.rows[1].guide.from .. " to follow. The menu above has more."
            or "Import a build to see your next talents here, with the level for each.")
    end
    return box
end

local function makePanel()
    panel = UI.Window(watcher, "PolarisPath", WIDTH, 708, function()
        ns.db.panel = false
        ns.RefreshNow()
    end)
    panel:SetFrameStrata("HIGH")
    panel:Layer(20)
    local logo = UI.Art(panel.top, "Logo", 84, "OVERLAY")
    logo:SetPoint("CENTER", panel, "TOPLEFT", 26, -24)
    panel.subtitle = UI.Text(panel, "body", "accent")
    panel.subtitle:SetPoint("TOPLEFT", 74, -34)
    panel.subtitle:SetPoint("TOPRIGHT", -14, -34)
    Theme.Watch(function()
        panel.subtitle:SetTextColor(unpack(C.accent))
    end)
    local inner = WIDTH - 28
    panel.picker = UI.Picker(panel, inner, function()
        return panel:GetFrameLevel() + 28
    end)
    panel.picker:SetPoint("TOPLEFT", 14, -62)
    panel.next = UI.NextPoint(panel, inner)
    panel.next:SetPoint("TOPLEFT", 14, -104)
    panel.path = UI.PathList(panel, inner, 408, "Next talents", true)
    panel.path:SetPoint("TOPLEFT", 14, -228)
    panel.choices = makeChoices(panel)
    panel.choices:SetPoint("TOPLEFT", 14, -228)
    panel.choices:SetSize(inner, 408)
    panel.note = UI.Text(panel, "small", "muted", "CENTER")
    panel.note:SetPoint("BOTTOMLEFT", 14, 43)
    panel.note:SetPoint("BOTTOMRIGHT", -14, 43)
    panel.note:SetWordWrap(true)
    panel.import = UI.Button(panel, "Import build", function()
        panel.picker.menu:Hide()
        Dialogs.Import()
    end)
    panel.import:SetPoint("BOTTOMLEFT", 14, 14)
    panel.edit = UI.Button(panel, "Plan and edit", function()
        ns.Open(true, "talents")
    end)
    panel.edit:SetPoint("BOTTOMRIGHT", -14, 14)
    for _, button in ipairs({ panel.import, panel.edit }) do
        button:SetWidth((inner - 6) / 2)
    end
end

local function makeOpener()
    opener = CreateFrame("Button", nil, watcher)
    opener:SetSize(44, 44)
    opener:SetFrameStrata("HIGH")
    local art = UI.Art(opener, "Icon", 44)
    art:SetPoint("CENTER")
    opener:SetScript("OnClick", ns.Guard(function()
        UI.Click()
        UI.HideTip()
        ns.db.panel = true
        ns.RefreshNow()
    end))
    opener:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Show PolarisPath", 1, 1, 1)
        GameTooltip:Show()
    end)
    opener:SetScript("OnLeave", UI.HideTip)
end

-- Where the game's window goes when the screen is too narrow for both: a little smaller, and to the left.
-- The game puts it back in the middle whenever it lays out its windows, so that's checked as it stays open.
local home, moves

local function settle(game)
    local scale = home.scale
    local both = (game:GetWidth() + GAP + WIDTH + 24) * scale
    local screen = UIParent:GetWidth()
    if (screen - game:GetWidth() * scale) / 2 >= (GAP + WIDTH + 6) * scale then
        return true -- there's room beside it as it is
    end
    if InCombatLockdown() then
        return home.moved == true -- the game doesn't let addons move its windows during a fight
    end
    local fit = scale * min(1, screen / both)
    local x = (screen - both * fit / scale) / 2 + 10 * fit
    local off = not home.moved or math.abs(game:GetScale() - fit) > 0.001
        or math.abs((game:GetLeft() or 0) * fit - x) > 2
    if off and moves < 5 and not IsMouseButtonDown() then
        moves, home.moved = moves + 1, true
        game:SetScale(fit)
        game:ClearAllPoints()
        game:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / fit, home.top / fit)
    end
    return true
end

local function goHome()
    local game = PlayerSpellsFrame
    if home and home.moved and not InCombatLockdown() then
        game:SetScale(home.scale)
        game:ClearAllPoints()
        game:SetPoint("TOP", UIParent, "TOP", 0, home.top / home.scale)
    end
    home = nil
end

local drawPanel
local function placePanel()
    local game = ns.TalentWindow()
    if not game then
        if panel then
            panel:Hide()
        end
        if opener then
            opener:Hide()
        end
        return
    end
    local want = ns.db.panel
    if want then
        if not home then
            local scale = game:GetScale()
            local top = game:GetTop()
            home, moves = { scale = scale, top = top and top * scale - UIParent:GetHeight() or -41 }, 0
        end
        want = settle(game)
    else
        goHome()
    end
    if want and not panel then
        makePanel()
    end
    if not want and not opener then
        makeOpener()
    end
    if panel then
        if want and not panel:IsShown() then
            panel.path.key = nil
            panel:Show()
            drawPanel()
        end
        panel:SetShown(want)
        if want then
            -- The same size on screen as the game's window.
            panel:SetScale(game:GetEffectiveScale() / UIParent:GetEffectiveScale())
            panel:ClearAllPoints()
            panel:SetPoint("TOPLEFT", game, "TOPRIGHT", GAP, 0)
        end
    end
    if opener then
        opener:SetShown(not want)
        opener:ClearAllPoints()
        opener:SetPoint("TOPRIGHT", game, "TOPRIGHT", 14, -62)
    end
end

function drawPanel()
    if not (panel and panel:IsShown()) then
        return
    end
    local view = ns.view
    panel.subtitle:SetText(ns.Subtitle())
    panel.picker:Draw(view)
    panel.next:Draw(view)
    local some = view.build ~= nil and #view.build.picks > 0
    panel.path:SetShown(some)
    panel.choices:SetShown(not some)
    if some then
        panel.path:Draw(view)
        local left = view.steps.missing or #view.build.picks - (view.steps.next or #view.build.picks + 1) + 1
        panel.path.count:SetText(left > 0 and left .. (view.steps.full and " missing" or " to go") or "")
        panel.path.empty:SetShown(left <= 0)
        panel.path.empty:SetText("Nothing left to learn.")
    else
        panel.choices:Draw()
    end
    local extra = ns.ExtraNote(view)
    panel.note:SetText(extra and extra .. "." or "")
end

-- Watching the window ---------------------------------------------------------------------------------

local function update()
    placeMarker()
    placePanel()
end

local function leave()
    watcher:Hide()
    if panel then
        panel.picker.menu:Hide()
    end
    if not (ns.window and ns.window:IsShown()) then
        Dialogs.Close()
    end
    goHome()
end

local function makeWatcher()
    watcher = CreateFrame("Frame", nil, UIParent)
    watcher:Hide()
    makeMarker()
    marker:Hide()
    local wait, tick = 0, ns.Guard(update)
    watcher:SetScript("OnUpdate", function(_, elapsed)
        wait = wait - elapsed
        if wait <= 0 then
            wait = 0.1
            tick()
        end
    end)
    local frame = talentsFrame()
    frame:HookScript("OnShow", ns.Guard(function()
        watcher:Show()
        wait = 0
        ns.Refresh()
    end))
    frame:HookScript("OnHide", ns.Guard(leave))
    watcher:SetShown(frame:IsVisible())
end

function ns.WatchTalentWindow()
    if EventUtil and EventUtil.ContinueOnAddOnLoaded then
        EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", ns.Guard(function()
            if not watcher and talentsFrame() then
                makeWatcher()
            end
        end))
    end
end

ns.OnRefresh(function()
    if watcher and watcher:IsShown() then
        placeMarker()
        placePanel()
        drawPaint()
        drawPanel()
    end
end)
