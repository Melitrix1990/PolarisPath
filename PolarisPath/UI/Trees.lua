-- The three talent trees in PolarisPath's window.
local _, ns = ...

local ipairs, pairs, unpack = ipairs, pairs, unpack
local CreateFrame = CreateFrame
local UI, Tree, Theme = ns.UI, ns.Tree, ns.Theme
local C = UI.C

local WIDTH, HEIGHT, GAP = 214, 470, 6
local SIZE, COL, ROW, TOP, LEFT = 42, 49, 57, 62, 13

local REASON = {
    points = "You've planned all 51 points.",
    max = "That talent is already full.",
    needed = "Another talent in your build needs that point.",
}

local function reason(why, node)
    if why == "row" then
        return "Put " .. node.row * 5 .. " points higher up in " .. ns.tree.tabs[node.tab].name .. " first."
    elseif why == "needs" then
        local from = ns.tree.nodes[node.needs]
        return "Fill " .. from.name .. " first."
    end
    return REASON[why]
end

local function onEnter(self)
    local build, view = ns.view.build, ns.view
    local node = self.node
    local learned = ns.player.ranks[node.id] or 0
    local planned = view.ranks[node.id] or 0
    local lines = {}
    if build then
        local levels = {}
        for _, step in ipairs(view.steps) do
            if step.id == node.id and step.state ~= "done" and step.level then
                levels[#levels + 1] = step.state == "now" and "now" or step.level
            end
        end
        if planned == 0 then
            lines[1] = { "Not in this build" }
        elseif learned >= planned then
            lines[1] = { "Done: " .. learned .. " of " .. planned .. " planned points learned", "green" }
        else
            lines[1] = { learned .. " of " .. planned .. " planned points learned" }
            if #levels > 0 then
                lines[2] = { "Next points: " .. (levels[1] == "now" and "" or "level ")
                    .. table.concat(levels, ", "), "text" }
            end
        end
    end
    if view.editing then
        lines[#lines + 1] = { "Left-click to add a point, right-click to remove one", "text" }
    end
    local rank = math.max(1, math.min(node.max, math.max(learned, planned)))
    UI.TalentTip(self, node.id, rank, lines)
    self.hover:Show()
end

local function onClick(self, button)
    local view = ns.view
    if not view.editing or not view.build then
        return
    end
    local ok, why
    if button == "RightButton" then
        ok, why = Tree.Remove(ns.tree, view.build.picks, self.node.id)
    else
        ok, why = Tree.Add(ns.tree, view.build.picks, self.node.id)
    end
    if ok then
        UI.Click()
        view.build.order = "own"
        ns.RefreshNow()
        onEnter(self)
    elseif reason(why, self.node) then
        ns.Notice(reason(why, self.node), "red")
    end
end

local function makeTalent(parent, node, t)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(SIZE, SIZE)
    button:SetPoint("TOPLEFT", LEFT + node.col * COL, -(TOP + node.row * ROW))
    button.node = node
    button.glow = UI.Art(button, "Glow", SIZE * 2, "BACKGROUND")
    button.glow:SetPoint("CENTER")
    button.glow:SetBlendMode("ADD")
    UI.Tint(button.glow, Theme.Tree(t))
    UI.Pulse(button.glow)
    button.glow:Hide()
    button.icon = UI.Talent(button, SIZE)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(node.icon)
    button.hover = UI.Fill(button, "OVERLAY", 1, 1, 1, 0.22)
    button.hover:SetBlendMode("ADD")
    button.hover:SetPoint("TOPLEFT", button.icon)
    button.hover:SetPoint("BOTTOMRIGHT", button.icon)
    button.hover:Hide()
    button.star = UI.Art(button, "Star", 22, "OVERLAY")
    button.star:SetPoint("CENTER", button, "TOPLEFT", 4, -4)
    button.badge = CreateFrame("Frame", nil, button)
    button.badge:SetSize(28, 17)
    button.badge:SetPoint("CENTER", button, "BOTTOM", 0, 1)
    local solid = UI.Fill(button.badge, "BACKGROUND", 0.04, 0.03, 0.03, 1)
    solid:SetPoint("TOPLEFT", 2, -2)
    solid:SetPoint("BOTTOMRIGHT", -2, 2)
    button.badge.back = UI.Atlas(button.badge:CreateTexture(nil, "BORDER"), "talents-main-ring-box-c60", 5)
    button.badge.back:SetAllPoints()
    button.rank = UI.Text(button.badge, "small", "text", "CENTER")
    button.rank:SetPoint("CENTER", 0, 0)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", ns.Guard(onClick))
    button:SetScript("OnEnter", ns.Guard(onEnter))
    button:SetScript("OnLeave", function(self)
        UI.HideTip()
        self.hover:Hide()
    end)
    return button
end

-- The line from a talent to the one that needs it: across first, then down.
local function connect(parent, from, to)
    local bars = {}
    local function bar(x, y, w, h)
        local shadow = UI.Fill(parent, "ARTWORK", 0, 0, 0, 0.8)
        shadow:SetPoint("TOPLEFT", x - 1, 1 - y)
        shadow:SetSize(w + 2, h + 2)
        local tex = parent:CreateTexture(nil, "ARTWORK", nil, 1)
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetPoint("TOPLEFT", x, -y)
        tex:SetSize(w, h)
        bars[#bars + 1] = tex
    end
    local x1 = LEFT + from.col * COL + SIZE / 2
    local x2 = LEFT + to.col * COL + SIZE / 2
    local y1 = TOP + from.row * ROW + SIZE / 2
    local y2 = TOP + to.row * ROW + SIZE / 2
    if y1 ~= y2 then
        bar(x2 - 1, y1, 3, y2 - y1)
    end
    if x1 ~= x2 then
        bar(math.min(x1, x2) - 1, y1 - 1, math.abs(x2 - x1) + 3, 3)
    end
    return { bars = bars, to = to }
end

-- The picture for a tree: the game's own, or the talent at its foot.
local function treeIcon(tab)
    if tab.icon then
        return tab.icon
    end
    local last = tab[1]
    for _, node in ipairs(tab) do
        if node.row > last.row then
            last = node
        end
    end
    return last.icon
end

---Builds the trees inside `parent`, side by side, and returns a function that redraws them.
function UI.Trees(parent)
    local buttons, links, heads = {}, {}, {}
    for t, tab in ipairs(ns.tree.tabs) do
        local panel = CreateFrame("Frame", nil, parent)
        panel:SetSize(WIDTH, HEIGHT)
        panel:SetPoint("TOPLEFT", (t - 1) * (WIDTH + GAP), 0)
        local art = panel:CreateTexture(nil, "BACKGROUND")
        art:SetPoint("TOPLEFT", 1, -1)
        art:SetPoint("BOTTOMRIGHT", -1, 1)
        -- The same painting again, as light, for the tree the theme comes from.
        local lift = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
        lift:SetAllPoints(art)
        lift:SetBlendMode("ADD")
        local emblem = Theme.Emblem(panel, 196, "BACKGROUND", 2)
        emblem:SetPoint("CENTER", 0, -24)
        local shade = UI.Fill(panel, "BORDER", 0, 0, 0, 0.62)
        shade:SetPoint("TOPLEFT", 1, -1)
        shade:SetPoint("TOPRIGHT", -1, -1)
        shade:SetHeight(50)
        local edge = UI.Atlas(panel:CreateTexture(nil, "BORDER", nil, 3), "talents-inner-frame-c60", 24)
        edge:SetPoint("TOPLEFT", -3, 3)
        edge:SetPoint("BOTTOMRIGHT", 3, -3)
        local line = UI.Divider(panel, WIDTH - 2, Theme.Tree(t))
        line:SetPoint("TOP", 0, -20)
        local icon = UI.Ring(panel, 30)
        icon:SetPoint("TOPLEFT", 14, -10)
        icon:SetTexture(treeIcon(tab))
        local name = UI.Text(panel, "strong")
        name:SetPoint("TOPLEFT", 56, -18)
        name:SetPoint("TOPRIGHT", -40, -18)
        name:SetText(tab.name)
        local points = UI.Text(panel, "title", "text", "RIGHT")
        points:SetPoint("TOPRIGHT", -14, -15)
        points:SetTextColor(unpack(Theme.Tree(t), 1, 3))
        heads[t] = { points = points, art = art, name = name, lift = lift, emblem = emblem }
        for _, node in ipairs(tab) do
            buttons[node.id] = makeTalent(panel, node, t)
        end
        for _, node in ipairs(tab) do
            local from = node.needs and ns.tree.nodes[node.needs]
            if from and from.tab == t then
                links[#links + 1] = connect(panel, from, node)
            end
        end
    end

    return function(view)
        local learned = ns.player.ranks
        local split = Tree.Split(ns.tree, view.build and view.ranks or learned)
        for t, head in ipairs(heads) do
            head.points:SetText(split[t])
            -- The tree the theme comes from is lit; the others stand back a little.
            local main = Theme.tree == t
            Theme.Paint(head.art, t, WIDTH - 2, HEIGHT - 2, (main or not Theme.tree) and 1 or 0.55)
            Theme.Paint(head.lift, t, WIDTH - 2, HEIGHT - 2, 0.45)
            head.lift:SetShown(main)
            Theme.DrawEmblem(head.emblem, t, main and 0.42 or 0.10)
        end
        local nextStep = view.steps and view.steps[view.steps.next or 0]
        for id, button in pairs(buttons) do
            local have, want = learned[id] or 0, view.ranks[id] or 0
            local edge, text, tone, lit = "gray", nil, "muted", true
            if view.editing then
                lit = want > 0
                text = want .. "/" .. button.node.max
                if lit then
                    edge, tone = "gold", "gold"
                elseif #view.build.picks < ns.MAX_POINTS and Tree.CanTake(ns.tree, view.ranks, id) then
                    lit, edge, tone = true, "green", "green"
                end
            elseif view.build then
                lit = want > 0 or have > 0
                if want > 0 then
                    text = have .. "/" .. want
                elseif have > 0 then
                    text = have .. "/0"
                end
                if have > want then
                    edge, tone = "red", "red"
                elseif want > 0 and have == want then
                    edge, tone = "gold", "gold"
                elseif want > 0 then
                    tone = "text"
                end
            else
                lit = have > 0
                if lit then
                    text, edge, tone = have .. "/" .. button.node.max, "gold", "gold"
                end
            end
            local isNext = not view.editing and nextStep and nextStep.id == id or false
            if isNext then
                edge, tone = "green", "green"
            end
            button.glow:SetShown(isNext)
            button.star:SetShown(isNext)
            button.icon:SetEdge(edge)
            button.icon:SetDesaturated(not lit)
            local shade = lit and 1 or 0.5
            button.icon:SetVertexColor(shade, shade, shade)
            button.badge:SetShown(text ~= nil)
            button.rank:SetText(text or "")
            button.rank:SetTextColor(unpack(C[tone]))
        end
        for _, link in ipairs(links) do
            local on = (view.ranks[link.to.id] or 0) > 0
                or not view.build and (learned[link.to.id] or 0) > 0
            for _, tex in ipairs(link.bars) do
                UI.Tint(tex, on and C.gold or C.dim)
            end
        end
    end
end
