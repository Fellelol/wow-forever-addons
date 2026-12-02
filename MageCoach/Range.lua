-- Range HUD: a vertical distance meter beside the screen centre with a glowing dot for your target,
-- spell icons at the yards they reach, and a faint Cone of Cold width overlay in front of you.
--
-- The game never tells addons the exact distance to a mob, so the meter brackets it with range checks:
-- every ranged spell you know (the game's own range, talents included) plus the interact distances.
-- The dot sits in the middle of that bracket and the readout shows it, e.g. "20-28 yd".
local _, MC = ...

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local format, tinsert, sort = string.format, table.insert, table.sort

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------
-- yards = nil means "use the game's range for this spell" (includes talents, e.g. Frostbolt 36).
local DEFAULT_SPELLS = {
    { name = "Frost Nova", yards = 10 },
    { name = "Cone of Cold", yards = 10 },
    { name = "Arcane Explosion", yards = 10 },
    { name = "Blast Wave", yards = 10 },
    { name = "Fire Blast" },
    { name = "Flamestrike", yards = 30 },
    { name = "Blizzard", yards = 30 },
    { name = "Frostbolt" },
    { name = "Fireball" },
}

-- Used when the game won't say a spell's range.
local FALLBACK = {
    ["Frostbolt"] = 30, ["Fireball"] = 35, ["Fire Blast"] = 20, ["Scorch"] = 30, ["Ice Lance"] = 30,
    ["Arcane Missiles"] = 30, ["Polymorph"] = 30, ["Counterspell"] = 30, ["Pyroblast"] = 35,
    ["Frostfire Bolt"] = 35, ["Arcane Blast"] = 30, ["Arcane Wrath"] = 30, ["Shoot"] = 30,
    ["Frost Nova"] = 10, ["Cone of Cold"] = 10, ["Arcane Explosion"] = 10, ["Blast Wave"] = 10,
    ["Flamestrike"] = 30, ["Blizzard"] = 30, ["Slow"] = 30, ["Detect Magic"] = 30,
}

-- Hostile spells used only to measure distance (any you know are used).
local PROBE_SPELLS = {
    "Fire Blast", "Scorch", "Frostbolt", "Fireball", "Ice Lance", "Arcane Missiles", "Polymorph",
    "Counterspell", "Pyroblast", "Frostfire Bolt", "Arcane Blast", "Arcane Wrath", "Shoot", "Slow",
    "Detect Magic",
}
-- CheckInteractDistance indexes: 3 = duel (~10 yd), 2 = trade (~11 yd), 4 = follow (~28 yd).
local INTERACT = { { 3, 10 }, { 2, 11 }, { 4, 28 } }

local ZONE_COLORS = {
    { 1.00, 0.30, 0.18 }, -- close: Nova / Cone / Explosion range, and the mob is on you
    { 0.25, 0.95, 0.55 }, -- in range of your spells
    { 0.35, 0.55, 1.00 }, -- out of range
}
local CONE_COLOR = { 0.55, 0.85, 1.00 }

local function CopyDefaults()
    local t = {}
    for i, s in ipairs(DEFAULT_SPELLS) do t[i] = { name = s.name, yards = s.yards } end
    return t
end

local function Cfg()
    local r = MageCoachDB.range
    if type(r) ~= "table" then r = {}; MageCoachDB.range = r end
    if r.on == nil then r.on = true end
    r.spells = r.spells or CopyDefaults()
    r.height = r.height or 230
    r.width = r.width or 10
    r.icon = r.icon or 22
    r.pos = r.pos or { "CENTER", "CENTER", 96, 12 }
    return r
end

local function ConeCfg()
    local c = MageCoachDB.cone
    if type(c) ~= "table" then c = {}; MageCoachDB.cone = c end
    if c.on == nil then c.on = true end
    c.spell = c.spell or "Cone of Cold"
    c.width = c.width or 175
    c.height = c.height or 72
    c.taper = c.taper or 0
    c.alpha = c.alpha or 0.10
    c.pos = c.pos or { "CENTER", "CENTER", 0, 88 }
    return c
end

------------------------------------------------------------------------
-- Spell helpers (defensive: Forever's client may hide some values in combat)
------------------------------------------------------------------------
local function IsSecret(v)
    return type(issecretvalue) == "function" and issecretvalue(v)
end

local function SpellInfo(name)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok and type(info) == "table" then return info end
    end
    if type(GetSpellInfo) == "function" then
        local ok, n, _, icon, _, minRange, maxRange = pcall(GetSpellInfo, name)
        if ok and n then return { name = n, iconID = icon, minRange = minRange, maxRange = maxRange } end
    end
end

local function SpellIcon(name)
    local info = SpellInfo(name)
    return (info and info.iconID) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- The game's max range for a spell you know, or nil.
local function GameRange(name)
    local info = SpellInfo(name)
    local r = info and info.maxRange
    if type(r) == "number" and not IsSecret(r) and r > 0 then return r end
end

-- true / false, nil when it doesn't apply (self or ground spells), or a hidden (secret) value.
local function SpellInRange(name, unit)
    if C_Spell and C_Spell.IsSpellInRange then
        local ok, v = pcall(C_Spell.IsSpellInRange, name, unit)
        if ok then return v end
        return nil
    end
    if type(IsSpellInRange) == "function" then
        local ok, v = pcall(IsSpellInRange, name, unit)
        if ok then
            if IsSecret(v) then return v end
            if v == 1 or v == true then return true elseif v == 0 or v == false then return false end
            return v
        end
    end
end

local function OnCooldown(name)
    local start, duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, name)
        if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
    elseif type(GetSpellCooldown) == "function" then
        local ok, s, d = pcall(GetSpellCooldown, name)
        if ok then start, duration = s, d end
    end
    if IsSecret(start) or IsSecret(duration) then return false end
    return (duration and duration > 1.6 and start and start > 0) and true or false
end

local function SpellYards(entry)
    return entry.yards or GameRange(entry.name) or FALLBACK[entry.name] or 30
end

------------------------------------------------------------------------
-- Distance estimate
------------------------------------------------------------------------
local probes = {} -- { name = spell, yards = n } for the spells you know

local function BuildProbes()
    wipe(probes)
    local seen = {}
    local function add(name)
        if seen[name] or not MC:Known(name) then return end
        local yards = GameRange(name)
        if yards then seen[name] = true; tinsert(probes, { name = name, yards = yards }) end
    end
    for _, n in ipairs(PROBE_SPELLS) do add(n) end
    for _, e in ipairs(Cfg().spells) do add(e.name) end
    sort(probes, function(a, b) return a.yards < b.yards end)
end

local lastHidden = 0
-- Returns lo, hi: the target is further than lo and no further than hi (hi nil = beyond every check).
-- Returns nil when nothing could be measured.
function MC:TargetDistance(unit)
    unit = unit or "target"
    local lo, hi, any = 0, nil, false
    local function result(yards, inRange)
        if inRange == true then
            any = true
            if not hi or yards < hi then hi = yards end
        elseif inRange == false then
            any = true
            if yards > lo then lo = yards end
        end
    end
    for _, p in ipairs(probes) do
        local r = SpellInRange(p.name, unit)
        if IsSecret(r) then lastHidden = GetTime() else result(p.yards, r) end
    end
    if type(CheckInteractDistance) == "function" then
        for _, ix in ipairs(INTERACT) do
            local ok, r = pcall(CheckInteractDistance, unit, ix[1])
            if ok and not IsSecret(r) then result(ix[2], r and true or false) end
        end
    end
    if not any then return nil end
    if hi and hi < lo then hi = lo end -- checks measure slightly differently; trust the larger
    return lo, hi
end

------------------------------------------------------------------------
-- Small drawing helpers
------------------------------------------------------------------------
local function Gradient(tex, r, g, b, aBottom, aTop)
    if tex.SetGradient and CreateColor then
        if pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r, g, b, aBottom), CreateColor(r, g, b, aTop)) then return end
    end
    if tex.SetGradientAlpha then
        if pcall(tex.SetGradientAlpha, tex, "VERTICAL", r, g, b, aBottom, r, g, b, aTop) then return end
    end
    tex:SetVertexColor(r, g, b, (aBottom + aTop) / 2)
end

local function Round(tex)
    if tex.SetMask then pcall(tex.SetMask, tex, ROUND_MASK) end
end

local function Lerp(a, b, t) return a + (b - a) * t end

------------------------------------------------------------------------
-- Distance meter
------------------------------------------------------------------------
local hud
local icons = {}
local layout = { maxY = 40, close = 10, far = 30 }
local dotY, dotColor = nil, { 1, 1, 1 }

local function YardsToY(yards)
    return min(max(yards, 0), layout.maxY) / layout.maxY * Cfg().height
end

local function ZoneOf(yards)
    if yards <= layout.close then return 1 elseif yards <= layout.far then return 2 end
    return 3
end

local function SavePos(f, key)
    local p, _, rp, x, y = f:GetPoint()
    key.pos = { p, rp, x, y }
end

local function MakeMovable(f, getCfg)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(s) if MageCoachDB.hudUnlocked then s:StartMoving() end end)
    f:SetScript("OnDragStop", function(s) s:StopMovingOrSizing(); SavePos(s, getCfg()) end)
end

local function CreateIcon(i)
    local f = CreateFrame("Frame", nil, hud)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.border = f:CreateTexture(nil, "BACKGROUND")
    f.border:SetPoint("TOPLEFT", -1, 1)
    f.border:SetPoint("BOTTOMRIGHT", 1, -1)
    f.border:SetTexture(WHITE)
    f.border:SetVertexColor(0, 0, 0, 0.85)
    f.glow = f:CreateTexture(nil, "OVERLAY")
    f.glow:SetPoint("TOPLEFT", -6, 6)
    f.glow:SetPoint("BOTTOMRIGHT", 6, -6)
    f.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    f.glow:SetBlendMode("ADD")
    f.glow:SetAlpha(0)
    icons[i] = f
    return f
end

local function CreateHUD()
    if hud then return hud end
    local cfg = Cfg()
    hud = CreateFrame("Frame", "MageCoachRangeHUD", UIParent)
    hud:SetFrameStrata("MEDIUM")
    MakeMovable(hud, Cfg)

    -- soft dark backing that fades out at both ends
    hud.shadow = hud:CreateTexture(nil, "BACKGROUND", nil, -8)
    hud.shadow:SetPoint("TOPLEFT", -8, 14)
    hud.shadow:SetPoint("BOTTOMRIGHT", 8, -14)
    hud.shadow:SetTexture(WHITE)
    hud.shadow:SetVertexColor(0, 0, 0, 0.35)

    hud.frame = hud:CreateTexture(nil, "BACKGROUND", nil, -7)
    hud.frame:SetPoint("TOPLEFT", -1, 1)
    hud.frame:SetPoint("BOTTOMRIGHT", 1, -1)
    hud.frame:SetTexture(WHITE)
    hud.frame:SetVertexColor(0, 0, 0, 0.9)

    hud.zones, hud.lines = {}, {}
    for i = 1, 3 do
        local z = hud:CreateTexture(nil, "BORDER")
        z:SetTexture(WHITE)
        hud.zones[i] = z
        local l = hud:CreateTexture(nil, "ARTWORK")
        l:SetTexture(WHITE)
        l:SetHeight(1)
        hud.lines[i] = l
    end

    -- the measured bracket (where the mob could be)
    hud.bracket = hud:CreateTexture(nil, "ARTWORK")
    hud.bracket:SetTexture(WHITE)
    hud.bracket:SetBlendMode("ADD")

    -- zone limit labels
    hud.labels = {}
    for i = 1, 3 do
        local fs = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("RIGHT", hud, "LEFT", -6, 0)
        hud.labels[i] = fs
    end

    -- the dot: a soft halo, a pulsing ring and a bright core
    local dot = CreateFrame("Frame", nil, hud)
    dot:SetSize(1, 1)
    dot:SetFrameLevel(hud:GetFrameLevel() + 5)
    dot.halo = dot:CreateTexture(nil, "BACKGROUND")
    dot.halo:SetSize(42, 42)
    dot.halo:SetPoint("CENTER")
    dot.halo:SetTexture(WHITE)
    Round(dot.halo)
    dot.halo:SetBlendMode("ADD")
    -- the ring lives on its own frame so it can pulse without the core blinking
    dot.ringFrame = CreateFrame("Frame", nil, dot)
    dot.ringFrame:SetSize(1, 1)
    dot.ringFrame:SetPoint("CENTER")
    dot.ring = dot.ringFrame:CreateTexture(nil, "BORDER")
    dot.ring:SetSize(22, 22)
    dot.ring:SetPoint("CENTER")
    dot.ring:SetTexture(WHITE)
    Round(dot.ring)
    dot.ring:SetBlendMode("ADD")
    dot.edge = dot:CreateTexture(nil, "ARTWORK")
    dot.edge:SetSize(15, 15)
    dot.edge:SetPoint("CENTER")
    dot.edge:SetTexture(WHITE)
    Round(dot.edge)
    dot.edge:SetVertexColor(0, 0, 0, 0.9)
    dot.core = dot:CreateTexture(nil, "OVERLAY")
    dot.core:SetSize(12, 12)
    dot.core:SetPoint("CENTER")
    dot.core:SetTexture(WHITE)
    Round(dot.core)
    dot.shine = dot:CreateTexture(nil, "OVERLAY", nil, 1)
    dot.shine:SetSize(5, 5)
    dot.shine:SetPoint("CENTER", -2, 2)
    dot.shine:SetTexture(WHITE)
    Round(dot.shine)
    dot.shine:SetVertexColor(1, 1, 1, 0.85)
    if dot.ringFrame.CreateAnimationGroup then
        local ag = dot.ringFrame:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(0.95); a:SetToAlpha(0.15) end
        a:SetDuration(0.7)
        a:SetSmoothing("IN_OUT")
        dot.pulse = ag
    end
    dot.text = dot:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    dot.text:SetPoint("RIGHT", dot, "LEFT", -30, 0)
    dot.text:SetShadowOffset(1, -1)
    hud.dot = dot

    hud.title = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hud.title:SetPoint("BOTTOM", hud, "TOP", 0, 18)
    hud.title:SetText("|cff69ccf0RANGE|r")

    hud.hint = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.hint:SetPoint("TOP", hud, "BOTTOM", 0, -18)
    hud.hint:SetText("|cff69ccf0drag me|r, then /mc lock")

    hud:Hide()
    return hud
end

function MC:LayoutHUD()
    if not hud then return end
    local cfg = Cfg()
    hud:ClearAllPoints()
    hud:SetPoint(cfg.pos[1], UIParent, cfg.pos[2], cfg.pos[3], cfg.pos[4])
    hud:SetSize(cfg.width, cfg.height)
    hud:EnableMouse(MageCoachDB.hudUnlocked and true or false)

    layout.close = cfg.close or 10
    -- which spells, and how far they reach
    local entries, longest = {}, 0
    for _, e in ipairs(cfg.spells) do
        if MC:Known(e.name) or MageCoachDB.hudUnlocked then
            local yards = SpellYards(e)
            tinsert(entries, { name = e.name, yards = yards })
            -- "far" = longest reach of a spell that needs a target
            if yards > layout.close and not e.yards then longest = max(longest, yards) end
        end
    end
    for _, p in ipairs(probes) do longest = max(longest, p.yards) end

    layout.far = cfg.far or (longest > layout.close and longest or 30)
    layout.maxY = cfg.max or (math.ceil((layout.far + 4) / 5) * 5)
    if layout.far >= layout.maxY then layout.maxY = layout.far + 4 end

    -- zones, bottom to top
    local bounds = { 0, layout.close, layout.far, layout.maxY }
    for i = 1, 3 do
        local z, c = hud.zones[i], ZONE_COLORS[i]
        local y0, y1 = YardsToY(bounds[i]), YardsToY(bounds[i + 1])
        z:ClearAllPoints()
        z:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", 0, y0)
        z:SetPoint("TOPRIGHT", hud, "BOTTOMRIGHT", 0, max(y1, y0 + 1))
        z.color = c
        local l = hud.lines[i]
        l:ClearAllPoints()
        l:SetPoint("LEFT", hud, "BOTTOMLEFT", -4, y1)
        l:SetPoint("RIGHT", hud, "BOTTOMRIGHT", 4, y1)
        l:SetVertexColor(0, 0, 0, i < 3 and 0.9 or 0)
        local fs = hud.labels[i]
        fs:ClearAllPoints()
        fs:SetPoint("RIGHT", hud, "BOTTOMLEFT", -7, y1)
        fs:SetText(i < 3 and format("|cff%02x%02x%02x%d|r", c[1] * 255, c[2] * 255, c[3] * 255, bounds[i + 1]) or "")
    end

    -- spell icons on the right, grouped by reach, nudged apart so they don't overlap
    sort(entries, function(a, b) return a.yards < b.yards end)
    local groups = {}
    for _, e in ipairs(entries) do
        local key = floor(e.yards + 0.5)
        local g = groups[#groups]
        if not g or g.yards ~= key then g = { yards = key, list = {} }; tinsert(groups, g) end
        tinsert(g.list, e)
    end
    for _, f in ipairs(icons) do f:Hide() end
    local size, n, lastY = cfg.icon, 0, -1000
    for _, g in ipairs(groups) do
        local exact = YardsToY(g.yards)
        local y = max(exact, lastY + size + 3)
        lastY = y
        for j, e in ipairs(g.list) do
            n = n + 1
            local f = icons[n] or CreateIcon(n)
            f:SetSize(size, size)
            f:ClearAllPoints()
            f:SetPoint("LEFT", hud, "BOTTOMRIGHT", 22 + (j - 1) * (size + 3), y)
            f.tex:SetTexture(SpellIcon(e.name))
            f.name, f.yards = e.name, e.yards
            f:Show()
        end
    end
    -- yard numbers beside the icon rows
    hud.ticks = hud.ticks or {}
    for _, t in ipairs(hud.ticks) do t.line:Hide(); t.fs:Hide() end
    lastY = -1000
    for i, g in ipairs(groups) do
        local t = hud.ticks[i]
        if not t then
            t = { line = hud:CreateTexture(nil, "ARTWORK"), fs = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") }
            t.line:SetTexture(WHITE)
            hud.ticks[i] = t
        end
        local exact = YardsToY(g.yards)
        local y = max(exact, lastY + size + 3)
        lastY = y
        t.line:ClearAllPoints()
        t.line:SetSize(6, 1)
        t.line:SetPoint("LEFT", hud, "BOTTOMRIGHT", 1, exact)
        t.line:SetVertexColor(1, 1, 1, 0.5)
        t.fs:ClearAllPoints()
        t.fs:SetPoint("RIGHT", hud, "BOTTOMRIGHT", 20, y)
        t.fs:SetText("|cffa0a0a0" .. g.yards .. "|r")
        t.line:Show()
        t.fs:Show()
    end
    self.rangeEntries = entries
end

local function HasEnemyTarget()
    return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

local function SetIconState(f, state, isHidden, hidden)
    -- state: 1 = in range, 0.5 = maybe, 0 = out of range
    -- hidden: a range result the client won't let addons read; the game can still apply it as alpha
    if isHidden and f.SetAlphaFromBoolean then
        if pcall(f.SetAlphaFromBoolean, f, hidden, 1, 0.3) then
            f.tex:SetDesaturated(false)
            f.glow:SetAlpha(0)
            return
        end
    end
    f:SetAlpha(state >= 1 and 1 or (state > 0 and 0.75 or 0.3))
    f.tex:SetDesaturated(state <= 0)
    f.glow:SetAlpha(state >= 1 and 0.55 or 0)
    if state >= 1 then f.glow:SetVertexColor(0.4, 1, 0.6) end
end

local function UpdateHUD(dt)
    local cfg = Cfg()
    local unlocked = MageCoachDB.hudUnlocked
    local hasTarget = HasEnemyTarget()
    if not cfg.on or not MC:IsMage() or not (hasTarget or unlocked) then
        hud:Hide()
        dotY = nil
        return nil
    end
    if not hud:IsShown() then hud:Show() end
    hud.hint:SetShown(unlocked and true or false)

    local lo, hi
    if hasTarget then lo, hi = MC:TargetDistance("target") end

    -- dot target position + readout
    local dot, wantY, text = hud.dot, nil, nil
    if lo then
        local mid = hi and (lo + hi) / 2 or min(lo + 3, layout.maxY)
        wantY = YardsToY(mid)
        if hi and hi > lo then text = format("%d-%d yd", lo, hi)
        elseif hi then text = format("%d yd", hi)
        else text = format(">%d yd", lo) end
    elseif unlocked and not hasTarget then
        wantY, text = YardsToY(layout.far * 0.7), "preview"
    end

    if wantY then
        dotY = dotY and Lerp(dotY, wantY, min(1, (dt or 0.03) * 12)) or wantY
        local yards = dotY / cfg.height * layout.maxY
        local zone = ZoneOf(yards)
        local c = ZONE_COLORS[zone]
        for i = 1, 3 do dotColor[i] = Lerp(dotColor[i], c[i], 0.25) end
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", hud, "BOTTOM", 0, dotY)
        dot.core:SetVertexColor(dotColor[1], dotColor[2], dotColor[3], 1)
        dot.ring:SetVertexColor(dotColor[1], dotColor[2], dotColor[3], 1)
        dot.halo:SetVertexColor(dotColor[1], dotColor[2], dotColor[3], 0.22)
        dot.text:SetText(text)
        dot.text:SetTextColor(Lerp(dotColor[1], 1, 0.4), Lerp(dotColor[2], 1, 0.4), Lerp(dotColor[3], 1, 0.4))
        dot:Show()
        if dot.pulse and not dot.pulse:IsPlaying() then dot.pulse:Play() end

        -- light the zone the mob is in, dim the rest
        for i = 1, 3 do
            local z, zc = hud.zones[i], ZONE_COLORS[i]
            if i == zone then Gradient(z, zc[1], zc[2], zc[3], 0.55, 0.95) else Gradient(z, zc[1], zc[2], zc[3], 0.12, 0.3) end
        end
        if lo and hi and hi > lo then
            hud.bracket:ClearAllPoints()
            hud.bracket:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", -3, YardsToY(lo))
            hud.bracket:SetPoint("TOPRIGHT", hud, "BOTTOMRIGHT", 3, YardsToY(hi))
            hud.bracket:SetVertexColor(1, 1, 1, 0.16)
            hud.bracket:Show()
        else
            hud.bracket:Hide()
        end
    else
        dot:Hide()
        hud.bracket:Hide()
        for i = 1, 3 do local zc = ZONE_COLORS[i]; Gradient(hud.zones[i], zc[1], zc[2], zc[3], 0.15, 0.35) end
        if hasTarget then
            dot.text:SetText("")
        end
    end

    -- spell icons
    for _, f in ipairs(icons) do
        if f:IsShown() then
            local direct = hasTarget and SpellInRange(f.name, "target")
            if IsSecret(direct) then
                SetIconState(f, 0, true, direct) -- passed on unread
            elseif direct == true or direct == false then
                SetIconState(f, direct and 1 or 0)
            elseif lo then
                local yards = f.yards
                local state = (hi and hi <= yards + 0.5) and 1 or ((lo < yards) and 0.5 or 0)
                SetIconState(f, state)
            else
                SetIconState(f, unlocked and 1 or 0)
            end
        end
    end
    return lo, hi
end

------------------------------------------------------------------------
-- Cone overlay: a faint shape above your character showing how wide Cone of Cold reaches.
------------------------------------------------------------------------
local cone

local function CreateCone()
    if cone then return cone end
    cone = CreateFrame("Frame", "MageCoachCone", UIParent)
    cone:SetFrameStrata("BACKGROUND")
    MakeMovable(cone, ConeCfg)
    cone.fill = cone:CreateTexture(nil, "BACKGROUND")
    cone.fill:SetAllPoints()
    cone.fill:SetTexture(WHITE)
    cone.inner = cone:CreateTexture(nil, "BORDER") -- brighter far edge, fading toward you
    cone.inner:SetTexture(WHITE)
    cone.inner:SetAllPoints()
    cone.edges = {}
    if cone.CreateLine then
        for i = 1, 4 do
            local l = cone:CreateLine(nil, "ARTWORK")
            l:SetTexture(WHITE)
            l:SetThickness(i == 1 and 2 or 1.2)
            cone.edges[i] = l
        end
    end
    cone.label = cone:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cone.label:SetPoint("BOTTOM", cone, "TOP", 0, 3)
    cone:Hide()
    return cone
end

function MC:LayoutCone()
    if not cone then return end
    local c = ConeCfg()
    cone:ClearAllPoints()
    cone:SetPoint(c.pos[1], UIParent, c.pos[2], c.pos[3], c.pos[4])
    cone:SetSize(c.width, c.height)
    cone:EnableMouse(MageCoachDB.hudUnlocked and true or false)
    local inset = c.width * c.taper / 2 -- the near (bottom) edge is narrower: it starts at you
    for _, t in ipairs({ cone.fill, cone.inner }) do
        if t.SetVertexOffset then
            -- vertex 2 = lower left, 4 = lower right
            pcall(t.SetVertexOffset, t, 2, inset, 0)
            pcall(t.SetVertexOffset, t, 4, -inset, 0)
        end
    end
    local e = cone.edges
    if #e == 4 then
        e[1]:SetStartPoint("TOPLEFT", cone, 0, 0); e[1]:SetEndPoint("TOPRIGHT", cone, 0, 0)          -- far edge
        e[2]:SetStartPoint("TOPLEFT", cone, 0, 0); e[2]:SetEndPoint("BOTTOMLEFT", cone, inset, 0)
        e[3]:SetStartPoint("TOPRIGHT", cone, 0, 0); e[3]:SetEndPoint("BOTTOMRIGHT", cone, -inset, 0)
        e[4]:SetStartPoint("BOTTOMLEFT", cone, inset, 0); e[4]:SetEndPoint("BOTTOMRIGHT", cone, -inset, 0)
    end
end

local function UpdateCone(lo, hi)
    local c = ConeCfg()
    local unlocked = MageCoachDB.hudUnlocked
    local known = MC:Known(c.spell)
    local hasTarget = HasEnemyTarget()
    if not c.on or not MC:IsMage() or not ((known and (hasTarget or UnitAffectingCombat("player"))) or unlocked) then
        cone:Hide()
        return
    end
    cone:Show()
    local yards = 10
    for _, e in ipairs(Cfg().spells) do if e.name == c.spell then yards = SpellYards(e) end end

    local a = c.alpha
    local r, g, b = CONE_COLOR[1], CONE_COLOR[2], CONE_COLOR[3]
    local mult, label = 1, ""
    if OnCooldown(c.spell) then
        r, g, b, mult = 0.6, 0.6, 0.6, 0.6
    elseif lo and hi and hi <= yards + 0.5 then
        mult, label = 2.4, "|cff8cd9ffin cone range|r" -- the mob is within reach: light it up
    elseif lo and lo < yards then
        mult = 1.6
    end
    if unlocked then label = "|cff69ccf0" .. c.spell .. " width - drag me|r" end
    cone.fill:SetVertexColor(r, g, b, min(0.6, a * mult * 0.6))
    Gradient(cone.inner, r, g, b, 0, min(0.7, a * mult))
    for i, l in ipairs(cone.edges) do
        l:SetVertexColor(r, g, b, min(0.9, (i == 1 and 0.5 or 0.25) * mult))
    end
    cone.label:SetText(label)
end

------------------------------------------------------------------------
-- Range tab in the MageCoach window
------------------------------------------------------------------------
function MC:BuildRange()
    local cfg, c = Cfg(), ConeCfg()
    local out = {}
    local function add(s) tinsert(out, s) end
    add("|cffffd100Distance meter|r  " .. (cfg.on and "|cff40ff40on|r" or "|cffff6060off|r") ..
        "   |cff808080(/mc hud on|off, /mc unlock to move)|r")
    add("The dot shows how far your target is. The game only lets addons test ranges, so it's a")
    add("bracket built from your spells' real ranges (talents included) - e.g. 20-28 yd.")
    add(" ")
    local z = ZONE_COLORS
    add(format("|cff%02x%02x%02xclose|r 0-%d   |cff%02x%02x%02xin range|r %d-%d   |cff%02x%02x%02xout of range|r %d+",
        z[1][1] * 255, z[1][2] * 255, z[1][3] * 255, layout.close,
        z[2][1] * 255, z[2][2] * 255, z[2][3] * 255, layout.close, layout.far,
        z[3][1] * 255, z[3][2] * 255, z[3][3] * 255, layout.far))
    add(" ")
    add("|cffffd100Spells on the meter|r")
    for _, e in ipairs(cfg.spells) do
        local yards = SpellYards(e)
        local how = e.yards and "set" or "game range"
        local line = format("  %s  |cffffffff%g yd|r  |cff808080(%s)|r", e.name, yards, how)
        if not MC:Known(e.name) then line = "|cff808080" .. format("  %s  %g yd  (not learned - hidden)", e.name, yards) .. "|r" end
        add(line)
    end
    add(" ")
    add("|cff808080/mc range add 30 Flamestrike|r  - add or change a spell's reach")
    add("|cff808080/mc range add auto Frostbolt|r  - use the game's range (talents included)")
    add("|cff808080/mc range del Blast Wave|r   |cff808080/mc range reset|r")
    add("|cff808080/mc range zones 10 36|r  (or zones 10 auto)   |cff808080/mc range max 40|r")
    add("|cff808080/mc range height 230|r   |cff808080/mc range icon 22|r")
    add(" ")
    add("|cffffd100Cone overlay|r  " .. (c.on and "|cff40ff40on|r" or "|cffff6060off|r") ..
        format("   |cff808080%s, %dx%d px, taper %.2f, alpha %.2f|r", c.spell, c.width, c.height, c.taper, c.alpha))
    add("A faint shape above your character showing how wide " .. c.spell .. " hits. It lights up")
    add("when the target is inside its reach and goes grey while it's on cooldown.")
    add("|cff808080/mc cone width 175|r  |cff808080height 72|r  |cff808080taper 0.4|r (narrower near you)  |cff808080alpha 0.1|r  |cff808080on|off|r")
    add("|cff808080/mc unlock|r  - drag the meter and the cone to fit your camera, then |cff808080/mc lock|r")
    if self.rangeHidden then
        add(" ")
        add("|cffff6060This client hides spell range results in combat right now; icons still light, the dot may not.|r")
    end
    return table.concat(out, "\n")
end

------------------------------------------------------------------------
-- Commands
------------------------------------------------------------------------
local function Relayout()
    BuildProbes()
    MC:LayoutHUD()
    MC:LayoutCone()
    MC:Refresh()
end

local function FindSpell(list, name)
    for i, e in ipairs(list) do if e.name:lower() == name:lower() then return i, e end end
end

function MC:RangeCommand(cmd, rest)
    local cfg, c = Cfg(), ConeCfg()
    local P = MC.Print
    if cmd == "unlock" or cmd == "lock" then
        MageCoachDB.hudUnlocked = (cmd == "unlock")
        P(MageCoachDB.hudUnlocked and "Unlocked: drag the distance meter and the cone overlay, then /mc lock."
            or "Locked. The meter shows when you target an enemy.")
        Relayout()
        return
    end
    if cmd == "hud" then
        local v = rest:lower()
        if v == "on" or v == "off" then cfg.on = (v == "on") else cfg.on = not cfg.on end
        P("Distance meter " .. (cfg.on and "on" or "off"))
        Relayout()
        return
    end
    if cmd == "cone" then
        local key, val = rest:lower():match("^(%S*)%s*(.-)$")
        local n = tonumber(val)
        if key == "on" or key == "off" then c.on = (key == "on")
        elseif key == "" then c.on = not c.on
        elseif key == "width" and n then c.width = max(20, n)
        elseif key == "height" and n then c.height = max(10, n)
        elseif key == "taper" and n then c.taper = min(0.9, max(0, n))
        elseif key == "alpha" and n then c.alpha = min(0.5, max(0.02, n))
        elseif key == "reset" then MageCoachDB.cone = nil; c = ConeCfg()
        else P("Usage: /mc cone on|off | width <px> | height <px> | taper <0-0.9> | alpha <0.02-0.5> | reset") return end
        P(format("Cone overlay %s, %dx%d, taper %.2f, alpha %.2f", c.on and "on" or "off", c.width, c.height, c.taper, c.alpha))
        Relayout()
        return
    end
    -- /mc range ...
    local sub, args = rest:match("^(%S*)%s*(.-)$")
    sub = (sub or ""):lower()
    if sub == "on" or sub == "off" then
        cfg.on = (sub == "on")
        P("Distance meter " .. sub)
    elseif sub == "add" or sub == "set" then
        local yards, name = args:match("^(%S+)%s+(.+)$")
        local n = tonumber(yards)
        if not name or not (n or (yards and yards:lower() == "auto")) then
            P("Usage: /mc range add <yards|auto> <spell name>   e.g. /mc range add 30 Flamestrike")
            return
        end
        local i, e = FindSpell(cfg.spells, name)
        if not e then
            local info = SpellInfo(name)
            e = { name = (info and info.name) or name }
            tinsert(cfg.spells, e)
        end
        e.yards = n
        P(format("%s on the meter at %s", e.name, n and (n .. " yd") or ("its game range (" .. SpellYards(e) .. " yd)")))
        if not MC:Known(e.name) then P("|cffffff00You don't know " .. e.name .. " (yet) - it shows once you learn it.|r") end
    elseif sub == "del" or sub == "remove" then
        local i, e = FindSpell(cfg.spells, args)
        if i then table.remove(cfg.spells, i); P(e.name .. " removed from the meter.")
        else P("Not on the meter: " .. args) end
    elseif sub == "reset" then
        cfg.spells = CopyDefaults()
        cfg.close, cfg.far, cfg.max = nil, nil, nil
        P("Range spells back to defaults.")
    elseif sub == "list" then
        for _, e in ipairs(cfg.spells) do P(format("  %s: %g yd%s", e.name, SpellYards(e), e.yards and "" or " (game range)")) end
        return
    elseif sub == "zones" then
        local a, b = args:match("^(%S+)%s*(%S*)$")
        cfg.close = tonumber(a) or cfg.close
        if b and b:lower() == "auto" then cfg.far = nil elseif tonumber(b) then cfg.far = tonumber(b) end
        P(format("Zones: close up to %d, in range up to %s", cfg.close or 10, cfg.far and tostring(cfg.far) or "your longest spell"))
    elseif sub == "max" then
        cfg.max = (args:lower() == "auto") and nil or tonumber(args)
        P("Meter top: " .. (cfg.max and (cfg.max .. " yd") or "auto"))
    elseif sub == "height" and tonumber(args) then
        cfg.height = max(80, tonumber(args))
    elseif sub == "icon" and tonumber(args) then
        cfg.icon = min(48, max(12, tonumber(args)))
    else
        P("Usage: /mc range add|del|reset|list|zones|max|height|icon|on|off  (see the Range page: /mc range)")
        return
    end
    Relayout()
end

function MC:RangeDebug()
    local P = MC.Print
    P("range: C_Spell.IsSpellInRange " .. ((C_Spell and C_Spell.IsSpellInRange) and "|cff40ff40yes|r" or "|cffff6060no|r")
        .. "  CheckInteractDistance " .. (type(CheckInteractDistance) == "function" and "|cff40ff40yes|r" or "|cffff6060no|r")
        .. "  SetVertexOffset " .. ((cone and cone.fill.SetVertexOffset) and "|cff40ff40yes|r" or "|cff808080no|r"))
    local names = {}
    for _, p in ipairs(probes) do tinsert(names, p.name .. " " .. p.yards) end
    P("  range checks: " .. (#names > 0 and table.concat(names, ", ") or "none (no ranged spells known?)"))
    if UnitExists("target") then
        local lo, hi = MC:TargetDistance("target")
        P("  target: " .. (lo and (hi and format("%d-%d yd", lo, hi) or format(">%d yd", lo)) or "can't measure"))
    end
    if GetTime() - lastHidden < 30 then P("  |cffffff00some range results were hidden by the client in the last 30 s|r") end
end

------------------------------------------------------------------------
-- Init
------------------------------------------------------------------------
function MC:InitRange()
    Cfg(); ConeCfg()
    if not self:IsMage() then return end
    BuildProbes()
    CreateHUD()
    CreateCone()
    self:LayoutHUD()
    self:LayoutCone()

    local elapsed = 0
    local ticker = CreateFrame("Frame")
    ticker:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.03 then return end
        local ok, lo, hi = pcall(UpdateHUD, elapsed)
        if not ok then MC.rangeError = lo; lo, hi = nil, nil end
        MC.rangeHidden = (GetTime() - lastHidden) < 5
        pcall(UpdateCone, lo, hi)
        elapsed = 0
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("SPELLS_CHANGED")
    ev:RegisterEvent("PLAYER_LEVEL_UP")
    ev:RegisterEvent("CHARACTER_POINTS_CHANGED")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    local pending
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_TARGET_CHANGED" then dotY = nil return end
        -- spell ranges change with talents and new ranks; these events come in bursts
        if pending then return end
        pending = true
        C_Timer.After(1, function()
            pending = nil
            BuildProbes()
            MC:LayoutHUD()
        end)
    end)
end
