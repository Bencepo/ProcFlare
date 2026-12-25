# Changelog

## Unreleased

ProcFlare 2.0: a new look for the alerts and the settings window, Rebuff for every class, a window look of your own, your own sounds, and fixes for taint and the rebuff icon.

### New

- Consumables settings per character: every character now has its own consumables profile, named after it ("Name-Realm"), so which kinds are on the bar, the warnings, your own slots, the layout and the rest of the Consumables tab can differ from character to character. On the first login with this version, each character that used "Default" gets a copy of it as its own profile, so everything looks as before; from then on a change on one character no longer shows on the others. Characters you had put on another named profile keep it. Shared profiles still work: pick one on the Profiles page to share it, "Use own" goes back to the character's own profile, and a line shows which profile this character uses. "Default" and the characters' own profiles cannot be deleted; characters on a deleted profile go back to their own.
- Settings reorganised: Sounds is now a page of Alerts (Alerts | Sounds), the Proc counter moved to Procs, the Minimap button to Look > General; the footer keeps Export and Import only (Preview and Move icons are the tiles on top), and the Rebuff button is called "Move icons" like the tile, since it moves every ProcFlare frame.
- Consumables bar: the buff time left is larger, white and outlined on a dark strip, readable on every icon.
- Potion rotation on the consumables bar: there are so many buff potions that the Other potion, Protection potion and Elixir buttons now rotate through them. The button shows the strongest one in your bags whose buff is not up yet (absorb amount for protection potions, stat amount for the rest, then duration and item level). Once its buff is up, the button moves on to the next one. One already covered by a stronger or equal buff of the same group (same stat, same school: Greater Fire Protection up skips Fire Protection) is skipped too, and one on cooldown while another is ready. With everything up, the button shows the buff that runs out first, dimmed, with its time left and a check. In combat the button keeps its item and gets a check when its buff is up; the rotation catches up when the fight ends. A pinned item stops the rotation for its button. The picker lists the items in the rotation's order with a small "active" (or "covered") tag. New section "Potion rotation" on its own page (Consumables > Rotation): one switch per kind, on for Other potion, Protection potion and Elixir, off for Juju and Scroll.
- Consumables picker in a new look (Ben's design B): right-click a bar button for a compact list with the ProcFlare logo and the kind's name on top, an "Auto best | Pinned" switch, and one row per item with its icon, its name in the item's quality colour, what it does and for how long, the count and a pin. A star marks the best item for your role, the item on the button now is highlighted in ProcFlare blue. A click on a row (left or right) puts that item on the bar button, so clicking the bar button uses it; "Auto best" goes back to the item chosen by itself. Up to 8 rows show, the mouse wheel scrolls the rest. New setting "Picker position" (Consumables > Bar layout): Auto opens it above the button on a horizontal bar (below without room above) and to the right on a vertical bar (left without room); or always above, below, right or left.
- Consumables bar: sits on the action bar layer, so the game's windows (collections, bags, character) open above it instead of under it.
- Settings in tabs (BencepoUI 33): Alerts, Procs, Rebuff, Consumables and Look. A centred header with the logo next to the name, What's new, Report a bug and Website as round buttons, and Export and Import at the bottom. Sections inside a tab are always open; the window opens on the tab you used last; a tab taller than the screen scrolls.
- New characters: on the first login of a character without its own consumables profile or imbue choice, ProcFlare offers to copy them from another character (same class first, newest first) with a preview. Skip asks never again for that character; "Not for new characters" turns it off (switch under Look > Share settings).
- Report a bug (round bug button in the settings header): a window with the link for a new issue and a report to copy: version, game client, language, the errors this addon caught (with how often) and its last steps. "Clear errors" empties the list.
- When this addon causes a Lua error, a small message says so once per error and session (never in combat); a click opens the report.
- What's new: after an update, once per version, a window lists the changes of that version. Switch "Show after an update" in it; the round sparkle button in the settings header opens it any time.
- Share settings: Export gives your settings as one line of text, Import takes such a line and shows each change ("setting: now -> new") before anything is applied. Window positions, histories and records are not part of it.
- Shared toolkit updated to BencepoUI 35: the round buttons in the settings header (What's new, Report a bug, Website) keep at least 14 px from the logo; with a long name they move closer to the edge and get a little smaller instead of touching it, the close button takes the same size.
- Consumables tab in five pages, picked with a small switch under the tabs: Items (the tiles and the two main switches), Bar (layout, when it shows, picker position), Rotation (the potion rotation switches), Warnings (role, red edge, low counts, ready check alert and its sound) and Profiles. The tab no longer scrolls through everything, and the window opens on the page you used last.
- Consumables tab: the consumables bar and its warnings are one tab now. A tile for each kind of the bar (Food, Water, Buff food, potions, flask, elixir ... and your own slots) shows the best item in your bags (or a sample) with two switches: "Bar" keeps its button on the bar, "Warn" lets it glow or count red when something is missing. A kind left off the bar still comes up while its warning has something missing. The bar's and the warnings' main switches sit above the tiles; layout, when the bar shows, the warnings (role, red edge, low counts, Dragonbreath Chili, drinks, reagents, ready check alert) and the profiles follow in compact sections. The separate Bar tab is gone; every setting kept its value.
- Consumables bar: conjured food is on the Food button and conjured water on the Water button; the separate "Conjured food and water" button is gone.
- Consumables bar: dropped next to action buttons (Snap on), it takes their button size and spacing, so the icons line up exactly.
- Consumables bar: the empty "add your own slot" button shows only while placing the bar (move mode, Edit Mode), so the bar ends at its last item.
- Ready check alert for consumables (#27, Ben's 6a): on a ready check, one large line in the middle of the screen names what your role is missing (flask, elixirs, Well Fed food, weapon oil or stone ...), with a sound you pick. Nothing missing: no alert. Off by default: Consumables warnings, "Alert on a ready check", with a Test alert button.
- Consumables warnings on the bar (#27, Ben's option A: one bar): in a dungeon or raid, and for two minutes after a ready check, the bar's buttons for the flask, elixirs, Well Fed food (also Dragonbreath Chili and drinks such as rum) and weapon oil or stone your role is missing glow and pulse. The button shows the missing item; with two elixirs missing it shows the next one once the first is up. Out of combat the bar shows then, whatever its own setting says. Follows WoW Forever's stacking (one elixir per stat, none for a stat a class buff already gives; a flask, food, chili and drink on top). Role automatic or set by hand. A buff that runs out soon gets a red edge with the time left (below 1 to 15 minutes, default 5). Healing and mana potions and engineering explosives below a count you set show a red count, and with your class's reagents (Symbol of Kings, Sacred Candle, Arcane Powder, Soul Shards ...) one chat line per instance. Items your character cannot use yet never count. Preview outside instances; /pfl cons lists what it reads. Food, Water and Buff food are three kinds on the bar now, each with its own key binding. The watcher row of the earlier 2.0 builds is gone: if it was on, the bar is switched on once, shown in dungeons and raids; its place and size are dropped.
- Consumables placing (#27): ProcFlare's move mode (/pfl move, Shift-click on the minimap button, "Move icons") now moves the consumables bar too, with sample icons and a handle to drag; with Edit Mode's Snap on it snaps to the grid and to other frames, as in Edit Mode. It now keeps the corner they start from where you put it, so the bar stays flush against your action bars when it gains or loses buttons. Changing the bar's direction keeps its new starting corner in place.
- Shaman weapon imbue choice (#30): in the Rebuff section, "Imbue main hand" picks the imbue Rebuff casts: Automatic (the imbue whose highest known rank you learned last, so Rockbiter at first, then Flametongue, Frostbrand and Windfury as you learn them), Last used (the one you cast yourself last), or Windfury, Flametongue, Frostbrand or Rockbiter. A choice you have not learned yet falls back to Automatic. Main hand only: shamans in WoW Forever cannot dual wield. Any temporary enchant counts, so your own imbue, oil or stone is never replaced. The tooltip shows "Main hand: ..." with the reason.
- Consumables options and profiles (#27): the bar's layout (direction, buttons per row, button size, spacing, background and border colours, background opacity) and opacity in and out of combat; when it shows (always, only in combat or only out of combat, only in dungeons and raids, only in a group, hidden while dead or on a flight path); a key binding per kind (Esc > Key Bindings > ProcFlare consumables), shown on the button; each thing the warnings look for can be switched off; profiles for the warnings and the bar (new, delete, export and import as a line of text), picked per character, each character with a profile of its own at first (see above). Items chosen in the picker and your own slots stay with the character.
- Consumables bar (new section "Consumables bar", off by default): one button per kind of consumable (food, water, buff food, conjured food and water, healing and mana potions, Healthstone, runes, other and protection potions, flask, elixir, Juju, scroll, bandage, weapon oil or stone, explosive, quest item, Hearthstone and up to four slots of your own), each with the best item in your bags for your role, its count, cooldown (potions share theirs, as in the game) and the time left on its buff. Right-click a button to choose its item: a click in the list puts it on the button. Only items your character can use. Place and size it in Edit Mode.
- Per proc (new section in the settings): each proc you have had on this class (the Seen procs list) can get its own sound (ProcFlare's packs, game sounds, SharedMedia sounds or none), its own icon size and a big pulsing icon like Clearcasting, with Preview and Reset. Saved per class; procs you leave alone sound and look as before.
- Edit Mode (BencepoUI 27): the proc icons, the rebuff icon (also with no buff missing, #9) and the proc counter (when on) show in the game's Edit Mode with a mover each; drag them, with Snap on they snap to Edit Mode's grid and to other frames, and a click on the icons' mover opens a panel with their size. /pfl move, Shift-click on the minimap button and the "Move icons" button under Rebuff work as before.
- Proc icons, rebuff icon and proc counter: with Edit Mode's Snap on (Esc > Edit Mode), they now also snap when you drag them outside Edit Mode: to the grid when it is switched on, the screen's edges and centre lines, and other frames.
- Shared toolkit updated to BencepoUI 28 (auction house helpers for VendorFloor and TransmogSweep: centred tab text, the auction house window movable by its header); no visible change here.
- Shared toolkit updated to BencepoUI 29 (choices as dropdown rows in the Edit Mode panel, for SwingCast's strip presets later); no visible change here.
- Shared toolkit updated to BencepoUI 30 (a confirm dialog in the popup look, for ProfCD's questions later; Edit Mode panels can be redrawn by the addon); no visible change here.
- Move mode and Edit Mode: the small proc icons drag the row too, not only the big Clearcasting icon. With fewer than three procs seen, grey sample icons fill the row up to three, so there is something to grab (they cannot be muted).
- Rebuff for every class: druid Omen of Clarity, priest Fear Ward / Touch of Weakness / Shadowguard (off), mage armor (any counts) and Dampen / Amplify Magic (off), warlock Soul Link, shaman weapon imbue (any temporary enchant on the main hand counts), hunter aspect (any counts) and rogue poisons on main and off hand (the first poison in your bags; the click uses it on the weapon).
- Rebuff for paladins: a blessing on yourself (any blessing counts; cast is Sanctuary or Kings when talented, else Might or Wisdom), an aura (Devotion when none is up) and Righteous Fury (off by default, for tanks).
- Rebuff in groups: only your own blessing counts (another paladin's does not hide a missing one), and yours is always one the player does not have yet. Paladins bless the whole group, each player with a fitting blessing (Kings when talented, else Might for warriors and rogues, Wisdom for the rest); druids keep Thorns up on every player marked as tank in the group (role Tank or Main Tank), whatever the class.
- Rebuff checked against WoW Forever: blessings last 1 hour and Salvation, Sanctuary and the greater blessings of Salvation no longer count as your blessing (Kings for yourself, Might for warriors and rogues, Wisdom for the rest); Omen of Clarity is no longer checked; Fear Ward for every priest; warlocks keep a Firestone or Spellstone on the main hand and can keep Demonic Sacrifice up (off by default); shaman imbues and Battle Shout with their Forever durations.
- "Move icons" (and /pfl move, Shift-click on the minimap button, or the new "Move icons" button under Rebuff) also shows the rebuff icon, dimmed, when no buff is missing, so you can drag it without Shift until Done. Clicking it then casts nothing. Out of combat only: in a fight it hides and comes back afterwards.
- Rebuff uses less CPU in raids and battlegrounds: it checks the group at most twice a second (buff changes show up to 0.3 s later than before).
- Alerts > Size keeps the proc icons centred on their spot instead of moving them across the screen. Your saved position is taken over once, at the same place.
- Warriors, rogues, hunters, paladins and priests (no Clearcasting-like proc) no longer see the Clearcasting alert, Screen flash and Clearcasting sound options; Preview shows them only the small proc icon with the proc sound.
- Your own sounds: sounds of SharedMedia addons appear in the Clearcasting and proc sound lists ("Custom: ..."). Long lists scroll with the mouse wheel.
- Appearance > window look: opacity and background colour of the addon's windows (apply at once; the settings window keeps its own colours and stays solid), the background can be switched off entirely, and an accent colour of your own (applies after a reload), with Reset look.
- Short command /pf opens the addon (next to the long one).
- /pfl menu (or /pfl settings) opens the window.

### Look

- New look of the settings window: the logo large at the top with the name in Cinzel, Report a bug, Ko-fi and the website as round buttons, the main actions as tiles with icons, sections with icons and switches instead of tick boxes.
- The settings window is grouped in sections that open and close with a click on their heading, all closed at first; Preview, Move icons, Unmute all and Seen procs stay on top. The window is only as tall as the open sections and remembers which ones you opened.
- The alerts in the new look: a soft glow and the name in Cinzel on the big proc icon, thin frames on dark backgrounds for the small proc icons and the rebuff icon, the proc counter and the Seen procs window in the menu's colours. Appearance > Style "Blizzard (game look)" keeps the old look of the alerts.
- Colours of the Bencepo logo family (warm black, ProcFlare blue). Settings > Appearance > Style: Logo, Slate (the old blue grey) or Graphite; applies after a reload.
- The logo in the game (header of the windows) is round now, without the dark square corners, so it fits every background colour.
- Section titles are centred; dropdowns stay inside the window (a long choice uses a smaller font) and show a chevron.
- Settings: switch labels and slider bars always stay inside their section (smaller font or a second line where needed).
- Settings: the options of a section are centred from top to bottom; with one column also from left to right.
- No text in the windows is cut off any more: buttons, tiles and dropdowns grow or wrap to fit their text.
- Readable without a background: with the window background off, the texts get an outline.
- An accent colour of your own (Appearance > window look) also colours the frame of the rebuff icon, like its glow.
- Shared settings window (BencepoUI 20): simpler and faster code, no visible change.
- Shared settings window (BencepoUI 21): the colour boxes of the window look (background and accent colour) open a small colour picker in the addon's look, with 16 presets and a hex field, instead of the game's. The prompt to reload after a style or accent change is a small window in the same look.
- Shared settings window (BencepoUI 22): a background colour of your own under Appearance > window look now also colours the panels and lists, darker than the frame so the texts stay readable. The colour picker offers a light silver grey instead of a second blue.
- Shared settings window (BencepoUI 23): with a bright background colour of your own (white, silver grey, yellow) the panels, lists and round buttons stay dark enough for their texts and icons to stand out. The settings window keeps the style's own colours completely, frame lines included.
- Window look (BencepoUI 24): a new background colour applies at once, the dark backs behind the icons included, no reload needed. The round buttons at the top of the settings window have no discs any more.
- Shared toolkit updated to BencepoUI 25 (the header gradient in the other Bencepo addons' windows); no visible change here.
- Shared toolkit updated to BencepoUI 26 (the auction house close button of VendorFloor and TransmogSweep without its ring); no visible change here.

### Fixes

- New characters: copying the consumables settings from another character (the offer on the first login) copies them into the new character's own profile; before, the reload after it could write the new character's settings into the other character's profile.
- Consumables: short stutters (up to 80 ms) with the consumables bar on. The game reports loaded spell data all the time, for every addon, and each report rebuilt the bar, reading the tooltip of every consumable in your bags twice. Now only the spell texts ProcFlare waits for rebuild the bar, and each item's tooltip is read once (again after a level up, a new skill or spell, or a reputation change).
- Consumables bar: Really Sticky Glue, the Basic Campfire Kit and other items that work on a target or place an object no longer show up as "Other potion". An item now goes by what it is and what it does: potions and elixirs by their item type, other consumables only with a buff on yourself (a stat, an absorb or a regeneration); trade goods and engineering items never. Elixirs are on the Elixir button and count for the elixir warning even when their description gives no duration.
- Consumables bar (#27): a missing flask, elixir or Well Fed food with none of it in your bags now shows as an empty button with the item's icon greyed out, glowing, "None in your bags." in the tooltip, so you see what to buy. Only when it is really missing: no empty Elixir button while an elixir is up, no empty Flask button below level 50. The preview shows a sample empty Flask button when nothing is missing, and the ready check alert names these too.
- Consumables bar (#27): with Edit Mode's Snap on, the bar now lines up with the action buttons' own edges, level at the top and with no gap at the side, not a few pixels off (the game's action bar frames are a little larger than their buttons). Also with Bartender and Dominos buttons. Button size and spacing sit on whole screen pixels at any UI scale, and the move-mode box is exactly the size of the buttons, with its label above it. In move mode and in Edit Mode alike.
- Rebuff icon and consumables buttons (#27): the mouse works on the whole icon again, with the tooltip and the click. Placed on or next to the action bars, they used to lose the mouse to the bars everywhere but a few small spots; they now lie above the action bars. The alerts no longer take the mouse before you first open move mode.
- Options > AddOns > ProcFlare > Open: the game's options stay open behind the ProcFlare window. Closing them from the addon tainted the game's panels (blocked actions afterwards).
- Fix: the settings toolkit no longer taints the game's popups and Escape menu (blocked actions such as stopping a cast or opening the spellbook).
- Fix: in "Move icons" the big icon no longer disappears when a buff on you changes.
- Fix: the "Move icons" tile in the open window switches to "Done moving" and back also when move mode is started with /pfl move or Shift-click on the minimap button.
- Fix: with a rebuff icon size other than 100 % the icon stays where you drop it after Shift-drag (it jumped away), and a new size keeps it centred on the same spot.
- Fix: after a /reload in combat the rebuff icon shows again once the fight is over; a size changed in combat applies then too.
- Fix: Rebuff can no longer run into a Lua error when the game hides whether a blessing on a player is yours; it then counts as yours, as when the caster is hidden.
- Fix: switching on "Procs on the target" or "Other procs" no longer alerts at once for your debuffs already on the target.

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
