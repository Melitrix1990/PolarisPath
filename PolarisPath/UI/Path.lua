-- The parts that show a build, shared by PolarisPath's window and its panel in the game's talent window:
-- the build menu, the next point, and the list of talents to come.
local _, ns = ...

local ipairs, max, min, unpack = ipairs, math.max, math.min, unpack
local CreateFrame = CreateFrame
local UI, Tree, Builds, Dialogs, Theme = ns.UI, ns.Tree, ns.Builds, ns.Dialogs, ns.Theme
local C = UI.C

---When a step comes, in words.
function ns.When(step)
    if step.state == "now" then
        return "Ready to spend now"
    elseif step.level then
        return "At level " .. step.level
    elseif ns.view.steps.full then
        return "Not learned"
    end
    return "After level 60"
end

-- Build menu ------------------------------------------------------------------------------------------

local ROW, HEAD, OWN = 24, 26, 8

local function menuRow(menu, i)
    local row = menu.rows[i]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, menu)
    row.back = UI.Atlas(row:CreateTexture(nil, "BACKGROUND"), "common-button-list-mid-hover", 8)
    row.back:SetAllPoints()
    row.back:Hide()
    row.mark = UI.Art(row, "Star", 16, "OVERLAY")
    row.mark:SetPoint("LEFT", 5, 0)
    row.delete = CreateFrame("Button", nil, row, "UIPanelCloseButton")
    row.delete:SetSize(18, 18)
    row.delete:SetPoint("RIGHT", -6, 0)
    row.delete:SetScript("OnClick", ns.Guard(function()
        UI.Click()
        menu:Hide()
        Dialogs.Delete(row.build)
    end))
    row.delete:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Delete this build", 1, 1, 1)
        GameTooltip:Show()
    end)
    row.delete:SetScript("OnLeave", UI.HideTip)
    row.delete:SetFrameLevel(row:GetFrameLevel() + 3)
    row.label = UI.Text(row, "body")
    row.label:SetPoint("LEFT", 26, 0)
    row.label:SetPoint("RIGHT", -28, 0)
    row:SetScript("OnEnter", function(self)
        self.back:SetShown(self.action ~= nil)
    end)
    row:SetScript("OnLeave", function(self)
        self.back:Hide()
    end)
    row:SetScript("OnClick", ns.Guard(function(self)
        if self.action then
            UI.Click()
            menu:Hide()
            self.action()
        end
    end))
    menu.rows[i] = row
    return row
end

local fillMenu
function fillMenu(menu)
    local n, height, active = 0, 10, Builds.Active()
    local function add(text, color, action, build, marked)
        n = n + 1
        local row, size = menuRow(menu, n), action and ROW or HEAD
        row:SetHeight(size)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 10, -height)
        row:SetPoint("TOPRIGHT", -10, -height)
        row.label:SetPoint("LEFT", action and 26 or 8, 0)
        row.label:SetText(text)
        row.label:SetTextColor(unpack(C[color]))
        row.action, row.build = action, build
        row.mark:SetShown(marked == true)
        row.delete:SetShown(build ~= nil)
        row:Show()
        height = height + size
    end
    local from
    for _, guide in ipairs(Builds.Guides(menu.sixty)) do
        if guide.from ~= from then
            from = guide.from
            add(from .. (menu.sixty and (from == "Icy Veins" and " level 60 guide" or " raid guide") or from == "Talents Forever" and " levelling builds"
                or " levelling guide"), "muted")
        end
        add(guide.name, "text", function()
            ns.StopEditing()
            Builds.UseGuide(guide)
        end, nil, active ~= nil and active.guide == guide.key)
    end
    if not Builds.AtLast() then
        add(menu.sixty and "Show levelling builds" or "Show level 60 builds", "gold", function()
            menu.sixty = not menu.sixty
            fillMenu(menu)
            menu:Show()
        end)
    end
    -- Your own builds, and levelling builds from before level 60: the newest ones when there are too many for the menu.
    local own = {}
    for _, build in ipairs(Builds.All()) do
        local guide = Builds.GuideOf(build)
        if not guide or Builds.AtLast() and not guide.sixty then
            own[#own + 1] = build
        end
    end
    add("Your builds", "muted")
    for i = max(1, #own - OWN + 1), #own do
        local build = own[i]
        add(build.name, "text", function()
            ns.StopEditing()
            Builds.Use(build)
        end, build, build == active)
    end
    add("Import a build", "gold", function()
        Dialogs.Import()
    end)
    add("Start an empty build", "gold", function()
        ns.StopEditing()
        -- Talents already learned come first, so the path carries on from where the player is.
        local picks = Tree.Arrange(ns.tree, Tree.ListRanks(ns.tree, ns.player.ranks))
        Builds.Save("My build", picks, "own")
        ns.RefreshNow()
        ns.Open(true, "talents")
        ns.view.editing = true
        ns.RefreshNow()
    end)
    for i = n + 1, #menu.rows do
        menu.rows[i]:Hide()
    end
    menu:SetHeight(height + 10)
end

---The box that names the build being followed, and the menu under it. Its `menu` should be hidden with its page.
function UI.Picker(parent, width, level)
    local picker = CreateFrame("Button", nil, parent)
    picker:SetSize(width, 30)
    local back = UI.Atlas(picker:CreateTexture(nil, "BACKGROUND"), "common-dropdown-textholder", 16)
    back:SetPoint("TOPLEFT", -7, 6)
    back:SetPoint("BOTTOMRIGHT", 7, -7)
    picker.arrow = UI.Atlas(picker:CreateTexture(nil, "ARTWORK"), "common-dropdown-a-button")
    picker.arrow:SetSize(27, 27)
    picker.arrow:SetPoint("RIGHT", -2, -1)
    picker.label = UI.Text(picker, "strong")
    picker.label:SetPoint("LEFT", 14, 0)
    picker.label:SetPoint("RIGHT", -32, 0)
    picker:SetScript("OnEnter", function(self)
        UI.Atlas(self.arrow, "common-dropdown-a-button-hover")
    end)
    picker:SetScript("OnLeave", function(self)
        UI.Atlas(self.arrow, "common-dropdown-a-button")
    end)
    local menu = CreateFrame("Frame", nil, parent)
    menu:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, 0)
    menu:SetPoint("TOPRIGHT", picker, "BOTTOMRIGHT", 0, 0)
    menu:EnableMouse(true)
    back = UI.Atlas(menu:CreateTexture(nil, "BACKGROUND"), "common-dropdown-bg", 20)
    back:SetPoint("TOPLEFT", -6, 4)
    back:SetPoint("BOTTOMRIGHT", 6, -8)
    local solid = UI.Fill(menu, "BACKGROUND", 0.03, 0.03, 0.03, 1)
    solid:SetDrawLayer("BACKGROUND", -3)
    solid:SetPoint("TOPLEFT", 2, -4)
    solid:SetPoint("BOTTOMRIGHT", -2, 2)
    menu.rows = {}
    menu:Hide()
    picker.menu = menu
    picker:SetScript("OnClick", ns.Guard(function()
        UI.Click()
        if menu:IsShown() then
            menu:Hide()
            return
        end
        menu:SetFrameLevel(level())
        local guide = Builds.GuideOf(Builds.Active())
        menu.sixty = Builds.AtLast() or guide ~= nil and guide.sixty
        fillMenu(menu)
        menu:Show()
    end))
    function picker:Draw(view)
        self.label:SetText(view.build and view.build.name or "No build chosen")
        self.label:SetTextColor(unpack(C[view.build and "text" or "muted"]))
    end
    return picker
end

-- Next point ---------------------------------------------------------------------------------------------

function UI.NextPoint(parent, width)
    local card = UI.Inset(parent, 0.55)
    card:SetSize(width, 114)
    card.art = card:CreateTexture(nil, "BACKGROUND", nil, -1)
    card.art:SetPoint("TOPLEFT", 1, -1)
    card.art:SetPoint("BOTTOMRIGHT", -1, 1)
    card.emblem = Theme.Emblem(card, 92, "BACKGROUND", 1)
    card.emblem:SetPoint("RIGHT", -8, -8)
    card.head = UI.Text(card, "strong", "gold")
    card.head:SetPoint("TOPLEFT", 14, -12)
    card.line = UI.Divider(card, width - 4)
    card.line:SetPoint("TOP", 0, -4)
    card.icon = UI.Talent(card, 54)
    card.icon:SetPoint("TOPLEFT", 17, -50)
    card.icon:SetEdge("green")
    card.name = UI.Text(card, "strong")
    card.name:SetPoint("TOPLEFT", 76, -48)
    card.name:SetWidth(width - 90)
    card.name:SetWordWrap(true)
    card.name:SetMaxLines(2)
    card.when = UI.Text(card, "small", "muted")
    card.when:SetPoint("TOPLEFT", 76, -86)
    card.when:SetWidth(width - 90)
    card.message = UI.Text(card, "body")
    card.message:SetPoint("TOPLEFT", 14, -46)
    card.message:SetPoint("TOPRIGHT", -14, -46)
    card.message:SetWordWrap(true)
    card.message:SetSpacing(3)
    card:EnableMouse(true)
    card:SetScript("OnEnter", ns.Guard(function(self)
        local step = ns.view.steps[ns.view.steps.next or 0]
        if step then
            UI.TalentTip(self, step.id, step.rank, { { ns.When(step) } })
        end
    end))
    card:SetScript("OnLeave", UI.HideTip)

    function card:Draw(view)
        local step = view.steps[view.steps.next or 0]
        self.icon:SetBoth(step ~= nil)
        local t = step and ns.tree.nodes[step.id].tab or Theme.tree or 1
        Theme.Paint(self.art, t, width - 2, 112, 1, 0.3)
        Theme.DrawEmblem(self.emblem, t, step and 0.30 or 0.16)
        self.name:SetShown(step ~= nil)
        self.when:SetShown(step ~= nil)
        self.message:SetShown(step == nil)
        local guide = Builds.GuideOf(view.build)
        if step then
            local node = ns.tree.nodes[step.id]
            self.head:SetText("Your next point")
            self.icon:SetTexture(node.icon)
            self.name:SetText(node.name .. "  |cffffd100" .. step.rank .. "/" .. step.max .. "|r")
            self.when:SetText(ns.When(step))
            self.when:SetTextColor(unpack(C[step.state == "now" and "green" or "muted"]))
        elseif view.steps.full then
            local n = view.steps.missing
            self.head:SetText(n == 1 and "1 point is different" or n .. " points are different")
            self.message:SetText("All your points are spent, but not quite as in this build. Reset your talents to follow it exactly.")
        elseif guide and guide.last < ns.LAST_LEVEL then
            self.head:SetText("Time for the next part")
            self.message:SetText("This part of the guide is done. Pick the build that follows it from the menu above.")
        elseif view.build and #view.build.picks > 0 then
            self.head:SetText("All done")
            self.message:SetText("Every point in this build is learned. Nicely travelled!")
        elseif view.build then
            self.head:SetText("Empty build")
            self.message:SetText(view.editing and "Click talents in the order you want to learn them."
                or "Choose Edit build to add talents, or import one.")
        else
            self.head:SetText("No build yet")
            self.message:SetText("Choose a build and PolarisPath will show you where every point goes.")
        end
    end
    return card
end

-- The list of talents to come ---------------------------------------------------------------------------

local STEP = 38

local function makeStep(child, i)
    local row = CreateFrame("Frame", nil, child)
    row:SetHeight(STEP)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * STEP)
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * STEP)
    row.over = UI.Atlas(row:CreateTexture(nil, "BACKGROUND"), "common-button-list-small-hover", 8)
    row.over:SetAllPoints()
    row.over:SetAlpha(0.7)
    row.over:Hide()
    row.back = UI.Atlas(row:CreateTexture(nil, "BACKGROUND", nil, 1), "common-button-list-small-selected", 8)
    row.back:SetAllPoints()
    Theme.Watch(function()
        UI.Recolor(row.back, C.accent)
    end)
    row.icon = UI.Talent(row, 32)
    row.icon:SetPoint("CENTER", row, "LEFT", 23, 0)
    row.level = UI.Text(row, "small", "gold")
    row.level:SetPoint("TOPLEFT", 46, -5)
    row.rank = UI.Text(row, "small", "muted", "RIGHT")
    row.rank:SetPoint("TOPRIGHT", -9, -5)
    row.name = UI.Text(row, "body")
    row.name:SetPoint("TOPLEFT", 46, -19)
    row.name:SetPoint("TOPRIGHT", -9, -19)
    row:EnableMouse(true)
    row:SetScript("OnEnter", ns.Guard(function(self)
        self.over:Show()
        local step = self.step
        if step then
            local done = step.state == "done"
            UI.TalentTip(self, step.id, step.rank, { { done and "Learned" or ns.When(step), done and "green" or "muted" } })
        end
    end))
    row:SetScript("OnLeave", function(self)
        self.over:Hide()
        UI.HideTip()
    end)
    return row
end

---A scrolling list of steps. With `ahead`, those already learned are left out.
function UI.PathList(parent, width, height, title, ahead)
    local panel = UI.Inset(parent, 0.72)
    panel:SetSize(width, height)
    local head = UI.Text(panel, "strong", "gold")
    head:SetPoint("TOPLEFT", 14, -14)
    head:SetText(title)
    panel.count = UI.Text(panel, "small", "muted", "RIGHT")
    panel.count:SetPoint("TOPRIGHT", -14, -16)
    panel.emblem = Theme.Emblem(panel, width - 60, "BACKGROUND", 1)
    panel.emblem:SetPoint("CENTER", 0, -14)
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", 8, -40)
    scroll:SetPoint("BOTTOMRIGHT", -14, 8)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(width - 22, 10)
    scroll:SetScrollChild(child)
    local track = UI.Fill(panel, "OVERLAY", 0.55, 0.42, 0.26, 0.9)
    track:SetWidth(3)
    panel.rows = {}
    panel.empty = UI.Text(panel, "body")
    panel.empty:SetPoint("TOPLEFT", 14, -46)
    panel.empty:SetPoint("TOPRIGHT", -14, -46)
    panel.empty:SetWordWrap(true)
    panel.empty:SetSpacing(4)

    local offset, total, room = 0, 0, height - 48
    function panel:ScrollTo(to)
        local limit = max(0, total * STEP - room)
        offset = max(0, min(limit, to))
        scroll:SetVerticalScroll(offset)
        track:SetShown(limit > 0)
        if limit > 0 then
            local size = max(30, room * room / (total * STEP))
            track:SetHeight(size)
            track:ClearAllPoints()
            track:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -7, -40 - (room - size) * offset / limit)
        end
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", ns.Guard(function(_, delta)
        panel:ScrollTo(offset - delta * STEP * 2)
    end))

    function panel:Draw(view)
        local steps = view.steps
        local from = ahead and not steps.full and (steps.next or #steps + 1) or 1
        Theme.DrawEmblem(self.emblem, Theme.tree, 0.12)
        total = 0
        for i = from, #steps do
            local step = steps[i]
            -- A later rank can already be learned when points went in out of order.
            if not (ahead and step.state == "done") then
                total = total + 1
                local row = self.rows[total] or makeStep(child, total)
                self.rows[total] = row
                row.step = step
                local node, done = ns.tree.nodes[step.id], step.state == "done"
                row.back:SetShown(i == steps.next)
                row.level:SetText(done and "Learned" or step.state == "now" and "Ready now"
                    or step.level and "Level " .. step.level or steps.full and "Not learned" or "After level 60")
                row.level:SetTextColor(unpack(C[done and "muted" or step.state == "now" and "green" or "gold"]))
                row.icon:SetTexture(node.icon)
                row.icon:SetEdge(done and "gold" or step.state == "now" and "green" or "gray")
                row.icon:SetDesaturated(done)
                row.name:SetText(node.name)
                row.name:SetTextColor(unpack(C[done and "muted" or "text"]))
                row.rank:SetText(step.rank .. "/" .. step.max)
                row:Show()
            end
        end
        child:SetHeight(max(10, total * STEP))
        for i = total + 1, #self.rows do
            self.rows[i].step = nil
            self.rows[i]:Hide()
        end
        -- Follow the next point, but leave the list alone while the player scrolls it.
        local key = (steps.next or total) .. ":" .. total
        if key ~= self.key then
            self.key = key
            self:ScrollTo(ahead and 0 or ((view.editing and total or steps.next or steps.gap or 1) - 2) * STEP)
        else
            self:ScrollTo(offset)
        end
    end
    return panel
end
