# Changelog

## Unreleased

- Russian client: the stats of elixirs, scrolls and food are read from the item's text in every form of the word, so warnings and the best item for your role can work with them.
- Paladin: a short speed-up of Flash of Light in a fight can no longer make Infusion of Light show for the rest of it.

## 2.1.0

- German translation: on a German client the addon speaks German.
- Consumables, their buffs and procs are recognised by item and spell ID, so they work on every client language.
- New: the proc alerts also run on Classic Era and Burning Crusade Classic Anniversary. Rebuff and the consumables bar follow Forever's rules and stay on Forever for now.
- Share settings: Import no longer changes this character's own consumables profile; consumables settings come over only as added profiles. Export takes your latest consumables settings.
- Role "Automatic" and the first sound pack follow a talent change at once, and are no longer guessed before the talents have loaded.
- No Lua error from reading talents where WoW Forever hides values (battlegrounds).
- The consumables bar keeps trying a little longer for item texts that load late, also for items looted later.
- Paladin: Infusion of Light no longer shows out of combat when the buff is not up, and no longer sticks after a loading screen.
- Less CPU in raids: the consumables bar listens only to your own buff and weapon changes, and the weapon's tooltip is read only while the weapon warning is on.
- Settings: the small page switch is easier to read, with larger and brighter text.
- Consumables picker: the chosen "Auto best" or "Pinned" is no longer blurred.
- Consumables picker: what an item does is easier to read (brighter text).
- Consumables picker: no more empty boxes instead of signs on Russian clients.
- German client: the picker's rotation tags are translated.
- German client: Rebuff no longer says "you" under the icon and in its tooltip.
- New-character import: shows the imbue by name instead of "AUTO" or "LAST", and character names without a dash at the end.

## 2.0.1

### Fixes

- Paladin: ProcFlare now looks for Infusion of Light during combat too, so it should no longer wait until the fight ends (not yet confirmed in game).
- A proc such as Crusader alerts every time again in combat, not only the first time in a fight.
- Own slots on the consumables bar can be added again: right-click the empty slot while placing the bar ("Move icons" or Edit Mode).
- The consumables bar switched off in combat disappears when the fight ends.
- Less CPU in dungeons and raids: ProcFlare no longer rebuilds the consumables bar every second for spells without a text.
- Share settings: Import brings over per proc settings, bar colours and SharedMedia sounds, and no longer lists internal data.
- Role "Automatic" and the first sound pack read your talents on WoW Forever's new talent system (before, a tank warrior or a feral druid without a group role got the consumables of the first tree).
- Share settings: Import only adds consumables profiles; yours are never replaced or removed. A name you already use gets "(imported)".
- Consumables profiles: your character's name shows without a dash at the end.
- /pfl cons no longer stops with a Lua error when an elixir, flask or food is missing.
- Settings window: Cancel in the colour picker no longer saves a colour, and imported looks keep working without a reload; the version shows only once.

## 2.0.0

ProcFlare 2.0: a consumables bar with warnings and a potion rotation, Rebuff for every class, settings per proc, a new look for the alerts and the settings, and fixes for taint and the rebuff icon.

### New

- Consumables bar (off by default): one button per kind of consumable (food, water, buff food, healing and mana potions, Healthstone, runes, other and protection potions, flask, elixir, Juju, scroll, bandage, weapon oil or stone, explosive, quest item, Hearthstone) and up to four slots of your own. Each shows the best usable item in your bags for your role, with count, cooldown and buff time left. A key binding per button.
- Picker: right-click a bar button for the items of that kind, with what they do and for how long. A click pins one to the button; "Auto best" goes back to the automatic choice.
- Potion rotation: the Other potion, Protection potion and Elixir buttons step through your buff potions, strongest first, and skip those whose buff (or a stronger one of the same kind) is up or that are on cooldown. One switch per kind; a pinned item stops the rotation.
- Consumables warnings: in dungeons and raids and after a ready check, the buttons for a missing flask, elixir, Well Fed food, chili, drink or weapon oil glow, following WoW Forever's stacking rules for your role. With none in your bags the button shows greyed out, so you know what to buy. Buffs about to run out get a red edge, low potions and reagents a red count.
- Ready check alert (off by default): one large line names what your role is missing, with a sound of your choice.
- Bar layout: direction, buttons per row, size, spacing, colours, opacity in and out of combat, and when it shows (always, in or out of combat, in dungeons and raids, in a group). Dropped next to your action buttons with Snap on, it lines up with them exactly.
- Consumables profiles: every character has its own; share one between characters, or export and import it as a line of text.
- Rebuff for every class: paladin blessings, auras and Righteous Fury, druid Thorns on your tanks, priest Fear Ward, mage armors, warlock Soul Link and weapon stones, shaman weapon imbues (pick which one), hunter aspects and rogue poisons. In groups paladins give every player a fitting blessing. Durations follow WoW Forever.
- Settings per proc: each proc you have seen can get its own sound, icon size and the big pulsing icon.
- Your own sounds: sounds of SharedMedia addons appear in the sound lists.
- Edit Mode: proc icons, rebuff icon, proc counter and consumables bar appear in the game's Edit Mode and snap to its grid and to other frames. "Move icons" snaps the same way.
- New characters: ProcFlare offers to copy the consumables settings and imbue choice from another character.
- Settings in tabs: Alerts, Procs, Rebuff, Consumables and Look, long tabs in pages, Export and Import at the bottom.
- Share settings: Export gives your settings as one line of text; Import shows every change before anything is applied.
- What's new: after an update a window lists the changes once; the sparkle button in the settings header opens it any time.
- Report a bug: the bug button in the settings header gives the link for a new issue and a report to copy (version, client, the errors the addon caught). When the addon causes a Lua error, a small message says so once (never in combat).
- Window look: opacity, background colour (or none) and an accent colour of your own.
- Short commands: /pf, /pfl menu, /pfl settings.

### Look

- Alerts in a new look: a soft glow and the name on the big proc icon, thin frames on dark backgrounds for the small icons and the rebuff icon. Style "Blizzard (game look)" keeps the old look.
- New settings window in ProcFlare blue (styles Logo, Slate, Graphite), with tiles, icons and switches. No text is cut off any more.
- Classes without a Clearcasting-like proc no longer see the Clearcasting options.
- Changing the alert size keeps the proc icons centred on their spot.

### Fixes

- No more taint: opening ProcFlare from the game's options no longer closes them, and the game's popups and Escape menu stay untouched (no more blocked actions).
- Less CPU: Rebuff checks the group at most twice a second in raids and battlegrounds, and the consumables bar no longer causes short stutters while spell data loads.
- Items used on a target or that place an object (Really Sticky Glue, Basic Campfire Kit) no longer count as potions.
- The rebuff icon and the bar buttons react to the mouse on the whole icon, also on top of action bars.
- The rebuff icon stays where you drop it at any size, comes back after a /reload in combat, and no longer causes a Lua error when the game hides who cast a blessing.
- In "Move icons" the big icon no longer disappears, and the tile follows /pfl move.
- "Procs on the target" no longer alerts at once for debuffs already on the target.
- Copying settings to a new character no longer writes into the other character's profile.

## 1.2.2

- Rebuff: less work out of combat (buff changes of nameplates and other non-group units are ignored, known spell ranks are cached) and code cleanup without behaviour changes.

## 1.2.1

- Reactive abilities (Overpower, Revenge, Riposte, Mongoose Bite, Counterattack) now work on their own: turning off "Other procs" no longer hides them.

## 1.2.0

- **Rebuff:** new icon that keeps your class buffs up in battlegrounds, parties and raids (solo optional). Out of combat it shows the next missing or running-out buff on you or your group; a click or its key (Key Bindings > ProcFlare, or `/click ProcFlareRebuff`) casts it on the next player in range. Hidden in combat.
- Druid: Mark of the Wild / Gift of the Wild and Thorns. Priest: Fortitude, Divine Spirit, Shadow Protection, Inner Fire. Mage: Arcane Intellect / Brilliance, armor. Warlock: Demon Armor. Shaman, hunter and warrior: their self buffs. Each can be turned off in the window.
- Picks the highest rank a low-level player can take, and the party version (Gift of the Wild, Prayer of Fortitude, Arcane Brilliance) when enough players of one party miss the buff.
- Battlegrounds: Forever hides all buffs there, so ProcFlare remembers what you cast yourself (kept over /reload). A cast that does not land skips that player for a set time ("Retry after", 3 minutes by default); a death resets a player at once.
- New settings in the window: where it is active, "Rebuff below" (minutes left), party spell threshold, icon size, retry time, and each class buff. `/pfl rebuff` turns it on or off.

## 1.1.0

- Settings window: "Seen procs" button opens a copyable log of every proc seen (spell ID, name, class, count, date), with a "Clear" button.
- Code cleanup, no change in behaviour.
- Settings window: "More from Bencepo" button in the footer links to all Bencepo addons (BencepoUI 6).

## 1.0.3

- Lower raid and combat CPU usage: player buffs, target debuffs and reactive abilities are scanned independently on dirty flags instead of running a full scan on every target aura change; hidden Clearcasting checks only run for classes with a big proc and when enabled, with pre-cached probe spells and reused scratch tables.
- Fixed: switching Warrior stances (`SPELLS_CHANGED`) no longer resets reactive ability tracking (Overpower, Revenge); repeated preview clicks no longer duplicate preview icons or interfere with real Clearcasting/Crusader procs; simultaneous procs no longer clip sounds; target debuff refreshes are deduplicated and counted properly.
- Shared settings window updated to BencepoUI 5.

## 1.0.2

- The shared settings window (BencepoUI 4): the hint in its title row ("drag to move …") no longer runs into the title and version; it is shortened or left out when there is no room.

## 1.0.1

- No Lua errors from buffs whose stack count or source the game hides from addons in combat: those buffs are now skipped like other hidden ones.
- English only: the German description in the addon list is removed.
- The shared settings window (BencepoUI) is now one version for all Bencepo addons. With several of them installed, every settings window looks and works the same, whichever addon loads first.
- Code cleanup, no change in how procs are found or shown.

## 1.0.0

- New icon in the addon list and on the minimap button, part of the new Bencepo logo family.
- ProcFlare is now 1.0: stable after the 0.x releases, nothing else changes.
- The package no longer contains a leftover backup file of the code.

## 0.4.0

- **Proc counter:** small window that counts each proc in this fight and in the last fight, with its icon. Turn it on under "Proc counter" in the window. A new count starts when you enter combat ("Reset when a fight starts", on by default) or by hand: "Reset counter", right-click the counter or `/pfl reset`. Drag it anywhere.
- A proc that fires again while its buff is still up (Crusader, Flurry) counts again.

## 0.3.1

- "Report a bug" button at the bottom of the window: shows the link to the bug reports, ready to copy with Ctrl+C.
- Fix: in move mode, active procs no longer overwrite the "muted" marks on the icons.
- Fix: a preview started in move mode no longer animates the move-mode icons.
- README lists `/procflare` and the `test`, `move` and `debug` commands.

## 0.3.0

- Own settings window instead of a page in the game's options: drag it anywhere, it stays open while you play and every change applies at once. `/pfl`, the minimap button or the addon menu open it; Options > AddOns > ProcFlare only points to it.
- Sound pack, both sounds and the channel are now picked from lists in the window; picking a sound plays it.
- Warlocks: Shadow Trance (Nightfall) gets the big alert like Clearcasting, in purple. Also found in combat, when the game hides buff details: Shadow Bolt turns instant.
- Reactive abilities: Overpower and Revenge (warrior), Riposte (rogue), Mongoose Bite and Counterattack (hunter) show as a proc for the few seconds after a dodge, parry or block opens them. Only your class's ones; switch off with "Reactive abilities".
- Class procs are now also seen in combat, when the game hides buff details: Flurry and Enrage (warrior), Flurry (shaman), Vengeance and Redoubt (paladin), Remorseless Attacks (rogue), Quick Shots (hunter), Spirit Tap and Focused Casting (priest), Nature's Grace (druid), and the Crusader enchant for everyone.

## 0.2.0

- Two sound packs, both loud and epic: **Melee** (war drums, war horn, axe clash, beast roar, rage spike, thud) and **Caster** (arcane surge, mana burst, frost shatter, fire burst, power chord, spark). ProcFlare picks the pack once from your class and talents; switch it under Options > AddOns > ProcFlare > Sound pack, and change each sound on its own.
- **Volume** slider for ProcFlare's own sounds (25 to 100 %).
- **Sound channel**: ProcFlare plays on the game's Sound Effects channel by default, so the game's volume slider for effects applies too. Master, Ambience or Dialog can be picked instead.
- Sounds you picked by hand stay.

## 0.1.7

- Existing installs switch from the old default sounds (Raid warning, Map ping) to ProcFlare's own sounds once. A sound you picked yourself stays.

## 0.1.6

- ProcFlare's own sounds: "ProcFlare chime" for Clearcasting and "ProcFlare ping" for other procs, the same tones as on the web page. They are the new defaults; the game's sounds (Raid warning, Map ping and others) can still be picked in the options.

## 0.1.5

- Brighter icon that stays readable on the round minimap button.

## 0.1.4

- Icon reworked: bigger die with clear pips and less glare, easy to read even at minimap size.

## 0.1.3

- New icon: a die mid-roll with a glowing face, for the minimap button and the addon list.

## 0.1.2

- Fixed: while your target's debuffs were hidden (in combat), a proc on the target could stop the scan halfway, so procs on you were announced again and again.
- Classes without Clearcasting no longer rescan their buffs on every change of mana, rage or energy; with Clearcasting at most five times a second.

## 0.1.1

- Clearcasting is now also found in combat, where Forever hides buff details from addons: by spell, by the game's own proc glow, or by your abilities becoming free.
- No more "Auras cannot be accessed when secret" errors in combat.
- Spells you cast yourself (e.g. Regrowth) no longer count as procs.

## 0.1.0

- Clearcasting: big pulsing icon above your character as long as the buff is up, with remaining seconds, a sound and a short blue flash at the screen edges. Also alerts again when a new proc refreshes it.
- Other procs (weapon enchants such as Crusader, trinkets, talents): small icons with countdown and a softer sound. Found on their own, no list to maintain.
- Procs on your target: debuffs your weapon or talents put on the target (e.g. Icy Chill, Spell Vulnerability).
- Move mode: drag the icons where you want them; your recent procs are shown and a right-click mutes or unmutes one.
- Options under Options > AddOns > ProcFlare: alerts, sounds, screen flash, only own procs, longest proc duration, size, preview.
- Minimap button and addon menu entry: left-click options, shift-click move mode, right-click preview.
