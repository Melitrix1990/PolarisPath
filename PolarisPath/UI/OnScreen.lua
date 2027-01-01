-- PolarisPath outside its window: the next point card, the banner, and the minimap button.
local _, ns = ...

local CreateFrame, UIParent = CreateFrame, UIParent
local UI, Theme = ns.UI, ns.Theme
local C = UI.C

local function nextStep()
    local view = ns.view
    return view.build and view.steps[view.steps.next or 0]
end

-- Next point card ----------------------------------------------------------------------------------

local card
local function makeCard()
    card = CreateFrame("Button", nil, UIParent)
    card:SetSize(250, 58)
    card:SetFrameStrata("MEDIUM")
    UI.Place(card, ns.db.cardPlace, "TOP", UIParent, "TOP", 0, -130)
    UI.Movable(card, card, function(place)
        ns.db.cardPlace = place
    end, function()
        return ns.db.cardLocked
    end)
    -- A strip of the tree's painting in the talent window's frame, with the emblem over its corner.
    card.art = card:CreateTexture(nil, "BACKGROUND", nil, -2)
    card.art:SetPoint("TOPLEFT", 1, -1)
    card.art:SetPoint("BOTTOMRIGHT", -1, 1)
    local shade = UI.Fill(card, "BACKGROUND", 0, 0, 0, 0.3)
    shade:SetPoint("TOPLEFT", 1, -1)
    shade:SetPoint("BOTTOMRIGHT", -1, 1)
    local edge = UI.Atlas(card:CreateTexture(nil, "BORDER"), "talents-inner-frame-c60", 24)
    edge:SetPoint("TOPLEFT", -3, 3)
    edge:SetPoint("BOTTOMRIGHT", 3, -3)
    card.glow = UI.Art(card, "Glow", 88, "BORDER")
    card.glow:SetPoint("CENTER", card, "LEFT", 32, 0)
    card.glow:SetBlendMode("ADD")
    UI.Pulse(card.glow)
    card.icon = UI.Talent(card, 44)
    card.icon:SetPoint("CENTER", card, "LEFT", 32, 0)
    card.name = UI.Text(card, "strong")
    card.name:SetPoint("TOPLEFT", 62, -13)
    card.name:SetPoint("TOPRIGHT", -24, -13)
    card.when = UI.Text(card, "small", "muted")
    card.when:SetPoint("BOTTOMLEFT", 62, 13)
    card.when:SetPoint("BOTTOMRIGHT", -42, 13)
    card.rank = UI.Text(card, "small", "gold", "RIGHT")
    card.rank:SetPoint("BOTTOMRIGHT", -12, 13)
    card.logo = UI.Art(card, "Icon", 30, "OVERLAY")
    card.logo:SetPoint("CENTER", card, "TOPRIGHT", -7, -7)
    card:SetScript("OnClick", ns.Guard(function()
        ns.Open()
    end))
    card:SetScript("OnEnter", ns.Guard(function(self)
        local step = nextStep()
        if step then
            UI.TalentTip(self, step.id, step.rank, {
                { ns.When(step), step.state == "now" and "green" or "muted" },
                { "Click to see your whole build, drag to move", "text" },
            })
        end
    end))
    card:SetScript("OnLeave", UI.HideTip)
end

local function drawCard()
    local step = nextStep()
    local show = ns.db.card and step
        and (step.state == "now" or not ns.db.cardOnlyReady)
    if not show then
        if card then
            card:Hide()
        end
        return
    end
    if not card then
        makeCard()
    end
    local node, now = ns.tree.nodes[step.id], step.state == "now"
    card.icon:SetTexture(node.icon)
    card.name:SetText(node.name)
    card.rank:SetText(step.rank .. "/" .. step.max)
    card.when:SetText(now and ns.player.unspent > 1 and "Ready now: " .. ns.player.unspent .. " points to spend"
        or ns.When(step))
    card.when:SetTextColor(unpack(C[now and "green" or "muted"]))
    card.glow:SetShown(now)
    card.icon:SetEdge(now and "green" or "gray")
    Theme.Paint(card.art, node.tab, 248, 56, 1, 0.22)
    UI.Tint(card.glow, Theme.Tree(node.tab))
    card:Show()
end

-- Banner --------------------------------------------------------------------------------------------

local banner
local function showBanner(step)
    if not banner then
        banner = CreateFrame("Frame", nil, UIParent)
        banner:SetSize(420, 96)
        banner:SetPoint("TOP", 0, -215)
        banner:SetFrameStrata("DIALOG")
        banner.art = banner:CreateTexture(nil, "BACKGROUND")
        banner.art:SetPoint("TOPLEFT", 1, -1)
        banner.art:SetPoint("BOTTOMRIGHT", -1, 1)
        local shade = UI.Fill(banner, "BACKGROUND", 0, 0, 0, 0.25)
        shade:SetAllPoints(banner.art)
        shade:SetDrawLayer("BACKGROUND", 1)
        local edge = UI.Atlas(banner:CreateTexture(nil, "BORDER"), "talents-inner-frame-c60", 24)
        edge:SetPoint("TOPLEFT", -3, 3)
        edge:SetPoint("BOTTOMRIGHT", 3, -3)
        banner.logo = UI.Art(banner, "Logo", 112, "OVERLAY")
        banner.logo:SetPoint("CENTER", banner, "LEFT", 50, 0)
        banner.head = UI.Text(banner, "head", "gold")
        banner.head:SetPoint("TOPLEFT", 116, -14)
        banner.head:SetPoint("TOPRIGHT", -14, -14)
        banner.icon = UI.Talent(banner, 42)
        banner.icon:SetPoint("CENTER", banner, "BOTTOMLEFT", 138, 32)
        banner.icon:SetEdge("green")
        banner.name = UI.Text(banner, "strong")
        banner.name:SetPoint("LEFT", banner, "BOTTOMLEFT", 168, 32)
        banner.name:SetWidth(240)
        local group = banner:CreateAnimationGroup()
        local function fade(order, from, to, seconds, wait)
            local alpha = group:CreateAnimation("Alpha")
            alpha:SetOrder(order)
            alpha:SetFromAlpha(from)
            alpha:SetToAlpha(to)
            alpha:SetDuration(seconds)
            alpha:SetStartDelay(wait)
        end
        fade(1, 0, 1, 0.35, 0)
        fade(2, 1, 0, 0.8, 6)
        group:SetScript("OnFinished", function()
            banner:Hide()
        end)
        banner.fade = group
    end
    local node = ns.tree.nodes[step.id]
    banner.head:SetText("Level " .. ns.player.level .. ": a point to spend")
    banner.icon:SetTexture(node.icon)
    banner.name:SetText(node.name .. "  |cffffd100" .. step.rank .. "/" .. step.max .. "|r")
    Theme.Paint(banner.art, node.tab, 418, 94, 1, 0.22)
    banner.fade:Stop()
    banner:Show()
    banner.fade:Play()
end

-- Shows the banner when a point arrives, not when logging in or switching talent sets.
local earned, earnedGroup
local function checkEarned()
    local p = ns.player
    if not p.ready then
        return
    end
    local gained = earned and earnedGroup == p.group and p.earned > earned
    earned, earnedGroup = p.earned, p.group
    local step = nextStep()
    if gained and ns.db.toast and not (ns.window and ns.window:IsShown()) and step and step.state == "now" then
        showBanner(step)
    end
end

-- Minimap button -----------------------------------------------------------------------------------------

local function launcherTip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("PolarisPath", unpack(C.gold))
    local step = nextStep()
    if step then
        local node = ns.tree.nodes[step.id]
        GameTooltip:AddLine("Next: " .. node.name .. " " .. step.rank .. "/" .. step.max, 1, 1, 1)
        GameTooltip:AddLine(ns.When(step), unpack(C[step.state == "now" and "green" or "muted"]))
    elseif ns.view.build then
        GameTooltip:AddLine("Your build is complete", 1, 1, 1)
    else
        GameTooltip:AddLine("No build chosen yet", 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: your build", unpack(C.muted))
    GameTooltip:AddLine("Right-click: settings", unpack(C.muted))
    GameTooltip:Show()
end

local function launcherClick(button)
    if button == "RightButton" and ns.tree then
        ns.Open(true, "settings")
    else
        ns.Open()
    end
end

local pin
local function placePin()
    local angle = math.rad(ns.db.minimapAngle)
    local radius = Minimap:GetWidth() / 2 + 6
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function makePin()
    pin = CreateFrame("Button", nil, Minimap)
    pin:SetSize(34, 34)
    pin:SetFrameStrata("MEDIUM")
    pin:SetFrameLevel(8)
    local art = pin:CreateTexture(nil, "ARTWORK")
    art:SetTexture(ns.MEDIA .. "Icon")
    art:SetAllPoints()
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin:RegisterForDrag("LeftButton")
    pin:SetScript("OnClick", ns.Guard(function(_, button)
        launcherClick(button)
    end))
    pin:SetScript("OnEnter", ns.Guard(launcherTip))
    pin:SetScript("OnLeave", UI.HideTip)
    pin:SetScript("OnDragStart", function(self)
        UI.HideTip()
        self:SetScript("OnUpdate", ns.Guard(function()
            local x, y = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local mx, my = Minimap:GetCenter()
            ns.db.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx))
            placePin()
        end))
    end)
    pin:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    placePin()
end

local function drawPin()
    if ns.db.minimap and not pin then
        makePin()
    end
    if pin then
        pin:SetShown(ns.db.minimap)
    end
end

-- The addon menu by the minimap finds these by name (PolarisPath.toc).
function PolarisPath_OnCompartmentClick(_, button)
    launcherClick(button)
end
function PolarisPath_OnCompartmentEnter(_, owner)
    launcherTip(owner)
end
function PolarisPath_OnCompartmentLeave()
    UI.HideTip()
end
PolarisPath_OnCompartmentClick = ns.Guard(PolarisPath_OnCompartmentClick)
PolarisPath_OnCompartmentEnter = ns.Guard(PolarisPath_OnCompartmentEnter)

ns.OnRefresh(function()
    drawCard()
    checkEarned()
    if banner and ns.window and ns.window:IsShown() then
        banner:Hide()
    end
    drawPin()
end)
