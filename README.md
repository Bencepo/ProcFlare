# ProcFlare

**Never miss a proc.** A big pulsing Clearcasting alert with sound and screen flash, and small icons with a countdown for weapon, trinket and talent procs. Nothing to set up.

**Website and live demo:** https://bencepo.github.io/procflare/

## What it does

- **Clearcasting.** Big icon above your character while the buff is up, with a sound and a short flash. Druid, mage, shaman, and Shadow Trance for warlocks.
- **Other procs.** Crusader, trinkets and talent procs as small icons with a countdown. New weapons and trinkets are picked up on their own.
- **Reactive abilities.** Overpower, Revenge, Riposte, Mongoose Bite and Counterattack for the seconds they are open.
- **Procs on your target.** Debuffs from your weapon or talents, such as Icy Chill.
- **Own sound packs.** Melee and caster, with volume and sound channel.
- **Proc counter.** Optional: how often each proc fired in this fight and the last one.
- **Rebuff.** Out of combat, one icon shows your missing class buffs on you and your group (Mark of the Wild, Thorns, Fortitude, Arcane Intellect ...). Each click or key press casts the next one on the next player, with the right rank for low-level players and the party version when enough are missing. Shamans choose their weapon imbue (automatic, last used or a fixed one). In battlegrounds, parties and raids; solo is optional.
- **Consumables bar.** One button per kind of consumable (food, water, buff food, flask, elixirs, potions, oils and stones, explosives, Hearthstone ...) with the best item in your bags, its count, cooldown and buff time. In dungeons and raids (and after a ready check) the buttons for what your role is missing glow, following WoW Forever's stacking rules; a buff about to run out gets a red edge, and low potions and explosives a red count. On request, a ready check shows one large line naming what is missing, with a sound. Right-click a button to choose the item; your own slots for anything else. Place it in Edit Mode; direction, rows, size, colours, opacity and when it shows are up to you, with a key binding per kind and profiles you can share. In the settings' Consumables tab a tile per kind switches its button on the bar and its warning on or off.

## How to use

- `/pfl` or the minimap button opens the window. Drag it anywhere, changes apply live.
- Move mode (shift-click the button): drag the alerts, the rebuff icon and the consumables bar; right-click a proc to mute it.
- Rebuff key: Key Bindings > ProcFlare, or a macro with `/click ProcFlareRebuff`. Shift-drag the rebuff icon to move it.

## Game versions

WoW Forever with everything. Classic Era and Burning Crusade Classic Anniversary with the proc alerts; Rebuff and the consumables bar follow Forever's rules and are not included there.

## Good to know

- English and German (Deutsch), following your game client's language.
- Procs that only deal damage (Fiery Weapon) or grant an extra attack (Hand of Justice, Windfury) cannot be shown: Forever keeps the combat log from addons.
- In restricted content (some boss fights, battlegrounds) Forever hides buff data. ProcFlare still tries Clearcasting there.
- Rebuff in battlegrounds: Forever hides every buff there, so ProcFlare goes by what you cast yourself. Buffs from other players cannot be seen; a cast that does not land (a stronger buff is up) skips that player for a few minutes. Deaths reset a player at once.
- Forever does not let addons cast on their own: the rebuff click is always yours.

## Feedback and bug reports

Found a bug or have an idea? [Open an issue](https://github.com/Bencepo/ProcFlare/issues/new/choose), it takes a minute. No GitHub account? Comment on [CurseForge](https://www.curseforge.com/wow/addons/procflare#comments). Every report gets read.

## More from Bencepo

All addons, live demos and guides: **https://bencepo.github.io**

Like the addons? Support them on Ko-fi: **https://ko-fi.com/bencepo**

## AI disclosure

The code was written with the help of an AI assistant (Claude). Bencepo designed the features, tests everything in game and maintains the addon.

## License

All rights reserved, see [LICENSE](LICENSE).
