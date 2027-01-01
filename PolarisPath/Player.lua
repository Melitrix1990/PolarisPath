-- The player's own talents, read from the game.
local _, ns = ...

local ipairs, pairs, floor, max, sort = ipairs, pairs, math.floor, math.max, table.sort
local C_Traits = C_Traits

local Tree = ns.Tree
local readable = ns.Readable

ns.CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true,
    SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true }

-- ns.player: level, group (talent set in use), ranks learned by node ID, spent, unspent, earned,
-- and `ready`, false until the game has talents to read.
ns.player = { level = 1, group = 1, ranks = {}, spent = 0, unspent = 0, earned = 0, ready = false }

local function activeGroup()
    local info = C_SpecializationInfo
    return info and info.GetActiveSpecGroup and readable(info.GetActiveSpecGroup()) or 1
end

local function activeConfig(group)
    local info = C_SpecializationInfo
    local id = info and info.GetCombatConfigIDForSpecGroup
        and readable(info.GetCombatConfigIDForSpecGroup(group))
    return id or C_ClassTalents and C_ClassTalents.GetActiveConfigID
        and readable(C_ClassTalents.GetActiveConfigID())
end
ns.ActiveConfig = activeConfig

-- The Legacy perk Talented starts talent points a level earlier for each rank.
local function earlyLevels()
    local const = Constants and Constants.LegacyConsts
    local treeID = const and const.LEGACY_TREE_ADVENTURE_ID
    local nodeID = const and const.LEGACY_TREE_ADVENTURE_TALENTED_NODE_ID
    local config = treeID and nodeID and C_Traits.GetConfigIDByTreeID
        and C_Traits.GetConfigIDByTreeID(treeID)
    local info = config and C_Traits.GetNodeInfo(config, nodeID)
    return info and readable(info.ranksPurchased) or 0
end

-- Rows or columns from positions on the game's tree. Talents in one row can sit a little apart,
-- so a small gap is the same row.
local function steps(list, key, out)
    sort(list, function(a, b)
        return a[key] < b[key]
    end)
    local widest = 0
    for i = 2, #list do
        widest = max(widest, list[i][key] - list[i - 1][key])
    end
    local step
    for i = 2, #list do
        local gap = list[i][key] - list[i - 1][key]
        if gap > widest / 4 and (not step or gap < step) then
            step = gap
        end
    end
    for _, node in ipairs(list) do
        node[out] = step and floor((node[key] - list[1][key]) / step + 0.5) or 0
    end
end

-- The tree built from the game itself, for when a patch has changed talents since Data.lua.
local function treeFromGame(config, treeID, known)
    local groups, tabs, all, links = {}, {}, {}, {}
    local shown = C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}
    sort(shown, function(a, b)
        return (a.orderIndex or 0) < (b.orderIndex or 0)
    end)
    for i, info in ipairs(shown) do
        groups[info.groupID] = i
        tabs[i] = { name = info.displayName }
    end
    if #tabs ~= 3 then
        return nil
    end
    local EDGE = Enum and Enum.TraitEdgeType or {}
    for _, id in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local info = C_Traits.GetNodeInfo(config, id)
        local t
        for _, group in ipairs(info and info.groupIDs or {}) do
            t = t or groups[group]
        end
        if t and info.isVisible and (info.maxRanks or 0) > 0 and #info.entryIDs == 1 then
            local entry = C_Traits.GetEntryInfo(config, info.entryIDs[1])
            local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
            local spell = def and (def.overriddenSpellID or def.spellID)
            local old = known.nodes[id]
            local node = { id = id, max = info.maxRanks, x = info.posX, y = info.posY, spell = spell,
                name = def and def.overrideName or spell and C_Spell.GetSpellName(spell)
                    or old and old.name or "Talent",
                icon = def and def.overrideIcon or spell and C_Spell.GetSpellTexture(spell)
                    or old and old.icon or 134400 }
            tabs[t][#tabs[t] + 1] = node
            all[#all + 1] = node
            for _, edge in ipairs(info.visibleEdges or {}) do
                if edge.type == (EDGE.RequiredForAvailability or 3)
                    or edge.type == (EDGE.SufficientForAvailability or 2) then
                    links[edge.targetNode] = node
                end
            end
        end
    end
    if #all == 0 then
        return nil
    end
    steps(all, "y", "row")
    for _, tab in ipairs(tabs) do
        steps(tab, "x", "col")
        for _, node in ipairs(tab) do
            local from = links[node.id]
            if from then
                node.needs, node.needsRanks = from.id, from.max
            end
        end
    end
    return Tree.Index({ class = known.class, tabs = tabs, changed = true })
end

-- Whether the game's tree still has the same talents, with the same ranks, as Data.lua.
local function sameAsGame(config, treeID, tree)
    for id, node in pairs(tree.nodes) do
        local info = C_Traits.GetNodeInfo(config, id)
        if not info or info.ID ~= id or info.maxRanks ~= node.max then
            return false
        end
    end
    local groups = {}
    for _, info in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do
        groups[info.groupID] = true
    end
    for _, id in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        if not tree.nodes[id] then
            local info = C_Traits.GetNodeInfo(config, id)
            for _, group in ipairs(info and info.isVisible and info.groupIDs or {}) do
                if groups[group] then
                    return false
                end
            end
        end
    end
    return true
end

---Sets ns.tree for the player's class and lets the other classes' data go.
function ns.LoadTree()
    local _, class = UnitClass("player")
    ns.class = class
    ns.tree = Tree.FromData(class)
    ns.baseTree = ns.tree
    ns.Data = nil
    ns.LoadGuides()
end

-- The game's own picture for each tree, in the order of ns.tree.tabs.
local function readIcons(treeID)
    local shown = C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}
    sort(shown, function(a, b)
        return (a.orderIndex or 0) < (b.orderIndex or 0)
    end)
    for t, tab in ipairs(ns.tree.tabs) do
        local info = #shown == #ns.tree.tabs and shown[t]
        tab.icon = info and (info.icon or 0) ~= 0 and info.icon or nil
    end
end

local checked = false
local function checkTree(config)
    if checked or not ns.tree then
        return
    end
    local info = C_Traits.GetConfigInfo(config)
    local treeID = info and info.treeIDs and info.treeIDs[1]
    local nodes = treeID and C_Traits.GetTreeNodes(treeID)
    if not nodes or #nodes == 0 then
        return
    end
    checked = true
    ns.treeChecked = true
    if not sameAsGame(config, treeID, ns.tree) then
        local tree = treeFromGame(config, treeID, ns.tree)
        if tree then
            ns.tree = tree
            ns.treeReplaced = true
        end
    end
    readIcons(treeID)
    for _, node in pairs(ns.tree.nodes) do
        if node.spell and C_Spell and C_Spell.RequestLoadSpellData then
            C_Spell.RequestLoadSpellData(node.spell)
        end
    end
end

---Reads the player's level, talents and points. Points staged in the talent window count as spent.
function ns.ReadPlayer()
    local p = ns.player
    p.level = readable(UnitLevel("player")) or p.level
    p.group = activeGroup()
    p.ready = false
    p.ranks, p.spent, p.unspent = {}, 0, 0
    local config = ns.tree and C_Traits and activeConfig(p.group)
    if not config then
        p.earned, p.firstLevel = 0, ns.FIRST_LEVEL
        return p
    end
    checkTree(config)
    p.config = config
    local info = C_Traits.GetConfigInfo(config)
    local treeID = info and info.treeIDs and info.treeIDs[1]
    local currency = treeID and C_Traits.GetTreeCurrencyInfo(config, treeID, false)
    currency = currency and currency[1]
    if currency then
        p.spent = readable(currency.spent) or 0
        p.unspent = readable(currency.quantity) or 0
    end
    for id in pairs(ns.tree.nodes) do
        local node = C_Traits.GetNodeInfo(config, id)
        local rank = node and readable(node.ranksPurchased) or 0
        if rank > 0 then
            p.ranks[id] = rank
        end
    end
    p.earned = p.spent + p.unspent
    if p.earned > 0 and p.earned < ns.MAX_POINTS then
        p.firstLevel = p.level - p.earned + 1
    else
        p.firstLevel = ns.FIRST_LEVEL - earlyLevels()
    end
    p.ready = currency ~= nil
    return p
end
