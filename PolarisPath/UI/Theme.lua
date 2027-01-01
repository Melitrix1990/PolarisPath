-- PolarisPath's themes: one for every class and talent tree, drawn from the game's own talent paintings.
local _, ns = ...

local ipairs, min, max = ipairs, math.min, math.max

local Theme = {}
ns.Theme = Theme

-- Each tree's colour. `tint` repaints the tree's painting in that colour where the game's own says too little
-- of the spec, and `at` is where its subject is (0 left, 1 right) for when the painting is cropped.
-- Every tree also has an emblem in Media\Emblems: a lion, a bow and a trap for the hunter's.
local TREES = {
    WARRIOR = { { 0.98, 0.68, 0.34, at = 0.1 }, { 1.00, 0.38, 0.28, at = 0.4 }, { 0.53, 0.76, 0.96, at = 0.1 } },
    PALADIN = { { 1.00, 0.86, 0.45 }, { 0.66, 0.82, 1.00, at = 0.3, tint = { 0.74, 0.87, 1.00 } }, { 1.00, 0.46, 0.38, tint = { 1.00, 0.66, 0.52 } } },
    HUNTER = { { 0.62, 0.92, 0.38, at = 0, tint = { 0.66, 1.00, 0.50 } }, { 0.98, 0.80, 0.42, at = 0.3 }, { 0.36, 0.84, 0.78 } },
    ROGUE = { { 0.56, 0.92, 0.42, tint = { 0.62, 1.00, 0.56 } }, { 1.00, 0.52, 0.36 }, { 0.70, 0.60, 1.00, tint = { 0.72, 0.64, 1.00 } } },
    PRIEST = { { 0.70, 0.86, 1.00, at = 0.1, tint = { 0.76, 0.88, 1.00 } }, { 1.00, 0.86, 0.42 }, { 0.76, 0.56, 1.00, tint = { 0.80, 0.52, 1.00 } } },
    SHAMAN = { { 0.90, 0.56, 1.00, at = 0.1 }, { 0.46, 0.68, 1.00 }, { 0.52, 0.90, 0.50, at = 0.8 } },
    MAGE = { { 0.78, 0.62, 1.00, tint = { 0.86, 0.66, 1.00 } }, { 1.00, 0.55, 0.26 }, { 0.54, 0.82, 1.00, at = 0.7 } },
    WARLOCK = { { 0.72, 0.52, 1.00, at = 0.9, tint = { 0.74, 0.60, 1.00 } }, { 0.66, 0.94, 0.34 }, { 1.00, 0.47, 0.26, at = 0.2 } },
    DRUID = { { 0.50, 0.68, 1.00, at = 0.3, tint = { 0.60, 0.76, 1.00 } }, { 1.00, 0.70, 0.42, at = 0.5 }, { 0.68, 0.92, 0.42 } },
}

Theme.accent = { 1, 0.82, 0 }
Theme.wash = { 0.5, 0.5, 0.5 } -- the colour over the window's stone

local listeners = {}
---Calls `fn` now and whenever the theme changes.
function Theme.Watch(fn)
    listeners[#listeners + 1] = fn
    fn()
end

function Theme.Tree(t)
    local all = TREES[ns.class]
    return all and all[t] or Theme.accent
end

local function largest(split)
    local best = 1
    for t = 2, 3 do
        if split[t] > split[best] then
            best = t
        end
    end
    return split[best] > 0 and best or nil
end

---The tree whose theme is showing: the player's choice, the build's main tree, or nil for the class.
function Theme.Main()
    local chosen = ns.char.theme
    if chosen and chosen >= 1 and chosen <= 3 then
        return chosen
    end
    local build = ns.Builds.Active()
    local ranks = build and ns.Tree.Ranks(ns.tree, build.picks) or ns.player.ranks
    return largest(ns.Tree.Split(ns.tree, ranks)) or largest(ns.Tree.Split(ns.tree, ns.player.ranks))
end

ns.OnRefresh(function()
    local tree = Theme.Main()
    local color = tree and Theme.Tree(tree)
    if not color then
        local class = RAID_CLASS_COLORS and RAID_CLASS_COLORS[ns.class]
        color = class and { class.r, class.g, class.b } or { 1, 0.82, 0 }
    end
    Theme.tree = tree
    local accent, wash, changed = Theme.accent, Theme.wash, false
    for i = 1, 3 do
        changed = changed or accent[i] ~= color[i]
        accent[i] = color[i]
        -- A deep shade of the accent that keeps the stone readable behind white text.
        wash[i] = 0.20 + 0.80 * color[i] * color[i]
    end
    if changed then
        for _, fn in ipairs(listeners) do
            fn()
        end
    end
end)

---Adds a spec's emblem to a frame, as a mark glowing through what's behind it.
function Theme.Emblem(parent, size, layer, sub)
    local tex = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    tex:SetSize(size, size)
    tex:SetBlendMode("ADD")
    return tex
end

---Draws tree `t`'s emblem in its colour. Hidden when there's no tree to show.
function Theme.DrawEmblem(tex, t, alpha)
    tex:SetShown(t ~= nil)
    if t then
        local class, color = ns.class or "", Theme.Tree(t)
        tex:SetTexture(ns.MEDIA .. "Emblems\\" .. class:sub(1, 1) .. class:sub(2):lower() .. t)
        tex:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    end
end

-- Paintings -----------------------------------------------------------------------------------

---Fills a texture of the given size with a tree's painting, cropped to fit. `up` is how far down the
---painting to look (0 to 1) when it's cropped in height, and `light` how bright to draw it.
function Theme.Paint(tex, t, width, height, light, up)
    light = light or 1
    local info = C_Texture and C_Texture.GetAtlasInfo
        and C_Texture.GetAtlasInfo("talent-background-" .. (ns.class or ""):lower())
    local color = Theme.Tree(t)
    if not info then
        tex:SetColorTexture(color[1] * 0.16, color[2] * 0.16, color[3] * 0.16)
        return
    end
    tex:SetTexture(info.file or info.filename)
    -- The three paintings sit side by side in one picture, each with a dark rim that's left out.
    local left, right = info.leftTexCoord, info.rightTexCoord
    local top, bottom = info.topTexCoord, info.bottomTexCoord
    local w, h = (right - left) / 3, bottom - top
    local x0, x1 = left + w * (t - 0.97), left + w * (t - 0.03)
    local y0, y1 = top + h * 0.02, bottom - h * 0.02
    local shape = (info.width / 3 * 0.94) / (info.height * 0.96)
    local want = width / height
    if want < shape then
        local cut, at = (x1 - x0) * (1 - want / shape), color.at or 0.5
        x0, x1 = x0 + cut * at, x1 - cut * (1 - at)
    else
        local keep = (y1 - y0) * shape / want
        y0 = y0 + (y1 - y0 - keep) * min(1, max(0, up or 0.5))
        y1 = y0 + keep
    end
    tex:SetTexCoord(x0, x1, y0, y1)
    local tint = color.tint
    tex:SetDesaturated(tint ~= nil)
    if tint then
        tex:SetVertexColor(tint[1] * light, tint[2] * light, tint[3] * light)
    else
        tex:SetVertexColor(light, light, light)
    end
end

---Fills a texture with exactly the tree's third of the class painting, as the game's talent window has it.
---Returns false if the game doesn't have the painting.
function Theme.Third(tex, t, light)
    local info = C_Texture.GetAtlasInfo("talent-background-" .. (ns.class or ""):lower())
    if not info then
        return false
    end
    tex:SetTexture(info.file or info.filename)
    local w = (info.rightTexCoord - info.leftTexCoord) / 3
    tex:SetTexCoord(info.leftTexCoord + w * (t - 1), info.leftTexCoord + w * t, info.topTexCoord, info.bottomTexCoord)
    local tint = Theme.Tree(t).tint
    tex:SetDesaturated(tint ~= nil)
    tint = tint or { 1, 1, 1 }
    tex:SetVertexColor(tint[1] * light, tint[2] * light, tint[3] * light)
    return true
end
