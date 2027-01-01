-- PolarisPath's page in the game's options, under AddOns.
local _, ns = ...

local UI = ns.UI

function ns.AddOptionsPage()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then
        return
    end
    local page = CreateFrame("Frame")
    page:Hide()
    local update
    page:SetScript("OnShow", ns.Guard(function()
        if not update then
            local logo = page:CreateTexture(nil, "ARTWORK")
            logo:SetTexture(ns.MEDIA .. "Logo")
            logo:SetSize(72, 72)
            logo:SetPoint("TOPLEFT", 16, -16)
            local title = UI.Text(page, "title", "gold")
            title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -8)
            title:SetText("PolarisPath")
            local about = UI.Text(page, "body")
            about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
            about:SetText("Your talent build, one point at a time. Version " .. ns.VERSION)
            local list = CreateFrame("Frame", nil, page)
            list:SetPoint("TOPLEFT", 20, -104)
            list:SetPoint("TOPRIGHT", -20, -104)
            list:SetHeight(240)
            update = UI.SettingsList(list)
            local open = UI.Button(page, "Open PolarisPath", function()
                if SettingsPanel and not InCombatLockdown() then
                    HideUIPanel(SettingsPanel)
                end
                ns.Open(true)
            end)
            open:SetPoint("TOPLEFT", 20, -356)
        end
        update()
    end))
    local category = Settings.RegisterCanvasLayoutCategory(page, "PolarisPath")
    Settings.RegisterAddOnCategory(category)
end
