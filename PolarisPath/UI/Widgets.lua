-- PolarisPath's building blocks, made from the game's own frames, buttons and textures.
local _, ns = ...

local ipairs, unpack = ipairs, unpack
local CreateFrame, GameTooltip = CreateFrame, GameTooltip

local UI = {}
ns.UI = UI
local Theme = ns.Theme

UI.C = {
    gold = { 1, 0.82, 0 },
    text = { 1, 1, 1 },
    muted = { 0.70, 0.66, 0.60 },
    dim = { 0.42, 0.40, 0.37 },
    green = { 0.12, 1, 0.12 },
    red = { 1, 0.30, 0.25 },
    ink = { 0.16, 0.08, 0.03 }, -- writing on parchment
    rust = { 0.42, 0.12, 0.03 },
    accent = Theme.accent,
}
local C = UI.C

local plain, fancy = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", "Fonts\\MORPHEUS.TTF"
local fonts = {}
for name, look in pairs({ tiny = { 10 }, small = { 11 }, body = { 12 }, strong = { 14 }, title = { 18 },
    head = { 19, fancy }, grand = { 34, fancy } }) do
    local font = CreateFont("PolarisPathFont_" .. name)
    if font:SetFont(look[2] or plain, look[1], "") == false then
        font:SetFont(plain, look[1], "")
    end
    font:SetShadowColor(0, 0, 0, 1)
    font:SetShadowOffset(1, -1)
    fonts[name] = font
end

function UI.Text(parent, font, color, justify)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(fonts[font])
    text:SetTextColor(unpack(C[color or "text"]))
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    if color == "ink" or color == "rust" then
        text:SetShadowColor(0, 0, 0, 0)
    end
    return text
end

function UI.Tint(tex, color, alpha)
    tex:SetVertexColor(color[1], color[2], color[3], alpha or 1)
end

---Draws one of the game's own pictures. Most frames among them already keep their corners as they
---stretch; `slice` sets that for one that doesn't.
function UI.Atlas(tex, name, slice)
    local info = C_Texture.GetAtlasInfo(name)
    if info then
        tex:SetAtlas(name)
        if slice and not info.sliceData and tex.SetTextureSliceMargins then
            tex:SetTextureSliceMargins(slice, slice, slice, slice)
        end
    else
        tex:SetColorTexture(0, 0, 0, 0)
    end
    return tex
end

---The same, recoloured.
function UI.Recolor(tex, color, alpha)
    tex:SetDesaturated(true)
    UI.Tint(tex, color, alpha)
end

function UI.Fill(parent, layer, r, g, b, a)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetColorTexture(r, g, b, a)
    return tex
end

---A dark inset with the thin ornamented frame of the game's talent window.
function UI.Inset(parent, alpha, kind)
    local frame = CreateFrame(kind or "Frame", nil, parent)
    frame.fill = UI.Fill(frame, "BACKGROUND", 0, 0, 0, alpha or 0.6)
    frame.fill:SetPoint("TOPLEFT", 2, -2)
    frame.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    frame.edge = UI.Atlas(frame:CreateTexture(nil, "BORDER", nil, 2), "talents-inner-frame-c60", 24)
    frame.edge:SetPoint("TOPLEFT", -3, 3)
    frame.edge:SetPoint("BOTTOMRIGHT", 3, -3)
    return frame
end

function UI.Art(parent, file, size, layer)
    local tex = parent:CreateTexture(nil, layer or "ARTWORK")
    tex:SetTexture(ns.MEDIA .. file)
    tex:SetSize(size, size)
    return tex
end

---The glowing line under the game's talent headings, in the theme's colour or the one given.
function UI.Divider(parent, width, color)
    local tex = UI.Atlas(parent:CreateTexture(nil, "BORDER", nil, 1), "talents-small-divider-c60")
    tex:SetSize(width, 34)
    if color then
        UI.Recolor(tex, color)
    else
        Theme.Watch(function()
            UI.Recolor(tex, C.accent)
        end)
    end
    return tex
end

---A picture in a bronze ring.
function UI.Ring(parent, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local ring = UI.Atlas(parent:CreateTexture(nil, "OVERLAY"), "Talents-Main-Ring-c60")
    ring:SetSize(size * 1.5, size * 1.5)
    ring:SetPoint("CENTER", icon)
    return icon
end

local EDGE = { gold = "yellow", green = "green", red = "red", gray = "gray", locked = "locked" }
---A talent's icon in the game's own talent frame. Size is the whole frame's.
function UI.Talent(parent, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(size * 0.84, size * 0.84)
    local edge = parent:CreateTexture(nil, "ARTWORK", nil, 3)
    edge:SetSize(size, size)
    edge:SetPoint("CENTER", icon)
    function icon:SetEdge(kind)
        UI.Atlas(edge, "talents-node-square-" .. EDGE[kind])
    end
    function icon:SetBoth(on)
        self:SetShown(on)
        edge:SetShown(on)
    end
    icon:SetEdge("gray")
    return icon
end

function UI.Click()
    if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
end

function UI.HideTip()
    GameTooltip:Hide()
end

---The game's red button.
function UI.Button(parent, label, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetHeight(24)
    function button:SetLabel(text)
        self:SetText(text)
        self:SetWidth(math.max(76, self:GetTextWidth() + 30))
    end
    button.SetReady = button.SetEnabled
    button:SetLabel(label)
    button:SetScript("OnClick", ns.Guard(function(self)
        UI.Click()
        onClick(self)
    end))
    return button
end

---The game's text box, with a faint hint while it's empty.
function UI.Input(parent, letters)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetHeight(24)
    edit:SetAutoFocus(false)
    edit:SetFontObject(fonts.body)
    edit:SetTextColor(unpack(C.text))
    edit:SetMaxLetters(letters or 0)
    edit.edit = edit
    edit.ghost = UI.Text(edit, "body", "dim")
    edit.ghost:SetPoint("LEFT", 2, 0)
    edit:HookScript("OnTextChanged", ns.Guard(function(self)
        self.ghost:SetShown(self:GetText() == "")
        if self.OnChange then
            self.OnChange(self:GetText())
        end
    end))
    return edit
end

---The game's tick box with its label.
function UI.Check(parent, label, get, set)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    box:SetSize(28, 28)
    box.label = UI.Text(box, "body")
    box.label:SetPoint("LEFT", box, "RIGHT", 4, 0)
    box.label:SetText(label)
    box:SetHitRectInsets(0, -box.label:GetStringWidth() - 6, 0, 0)
    function box:Update()
        self:SetChecked(get() and true or false)
    end
    box:SetScript("OnClick", ns.Guard(function(self)
        UI.Click()
        set(not get())
        self:Update()
    end))
    return box
end

---A window in the game's own metal frame, over stone in the theme's colour.
function UI.Window(parent, title, width, height, onClose)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, height)
    frame:EnableMouse(true)
    frame.layoutType = "ButtonFrameTemplateNoPortrait"
    local stone = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    stone:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    stone:SetHorizTile(true)
    stone:SetVertTile(true)
    stone:SetPoint("TOPLEFT", 6, -4)
    stone:SetPoint("BOTTOMRIGHT", -5, 4)
    Theme.Watch(function()
        UI.Tint(stone, Theme.wash)
    end)
    frame.border = CreateFrame("Frame", nil, frame, "NineSlicePanelTemplate")
    frame.top = CreateFrame("Frame", nil, frame)
    frame.top:SetAllPoints()
    frame.title = UI.Text(frame.top, "body", "gold", "CENTER")
    frame.title:SetPoint("TOP", 0, -6)
    frame.title:SetText(title)
    frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    frame.close:SetPoint("TOPRIGHT", 0, 0)
    frame.close:SetScript("OnClick", ns.Guard(function()
        UI.Click()
        onClose()
    end))
    ---Puts the metal, title and close button above everything in the window.
    function frame:Layer(level)
        self:SetFrameLevel(level)
        self.border:SetFrameLevel(level + 30)
        self.top:SetFrameLevel(level + 32)
        self.close:SetFrameLevel(level + 34)
    end
    return frame
end

---Lets a frame be dragged, calling `done` when it's dropped.
function UI.Movable(frame, handle, done, locked)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if not (locked and locked()) then
            frame:StartMoving()
        end
    end)
    handle:SetScript("OnDragStop", ns.Guard(function()
        frame:StopMovingOrSizing()
        frame:SetUserPlaced(false)
        if done then
            local point, _, relative, x, y = frame:GetPoint(1)
            done({ point, relative, x, y })
        end
    end))
end

function UI.Place(frame, saved, ...)
    frame:ClearAllPoints()
    if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" then
        frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        frame:SetPoint(...)
    end
end

-- Talent tooltips -----------------------------------------------------------------------------

-- The game redraws a tooltip when a spell finishes loading and drops lines added to it, so ours
-- are drawn again then.
local redraw
local function drawTalent(button, id, rank, lines)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT", 6, 0)
    local node = ns.tree.nodes[id]
    GameTooltip:SetText(node.name, 1, 1, 1)
    GameTooltip:AddLine("Rank " .. rank .. "/" .. node.max, unpack(C.gold))
    for _, line in ipairs(lines) do
        GameTooltip:AddLine(line[1], unpack(C[line[2] or "muted"]))
    end
    local info = ns.player.config and C_Traits.GetNodeInfo(ns.player.config, id)
    local entry = info and info.entryIDs and info.entryIDs[1]
    if entry and GameTooltip.AppendInfo then
        GameTooltip:AddLine(" ")
        pcall(GameTooltip.AppendInfo, GameTooltip, "GetTraitEntry", entry, rank)
    end
    GameTooltip:Show()
end
drawTalent = ns.Guard(drawTalent)

function UI.TalentTip(button, id, rank, lines)
    redraw = function()
        drawTalent(button, id, rank, lines)
    end
    button.polarisTip = redraw
    redraw()
end

if GameTooltip.RefreshData then
    hooksecurefunc(GameTooltip, "RefreshData", function(tip)
        local owner = tip:GetOwner()
        if redraw and owner and owner.polarisTip == redraw then
            redraw()
        end
    end)
end

---Makes a texture breathe gently.
function UI.Pulse(tex)
    local group = tex:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.45)
    fade:SetToAlpha(1)
    fade:SetDuration(0.9)
    fade:SetSmoothing("IN_OUT")
    group:Play()
end
