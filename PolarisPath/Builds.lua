-- Saved builds, and the steps of the one being followed.
local _, ns = ...

local ipairs, pairs, type, max = ipairs, pairs, type, math.max

local Tree, Link = ns.Tree, ns.Link
local Builds = {}
ns.Builds = Builds

function Builds.All()
    return ns.char.builds
end

local function byID(id)
    for i, build in ipairs(ns.char.builds) do
        if build.id == id then
            return build, i
        end
    end
end

---The build being followed with the talent set in use. None until the saved builds have been
---checked against the game's tree.
local repaired = false
function Builds.Active()
    return repaired and byID(ns.char.active[ns.player.group]) or nil
end

function Builds.Use(build)
    ns.char.active[ns.player.group] = build and build.id or nil
    ns.char.offered[ns.player.group] = true -- the player has chosen, so nothing is picked for them
    ns.Refresh()
end

function Builds.Save(name, picks, order)
    local id = 0
    for _, build in ipairs(ns.char.builds) do
        id = max(id, build.id or 0)
    end
    local build = { id = id + 1, name = name, picks = picks, order = order }
    ns.char.builds[#ns.char.builds + 1] = build
    Builds.Use(build)
    return build
end

function Builds.Delete(build)
    local _, i = byID(build.id)
    if i then
        table.remove(ns.char.builds, i)
        for group, id in pairs(ns.char.active) do
            if id == build.id then
                ns.char.active[group] = nil
            end
        end
    end
    ns.Refresh()
end

-- Guides ------------------------------------------------------------------------------------------

ns.LAST_LEVEL = 60

---Keeps this class's guides from Guides.lua as one list: { key, from, tab, name, order, first, last,
---sixty }, where sixty marks a build for raids and dungeons at the last level.
function ns.LoadGuides()
    local list = {}
    for _, source in ipairs(ns.Guides[ns.class] or {}) do
        for _, g in ipairs(source) do
            local sixty = source.level60 == true
            list[#list + 1] = { key = source.from .. (sixty and " 60: " or ": ") .. g[2], sixty = sixty, from = source.from, tab = g[1], name = g[2],
                order = g[3], first = g[4] or ns.FIRST_LEVEL, last = g[5] or ns.LAST_LEVEL }
        end
    end
    ns.guides, ns.Guides = list, nil
end

---The guides worth showing: the ones for raids and dungeons at level 60, or the levelling ones, of which
---there are none once the character is 60.
function Builds.Guides(sixty)
    local list = {}
    for _, guide in ipairs(ns.guides) do
        if guide.sixty == (sixty == true) and (guide.sixty or not Builds.AtLast()) then
            list[#list + 1] = guide
        end
    end
    return list
end

function Builds.AtLast()
    return ns.player.level >= ns.LAST_LEVEL
end

function Builds.GuideOf(build)
    for _, guide in ipairs(build and build.guide and ns.guides or {}) do
        if guide.key == build.guide then
            return guide
        end
    end
end

---Follows a guide's build.
function Builds.UseGuide(guide)
    for _, build in ipairs(ns.char.builds) do
        if build.guide == guide.key then
            Builds.Use(build)
            return build
        end
    end
    local from = Link.FromOrder(ns.tree, guide.order)
    if from then
        local build = Builds.Save(guide.name .. (guide.sixty and ", level 60 (" or " (") .. guide.from .. ")", from.picks, "link")
        build.guide, build.guideOrder = guide.key, guide.order
        return build
    end
end

---The levelling build, from the first site in Guides.lua, closest to the talents already learned, for someone who is levelling
---and hasn't chosen a build. None before the first point, when it could be any of them.
function Builds.Suggest()
    local p = ns.player
    if not repaired or not p.ready or p.spent == 0 or Builds.AtLast()
        or ns.char.offered[p.group] or Builds.Active() then
        return nil
    end
    local best, most
    for _, guide in ipairs(Builds.Guides()) do
        if guide.from == ns.guides[1].from and p.level >= guide.first and p.level <= guide.last then
            local from = Link.FromOrder(ns.tree, guide.order)
            local ranks, score = from and Tree.Ranks(ns.tree, from.picks) or {}, 0
            for id, rank in pairs(p.ranks) do
                score = score + math.min(rank, ranks[id] or 0)
            end
            if from and score > (most or 0) then
                best, most = guide, score
            end
        end
    end
    return best
end

---A name such as "Shadow 0/21/30" for a new build.
function Builds.NameFor(tree, picks)
    local split = Tree.Split(tree, (Tree.Ranks(tree, picks)))
    local best = 1
    for t = 2, 3 do
        if split[t] > split[best] then
            best = t
        end
    end
    if split[best] == 0 then
        return "New build"
    end
    return tree.tabs[best].name .. " " .. split[1] .. "/" .. split[2] .. "/" .. split[3]
end

---Drops saved points the game's current tree can't hold. Returns how many went.
function Builds.Repair()
    local lost = 0
    for _, build in ipairs(ns.char.builds) do
        -- A newer PolarisPath can bring a newer version of the guide a build came from.
        local guide = Builds.GuideOf(build)
        if guide and guide.order ~= build.guideOrder then
            local from = Link.FromOrder(ns.tree, guide.order)
            build.picks, build.guideOrder = from and from.picks or build.picks, guide.order
        end
        local known = {}
        for _, id in ipairs(type(build.picks) == "table" and build.picks or {}) do
            if ns.tree.nodes[id] and #known < ns.MAX_POINTS then
                known[#known + 1] = id
            end
        end
        local before = type(build.picks) == "table" and #build.picks or 0
        build.picks = Tree.Arrange(ns.tree, known)
        build.name = type(build.name) == "string" and build.name or "Build"
        lost = lost + before - #build.picks
    end
    return lost
end

ns.OnRefresh(function()
    if not repaired and ns.treeChecked then
        repaired = true
        local lost = Builds.Repair()
        if lost > 0 then
            ns.Print("The game's talents have changed, so " .. lost
                .. (lost == 1 and " planned point was" or " planned points were")
                .. " removed from your builds. Import them again to be up to date.")
        end
    end
    local guide = Builds.Suggest()
    if guide and Builds.UseGuide(guide) then
        ns.Print("Following the " .. guide.name .. " levelling build from " .. guide.from
            .. ". Open your talents to see it or to pick another.")
    end
end)

---The followed build's points against the player's talents. Each step is
---{ id, rank, max, state, level }, where state is "done", "now" (there's a point for it) or
---"later", and level is when a later one comes (nil if the character never gets that many points).
function Builds.Steps(build)
    local p, tree = ns.player, ns.tree
    local steps, counts, ahead = {}, {}, 0
    steps.extra = 0
    for i, id in ipairs(build.picks) do
        local rank = (counts[id] or 0) + 1
        counts[id] = rank
        local step = { id = id, rank = rank, max = tree.nodes[id].max }
        if rank <= (p.ranks[id] or 0) then
            step.state = "done"
            step.level = p.firstLevel + i - 1
        else
            ahead = ahead + 1
            steps.next = steps.next or i
            if ahead <= p.unspent then
                step.state = "now"
                step.level = p.level
            else
                step.state = "later"
                if p.earned + ahead - p.unspent <= ns.MAX_POINTS then
                    local level = max(p.level, p.earned > 0 and 0 or p.firstLevel - 1) + ahead - p.unspent
                    step.level = level <= ns.LAST_LEVEL and level or nil
                end
            end
        end
        steps[i] = step
    end
    -- Every point there is has been spent, some of them elsewhere, so there's no next one to wait for: `missing`
    -- counts the build's points that aren't learned and `gap` is the first of them.
    if ahead > 0 and p.unspent == 0 and p.earned >= ns.MAX_POINTS then
        steps.full, steps.missing, steps.gap, steps.next = true, ahead, steps.next, nil
    end
    for id, rank in pairs(p.ranks) do
        steps.extra = steps.extra + max(0, rank - (counts[id] or 0))
    end
    return steps
end
