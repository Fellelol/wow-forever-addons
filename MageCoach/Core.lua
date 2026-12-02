local ADDON, MC = ...
local D = MC.Data
_G.MageCoach = MC

local floor, max, min = math.floor, math.max, math.min
local format, tinsert, concat = string.format, table.insert, table.concat

local MAX_LEVEL = 60
local TABS = { "Range", "Trainer", "Tips", "Zones" }

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff69ccf0MageCoach|r: " .. tostring(msg))
end
MC.Print = Print

local function C(color, text) return "|c" .. color .. text .. "|r" end
local GREEN, YELLOW, GREY, WHITE, RED, GOLD = "ff40ff40", "ffffff00", "ff808080", "ffffffff", "ffff6060", "ffffd100"

function MC:IsMage()
    local _, class = UnitClass("player")
    return class == "MAGE"
end

function MC:Faction()
    local f = UnitFactionGroup("player")
    if f == "Alliance" then return "A" elseif f == "Horde" then return "H" end
    return "B"
end

function MC:Level()
    return self.levelOverride or UnitLevel("player") or 1
end

-- Main school: only used to weight gear (Mage power) and pick the filler spell for the DPS estimate.
local SCHOOLS = {
    frost = { name = "Frost", color = "ff3fc7eb" },
    fire = { name = "Fire", color = "ffff7c0a" },
    arcane = { name = "Arcane", color = "ffb48cff" },
}
MC.Schools = SCHOOLS

function MC:School()
    local key = MageCoachCharDB and MageCoachCharDB.school
    if SCHOOLS[key] then return key end
    local old = MageCoachCharDB and MageCoachCharDB.path -- from the old talent-path setting
    if old == "fire" or old == "arcane" then return old end
    return "frost"
end

function MC:SchoolInfo()
    return SCHOOLS[self:School()]
end

function MC:SetSchool(key)
    if not SCHOOLS[key] then
        Print("Use: /mc school frost|fire|arcane")
        return
    end
    MageCoachCharDB.school = key
    Print("Main school: " .. C(SCHOOLS[key].color, SCHOOLS[key].name) .. " (used for Mage power and the DPS estimate)")
    if self.UpdatePowerLabel then self:UpdatePowerLabel() end
end

-- Returns { [talentName] = currentRank } or nil when the classic talent API is unavailable.
-- Used by the DPS estimate for damage talents.
function MC:ReadTalentRanks()
    if type(GetNumTalentTabs) ~= "function" or type(GetNumTalents) ~= "function" or type(GetTalentInfo) ~= "function" then
        return nil
    end
    local ok, numTabs = pcall(GetNumTalentTabs)
    if not ok or type(numTabs) ~= "number" or numTabs == 0 then return nil end
    local ranks, found = {}, false
    for tab = 1, numTabs do
        local okN, n = pcall(GetNumTalents, tab)
        if okN and type(n) == "number" then
            for i = 1, n do
                local okI, name, _, _, _, rank = pcall(GetTalentInfo, tab, i)
                if okI and type(name) == "string" and type(rank) == "number" then
                    ranks[name] = rank
                    found = true
                end
            end
        end
    end
    return found and ranks or nil
end

-- True if the spell is in your spellbook.
function MC:Known(name)
    if not name then return false end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok and info then return true end
    end
    if type(GetSpellInfo) == "function" then
        local ok, n = pcall(GetSpellInfo, name)
        if ok and n then return true end
    end
    return false
end

local function SpellLabel(s)
    local name = s[2]
    if s[3] then name = name .. " (Rank " .. s[3] .. ")" end
    return name
end

function MC:BuildTrainer()
    local level = self:Level()
    local out = {}
    tinsert(out, C(GOLD, "Trainer list"))
    tinsert(out, C(GREEN, "new / buy") .. "   " .. C(GREY, "coming up") .. "   " .. C(RED, "needs a talent"))
    tinsert(out, " ")

    local byLevel, levels = {}, {}
    for _, s in ipairs(D.Spells) do
        if s[1] <= level + 4 then
            if not byLevel[s[1]] then byLevel[s[1]] = {}; tinsert(levels, s[1]) end
            tinsert(byLevel[s[1]], s)
        end
    end
    table.sort(levels, function(a, b) return a > b end) -- newest first

    for _, lvl in ipairs(levels) do
        local header = "Level " .. lvl
        if lvl > level then header = header .. "  (coming up)"
        elseif lvl > level - 2 then header = header .. "  (new!)" end
        tinsert(out, C(lvl > level and GREY or GOLD, header))
        for _, s in ipairs(byLevel[lvl]) do
            local label = SpellLabel(s)
            local line
            if s[4] then
                local tree = SCHOOLS[s[4]] and SCHOOLS[s[4]].name or s[4]
                line = C(RED, "  " .. label .. "  - " .. tree .. " talent")
            else
                line = C(lvl > level and GREY or GREEN, "  " .. label)
            end
            if s[5] then line = line .. C(GREY, "  " .. s[5]) end
            tinsert(out, line)
        end
    end
    return concat(out, "\n")
end

function MC:Bracket(level)
    for _, b in ipairs(D.Brackets) do
        if level >= b.min and level <= b.max then return b end
    end
    return D.Brackets[#D.Brackets]
end

function MC:BuildTips()
    local level = self:Level()
    local b = self:Bracket(level)
    local out = {}

    tinsert(out, C(GOLD, "Right now (level " .. level .. ")"))
    tinsert(out, "  Water: " .. b.water)
    tinsert(out, "  Wand: " .. b.wand)
    tinsert(out, "  " .. b.extra)
    if b.aoe then tinsert(out, "  " .. C(YELLOW, "AoE / mana: ") .. b.aoe) end
    tinsert(out, " ")

    tinsert(out, C(GOLD, "Professions"))
    for _, p in ipairs(D.Professions) do tinsert(out, "  " .. p) end
    tinsert(out, " ")

    tinsert(out, C(GOLD, "Stats"))
    tinsert(out, "  " .. D.Stats)
    tinsert(out, " ")

    tinsert(out, C(GOLD, "Consumables"))
    for _, c in ipairs(D.Consumables) do tinsert(out, "  " .. c) end
    tinsert(out, " ")

    tinsert(out, C(GOLD, "General tips"))
    for _, t in ipairs(D.GeneralTips) do tinsert(out, "  - " .. t) end
    return concat(out, "\n")
end

function MC:ZonesFor(level)
    local fac, list = self:Faction(), {}
    for _, z in ipairs(D.Zones) do
        if (z[5] == "B" or z[5] == fac) and level >= z[3] - 1 and level <= z[4] - 2 then
            tinsert(list, z)
        end
    end
    return list
end

function MC:BuildZones()
    local level, fac = self:Level(), self:Faction()
    local out = {}
    tinsert(out, C(GOLD, "Good zones for level " .. level))
    local now = self:ZonesFor(level)
    if #now == 0 then tinsert(out, C(GREY, "  (none listed - try dungeons or the zones below)")) end
    for _, z in ipairs(now) do
        tinsert(out, C(GREEN, format("  %s  (%d-%d)", z[2], z[3], z[4])))
    end
    tinsert(out, " ")
    tinsert(out, C(GREY, "Questie / RestedXP handle the actual quests. Open the world map: MageCoach marks trainers and says whether a zone fits your level."))
    tinsert(out, " ")
    tinsert(out, C(GOLD, "All zones"))
    for _, z in ipairs(D.Zones) do
        if z[5] == "B" or z[5] == fac then
            local line = format("  %2d-%2d  %s", z[3], z[4], z[2])
            if level >= z[3] - 1 and level <= z[4] - 2 then line = C(GREEN, line)
            elseif level > z[4] then line = C(GREY, line) end
            tinsert(out, line)
        end
    end
    return concat(out, "\n")
end

------------------------------------------------------------------------
-- UI
------------------------------------------------------------------------
local frame

local function MakeButton(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 90, 22)
    b:SetText(text)
    return b
end

function MC:CreateUI()
    if frame then return frame end
    frame = CreateFrame("Frame", "MageCoachFrame", UIParent, "BackdropTemplate")
    frame:SetSize(440, 520)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        MageCoachDB.pos = { point, relPoint, x, y }
        MC.anchoredTo = nil
    end)
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.04, 0.05, 0.10, 0.94)
    frame:SetBackdropBorderColor(0.41, 0.80, 0.94, 0.9)
    frame:Hide()
    tinsert(UISpecialFrames, "MageCoachFrame")

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("|cff69ccf0MageCoach|r")
    frame.title = title

    local sub = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    frame.sub = sub

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    -- Tab buttons
    frame.tabButtons = {}
    prev = nil
    for i, name in ipairs(TABS) do
        local b = MakeButton(frame, name, 100)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 12, -38) end
        b:SetScript("OnClick", function() MC:ShowTab(i) end)
        frame.tabButtons[i] = b
        prev = b
    end

    -- Scrolling body
    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 14, -68)
    scroll:SetPoint("BOTTOMRIGHT", -14, 12)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(s, delta)
        local new = s:GetVerticalScroll() - delta * 40
        new = max(0, min(new, s:GetVerticalScrollRange()))
        s:SetVerticalScroll(new)
    end)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(410, 10)
    scroll:SetScrollChild(child)
    local body = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT")
    body:SetWidth(408)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    if body.SetSpacing then body:SetSpacing(2) end
    frame.scroll, frame.child, frame.body = scroll, child, body

    self:RestorePosition()
    return frame
end

function MC:RestorePosition()
    frame:ClearAllPoints()
    local p = MageCoachDB.pos
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER", UIParent, "CENTER", 250, 0) end
end

local builders = { "BuildRange", "BuildTrainer", "BuildTips", "BuildZones" }

function MC:Refresh()
    if not frame or not frame:IsShown() then return end
    local tab = self.tab or 1
    for i, b in ipairs(frame.tabButtons) do
        if i == tab then b:LockHighlight() else b:UnlockHighlight() end
    end
    frame.sub:SetText(format("Level %d", self:Level()))
    local ok, text = pcall(self[builders[tab]], self)
    if not ok then text = "|cffff6060Error building page:|r " .. tostring(text) end
    frame.body:SetText(text)
    frame.child:SetHeight(frame.body:GetStringHeight() + 20)
    frame.scroll:SetVerticalScroll(0)
end

function MC:ShowTab(i)
    self:CreateUI()
    self.tab = i
    MageCoachDB.tab = i
    frame:Show()
    self:Refresh()
end

function MC:Toggle()
    self:CreateUI()
    if frame:IsShown() then frame:Hide() else self:ShowTab(self.tab or 1) end
end

-- Open next to a Blizzard frame (talent window / trainer).
function MC:ShowBeside(other, tab)
    if not MageCoachDB.autoShow or not self:IsMage() then return end
    self:ShowTab(tab)
    if other and other.IsShown and other:IsShown() then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", other, "TOPRIGHT", 8, 0)
        self.anchoredTo = other
    end
end

function MC:HideIfBeside(other)
    if frame and self.anchoredTo == other then
        frame:Hide()
        self.anchoredTo = nil
        self:RestorePosition()
    end
end

------------------------------------------------------------------------
-- Minimap button
------------------------------------------------------------------------
function MC:CreateMinimapButton()
    if self.mmButton or not Minimap then return end
    local b = CreateFrame("Button", "MageCoachMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\Spell_Holy_MagicalSentry")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    local function Place()
        local a = math.rad(MageCoachDB.mmAngle or 200)
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
    end
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            MageCoachDB.pins = not MageCoachDB.pins
            Print("Map pins " .. (MageCoachDB.pins and "on" or "off"))
            if MC.RefreshMap then MC:RefreshMap() end
        else
            MC:Toggle()
        end
    end)
    b:SetScript("OnDragStart", function(s)
        s:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            MageCoachDB.mmAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
        GameTooltip:AddLine("MageCoach")
        GameTooltip:AddLine("Left-click: open / close", 1, 1, 1)
        GameTooltip:AddLine("Right-click: toggle map pins", 1, 1, 1)
        GameTooltip:AddLine("Drag: move", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place()
    if MageCoachDB.hideMinimap then b:Hide() end
    self.mmButton = b
end

------------------------------------------------------------------------
-- Level-up announcement
------------------------------------------------------------------------
function MC:AnnounceLevel(level)
    if not self:IsMage() then return end
    local new = {}
    for _, s in ipairs(D.Spells) do
        if s[1] == level and not s[4] then
            tinsert(new, SpellLabel(s))
        end
    end
    if #new > 0 then Print("New at the trainer: " .. concat(new, ", ")) end
    for _, z in ipairs(D.Zones) do
        if (z[5] == "B" or z[5] == self:Faction()) and z[3] - 1 == level then
            Print("New zone opens up: " .. C(GREEN, z[2]) .. format(" (%d-%d)", z[3], z[4]))
        end
    end
end

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------
local function Help()
    Print("commands:")
    Print("  /mc - open/close")
    Print("  /mc range | trainer | tips | zones  - open a page")
    Print("  /mc hud on|off  - distance arc beside your character (closest at the top)")
    Print("  /mc unlock | lock  - move the distance meter and cone overlay (drag them)")
    Print("  /mc range add <yards|auto> <spell>  - put a spell on the meter (e.g. /mc range add 30 Flamestrike)")
    Print("  /mc range del <spell>  |  /mc range reset  - remove a spell / back to defaults")
    Print("  /mc range zones <near> <close> <far|auto>  - zone limits (default 5 / 10 / your longest spell)")
    Print("  /mc range test <item ids>  - can an item measure distance? (target a mob out of combat)")
    Print("  /mc range watch  - print every range check that flips on your target")
    Print("  /mc range max <yards>  |  height <px>  |  icon <px>  |  icons on|off")
    Print("  /mc cone on|off  |  width <px>  |  height <px>  |  alpha <0.02-0.5>")
    Print("  /mc school frost|fire|arcane  - main school for Mage power / DPS estimate")
    Print("  /mc pins on|off  - trainer pins + zone hint on the world map")
    Print("  /mc pin <note>  - pin your current spot   /mc pins clear  - remove your pins")
    Print("  /mc power  - gear score breakdown   /mc power on|off  - show/hide it")
    Print("  /mc dps  - how the DPS estimate is worked out")
    Print("  /mc auto on|off  - open the trainer list beside the class trainer")
    Print("  /mc minimap  - show/hide minimap button")
    Print("  /mc debug  - check which game APIs this client has")
end

local function Debug()
    local _, _, _, iface = GetBuildInfo()
    Print("interface " .. tostring(iface) .. ", level " .. MC:Level() .. ", faction " .. MC:Faction())
    Print("WorldMapFrame canvas " .. ((WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child) and "|cff40ff40yes|r" or "|cffff6060no|r"))
    if C_Map and C_Map.GetBestMapForUnit then
        local id = C_Map.GetBestMapForUnit("player")
        local info = id and C_Map.GetMapInfo(id)
        Print("current uiMapID " .. tostring(id) .. " (" .. tostring(info and info.name) .. ")")
    end
end

SLASH_MAGECOACH1 = "/mc"
SLASH_MAGECOACH2 = "/magecoach"
SlashCmdList.MAGECOACH = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    rest = rest or ""
    if cmd == "" then
        MC:Toggle()
    elseif cmd == "range" and rest == "" then MC:ShowTab(1)
    elseif cmd == "range" or cmd == "hud" or cmd == "cone" or cmd == "lock" or cmd == "unlock" then
        if MC.RangeCommand then MC:RangeCommand(cmd, rest) end
    elseif cmd == "trainer" then MC:ShowTab(2)
    elseif cmd == "tips" then MC:ShowTab(3)
    elseif cmd == "zones" then MC:ShowTab(4)
    elseif cmd == "school" then
        MC:SetSchool(rest:lower():gsub("%s", ""))
    elseif cmd == "pins" then
        rest = rest:lower()
        if rest == "clear" then
            MageCoachDB.customPins = {}
            Print("Your pins were cleared.")
        elseif rest == "on" or rest == "off" then
            MageCoachDB.pins = (rest == "on")
            Print("Map pins " .. rest)
        else
            MageCoachDB.pins = not MageCoachDB.pins
            Print("Map pins " .. (MageCoachDB.pins and "on" or "off"))
        end
        if MC.RefreshMap then MC:RefreshMap() end
    elseif cmd == "pin" then
        if MC.AddCustomPin then MC:AddCustomPin(rest) end
    elseif cmd == "auto" then
        MageCoachDB.autoShow = (rest:lower() ~= "off")
        Print("Auto-open " .. (MageCoachDB.autoShow and "on" or "off"))
    elseif cmd == "minimap" then
        MageCoachDB.hideMinimap = not MageCoachDB.hideMinimap
        if MC.mmButton then MC.mmButton:SetShown(not MageCoachDB.hideMinimap) end
    elseif cmd == "level" then -- testing aid: /mc level 25 (blank resets)
        MC.levelOverride = tonumber(rest)
        Print("Previewing level " .. MC:Level())
        MC:Refresh()
        if MC.RefreshMap then MC:RefreshMap() end
    elseif cmd == "power" then
        rest = rest:lower()
        if rest == "on" or rest == "off" then
            MageCoachDB.power = (rest == "on")
            Print("Mage power " .. rest)
            if MC.UpdatePowerLabel then MC:UpdatePowerLabel() end
        elseif MC.PowerReport then
            MC:PowerReport()
        end
    elseif cmd == "dps" then
        if MC.DpsReport then MC:DpsReport() end
    elseif cmd == "debug" then
        Debug()
        if MC.RangeDebug then MC:RangeDebug() end
        if MC.MeterDebug then MC:MeterDebug() end
    else
        Help()
    end
end

------------------------------------------------------------------------
-- Clean up what older versions left behind
------------------------------------------------------------------------
local function Cleanup()
    -- the old next-spell helper made a "MageCoach" macro; it is gone now
    if MageCoachDB.macroCreated and not InCombatLockdown() and type(GetMacroIndexByName) == "function" then
        local idx = GetMacroIndexByName("MageCoach")
        if idx and idx > 0 and type(DeleteMacro) == "function" then
            if pcall(DeleteMacro, idx) then Print("Removed the old \"MageCoach\" rotation macro.") end
        end
    end
    for _, k in ipairs({ "macroCreated", "helper", "helperLocked", "helperPos", "aoeThreshold" }) do MageCoachDB[k] = nil end
    MageCoachCharDB.path = nil
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("TRAINER_SHOW")
ev:RegisterEvent("TRAINER_CLOSED")

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            MageCoachDB = MageCoachDB or {}
            MageCoachCharDB = MageCoachCharDB or {}
            if MageCoachDB.autoShow == nil then MageCoachDB.autoShow = true end
            if MageCoachDB.pins == nil then MageCoachDB.pins = true end
            MageCoachDB.customPins = MageCoachDB.customPins or {}
            MC.tab = MageCoachDB.tab or 1
            if MC.tab > #TABS then MC.tab = 1 end
        end
    elseif event == "PLAYER_LOGIN" then
        if not MageCoachCharDB.school and MC:IsMage() then MageCoachCharDB.school = MC:School() end
        Cleanup()
        MC:CreateMinimapButton()
        if MC.InitMap then MC:InitMap() end
        if MC.InitRange then MC:InitRange() end
        if MC.InitPower then MC:InitPower() end
        if MC:IsMage() then
            Print("loaded. /mc to open, /mc help for commands. Distance meter shows when you target an enemy (/mc unlock to move it).")
        end
    elseif event == "PLAYER_LEVEL_UP" then
        -- UnitLevel can lag behind this event, so preview the new level for the message.
        MC:AnnounceLevel(tonumber(arg1) or MC:Level())
        C_Timer.After(1, function()
            MC:Refresh()
            if MC.RefreshMap then MC:RefreshMap() end
        end)
    elseif event == "TRAINER_SHOW" then
        local _, class = UnitClass("player")
        -- Only pop up at mage trainers: IsTradeskillTrainer exists on Classic clients.
        local isTrade = type(IsTradeskillTrainer) == "function" and IsTradeskillTrainer()
        if class == "MAGE" and not isTrade and MageCoachDB.autoShow then
            -- The trainer window is load-on-demand; give it a moment to appear before anchoring.
            C_Timer.After(0.2, function()
                MC.openedForTrainer = true
                MC:ShowBeside(_G.ClassTrainerFrame, 2)
            end)
        end
    elseif event == "TRAINER_CLOSED" then
        if MC.openedForTrainer and frame then
            MC.openedForTrainer = nil
            frame:Hide()
            MC.anchoredTo = nil
            MC:RestorePosition()
        end
    end
end)
