# Range checks on WoW Forever

The distance meter can only ask the game "is the target within X yards?". Every check below adds a step.
An item only works if the game gives it a range **and** answers `+` or `-` on an enemy target.

Test any item yourself: target a mob **out of combat** and type `/mc range test <item id>` (the number in
the Wowhead link, several IDs allowed). "usable" in the result means it can be added to the meter.

## Ranges

| Range | Status | Source |
|---|---|---|
| 5 yd | ✅ in the meter (out of combat) | Voodoo Charm (8149) |
| 8 yd | ✅ in the meter (also in combat) | trade / duel / pet duel distance (measured) |
| 10 yd | ✅ in the meter (out of combat) | Yeh'kinya's Bramble (10699), Stratholme Holy Water (13180) |
| 15 yd | ❌ wanted, nothing found yet | |
| 20 yd | ✅ in the meter | Fire Blast; Gnomish Death Ray (10645) |
| 25 yd | ✅ in the meter (out of combat) | Egan's Blaster (13289) |
| 28 yd | ✅ in the meter (also in combat) | inspect / follow distance (measured) |
| 30 yd | ✅ in the meter | your 30 yd spells; Large Rope Net (835), Six Demon Bag (7734) |
| 35 yd | ✅ in the meter | Fireball; Zorbin's Ultra-Shrinker (18904) |
| 36 yd | ✅ in the meter | Frostbolt, Ice Lance (with talents) |

Out of combat the meter steps are 0-5, 5-8, 8-10, 10-20, 20-25, 25-28, 28-30, 30-35, 35-36 yd.
In combat the game blocks item checks, so it's 0-8, 8-20, 20-28, 28-30, 30-36 yd.

## Items tried

**Usable but redundant (30 yd on Forever, even where guides say 10-15):**
Gnomish Net-o-Matic Projector (10720), Magic Dust (2091), Really Sticky Glue (4941), Slumber Sand (3434),
Elune's Candle (21713), Goblin Rocket Helmet (10588).

**Has a range but no answer on a target (thrown at the ground, or self-use):**
Large Copper Bomb (4370) 15, Hi-Explosive Bomb (10562) 15, Arcane Bomb (16040) 15, Big Iron Bomb (4394) 15,
Dark Iron Bomb (16005) 15, Rough Copper Bomb (4360) 20, Small Bronze Bomb (4374) 20,
Spectral Essence (13544) 10, Horn of Awakening (13536) 5, Beacon Torch (12815) 5,
Gnomish Mind Control Cap (10726) 30, Ez-Thro Dynamite (6714) 30, Ez-Thro Dynamite II (18588) 30,
Coarse Dynamite (4365) 30, Rough Dynamite (4358) 30, Goblin Mortar (10577) 40, Brazier of Invocation (22057) 40,
Thorium Grenade (15993) 45, Scepter of Celebras (17191) 100.

**No range and no answer:**
Iron Grenade (4390), Crystal Charge (11566), Vial of Phlogiston (6841), Heavy / Solid / Dense Dynamite
(4378, 10507, 18641), Gnomish Rocket Boots (10724), Sheen of Zanza (20080), Goblin Dragon Gun (10727),
Compact Harvest Reaper Kit (4391), Mechanical Dragonling (4396), Barov Peasant Caller (14022),
Dog Whistle (3456), Silithid Carapace Fragment (20384), Gordok Shackle Key (18250),
Gnomish Harm Prevention Belt (10721), Defender of the Timbermaw (21326), Vanquished Tentacle of C'Thun (21579),
Skull of Impending Doom (4984).

**Not in WoW Forever (later expansions):**
Attuned Crystal Cores (34368), Burning Torch (33278), Sparrowhawk Net (32321), Sturdy Rope (33069),
Netherweave Net (24268), Frostweave Net (41509), Heavy Netherweave Net (24269), The Decapitator (28767).

## Backlog (not tried yet)

- [ ] Barov Servant Caller (14023)
- [ ] Book of the Dead (13353)
- [ ] Gnomish Alarm-o-Bot (18645) - placed on the ground, unlikely
- [ ] Heart of Noxxion (17744) - self-use, unlikely
- [ ] Mark of Resolution (17759) - self-use, unlikely
- [ ] Rune of the Dawn (19812) - passive, unlikely
- [ ] Seal of the Dawn (13209) - passive, unlikely
- [ ] Crystal Spire (11567) - self buff, unlikely
- [ ] Crystal Ward (11564) - self buff, unlikely

Test them all at once:
`/mc range test 14023 13353 18645 17744 17759 19812 13209 11567 11564`
