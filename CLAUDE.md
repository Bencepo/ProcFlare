# Notes for Claude

ProcFlare: proc alerts for WoW Forever (Lua 5.1). Author and rights holder: Bencepo. All rights reserved, no open-source license.

## Layout

- `ProcFlare.lua`: proc alerts (aura scan, alerts, sounds, proc counter, settings window, minimap button, events).
- `Rebuff.lua`: rebuff icon (missing class buffs out of combat, secure button `ProcFlareRebuff`, key binding in `Bindings.xml`). Shares the addon table `ns` with ProcFlare.lua: `ns.RebuffInit`, `ns.RebuffOptions`, `ns.RebuffRefresh`, `ns.RebuffToggle` (`/pfl rebuff`), `ns.RebuffDebug` (`/pfl rebuffdebug`); from ProcFlare.lua it reads `ns.issecret`, `ns.spellName`, `ns.spellIcon`, `ns.AuraAt` (the secret-safe read of one aura), `ns.ACCENT`, `ns.ToggleMove` and, in the logo look, `ns.T` and `ns.UI`. In battlegrounds Forever hides every aura, range and even "is this unit me?" (secret values, also out of combat); Rebuff then goes by the player's own casts (memory in `ProcFlareDB.rebuffMemory`, keyed by name or unit token). Never test a value from the game without `issecretvalue` first.
- The main chunk of ProcFlare.lua is at 195 of Lua's 200 locals: new helpers and shared state go on `ns` (e.g. `ns.SkinAlerts`, `ns.win` for the settings window).
- `Sounds/`: ProcFlare's own sounds, `<name>_<volume>.ogg` in four volume steps (25/50/75/100). Melee and caster sound packs are Ben's unique selling point.
- `Icons/minimap.tga`: in-game icon (addon list, minimap), 64x64 TGA from the Bencepo logo family. `media/logo.png`: logo for CurseForge, Wago and the website (not packaged).
- `Libs/`: LibStub, CallbackHandler, LibDataBroker, LibDBIcon, BencepoUI (shared settings window; bump its LibStub minor on changes).

## How it works

- A proc is any new buff on the player that lasts at most `maxDuration` (30 s), comes from the player and was not cast just before. No list to maintain.
- Clearcasting-like procs (`BIG`: druid, mage, shaman, warlock Shadow Trance) get the big pulsing icon, sound and screen flash.
- Forever hides buff details from addons in combat ("secret" values; reading them errors). Every aura read goes through `C_Secrets.ShouldUnitAuraIndexBeSecret` / `issecretvalue`. Known proc buffs per class (`WATCH`) are queried by spell id so they still show in combat.
- Procs of other classes are only active for the class being played.
- Reactive abilities after dodge/parry/block (Overpower, Revenge, Riposte ...) are optional.

## Rules

- English only: UI texts, commands, descriptions. No translations, no `Notes-xxXX` in the .toc. Settings in the BencepoUI window, not in Blizzard's options.
- `Libs/BencepoUI` is shared by all Bencepo addons and must be the same file in each (canonical: minor 27, Dec 2026: sections (centred titles), banner, styles, sound picks, crest header, tiles, switches, compact header, texts never cut, dropdowns kept inside the window, skin helpers for own frames, UI:RoundButton, UI:ArtTex, UI:Coins, buttons with icons, centred compact header, UI:SkinAHTabs, UI:SkinCloseButton, labels and slider bars fit their section, sections centred (top to bottom, one-column ones also left to right), window look per addon (UI:Look, sec:WindowLook, UI:Paint: opacity and background live, accent after reload), opts.addon required, own reload prompt and colour picker in the look of UI:ShowLink (StaticPopupDialogs and ColorPickerFrame untouched), UI:PickColor for an addon's own colours (optional opacity slider), UI:AskReload(T, text), a background colour of the window look also colours panels and wells (minor 23: kept dark by luminance for contrast on a bright colour; settings windows keep the style colours completely; no background colour with WindowLook noOpacity; minor 24: no discs behind the round buttons, header bars in theme.head (dark on a bright colour), the background colour applies fully live, UI:OnLook(owner, fn) for colours an addon sets itself; minor 25: with a background colour the header is a gradient from near black into it, UI:HeaderShade; minor 26: UI:SkinCloseButton shows only the X, no ring; minor 27: the header shade lies above the window's backdrop, UI:EditMode(frame, o) places an addon's own screen frames in the game's Edit Mode: mover with the addon's name, drag, Snap to the grid and other frames, a panel with the frame's size; UI:Snap(frame) the same snapping after a drag of the addon's own move mode); art in Libs/BencepoUI/art: icons, shapes, Cinzel font under OFL; the radar card art (radar_face*, arc*, glow_sq, sweep, donut*) only in Bonanza, the one addon using it). LibStub loads only the highest minor, so two different copies with the same minor make the result depend on load order. Change it in one repo, bump the minor, copy it to the others.
- CI runs luacheck and LuaLS with the WoW API annotations; LuaLS must report zero diagnostics or the release stops.
- Release: new version heading at the top of `CHANGELOG.md`, push to `main`; the workflow uploads to CurseForge and Wago. After Ben's test and go it goes into the next weekly release. The release reaches players right away.
- Release rhythm (Ben, Nov 2026): at most one release per addon per week. Tested changes are collected under `## Unreleased` at the top of `CHANGELOG.md` (the workflow only releases a numbered heading, so pushes to `main` with `## Unreleased` release nothing); the weekly release renames it to the version. Exception: hotfixes for Lua errors or a broken core feature go out at once.
- Comments (Ben, Dec 2026): before each release read the comments on CurseForge (and Wago, if any) and take open requests and bug reports into the release. After the release, reply to everyone whose topic it covers (what changed, which version). Every reply is drafted first and posted only after Ben's go.
