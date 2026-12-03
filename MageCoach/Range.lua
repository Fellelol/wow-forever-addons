-- Range HUD: a segmented arc beside your character (closest at the top) with a sharp dot for your
-- target, a few spell icons at the yards they reach, and a soft curved Cone of Cold band in front of you.
--
-- The game never tells addons the exact distance to a mob, so the meter brackets it with range checks:
-- every ranged spell you know (the game's own range, talents included), the interact distances and,
-- out of combat, items with a use range (5/10/20/25/30/35 yd on Forever). The readout shows the bracket,
-- e.g. "20-25 yd"; the dot moves to the edge the target just crossed and drifts to the middle.
local _, MC = ...

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local format, tinsert, sort = string.format, table.insert, table.sort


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
-- CheckInteractDistance on WoW Forever (measured with /mc range watch): trade, duel and pet duel all
-- flip at the same spot, about 8 yd; inspect and follow flip together at about 28 yd.
local INTERACT = { { 2, 8 }, { 4, 28 } }
-- Items with a use range on enemies (the same trick range-check libraries use; you don't need to own
-- them). Items this client doesn't know simply give no answer. Only asked out of combat: Retail-based
-- clients block item range checks on enemies in combat.
local PROBE_ITEMS = {
    { 8149, 5 },   -- Voodoo Charm
    { 10699, 10 }, -- Yeh'kinya's Bramble
    { 13180, 10 }, -- Stratholme Holy Water
    { 10645, 20 }, -- Gnomish Death Ray
    { 13289, 25 }, -- Egan's Blaster
    { 835, 30 },   -- Large Rope Net
    { 7734, 30 },  -- Six Demon Bag
    { 18904, 35 }, -- Zorbin's Ultra-Shrinker
}

local ZONE_COLORS = {
    { 0.62, 0.60, 0.58 }, -- too close (under 5 yd): the mob is on you
    { 1.00, 0.45, 0.26 }, -- the close spot (5-10 yd): Nova / Cone / Explosion range
    { 0.36, 0.86, 0.70 }, -- in range of your spells
    { 0.42, 0.48, 0.60 }, -- out of range
}
local CONE_COLOR = { 0.45, 0.85, 0.75 }
local NOVA_COLOR = { 0.62, 0.86, 1.00 }   -- Frost Nova cooldown line
local FROZEN_COLOR = { 0.75, 0.95, 1.00 } -- target frozen (Nova / Frostbite)
local CHILL_COLOR = { 0.40, 0.62, 1.00 }  -- target chilled (Frostbolt / Cone of Cold)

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
    if r.icon == nil or r.icon == 22 then r.icon = 16 end -- 22 was the old default; the arc uses smaller icons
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

-- Cooldown progress for the cone band and the Nova line: returns 0..1 (1 = ready). The global cooldown
-- doesn't count. If the client hides the cooldown numbers (secret values in combat), it falls back to
-- the moment you cast the spell plus the last cooldown length it could read.
local cdState = {
    ["Cone of Cold"] = { knownCD = 10 },
    ["Frost Nova"] = { knownCD = 25 },
}
local function CdState(name)
    local st = cdState[name]
    if not st then st = { knownCD = 10 }; cdState[name] = st end
    return st
end
-- The band finishes this many seconds early (10 s cooldown -> full at 9.7 s): it felt a touch late
-- in-game, partly because the shown fill eases toward the real value.
local CD_LEAD = 0.3

------------------------------------------------------------------------
-- Your roots and slows on the target (Frost Nova / Frostbite freeze it; Frostbolt / Cone of Cold chill it)
------------------------------------------------------------------------
local ROOTS = { ["Frost Nova"] = true, ["Frostbite"] = true }
local CHILLS = { ["Frostbolt"] = true, ["Cone of Cold"] = true, ["Chilled"] = true, ["Blizzard"] = true,
    ["Frostfire Bolt"] = true }
local debuffHidden = 0 -- last time the client hid aura details

-- WoW Forever won't let addons read a mob's debuffs in combat ("Auras cannot be accessed when secret"),
-- so roots and slows are also timed from your own casts:
--   Frost Nova: 8 s root if the target was within 10 yd. Ends early if the mob's distance step changes
--     while you stand still (it broke free and walked).
--   Cone of Cold: 8 s chill if the target was within cone range.
--   Frostbolt: chill by rank, starting as the bolt lands (resists can't be seen).
-- Frostbite procs can't be seen this way.
local FROSTBOLT_SLOW = { [116] = 5, [205] = 6, [837] = 6, [7322] = 7, [8406] = 7, [8407] = 8, [8408] = 8,
    [10179] = 9, [10180] = 9, [10181] = 9, [25304] = 9 }
local NOVA_ROOT, CONE_CHILL, FROSTBITE_ROOT = 8, 8, 5

-- The game makes Ice Lance glow while your target is frozen (Frost Nova, Frostbite) - readable in
-- combat (the trick MageProcs uses). When available it decides "frozen", including early breaks and
-- Frostbite procs. Fingers of Frost (a later talent) also lights it, which then reads as frozen too.
local glowSeen = false -- only trust "not glowing" once the game has shown the frozen glow at all
local function FrozenGlow()
    local IsOverlayed = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
    if type(IsOverlayed) ~= "function" or not MC:Known("Ice Lance") then return nil end
    local info = SpellInfo("Ice Lance")
    local id = info and info.spellID
    if not id or IsSecret(id) then return nil end
    local ok, v = pcall(IsOverlayed, id)
    if not ok or IsSecret(v) then return nil end
    if v then glowSeen = true end
    if not v and not glowSeen then return nil end
    return v and true or false
end
local curLo, curHi -- the target's distance bracket, kept up to date by the meter
local frostKind, frostLeft, frostTotal -- your root/slow on the target, for the line above the cone
local timers = {}   -- [target key] = { root = {...}, chill = {...} }

local function TargetKey()
    local ok, g = pcall(UnitGUID, "target")
    if ok and g and not IsSecret(g) then return g end
    return "target" -- wiped on target change
end

local function PlayerMoving()
    local ok, speed = pcall(GetUnitSpeed, "player")
    return ok and not IsSecret(speed) and type(speed) == "number" and speed > 0
end

local function OnFrostCast(spellID, name)
    if not UnitExists("target") then return end
    local now, key = GetTime(), TargetKey()
    for k, v in pairs(timers) do -- forget finished timers on other mobs
        local rootDone = not v.root or now >= v.root.start + v.root.dur
        local chillDone = not v.chill or now >= v.chill.start + v.chill.dur
        if k ~= key and rootDone and chillDone then timers[k] = nil end
    end
    local t = timers[key] or {}
    timers[key] = t
    if name == "Frost Nova" then
        -- in combat the steps jump from 8 to 20 yd, so "could be within 10 yd" is enough here;
        -- the Ice Lance glow (when this client shows it) clears a wrong guess within half a second
        if curLo and curLo < 10 then
            t.root = { start = now, dur = NOVA_ROOT, lo = curLo, hi = curHi, since = nil }
        end
    elseif name == "Cone of Cold" then
        if curHi and curHi <= 10.5 then t.chill = { start = now, dur = CONE_CHILL } end
    elseif name == "Frostbolt" then
        local travel = curLo and min(1, (curLo + (curHi or curLo)) / 2 / 28) or 0.5 -- the bolt flies ~28 yd/s
        t.chill = { start = now + travel, dur = FROSTBOLT_SLOW[spellID] or 7 }
    end
end

-- Timed roots/slows for the current target: kind, seconds left, duration.
local function TimedFrost(lo, hi)
    local key = TargetKey()
    local t = timers[key]
    if not t then
        if FrozenGlow() ~= true then return end
        t = {}
        timers[key] = t
    end
    local now = GetTime()
    local r = t.root
    local glow = FrozenGlow()
    if glow == true and not r then -- frozen without a Nova of yours: a Frostbite proc
        r = { start = now, dur = FROSTBITE_ROOT, lo = lo, hi = hi }
        t.root = r
    end
    if r then
        if now >= r.start + r.dur then t.root, r = nil, nil
        elseif glow ~= nil then
            if glow == false and now - r.start > 0.4 then t.root, r = nil, nil end -- thawed or broke
        elseif PlayerMoving() then
            r.lo, r.hi, r.since = lo, hi, nil -- you moved: the new step is the new normal
        elseif lo and (lo ~= r.lo or hi ~= r.hi) then
            r.since = r.since or now
            if now - r.since > 0.3 then t.root, r = nil, nil end -- the mob walked: the root broke
        else
            r.since = nil
        end
    end
    if r then return "root", r.start + r.dur - now, r.dur end
    local c = t.chill
    if c then
        if now >= c.start + c.dur then t.chill = nil
        elseif now >= c.start then return "chill", c.start + c.dur - now, c.dur end
    end
end

-- Returns kind ("root" / "chill" / nil), seconds left, full duration. Roots win over chills.
local function TargetFrost(unit)
    local best, bestLeft, bestDur
    local now = GetTime()
    local function consider(name, duration, expires)
        if IsSecret(name) or IsSecret(duration) or IsSecret(expires) then debuffHidden = now return end
        local kind = ROOTS[name] and "root" or CHILLS[name] and "chill"
        if not kind then return end
        local left = (type(expires) == "number" and expires > 0) and max(0, expires - now) or nil
        if not best or (kind == "root" and best == "chill") or (kind == best and (left or 99) > (bestLeft or 99)) then
            best, bestLeft, bestDur = kind, left, duration
        end
    end
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|PLAYER")
            if not ok then debuffHidden = now break end
            if type(a) ~= "table" then break end
            consider(a.name, a.duration, a.expirationTime)
        end
    elseif type(UnitDebuff) == "function" then
        for i = 1, 40 do
            local ok, name, _, _, _, duration, expires = pcall(UnitDebuff, unit, i, "PLAYER")
            if not ok or not name then break end
            consider(name, duration, expires)
        end
    end
    if best then return best, bestLeft, bestDur end
    return TimedFrost(curLo, curHi)
end
local function CooldownProgress(name)
    local st = CdState(name)
    local start, duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, name)
        if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
    elseif type(GetSpellCooldown) == "function" then
        local ok, s, d = pcall(GetSpellCooldown, name)
        if ok then start, duration = s, d end
    end
    local now = GetTime()
    if not IsSecret(start) and not IsSecret(duration) and type(start) == "number" and type(duration) == "number" then
        if duration > 1.6 and start > 0 then
            st.knownCD = duration
            return min(1, max(0, (now - start) / max(0.5, duration - CD_LEAD)))
        end
        if start == 0 or duration == 0 then st.castAt = nil end
        return 1
    end
    local span = max(0.5, st.knownCD - CD_LEAD)
    if st.castAt and now - st.castAt < span then return (now - st.castAt) / span end
    return 1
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

local function InCombat()
    return (type(InCombatLockdown) == "function" and InCombatLockdown()) or UnitAffectingCombat("player")
end

local function ItemInRange(id, unit)
    local fn = (C_Item and C_Item.IsItemInRange) or IsItemInRange
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, id, unit)
    if not ok or IsSecret(v) then return nil end
    if v == 1 or v == true then return true elseif v == 0 or v == false then return false end
end

-- The range the game gives the item's use spell (more reliable than the table), else the table value.
local function ItemYards(it)
    if it.game == nil then
        local getSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        if type(getSpell) == "function" then
            local ok, _, spellID = pcall(getSpell, it[1])
            if ok and spellID and not IsSecret(spellID) then
                local info = SpellInfo(spellID)
                local r = info and info.maxRange
                it.game = (type(r) == "number" and not IsSecret(r) and r > 0) and r or false
            end
        end
    end
    return it.game or it[2]
end

local function RequestItems()
    if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
    for _, it in ipairs(PROBE_ITEMS) do pcall(C_Item.RequestLoadItemDataByID, it[1]) end
end

local function ItemName(id)
    local fn = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    if type(fn) ~= "function" then return nil end
    local ok, n = pcall(fn, id)
    if ok and type(n) == "string" then return n end
end

-- /mc range test <item ids>: what the game says about each item on your target. Only items that show
-- a range AND + or - can be used as range checks.
function MC:RangeTest(rest)
    local P = MC.Print
    local ids = {}
    for n in rest:gmatch("%d+") do tinsert(ids, tonumber(n)) end
    if #ids == 0 then P("Usage: /mc range test <item id> [more ids]  (the number in the Wowhead link)") return end
    if not UnitExists("target") then P("Target an enemy first, out of combat.") return end
    if InCombat() then P("Item checks only work out of combat.") return end
    local loading = false
    for _, id in ipairs(ids) do
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        local it = { id, 0 }
        ItemYards(it)
        local r = ItemInRange(id, "target")
        local name = ItemName(id)
        if not name then loading = true end
        local verdict = (it.game and r ~= nil) and "|cff40ff40usable|r"
            or it.game and "|cffff6060no answer on a target|r" or "|cff808080no range|r"
        P(format("  %s (%d): range %s, %s -> %s", name or "unknown item", id,
            it.game and (floor(it.game + 0.5) .. " yd") or "-",
            r == true and "|cff40ff40+|r" or r == false and "|cffff6060-|r" or "|cff808080?|r", verdict))
    end
    if loading then P("  some items weren't loaded yet: run the same command once more") end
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
    if not InCombat() then
        for _, it in ipairs(PROBE_ITEMS) do
            local r = ItemInRange(it[1], unit)
            if r ~= nil then result(ItemYards(it), r) end
        end
    end
    if not any then return nil end
    if hi and hi < lo then hi = lo end -- checks measure slightly differently; trust the larger
    return lo, hi
end

------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\MageCoach\\Media\\"
local SPAN = math.rad(50) -- the arc runs from +50 degrees (top) to -50 degrees (bottom)

local function Lerp(a, b, t) return a + (b - a) * t end

local function Tex(parent, layer, file, blend, sub)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(MEDIA .. file)
    if blend then t:SetBlendMode(blend) end
    return t
end

local function Rotate(tex, radians)
    if tex.SetRotation then pcall(tex.SetRotation, tex, radians) end
end

local function Hex(c, text)
    return format("|cff%02x%02x%02x%s|r", floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255), text)
end

------------------------------------------------------------------------
-- Distance meter: a segmented arc curving around your character, closest at the top.
-- One pip per yard; pips light up from the top down to your target's distance.
------------------------------------------------------------------------
local hud
local icons = {}
local layout = { maxY = 40, near = 5, close = 10, far = 30, radius = 150 }
local dotYards, dotColor = nil, { 1, 1, 1 }
local estYards -- best guess inside the current bracket (see Estimate)

-- 1 too close (under near), 2 close spot (near to close), 3 in range, 4 out of range
local function ZoneOf(yards)
    if yards < layout.near then return 1 elseif yards <= layout.close then return 2
    elseif yards <= layout.far then return 3 end
    return 4
end

-- 0 yd at the top of the arc, maxY at the bottom
local function AngleOf(yards)
    local t = min(max(yards, 0), layout.maxY) / layout.maxY
    return SPAN - 2 * SPAN * t
end

-- a point at `angle` on a circle of radius r around the arc's centre, relative to the hud's centre
-- (the middle of the arc sits on the hud's centre; the arc's centre is to the left, near you)
local function ArcXY(angle, r)
    r = r or layout.radius
    return -layout.radius + r * math.cos(angle), r * math.sin(angle)
end

local function Place(region, angle, r)
    local x, y = ArcXY(angle, r)
    region:ClearAllPoints()
    region:SetPoint("CENTER", hud, "CENTER", x, y)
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
    icons[i] = f
    return f
end

local function CreatePip(i)
    local p = {}
    p.tex = Tex(hud, "ARTWORK", "pip")
    hud.pips[i] = p
    return p
end

-- Media\arcline.tga: a smooth 50-degree arc line (128x512). Its geometry, in texture pixels:
local ARC_W, ARC_H, ARC_R, ARC_CX, ARC_CY = 128, 512, 302.854, -187.871, 256

-- Show the part of the arc line between angles aLo and aHi (radians, bottom to top) at radius r,
-- concentric with the distance arc. Thickness scales with r (about 3.5 px on the default meter).
local function ArcPart(tex, r, aLo, aHi)
    aLo, aHi = max(aLo, -SPAN), min(aHi, SPAN)
    local yTop = (aHi >= SPAN - 0.001) and 0 or (ARC_CY - ARC_R * math.sin(aHi))
    local yBot = (aLo <= -SPAN + 0.001) and ARC_H or (ARC_CY - ARC_R * math.sin(aLo))
    if yBot - yTop < 1 then tex:Hide() return end
    local k = r / ARC_R
    tex:SetTexCoord(0, 1, yTop / ARC_H, yBot / ARC_H)
    tex:SetSize(ARC_W * k, (yBot - yTop) * k)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", hud, "CENTER", -layout.radius - ARC_CX * k, (ARC_CY - yTop) * k)
    tex:Show()
end

local function CreateHUD()
    if hud then return hud end
    hud = CreateFrame("Frame", "MageCoachRangeHUD", UIParent)
    hud:SetFrameStrata("MEDIUM")
    MakeMovable(hud, Cfg)
    hud.pips, hud.labels = {}, {}
    for i = 1, 3 do
        local fs = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetShadowOffset(1, -1)
        hud.labels[i] = fs
    end

    -- the dot: a pulsing ring and a bright core
    local dot = CreateFrame("Frame", nil, hud)
    dot:SetSize(1, 1)
    dot:SetFrameLevel(hud:GetFrameLevel() + 5)
    dot.ringFrame = CreateFrame("Frame", nil, dot) -- own frame so it can pulse without the core blinking
    dot.ringFrame:SetSize(1, 1)
    dot.ringFrame:SetPoint("CENTER")
    dot.ring = Tex(dot.ringFrame, "BORDER", "ring")
    dot.ring:SetSize(22, 22)
    dot.ring:SetPoint("CENTER")
    dot.core = Tex(dot, "OVERLAY", "dot")
    dot.core:SetSize(11, 11)
    dot.core:SetPoint("CENTER")
    if dot.ringFrame.CreateAnimationGroup then
        local ag = dot.ringFrame:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(0.9); a:SetToAlpha(0.2) end
        a:SetDuration(0.8)
        a:SetSmoothing("IN_OUT")
        dot.pulse = ag
    end
    dot.text = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dot.text:SetShadowOffset(1, -1)
    hud.dot = dot

    hud.novaTrack = Tex(hud, "ARTWORK", "arcline", nil, 1)
    hud.novaFill = Tex(hud, "ARTWORK", "arcline", nil, 2)

    hud.hint = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.hint:SetText("|cff69ccf0drag me|r, then /mc lock")

    hud:Hide()
    return hud
end

function MC:LayoutHUD()
    if not hud then return end
    local cfg = Cfg()
    -- radius from the meter's height: the arc spans 2 * radius * sin(50 deg) top to bottom
    layout.radius = cfg.height / (2 * math.sin(SPAN))
    hud:ClearAllPoints()
    hud:SetPoint(cfg.pos[1], UIParent, cfg.pos[2], cfg.pos[3], cfg.pos[4])
    hud:SetSize(max(30, cfg.width * 3), cfg.height) -- the drag handle; the arc itself spills over
    hud:EnableMouse(MageCoachDB.hudUnlocked and true or false)

    layout.near = cfg.near or 5
    layout.close = cfg.close or 10
    if layout.near >= layout.close then layout.near = max(0, layout.close - 3) end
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

    -- pips: one per yard (fewer on very long meters), short radial dashes along the arc
    local n = min(60, floor(layout.maxY + 0.5))
    local step = 2 * SPAN / n
    local along = max(2.5, layout.radius * step - 2) -- width along the arc, leaving a small gap
    local radial = max(6, cfg.width)
    for i, p in ipairs(hud.pips) do p.tex:Hide() end
    for i = 1, n do
        local p = hud.pips[i] or CreatePip(i)
        local yards = (i - 0.5) * layout.maxY / n
        local angle = AngleOf(yards)
        p.yards, p.zone = yards, ZoneOf(yards)
        p.tex:SetSize(along, radial)
        Place(p.tex, angle)
        Rotate(p.tex, angle - math.pi / 2) -- the pip's long side points away from the arc's centre
        p.tex:Show()
    end
    hud.pipCount = n

    -- Frost Nova cooldown: a thin line on the inner side of the arc, filling from the bottom up
    hud.novaR = layout.radius - radial / 2 - 6
    hud.novaShown, hud.novaFlash, hud.novaReady = 1, 0, true

    -- zone limits: small numbers just outside the arc
    local bounds = { layout.near, layout.close, layout.far }
    for i = 1, 3 do
        local fs = hud.labels[i]
        Place(fs, AngleOf(bounds[i]), layout.radius + radial / 2 + 10)
        fs:SetText(Hex(ZONE_COLORS[i == 3 and 3 or 2], tostring(floor(bounds[i] + 0.5)))) -- 7 and 10 frame the close spot
    end

    -- a few small spell icons further out, at the yards they reach, lit when the target is in range
    for _, f in ipairs(icons) do f:Hide() end
    sort(entries, function(a, b) return a.yards < b.yards end)
    if cfg.icons ~= false then
        local size = cfg.icon
        local groups = {}
        for _, e in ipairs(entries) do
            local key = floor(e.yards + 0.5)
            local g = groups[#groups]
            if not g or g.yards ~= key then g = { yards = key, list = {} }; tinsert(groups, g) end
            tinsert(g.list, e)
        end
        local minStep = (size + 3) / (layout.radius + 40) -- keep rows from overlapping
        local lastAngle, count = nil, 0
        for _, g in ipairs(groups) do
            local angle = AngleOf(g.yards)
            if lastAngle and lastAngle - angle < minStep then angle = lastAngle - minStep end
            lastAngle = angle
            for j, e in ipairs(g.list) do
                count = count + 1
                local f = icons[count] or CreateIcon(count)
                f:SetSize(size, size)
                Place(f, angle, layout.radius + radial / 2 + 28 + (j - 1) * (size + 3))
                f.tex:SetTexture(SpellIcon(e.name))
                f.name, f.yards = e.name, e.yards
                f:Show()
            end
        end
    end

    local hx, hy = ArcXY(-SPAN)
    hud.hint:ClearAllPoints()
    hud.hint:SetPoint("TOP", hud, "CENTER", hx, hy - 16)
    self.rangeEntries = entries
end

local function HasEnemyTarget()
    return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

local function SetIconState(f, state, isHidden, hidden)
    -- state: 1 = in range, 0.5 = maybe, 0 = out of range
    -- hidden: a range result the client won't let addons read; the game can still apply it as alpha
    if isHidden and f.SetAlphaFromBoolean then
        if pcall(f.SetAlphaFromBoolean, f, hidden, 0.95, 0.25) then
            f.tex:SetDesaturated(false)
            return
        end
    end
    f:SetAlpha(state >= 1 and 0.95 or (state > 0 and 0.6 or 0.25))
    f.tex:SetDesaturated(state <= 0)
end

-- The checks only say "between lo and hi". When the bracket changes the target has just crossed one of
-- its edges, so the guess jumps to that edge (not the middle) and then drifts slowly to the middle.
-- That makes the dot follow a mob walking in quite closely even when the brackets are wide.
local function Estimate(lo, hi, dt)
    local top = hi or (lo + 3)
    -- a bracket inside the close spot (e.g. 5-8 yd): park the dot in the middle of the spot
    if hi and lo >= layout.near - 0.01 and hi <= layout.close + 0.01 then
        local spot = (layout.near + layout.close) / 2
        estYards = (spot >= lo and spot <= hi) and spot or (lo + hi) / 2
        return estYards
    end
    local mid = (lo + top) / 2
    local inset = min(0.5, (top - lo) / 4)
    if not estYards then
        estYards = mid
    elseif estYards < lo + inset then
        estYards = lo + inset
    elseif estYards > top - inset then
        estYards = top - inset
    else
        estYards = estYards + (mid - estYards) * min(1, (dt or 0.03) * 1.2)
    end
    return min(estYards, layout.maxY)
end

local function UpdateHUD(dt)
    local cfg = Cfg()
    local unlocked = MageCoachDB.hudUnlocked
    local hasTarget = HasEnemyTarget()
    if not cfg.on or not MC:IsMage() or not (hasTarget or unlocked) then
        hud:Hide()
        dotYards, estYards = nil, nil
        frostKind = nil
        return nil
    end
    if not hud:IsShown() then hud:Show() end
    hud.hint:SetShown(unlocked and true or false)

    local lo, hi
    if hasTarget then lo, hi = MC:TargetDistance("target") end
    curLo, curHi = lo, hi

    local dot, want, text = hud.dot, nil, nil
    if lo then
        want = Estimate(lo, hi, dt)
        if hi and hi > lo then text = format("%d-%d yd", lo, hi)
        elseif hi then text = format("%d yd", hi)
        else text = format(">%d yd", lo) end
    elseif unlocked and not hasTarget then
        want, text = layout.far * 0.7, "preview"
    end

    -- your root / slow on the target
    local frost, left, total
    if hasTarget then frost, left, total = TargetFrost("target") end
    local frozen = frost == "root"
    frostKind, frostLeft, frostTotal = frost, left, total -- the cone draws the timer
    if frozen and text then text = text .. "  |cffbfeeffFROZEN|r" end

    if want then
        dotYards = dotYards and Lerp(dotYards, want, min(1, (dt or 0.03) * 25)) or want
        local c = ZONE_COLORS[ZoneOf(dotYards)]
        if frozen then c = FROZEN_COLOR end
        for i = 1, 3 do dotColor[i] = Lerp(dotColor[i], c[i], 0.25) end
        local angle = AngleOf(dotYards)
        Place(dot, angle)
        dot.core:SetVertexColor(Lerp(dotColor[1], 1, 0.55), Lerp(dotColor[2], 1, 0.55), Lerp(dotColor[3], 1, 0.55), 1)
        dot.ring:SetVertexColor(dotColor[1], dotColor[2], dotColor[3], 0.9)
        dot.text:ClearAllPoints()
        local tx, ty = ArcXY(angle, layout.radius + 16)
        dot.text:SetPoint("LEFT", hud, "CENTER", tx, ty)
        dot.text:SetText(text)
        dot.text:SetTextColor(Lerp(dotColor[1], 1, 0.5), Lerp(dotColor[2], 1, 0.5), Lerp(dotColor[3], 1, 0.5))
        dot:Show()
        dot.text:Show()
        if dot.pulse and not dot.pulse:IsPlaying() then dot.pulse:Play() end

    else
        dot:Hide()
        dot.text:Hide()
    end

    -- Frost Nova cooldown line
    if MC:Known("Frost Nova") or unlocked then
        local progress = CooldownProgress("Frost Nova")
        local ready = progress >= 1
        if ready and not hud.novaReady then hud.novaFlash = 1 end
        hud.novaReady = ready
        hud.novaFlash = max(0, hud.novaFlash - (dt or 0.03) * 2.5)
        if progress < hud.novaShown - 0.2 then hud.novaShown = progress
        else hud.novaShown = hud.novaShown + (progress - hud.novaShown) * min(1, (dt or 0.03) * 10) end
        local c = NOVA_COLOR
        if ready then
            hud.novaTrack:Hide()
            ArcPart(hud.novaFill, hud.novaR, -SPAN, SPAN)
            hud.novaFill:SetVertexColor(c[1], c[2], c[3], min(1, 0.7 + 0.3 * hud.novaFlash))
        else
            ArcPart(hud.novaTrack, hud.novaR, -SPAN, SPAN)
            hud.novaTrack:SetVertexColor(c[1], c[2], c[3], 0.12)
            if hud.novaShown > 0.01 then
                ArcPart(hud.novaFill, hud.novaR, -SPAN, -SPAN + 2 * SPAN * hud.novaShown)
                hud.novaFill:SetVertexColor(c[1], c[2], c[3], 0.55)
            else
                hud.novaFill:Hide()
            end
        end
    else
        hud.novaTrack:Hide(); hud.novaFill:Hide()
    end

    -- pips: lit from the top down to the target, brighter inside the measured bracket
    for i = 1, hud.pipCount or 0 do
        local p = hud.pips[i]
        local c = ZONE_COLORS[p.zone]
        local a = 0.22
        if p.zone == 2 then a = 0.4 end -- the 5-10 yd spot always shows a little
        if dotYards and p.yards <= dotYards then a = 0.95 end
        if p.zone == 1 and a < 0.9 then a = a * 0.6 end
        p.tex:SetVertexColor(c[1], c[2], c[3], a)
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
-- Cone overlay: a soft curved band above your character showing how wide Cone of Cold reaches.
------------------------------------------------------------------------
local cone

local function CreateCone()
    if cone then return cone end
    cone = CreateFrame("Frame", "MageCoachCone", UIParent)
    cone:SetFrameStrata("BACKGROUND")
    MakeMovable(cone, ConeCfg)
    -- the empty track, then the fill and far edge, both cropped from the left as the cooldown runs
    cone.track = Tex(cone, "BACKGROUND", "coneband")
    cone.track:SetAllPoints()
    cone.fill = Tex(cone, "BORDER", "coneband")
    cone.fill:SetPoint("TOPLEFT"); cone.fill:SetPoint("BOTTOMLEFT")
    cone.edge = Tex(cone, "ARTWORK", "coneedge", "ADD") -- the far edge, brighter
    cone.edge:SetPoint("TOPLEFT"); cone.edge:SetPoint("BOTTOMLEFT")
    cone.shown, cone.flash, cone.wasReady = 0, 0, true
    -- root / slow timer: a curved line just above the band (Media\coneline.tga is the band's
    -- canvas moved up 32 px), full when it lands and draining right to left as it wears off
    cone.timer = CreateFrame("Frame", nil, cone)
    cone.timer:SetPoint("TOPLEFT", cone, "TOPLEFT", 0, 0)
    cone.timer.track = Tex(cone.timer, "ARTWORK", "coneline", nil, 1)
    cone.timer.track:SetAllPoints()
    cone.timer.fill = Tex(cone.timer, "ARTWORK", "coneline", nil, 2)
    cone.timer.fill:SetPoint("TOPLEFT"); cone.timer.fill:SetPoint("BOTTOMLEFT")
    cone.label = cone:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cone.label:SetPoint("BOTTOM", cone, "TOP", 0, 2)
    cone.label:SetShadowOffset(1, -1)
    cone:Hide()
    return cone
end

function MC:LayoutCone()
    if not cone then return end
    local c = ConeCfg()
    cone:ClearAllPoints()
    cone:SetPoint(c.pos[1], UIParent, c.pos[2], c.pos[3], c.pos[4])
    cone:SetSize(c.width, c.height)
    local up = 32 * c.height / 128 -- the line's canvas sits 32 texture pixels above the band's
    cone.timer:ClearAllPoints()
    cone.timer:SetPoint("BOTTOMLEFT", cone, "BOTTOMLEFT", 0, up)
    cone.timer:SetSize(c.width, c.height)
    cone.label:ClearAllPoints()
    cone.label:SetPoint("BOTTOM", cone, "TOP", 0, up * 0.75 + 4)
    cone:EnableMouse(MageCoachDB.hudUnlocked and true or false)
end

local function Crop(tex, f, width)
    if f <= 0.005 then tex:Hide() return end
    tex:Show()
    tex:SetWidth(max(1, width * f))
    tex:SetTexCoord(0, f, 0, 1)
end

local function UpdateCone(lo, hi, dt)
    dt = dt or 0.03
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

    local r, g, b = CONE_COLOR[1], CONE_COLOR[2], CONE_COLOR[3]
    local progress = known and CooldownProgress(c.spell) or 1
    local ready = progress >= 1
    local mult, label = 1.8, ""
    if not ready then
        mult = 0.9 -- charging: a dimmer fill that grows from the left
    elseif lo and hi and hi <= yards + 0.5 then
        mult, label = 2.6, "|cff8cd9ffin cone range|r" -- the mob is within reach: light it up
    elseif lo and lo < yards then
        mult = 2.2
    end
    if unlocked then label = "|cff69ccf0" .. c.spell .. " - drag me|r" end

    -- ready again: a short bright pop that fades out
    if ready and not cone.wasReady then cone.flash = 1 end
    cone.wasReady = ready
    cone.flash = max(0, cone.flash - dt * 2.5)
    -- ease the shown fill toward the real progress (snaps to empty when you cast)
    if progress < cone.shown - 0.2 then cone.shown = progress
    else cone.shown = cone.shown + (progress - cone.shown) * min(1, dt * 10) end

    local width = c.width
    Crop(cone.fill, cone.shown, width)
    Crop(cone.edge, cone.shown, width)
    -- alpha 0.1 (the default) gives a soft band; the texture carries its own shape and fade
    local fa = min(0.9, c.alpha * 3.5 * mult + 0.35 * cone.flash)
    if ready then
        cone.fill:SetVertexColor(r, g, b, fa)
        cone.edge:SetVertexColor(r, g, b, min(1, 0.4 * mult + 0.6 * cone.flash))
    else
        cone.fill:SetVertexColor(Lerp(0.6, r, 0.6), Lerp(0.6, g, 0.6), Lerp(0.6, b, 0.6), fa)
        cone.edge:SetVertexColor(r, g, b, 0.35)
    end
    cone.track:SetVertexColor(0.6, 0.6, 0.6, ready and 0 or 0.14)
    cone.label:SetText(label)

    if frostKind and frostLeft and frostTotal and frostTotal > 0 then
        local col = frostKind == "root" and FROZEN_COLOR or CHILL_COLOR
        cone.timer.track:SetVertexColor(col[1], col[2], col[3], 0.15)
        Crop(cone.timer.fill, min(1, frostLeft / frostTotal), c.width)
        cone.timer.fill:SetVertexColor(col[1], col[2], col[3], 0.95)
        cone.timer:Show()
    else
        cone.timer:Hide()
    end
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
    add(Hex(z[1], "too close") .. format(" 0-%d   ", layout.near) .. Hex(z[2], "close spot") .. format(" %d-%d   ", layout.near, layout.close)
        .. Hex(z[3], "in range") .. format(" %d-%d   ", layout.close, layout.far) .. Hex(z[4], "out of range") .. format(" %d+", layout.far))
    add("Closest is at the top of the arc; pips light up from the top down to your target.")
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
    add("|cff808080/mc range zones 7 10 36|r  (or zones 7 10 auto)   |cff808080/mc range max 40|r")
    add("|cff808080/mc range height 230|r (arc size)   |cff808080/mc range icon 16|r   |cff808080/mc range icons on|off|r")
    add(" ")
    add("|cffffd100Cone overlay|r  " .. (c.on and "|cff40ff40on|r" or "|cffff6060off|r") ..
        format("   |cff808080%s, %dx%d px, alpha %.2f|r", c.spell, c.width, c.height, c.alpha))
    add("A soft curved band above your character showing how wide " .. c.spell .. " hits. It lights up")
    add("when the target is inside its reach and goes grey while it's on cooldown.")
    add("|cff808080/mc cone width 175|r  |cff808080height 72|r  |cff808080alpha 0.1|r  |cff808080on|off|r")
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

------------------------------------------------------------------------
-- Watch mode: prints every range check that flips on your target, in order, so you can see where
-- each interact distance really sits on this client (walk slowly toward or away from a mob).
------------------------------------------------------------------------
local INTERACT_NAMES = { "inspect", "trade", "duel", "follow", "pet duel" }
local watching, watchState, watchGuid = false, {}, nil

local function WatchChecks(unit)
    local out = {}
    for _, p in ipairs(probes) do
        local r = SpellInRange(p.name, unit)
        if not IsSecret(r) and r ~= nil then out[p.name .. " (" .. floor(p.yards + 0.5) .. ")"] = r and true or false end
    end
    if type(CheckInteractDistance) == "function" then
        for i, n in ipairs(INTERACT_NAMES) do
            local ok, r = pcall(CheckInteractDistance, unit, i)
            if ok and not IsSecret(r) then out[n] = r and true or false end
        end
    end
    if not InCombat() then
        for _, it in ipairs(PROBE_ITEMS) do
            local r = ItemInRange(it[1], unit)
            if r ~= nil then out["item " .. floor(ItemYards(it) + 0.5)] = r end
        end
    end
    return out
end

local function WatchTick()
    if not watching or not UnitExists("target") then return end
    local guid = UnitGUID and UnitGUID("target")
    if guid ~= watchGuid then watchGuid = guid; wipe(watchState) end
    local now, ins, outs = WatchChecks("target"), {}, {}
    for k, v in pairs(now) do
        if watchState[k] ~= nil and watchState[k] ~= v then tinsert(v and ins or outs, k) end
        watchState[k] = v
    end
    sort(ins); sort(outs)
    if #ins > 0 then MC.Print("|cff40ff40in:|r " .. table.concat(ins, ", ")) end
    if #outs > 0 then MC.Print("|cffff6060out:|r " .. table.concat(outs, ", ")) end
end

function MC:RangeCommand(cmd, rest)
    local cfg, c = Cfg(), ConeCfg()
    local P = MC.Print
    if cmd == "range" and rest:lower():match("^test") then
        MC:RangeTest(rest:sub(5))
        return
    end
    if cmd == "range" and rest:lower() == "watch" then
        watching = not watching
        wipe(watchState); watchGuid = nil
        P(watching and "Range watch on: target a mob out of combat and walk slowly toward it. Every check that flips is printed in order. /mc range watch again to stop."
            or "Range watch off.")
        return
    end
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
        else P("Usage: /mc cone on|off | width <px> | height <px> | alpha <0.02-0.5> | reset") return end
        P(format("Cone overlay %s, %dx%d, alpha %.2f", c.on and "on" or "off", c.width, c.height, c.alpha))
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
        cfg.near, cfg.close, cfg.far, cfg.max = nil, nil, nil, nil
        P("Range spells back to defaults.")
    elseif sub == "list" then
        for _, e in ipairs(cfg.spells) do P(format("  %s: %g yd%s", e.name, SpellYards(e), e.yards and "" or " (game range)")) end
        return
    elseif sub == "zones" then
        -- zones <near> <close> <far|auto>, or the older zones <close> <far|auto>
        local w = {}
        for t in args:gmatch("%S+") do tinsert(w, t) end
        local a, b, c3
        if #w >= 3 then a, b, c3 = w[1], w[2], w[3] else b, c3 = w[1], w[2] end
        if tonumber(a) then cfg.near = tonumber(a) end
        if tonumber(b) then cfg.close = tonumber(b) end
        if c3 and c3:lower() == "auto" then cfg.far = nil elseif tonumber(c3) then cfg.far = tonumber(c3) end
        P(format("Zones: close spot %d-%d yd, in range up to %s", cfg.near or 5, cfg.close or 10,
            cfg.far and (cfg.far .. " yd") or "your longest spell"))
    elseif sub == "icons" then
        local v = args:lower()
        if v == "on" or v == "off" then cfg.icons = (v == "on") else cfg.icons = (cfg.icons == false) end
        P("Spell icons on the meter " .. (cfg.icons ~= false and "on" or "off"))
    elseif sub == "max" then
        cfg.max = (args:lower() == "auto") and nil or tonumber(args)
        P("Meter top: " .. (cfg.max and (cfg.max .. " yd") or "auto"))
    elseif sub == "height" and tonumber(args) then
        cfg.height = min(600, max(80, tonumber(args)))
    elseif sub == "icon" and tonumber(args) then
        cfg.icon = min(48, max(12, tonumber(args)))
    else
        P("Usage: /mc range add|del|reset|list|zones|max|height|icon|icons|watch|test|on|off  (see the Range page: /mc range)")
        return
    end
    Relayout()
end

function MC:RangeDebug()
    local P = MC.Print
    P("range: C_Spell.IsSpellInRange " .. ((C_Spell and C_Spell.IsSpellInRange) and "|cff40ff40yes|r" or "|cffff6060no|r")
        .. "  CheckInteractDistance " .. (type(CheckInteractDistance) == "function" and "|cff40ff40yes|r" or "|cffff6060no|r")
        .. "  SetRotation " .. ((hud and hud.dot.core.SetRotation) and "|cff40ff40yes|r" or "|cff808080no|r"))
    local names = {}
    for _, p in ipairs(probes) do tinsert(names, p.name .. " " .. p.yards) end
    P("  range checks: " .. (#names > 0 and table.concat(names, ", ") or "none (no ranged spells known?)"))
    local fn = (C_Item and C_Item.IsItemInRange) or IsItemInRange
    if type(fn) ~= "function" then
        P("  item checks: |cffff6060no IsItemInRange|r")
    elseif InCombat() then
        P("  item checks: |cffffff00skipped in combat|r (the client blocks them on enemies)")
    elseif UnitExists("target") then
        local parts = {}
        for _, it in ipairs(PROBE_ITEMS) do
            local r = ItemInRange(it[1], "target")
            local y = it.game and floor(it.game + 0.5) or it[2]
            tinsert(parts, y .. (it.game and "" or "*") .. (r == true and "|cff40ff40+|r" or r == false and "|cffff6060-|r" or "|cff808080?|r"))
        end
        P("  item checks (+ in, - out, ? no answer, * range not confirmed by the game): " .. table.concat(parts, " "))
    else
        P("  item checks: target an enemy to test them")
    end
    if UnitExists("target") then
        local lo, hi = MC:TargetDistance("target")
        P("  target: " .. (lo and (hi and format("%d-%d yd", lo, hi) or format(">%d yd", lo)) or "can't measure"))
    end
    if type(CheckInteractDistance) == "function" and UnitExists("target") then
        local parts = {}
        for i, n in ipairs(INTERACT_NAMES) do
            local ok, r = pcall(CheckInteractDistance, "target", i)
            tinsert(parts, n .. (not ok and "|cff808080?|r" or r and "|cff40ff40+|r" or "|cffff6060-|r"))
        end
        P("  interact (" .. #INTERACT_NAMES .. "): " .. table.concat(parts, " "))
    end
    if UnitExists("target") then
        local kind, left = TargetFrost("target")
        P("  your frost on target: " .. (kind and format("%s, %s left", kind, left and format("%.1f s", left) or "?")
            or "none") .. ((GetTime() - debuffHidden < 2) and "  |cffffff00(aura details hidden by the client)|r" or ""))
        -- raw view of the target's debuffs, to see what this client hands addons
        local function show(v) if IsSecret(v) then return "|cffffff00secret|r" end return tostring(v) end
        local fn = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
        local info = SpellInfo("Ice Lance")
        local id = info and info.spellID
        local raw = "-"
        if type(fn) == "function" and id then
            local ok, v = pcall(fn, id)
            raw = not ok and ("error " .. tostring(v)) or IsSecret(v) and "secret" or tostring(v)
        end
        P(format("  Ice Lance frozen glow: api %s, Ice Lance id %s, glowing now: %s, seen this session: %s",
            type(fn) == "function" and "yes" or "no", tostring(id), raw, tostring(glowSeen)))
        P("  C_UnitAuras.GetAuraDataByIndex " .. ((C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) and "yes" or "no")
            .. "  UnitDebuff " .. (type(UnitDebuff) == "function" and "yes" or "no")
            .. "  AuraUtil.ForEachAura " .. ((AuraUtil and AuraUtil.ForEachAura) and "yes" or "no"))
        for _, filter in ipairs({ "HARMFUL|PLAYER", "HARMFUL" }) do
            local n = 0
            if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
                for i = 1, 40 do
                    local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "target", i, filter)
                    if not ok then P(format("    %s #%d: error %s", filter, i, tostring(a))) break end
                    if IsSecret(a) then P(format("    %s #%d: whole aura secret", filter, i)) break end
                    if type(a) ~= "table" then break end
                    n = n + 1
                    if n <= 6 then
                        P(format("    %s #%d: %s id %s dur %s exp %s src %s", filter, i, show(a.name), show(a.spellId),
                            show(a.duration), show(a.expirationTime), show(a.sourceUnit)))
                    end
                end
            end
            P(format("    %s: %d aura(s)", filter, n))
        end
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
    RequestItems()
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
        pcall(UpdateCone, lo, hi, elapsed)
        pcall(WatchTick)
        elapsed = 0
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("SPELLS_CHANGED")
    ev:RegisterEvent("PLAYER_LEVEL_UP")
    ev:RegisterEvent("CHARACTER_POINTS_CHANGED")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    local pending
    ev:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            -- backup for the cone fill when the client hides cooldown numbers
            if spellID and not IsSecret(spellID) then
                local info = SpellInfo(spellID)
                if info and cdState[info.name] then cdState[info.name].castAt = GetTime() end
                if info then pcall(OnFrostCast, spellID, info.name) end
            end
            return
        end
        if event == "PLAYER_TARGET_CHANGED" then dotYards, estYards, timers.target = nil, nil, nil return end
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
