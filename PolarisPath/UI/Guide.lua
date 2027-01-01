-- The guide: what PolarisPath does and its shortcuts, on a page of the game's own parchment.
local _, ns = ...

local ipairs = ipairs
local UI = ns.UI

local STEPS = {
    "Press your talents key, usually N. PolarisPath sits beside the game's own talent window.",
    "Choose a build from its menu, for levelling or for level 60, or import one you found or made yourself.",
    "Spend each point on the talent with the star.",
}
local PLAYING = {
    { "Next talents", "Beside your talents: what to take, and at which level." },
    { "Themes", "The talent window takes its colours from your build's main tree." },
    { "Next point card", "A small card on screen names your next talent." },
    { "Level-up banner", "Each new point brings up the talent to put it in." },
}
local SHORTCUTS = {
    { "N", "Your talents, with your path beside" },
    { "/polaris", "This window, for planning and editing" },
    { "/polaris import", "Add a build from a link" },
    { "/polaris guide", "Come back to this page" },
    { "/polaris settings", "Change what's shown" },
    { "/polaris reset", "Put the window and card back" },
    { "Minimap button", "Left-click: this window\nRight-click: settings" },
    { "Next point card", "Click: this window\nDrag: move the card" },
    { "Edit build", "Left-click: add a point\nRight-click: take one away" },
}
local COLOURS = { { "green", "Next" }, { "gray", "Later" }, { "gold", "Learned" }, { "red", "Not in build" } }

function ns.MakeGuide(page)
    -- The sheet from the game's spellbook, without the strip of wood along its top.
    local sheet = page:CreateTexture(nil, "BACKGROUND", nil, 1)
    sheet:SetPoint("TOPLEFT", 6, -24)
    sheet:SetPoint("BOTTOMRIGHT", -6, 4)
    local info = C_Texture.GetAtlasInfo("spellbook-page-condensed-c60")
    if info then
        sheet:SetTexture(info.file or info.filename)
        local x, y = info.rightTexCoord - info.leftTexCoord, info.bottomTexCoord - info.topTexCoord
        sheet:SetTexCoord(info.leftTexCoord + x * 0.02, info.rightTexCoord - x * 0.01,
            info.topTexCoord + y * 0.095, info.bottomTexCoord - y * 0.02)
    else
        sheet:SetColorTexture(0.78, 0.64, 0.42)
    end

    local function text(font, color, x, y, width, words)
        local line = UI.Text(page, font, color)
        line:SetPoint("TOPLEFT", x, y)
        line:SetWidth(width)
        line:SetWordWrap(true)
        line:SetSpacing(2)
        line:SetText(words)
        return line
    end
    local function rule(x, y, width)
        local tex = UI.Fill(page, "ARTWORK", 0.35, 0.16, 0.05, 0.55)
        tex:SetPoint("TOPLEFT", x, y)
        tex:SetSize(width, 1)
    end

    text("grand", "rust", 112, -44, 500, "PolarisPath")
    text("strong", "ink", 114, -84, 760, "Your talent build, one point at a time. Plan it once, and PolarisPath shows you "
        .. "where every point goes as you level.")

    local L, R, W = 58, 500, 392
    text("head", "rust", L, -132, W, "Getting started")
    rule(L, -156, W)
    for i, words in ipairs(STEPS) do
        local y = -166 - (i == 1 and 0 or i == 2 and 34 or 68)
        text("strong", "rust", L, y, 20, i .. ".")
        text("body", "ink", L + 22, y - 1, W - 22, words)
    end
    text("head", "rust", L, -262, W, "While you play")
    rule(L, -286, W)
    for i, row in ipairs(PLAYING) do
        local y = -296 - (i - 1) * 38
        text("body", "rust", L, y, 120, row[1])
        text("body", "ink", L + 124, y, W - 124, row[2])
    end
    text("body", "rust", L, -458, 120, "Talent frames")
    local x = L + 124
    for _, colour in ipairs(COLOURS) do
        local sample = UI.Talent(page, 18)
        sample:SetPoint("TOPLEFT", x, -458)
        sample:SetTexture("Interface\\Buttons\\WHITE8X8")
        sample:SetVertexColor(0.12, 0.10, 0.08)
        sample:SetEdge(colour[1])
        local label = text("small", "ink", x + 20, -460, 80, colour[2])
        x = x + label:GetStringWidth() + 32
    end

    text("head", "rust", R, -132, W, "Shortcuts")
    rule(R, -156, W)
    local y = -166
    local game
    for _, row in ipairs(SHORTCUTS) do
        local name = text("body", "rust", R, y, 124, row[1])
        game = game or name -- the first is the game's own key
        text("body", "ink", R + 130, y, W - 130, row[2])
        y = y - (row[2]:find("\n") and 37 or 23)
    end
    text("body", "rust", R, y, 124, "Your own key")
    local key = text("body", "ink", R + 130, y, W - 130, "")

    local import = UI.Button(page, "Import build", function()
        ns.Page("talents")
        ns.Dialogs.Import()
    end)
    import:SetPoint("BOTTOM", -84, 30)
    local open = UI.Button(page, "Show my talents", function()
        ns.Page("talents")
    end)
    open:SetPoint("LEFT", import, "RIGHT", 8, 0)

    function page:Draw()
        local bound = GetBindingKey and GetBindingKey("POLARISPATH_TOGGLE")
        local talents = GetBindingKey and GetBindingKey("TOGGLETALENTS")
        game:SetText(talents or "N")
        key:SetText(bound and bound .. " opens or closes PolarisPath"
            or "Choose one in the game's options, under Keybindings")
    end
end
