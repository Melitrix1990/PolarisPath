-- The talent tree rules: what can be taken when, and the order points go in.
-- A build is a list of talent node IDs, one for each point, in the order they're learned.
local _, ns = ...

local ipairs, pairs, sort, min = ipairs, pairs, table.sort, math.min

ns.MAX_POINTS = 51
ns.FIRST_LEVEL = 10
local PER_ROW = 5

local Tree = {}
ns.Tree = Tree

local function byPlace(a, b)
    if a.row ~= b.row then
        return a.row < b.row
    end
    if a.col ~= b.col then
        return a.col < b.col
    end
    return a.id < b.id
end

-- Gives each talent its place in its tab. Wowhead's links count talents in this same order.
function Tree.Index(tree)
    tree.nodes = {}
    for t, tab in ipairs(tree.tabs) do
        sort(tab, byPlace)
        for i, node in ipairs(tab) do
            node.tab, node.index = t, i
            tree.nodes[node.id] = node
        end
    end
    return tree
end

---The class's tree from Data.lua.
function Tree.FromData(class)
    local data = ns.Data[class]
    if not data then
        return nil
    end
    local tree = { class = class, tabs = {} }
    for t, source in ipairs(data) do
        local tab = { name = source.name }
        for i, s in ipairs(source) do
            tab[i] = { id = s[1], row = s[2], col = s[3], max = s[4], spell = s[5],
                icon = "Interface\\Icons\\" .. s[6], name = s[7], needs = s[8], needsRanks = s[9] }
        end
        tree.tabs[t] = tab
    end
    return Tree.Index(tree)
end

-- Points in the rows above a talent, in its tab.
local function pointsAbove(tree, ranks, node)
    local points = 0
    for _, other in ipairs(tree.tabs[node.tab]) do
        if other.row >= node.row then
            break
        end
        points = points + (ranks[other.id] or 0)
    end
    return points
end

---Whether the talent can take one more point. If not, also why: "max", "row" or "needs".
function Tree.CanTake(tree, ranks, id)
    local node = tree.nodes[id]
    if not node then
        return false, "unknown"
    elseif (ranks[id] or 0) >= node.max then
        return false, "max"
    elseif pointsAbove(tree, ranks, node) < node.row * PER_ROW then
        return false, "row"
    elseif node.needs and (ranks[node.needs] or 0) < node.needsRanks then
        return false, "needs"
    end
    return true
end

---Ranks after the build's first `limit` points, and the first point that breaks a rule, if any.
function Tree.Ranks(tree, picks, limit)
    local ranks, bad = {}, nil
    for i = 1, min(limit or #picks, #picks) do
        local id = picks[i]
        if not bad and not Tree.CanTake(tree, ranks, id) then
            bad = i
        end
        ranks[id] = (ranks[id] or 0) + 1
    end
    return ranks, bad
end

---Adds a point at the end of the build.
function Tree.Add(tree, picks, id)
    if #picks >= ns.MAX_POINTS then
        return false, "points"
    end
    local ok, why = Tree.CanTake(tree, (Tree.Ranks(tree, picks)), id)
    if ok then
        picks[#picks + 1] = id
    end
    return ok, why
end

---Takes the talent's last point out of the build, unless another talent depends on it.
function Tree.Remove(tree, picks, id)
    for i = #picks, 1, -1 do
        if picks[i] == id then
            local rest = {}
            for j, pick in ipairs(picks) do
                if j ~= i then
                    rest[#rest + 1] = pick
                end
            end
            -- The points left may still be fine in another order, so that's tried too.
            local ordered, complete = Tree.Arrange(tree, rest)
            if not complete then
                return false, "needed"
            end
            for j = 1, #picks do
                picks[j] = ordered[j]
            end
            return true
        end
    end
    return false, "none"
end

---Puts points in an order the rules allow, keeping as close as possible to the order given.
---Returns the points placed, whether all of them fit, and whether the order had to change.
function Tree.Arrange(tree, wanted)
    local left, picks, ranks, moved = {}, {}, {}, false
    for i, id in ipairs(wanted) do
        left[i] = id
    end
    while #left > 0 do
        local found
        for i, id in ipairs(left) do
            if Tree.CanTake(tree, ranks, id) then
                found = i
                break
            end
        end
        if not found then
            return picks, false, moved
        end
        moved = moved or found > 1
        local id = table.remove(left, found)
        picks[#picks + 1] = id
        ranks[id] = (ranks[id] or 0) + 1
    end
    return picks, true, moved
end

---A sensible order for ranks that came without one: the biggest tab first, from the top down.
function Tree.ListRanks(tree, ranks)
    local tabs = {}
    for t, tab in ipairs(tree.tabs) do
        local points = 0
        for _, node in ipairs(tab) do
            points = points + (ranks[node.id] or 0)
        end
        tabs[t] = { tab = tab, points = points, t = t }
    end
    sort(tabs, function(a, b)
        if a.points ~= b.points then
            return a.points > b.points
        end
        return a.t < b.t
    end)
    local list = {}
    for _, entry in ipairs(tabs) do
        for _, node in ipairs(entry.tab) do
            for _ = 1, ranks[node.id] or 0 do
                list[#list + 1] = node.id
            end
        end
    end
    return list
end

---Points in each tab.
function Tree.Split(tree, ranks)
    local split = { 0, 0, 0 }
    for id, n in pairs(ranks) do
        local node = tree.nodes[id]
        if node then
            split[node.tab] = split[node.tab] + n
        end
    end
    return split
end
