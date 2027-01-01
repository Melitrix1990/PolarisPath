-- The panels that open over PolarisPath or the game's talent window: import, rename, delete and copy link.
local _, ns = ...

local CreateFrame = CreateFrame
local UI, Tree, Link, Builds = ns.UI, ns.Tree, ns.Link, ns.Builds
local C = UI.C

local Dialogs = {}
ns.Dialogs = Dialogs
local shade, current

-- Panels open over PolarisPath's window if it's there, or over the game's talent window.
local function makeShade()
    shade = CreateFrame("Button", nil, UIParent)
    local dark = UI.Fill(shade, "BACKGROUND", 0, 0, 0, 0.7)
    dark:SetPoint("TOPLEFT", 4, -24)
    dark:SetPoint("BOTTOMRIGHT", -4, 4)
    shade:SetScript("OnClick", ns.Guard(function()
        Dialogs.Close()
    end))
    shade:Hide()
end

local function placeShade()
    local game = ns.TalentWindow and ns.TalentWindow()
    shade:ClearAllPoints()
    if game and not (ns.window and ns.window:IsShown()) then
        shade:SetParent(UIParent)
        shade:SetFrameStrata("DIALOG")
        shade:SetFrameLevel(20)
        shade:SetAllPoints(game)
    else
        ns.Open(true, "talents")
        shade:SetParent(ns.window)
        shade:SetFrameStrata("HIGH")
        shade:SetFrameLevel(ns.window:GetFrameLevel() + 20)
        shade:SetAllPoints(ns.window)
    end
end

function Dialogs.Close()
    if shade then
        shade:Hide()
    end
    if current then
        current:Hide()
        current = nil
    end
end

local function open(dialog)
    Dialogs.Close()
    placeShade()
    dialog:Layer(shade:GetFrameLevel() + 30)
    shade:Show()
    dialog:Show()
    current = dialog
end

local function newDialog(title, text, width, height)
    if not shade then
        makeShade()
    end
    local dialog = UI.Window(shade, title, width, height, Dialogs.Close)
    dialog:SetPoint("CENTER", 0, 10)
    dialog:Hide()
    dialog.text = UI.Text(dialog, "body")
    dialog.text:SetWordWrap(true)
    dialog.text:SetSpacing(3)
    dialog.text:SetPoint("TOPLEFT", 22, -44)
    dialog.text:SetPoint("TOPRIGHT", -22, -44)
    dialog.text:SetText(text or "")
    return dialog
end

local function footer(dialog, label, onOK)
    dialog.ok = UI.Button(dialog, label, onOK)
    dialog.ok:SetPoint("BOTTOMRIGHT", -16, 14)
    dialog.cancel = UI.Button(dialog, "Cancel", Dialogs.Close)
    dialog.cancel:SetPoint("RIGHT", dialog.ok, "LEFT", -6, 0)
end

-- Import ----------------------------------------------------------------------------------------

local ORDER_NOTE = {
    link = "Point order: taken from the link, so you'll follow it exactly.",
    part = "Point order: taken from the link, with a few points moved so every step is allowed.",
    made = "This link has no point order, so PolarisPath worked one out. You can change it with Edit build.",
}

local import
local function makeImport()
    local dialog = newDialog("Import a build",
        "Copy the address of a build from a WoW Forever talent calculator, then paste it here with Ctrl+V. "
        .. "Links from Wowhead, Icy Veins and Talents Forever all work.", 500, 292)
    dialog.link = UI.Input(dialog, 0)
    dialog.link:SetPoint("TOPLEFT", 24, -102)
    dialog.link:SetPoint("TOPRIGHT", -22, -102)
    dialog.link.ghost:SetText("https://...")
    dialog.status = UI.Text(dialog, "strong")
    dialog.status:SetPoint("TOPLEFT", dialog.link, "BOTTOMLEFT", 2, -12)
    dialog.status:SetPoint("TOPRIGHT", dialog.link, "BOTTOMRIGHT", -2, -12)
    dialog.status:SetWordWrap(true)
    dialog.note = UI.Text(dialog, "small", "muted")
    dialog.note:SetPoint("TOPLEFT", dialog.status, "BOTTOMLEFT", 0, -5)
    dialog.note:SetPoint("TOPRIGHT", dialog.status, "BOTTOMRIGHT", 0, -5)
    dialog.note:SetWordWrap(true)
    dialog.nameLabel = UI.Text(dialog, "small", "muted")
    dialog.nameLabel:SetText("Name")
    dialog.nameLabel:SetPoint("BOTTOMLEFT", 22, 80)
    dialog.name = UI.Input(dialog, 40)
    dialog.name:SetPoint("BOTTOMLEFT", 24, 52)
    dialog.name:SetPoint("BOTTOMRIGHT", -22, 52)

    local function save()
        local build = dialog.build
        if not build then
            return
        end
        local name = strtrim(dialog.name.edit:GetText())
        Builds.Save(name ~= "" and name or Builds.NameFor(ns.tree, build.picks), build.picks, build.order)
        Dialogs.Close()
        ns.StopEditing()
        if ns.window and ns.window:IsShown() then
            ns.Page("talents")
            ns.Notice("Build imported. Follow the star!", "green")
        end
    end
    footer(dialog, "Import", save)

    dialog.link.OnChange = function(text)
        local build, message
        if strtrim(text) ~= "" then
            build, message = Link.Read(ns.tree, text)
        end
        dialog.build = build
        dialog.ok:SetReady(build ~= nil)
        dialog.name:SetShown(build ~= nil)
        dialog.nameLabel:SetShown(build ~= nil)
        if build then
            local split = Tree.Split(ns.tree, (Tree.Ranks(ns.tree, build.picks)))
            local parts = {}
            for t, tab in ipairs(ns.tree.tabs) do
                parts[t] = tab.name .. " " .. split[t]
            end
            dialog.status:SetText(#build.picks .. (#build.picks == 1 and " point:  " or " points:  ")
                .. table.concat(parts, "  /  "))
            dialog.status:SetTextColor(unpack(C.green))
            local note = ORDER_NOTE[build.order]
            if (build.lost or 0) > 0 then
                note = build.lost .. " of its points no longer fit the game's talents and were left out."
            end
            dialog.note:SetText(note)
            dialog.name.edit:SetText(Builds.NameFor(ns.tree, build.picks))
        else
            dialog.status:SetText(message or "")
            dialog.status:SetTextColor(unpack(C.red))
            dialog.note:SetText("")
        end
    end
    dialog.link.edit:SetScript("OnEnterPressed", ns.Guard(save))
    dialog.name.edit:SetScript("OnEnterPressed", ns.Guard(save))
    return dialog
end

function Dialogs.Import()
    import = import or makeImport()
    open(import)
    import.link.edit:SetText("")
    import.link.OnChange("")
    import.link.edit:SetFocus()
end

-- Rename, delete and copy -------------------------------------------------------------------------

local rename
function Dialogs.Rename(build)
    if not rename then
        rename = newDialog("Rename build", nil, 400, 128)
        rename.name = UI.Input(rename, 40)
        rename.name:SetPoint("TOPLEFT", 24, -46)
        rename.name:SetPoint("TOPRIGHT", -22, -46)
        local function save()
            local name = strtrim(rename.name.edit:GetText())
            if name ~= "" then
                rename.build.name = name
                Dialogs.Close()
                ns.Refresh()
            end
        end
        footer(rename, "Save", save)
        rename.name.OnChange = function(text)
            rename.ok:SetReady(strtrim(text) ~= "")
        end
        rename.name.edit:SetScript("OnEnterPressed", ns.Guard(save))
    end
    rename.build = build
    open(rename)
    rename.name.edit:SetText(build.name)
    rename.name.edit:SetFocus()
    rename.name.edit:HighlightText()
end

local delete
function Dialogs.Delete(build)
    if not delete then
        delete = newDialog("Delete this build?", nil, 400, 136)
        footer(delete, "Delete", function()
            Dialogs.Close()
            ns.StopEditing()
            Builds.Delete(delete.build)
        end)
    end
    delete.build = build
    delete.text:SetText("\"" .. build.name .. "\" will be removed from PolarisPath. "
        .. "The talents you've learned aren't affected.")
    open(delete)
end

local copy
function Dialogs.Copy(build)
    local link = Link.Write(ns.baseTree, build.picks)
    if ns.tree.changed or not link then
        ns.Notice("There's no link for this build yet.", "red")
        return
    end
    if not copy then
        copy = newDialog("Copy link",
            "Press Ctrl+C to copy the address of this build, then paste it into your browser.", 500, 152)
        copy.link = UI.Input(copy, 0)
        copy.link:SetPoint("TOPLEFT", 24, -72)
        copy.link:SetPoint("TOPRIGHT", -22, -72)
        -- The address is only for copying, so typing over it puts it back.
        copy.link.edit:SetScript("OnChar", function(self)
            self:SetText(copy.address)
            self:HighlightText()
        end)
        copy.done = UI.Button(copy, "Done", Dialogs.Close)
        copy.done:SetPoint("BOTTOMRIGHT", -16, 14)
    end
    copy.address = link
    open(copy)
    copy.link.edit:SetText(link)
    copy.link.edit:SetFocus()
    copy.link.edit:HighlightText()
end

