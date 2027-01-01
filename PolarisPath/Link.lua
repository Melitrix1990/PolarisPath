-- Reads talent builds from calculator links: Wowhead's, Icy Veins', Talents Forever's, or just the digits of each tree.
-- Icy Veins' links (.../wow-forever/<class>-talent-calculator#tc-<letters>~<version>) have a letter for every
-- point, in order. Guides.lua has the letters. Wowhead's are
--   wowhead.com/forever/talent-calc/<class>/<version><tab>-<tab>-<tab>[_extras]/<order>
-- Each tab is a digit per talent (its ranks) by row, then column. The order is the tab's number
-- (0 to 2) followed by letters: a lower-case one is a point, an upper-case one fills the talent.
local _, ns = ...

local ipairs, pairs, tonumber, concat = ipairs, pairs, tonumber, table.concat
local find, gsub, lower, match, rep, sub, upper = string.find, string.gsub, string.lower,
    string.match, string.rep, string.sub, string.upper

local Tree = ns.Tree
local Link = {}
ns.Link = Link

local ONE = "abcdefghjkmnpqrstvwzxyilou468-~!"
local ALL = "ABCDEFGHJKMNPQRSTVWZXYILOU579_^."

-- Earlier numberings that are the same as today's except for these classes' trees.
local SAME_EXCEPT = {
    vgakgd = { WARRIOR = true },
    vkndmh = { WARRIOR = true, DRUID = true },
}

local MESSAGE = {
    none = "That isn't a talent build PolarisPath can read. Paste a link from a WoW Forever talent calculator.",
    game = "That link is for a different version of WoW. Use a WoW Forever talent calculator.",
    empty = "That link has no talents in it yet. Pick some, then copy the address again.",
    old = "That's an older link. Open it in your browser, then copy the new address from there.",
    new = "That site has changed its talent layout since this version of PolarisPath, so the link can't be read safely.",
    damaged = "Part of that link is missing or damaged. Try copying the whole address again.",
    rules = "The talents in that link don't fit together. Try copying the whole address again.",
}

local function fail(why)
    return nil, MESSAGE[why] or why, why
end

local function classLabel(class)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
        or sub(class, 1, 1) .. lower(sub(class, 2))
end
Link.ClassLabel = classLabel

-- The order string as node IDs.
local function readOrder(tree, text)
    local list, tab = {}, nil
    for i = 1, #text do
        local ch = sub(text, i, i)
        if find(ch, "^[012]$") then
            tab = tree.tabs[tonumber(ch) + 1]
        elseif tab then
            local one, all = find(ONE, ch, 1, true), find(ALL, ch, 1, true)
            local node = tab[one or all or 0]
            for _ = 1, node and (one and 1 or node.max) or 0 do
                list[#list + 1] = node.id
            end
        end
    end
    return list
end
Link.ReadOrder = readOrder

-- Turns points in the order wanted into a build. They belong to `layout`, the tree the link was written
-- for, which a patch may have left behind.
local function finish(tree, layout, wanted)
    local picks, complete, moved = Tree.Arrange(layout, wanted)
    if not complete then
        return fail("rules")
    end
    local lost = 0
    if layout ~= tree then
        local known = {}
        for _, id in ipairs(picks) do
            if tree.nodes[id] then
                known[#known + 1] = id
            end
        end
        known = Tree.Arrange(tree, known)
        lost, picks = #picks - #known, known
    end
    return { picks = picks, lost = lost }, moved
end

---A build from an order string, as Guides.lua has them.
function Link.FromOrder(tree, order)
    local layout = tree.changed and ns.baseTree or tree
    return (finish(tree, layout, readOrder(layout, order)))
end

local function wrongClass(tree, class)
    if not ns.CLASSES[class] then
        return fail("none")
    end
    return fail("This is a " .. classLabel(class) .. " build, and you're playing a "
        .. classLabel(tree.class) .. ".")
end

-- The rest of a Wowhead link: the digits of each tree, and the order if it has one.
local function readPoints(tree, layout, points, order)
    if find(points, "[^%d%-]") then
        return fail("damaged")
    end
    local ranks, total, t = {}, 0, 0
    for digits in string.gmatch(points .. "-", "([^%-]*)%-") do
        t = t + 1
        local tab = layout.tabs[t]
        if #digits > (tab and #tab or 0) then
            return fail("damaged")
        end
        for i = 1, #digits do
            local node, n = tab[i], tonumber(sub(digits, i, i))
            if n > node.max then
                return fail("damaged")
            end
            if n > 0 then
                ranks[node.id] = n
            end
            total = total + n
        end
    end
    if total > ns.MAX_POINTS then
        return fail("damaged")
    end

    -- The link's own order first, then whatever it left out.
    local wanted, used = {}, {}
    for _, id in ipairs(readOrder(layout, order)) do
        if (used[id] or 0) < (ranks[id] or 0) then
            used[id] = (used[id] or 0) + 1
            wanted[#wanted + 1] = id
        end
    end
    local given, left = #wanted, {}
    for id, n in pairs(ranks) do
        left[id] = n - (used[id] or 0)
    end
    for _, id in ipairs(Tree.ListRanks(layout, left)) do
        wanted[#wanted + 1] = id
    end
    local build, moved, why = finish(tree, layout, wanted)
    if not build then
        return nil, moved, why
    end
    build.order = given == 0 and "made" or (given < total or moved) and "part" or "link"
    return build
end

local function readWowhead(tree, before, rest)
    if not find(lower(before), "wowhead%.com") then
        return fail("none")
    elseif not find(lower(before), "wowhead%.com/forever/") then
        return fail("game")
    end
    rest = gsub(rest, "^embed/", "")
    rest = match(rest, "^[^%?#]*")
    local slug, hash, order = match(rest, "^([%a%-]+)/?([^/]*)/?([^/]*)")
    local class = slug and upper(slug)
    if not class then
        return fail("none")
    elseif class ~= tree.class then
        return wrongClass(tree, class)
    end
    local version, points = match(hash, "^(v%a*)(.*)$")
    points = match(points or hash, "^[^_]*")
    if not find(points, "[1-9]") then
        return fail("empty")
    end
    -- Links are read against the layout they were written for, which a patch may have left behind.
    local layout = tree.changed and ns.baseTree or tree
    if version ~= ns.DATA_VERSION then
        local same = SAME_EXCEPT[version or ""]
        if not version or version == "v" or same and same[class] then
            return fail("old")
        elseif not same then
            if not tree.changed then
                return fail("new")
            end
            layout = tree -- the game and Wowhead have both moved on, so they should agree
        end
    end
    return readPoints(tree, layout, points, order)
end

local function readIcyVeins(tree, before, letters)
    before = lower(before)
    local class = match(before, "([%a]+)%-talent%-calculator")
    if before ~= "" and not find(before, "wow%-forever/") then
        return fail(find(before, "icy%-veins%.com") and "game" or "none")
    elseif class and upper(class) ~= tree.class then
        return wrongClass(tree, upper(class))
    elseif letters == "" then
        return fail("empty")
    end
    local layout = tree.changed and ns.baseTree or tree
    local nodes, known = {}, ns.IcyLetters[tree.class]
    for _, tab in ipairs(layout.tabs) do
        for _, node in ipairs(tab) do
            nodes[#nodes + 1] = node
        end
    end
    local wanted, ranks, left = {}, {}, 0
    for i = 1, #letters do
        local node = nodes[find(known, sub(letters, i, i), 1, true) or 0]
        if not node then
            return fail("new")
        end
        ranks[node.id] = (ranks[node.id] or 0) + 1
        -- An older link can hold a rank that the talent has since lost.
        if ranks[node.id] > node.max then
            left = left + 1
        else
            wanted[#wanted + 1] = node.id
        end
    end
    if #letters > ns.MAX_POINTS then
        return fail("damaged")
    end
    local build, moved, why = finish(tree, layout, wanted)
    if not build then
        return nil, moved, why
    end
    build.lost = build.lost + left
    build.order = moved and "part" or "link"
    return build
end

-- Talents Forever's links: talentsforever.com/<class>/<level>/<digits>-<digits>-<digits>-<order>-<layout>. In the
-- order a letter fills a talent, and 1 to 4 after it is how many points it gets for now.
local FOREVER_LAYOUT = "12" -- the layout Data.lua matches
local FOREVER_LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz056789"

local function readTalentsForever(tree, rest)
    local class, code = match(match(rest, "^[^%?#]*"), "^(%a+)/?%d*/?(.*)$")
    class = class and upper(class)
    if not class or not ns.CLASSES[class] then
        return fail("none")
    elseif class ~= tree.class then
        return wrongClass(tree, class)
    end
    code = gsub(code, "/+$", "")
    if not find(code, "[1-9]") then
        return fail("empty")
    end
    local a, b, c, order, version = match(code, "^(%d*)%-(%d*)%-(%d*)%-(%w*)%-(%d+)$")
    if not a then -- a build without an order has one part fewer
        a, b, c, version = match(code, "^(%d*)%-(%d*)%-(%d*)%-(%d+)$")
        order = ""
    end
    if not a then
        return fail("damaged")
    elseif version ~= FOREVER_LAYOUT then
        return fail(tonumber(version) < tonumber(FOREVER_LAYOUT) and "old" or "new")
    end
    local layout = tree.changed and ns.baseTree or tree
    local nodes, left, text = {}, {}, {}
    for t, digits in ipairs({ a, b, c }) do
        for i, node in ipairs(layout.tabs[t]) do
            nodes[#nodes + 1] = { t = t - 1, i = i }
            left[#nodes] = tonumber(sub(digits, i, i)) or 0
        end
    end
    -- Rewritten in PolarisPath's own letters, one per point.
    for letter, count in string.gmatch(order, "([%a05-9])([1-4]?)") do
        local at = find(FOREVER_LETTERS, letter, 1, true)
        local node = nodes[at]
        if not node then
            return fail("damaged")
        end
        local n = tonumber(count) or left[at]
        left[at] = left[at] - n
        text[#text + 1] = node.t .. string.rep(sub(ONE, node.i, node.i), n)
    end
    return readPoints(tree, layout, a .. "-" .. b .. "-" .. c, concat(text))
end

---Reads a link for the given tree.
---@return table? build { picks, lost, order = "link" | "part" | "made" }
---@return string? message what to tell the player when it can't be read
---@return string? why
function Link.Read(tree, text)
    text = gsub(text or "", "%s", "")
    text = gsub(text, "%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
    local before, rest = match(text, "^(.-)talent%-calc/(.*)$")
    if rest then
        return readWowhead(tree, before, rest)
    end
    rest = match(text, "[Tt][Aa][Ll][Ee][Nn][Tt][Ss][Ff][Oo][Rr][Ee][Vv][Ee][Rr]%.[Cc][Oo][Mm]/(.*)$")
    if rest then
        return readTalentsForever(tree, rest)
    end
    before, rest = match(text, "^(.-)#?tc%-([%w]*)")
    if rest then
        return readIcyVeins(tree, before, rest)
    elseif find(text, "^%d*%-?%d*%-?%d*$") and find(text, "[1-9]") then
        return readPoints(tree, tree.changed and ns.baseTree or tree, text, "")
    elseif find(lower(text), "talent%-calculator") then
        return fail("empty")
    end
    return fail("none")
end

---The Wowhead link for a build, in its order.
function Link.Write(tree, picks)
    if tree.changed or #picks == 0 then
        return nil
    end
    local ranks, tabs = Tree.Ranks(tree, picks), {}
    for t, tab in ipairs(tree.tabs) do
        local digits = {}
        for i, node in ipairs(tab) do
            digits[i] = ranks[node.id] or 0
        end
        tabs[t] = gsub(concat(digits), "0+$", "")
    end
    local order, last = "", nil
    for _, id in ipairs(picks) do
        local node = tree.nodes[id]
        if node.tab ~= last then
            last = node.tab
            order = order .. (last - 1)
        end
        local one = sub(ONE, node.index, node.index)
        order = order .. one
        if node.max > 1 and sub(order, -node.max) == rep(one, node.max) then
            order = sub(order, 1, -node.max - 1) .. sub(ALL, node.index, node.index)
        end
    end
    return "https://www.wowhead.com/forever/talent-calc/" .. lower(tree.class) .. "/"
        .. ns.DATA_VERSION .. gsub(concat(tabs, "-"), "%-+$", "") .. "/" .. order
end
