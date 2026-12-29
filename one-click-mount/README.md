# One-Click Mount

One action bar button that picks the right mount or movement spell for where you are. For World of Warcraft Retail (Midnight) and WoW Forever.

Created by Lurx.

<p>
  <img src="screenshots/retail-default-general.png" alt="Retail, General tab: Flying, Ground and Combat rules, plus Shift, Ctrl and Alt modifiers" width="32%">
  <img src="screenshots/retail-default-locations.png" alt="Retail, Locations tab: Ahn'Qiraj, Undermine and Vashj'ir, and Your zones with the Add zone button" width="32%">
  <img src="screenshots/forever-default-general.png" alt="Forever, General tab: one Mount row, Riding accessories with Carrot on a Stick, Combat / indoors, and Shift, Ctrl and Alt" width="32%">
</p>

*Retail: General tab · Locations tab · Forever: General tab, with Riding accessories.*

## Install

1. Download the latest zip from [Releases](../../releases), or copy the `OneClickMount` folder from this repo.
2. Put the `OneClickMount` folder in your game's AddOns folder:
   - **Retail:** `World of Warcraft/_retail_/Interface/AddOns/`
   - **Forever:** `World of Warcraft/_forever_/Interface/AddOns/`
3. Start WoW, or type `/reload` if it's already running.
4. Type `/ocm`, drag your mounts into the rows, then drag the icon at the top right onto your action bar. You need one free character macro slot.

The same files work in both games. The addon detects which one it's running in and shows only the rules that apply there.

## What the button does, in order

1. **In combat or indoors:** your class speed spell (Ghost Wolf, Aspect of the Cheetah, Travel Form, Divine Steed...), picked automatically for your class and spec.
2. **Holding Shift, Ctrl or Alt:** whatever is in that row: a mount, a spell or an item. On Retail that's handy for vendor or passenger mounts.
3. **Special zones (Retail):** zone-specific mounts, such as the Qiraji tanks in Ahn'Qiraj.
4. **Your own zones:** Locations tab, "Add zone". Pick your current zone, any zone by continent, or zones by type, such as all desert zones as one rule. You don't have to travel there first.
5. **Otherwise:** your mount. On Retail that's your Flying mount where you can fly and your Ground mount elsewhere.

## Features

### Everywhere

- **One click ends what's active:** clicking again dismounts you, cancels Ghost Wolf or Travel Form, or leaves a vehicle.
- **Mount rows:** drag mounts from the Mount Journal; several in one row are picked at random. "Summon Random Favorite Mount" works in the mount rows too.
- **Mounts you can't use are skipped:** wrong faction, not collected, or not usable by this character yet.
- **Characters that can't ride yet:** the mount rows are switched off and greyed out ("Can't ride yet"), and your speed spell becomes the button's default until the character learns to ride. Your settings come back as soon as it can ride.
- **Instant spells from a mount:** if the spell on Shift, Ctrl or Alt is instant for you (like Ghost Wolf with the right talents), holding that key while mounted casts it in one click. Spells with a cast time still just dismount you.
- **Shared or per-character settings:** settings are shared across your characters by default, and any character can switch to its own copy.
- **Each character sees only what it has:** with shared settings, a row can hold another class's spell (Ghost Wolf on your shaman, Blink on your mage), an item this character doesn't carry, or a mount it can't ride. Those stay saved for the characters that have them, but are hidden on the others and never go in their macro.
- **Zone rules without travelling:** "Add zone" on the Locations tab offers your current zone, every zone by continent, and zones by type (desert, forest and grassland, snowy, haunted...). "All desert zones" adds one rule that covers all of them. On Retail, zone types include every expansion's zones. Up to 5 zone rules.
- **Editing:** drag slots to move them, hold Ctrl to copy, right-click to clear. Every rule has an on/off switch.
- **Combat-safe:** the settings window closes during combat and reopens afterwards.

### Retail

<p>
  <img src="screenshots/retail-default-general.png" alt="Retail, General tab: Flying, Ground and Combat / indoors, and Shift, Ctrl and Alt" width="40%">
  <img src="screenshots/retail-default-locations.png" alt="Retail, Locations tab: Ahn'Qiraj, Undermine and Vashj'ir, and Your zones" width="40%">
</p>

- **Flying and Ground rows:** Flying takes only flying mounts, Ground takes only ground mounts, and modifier rows take anything. Where you can't fly, Ground takes over.
- **Dismount while flying (optional):** off by default, so a click in the air never drops you out of the sky.
- **Special zones:** Qiraji tanks in Ahn'Qiraj, the G-99 Breakneck in Undermine, and underwater mounts while swimming in Vashj'ir.
- **No-mount areas:** outdoors where mounting isn't allowed (Trading Post, Lorewalking areas), the button switches to your class speed spell, and back when you leave.

### Forever

<p>
  <img src="screenshots/forever-default-general.png" alt="Forever, General tab: one Mount row, Riding accessories with Carrot on a Stick, Combat / indoors, and Shift, Ctrl and Alt" width="40%">
  <img src="screenshots/forever-default-locations.png" alt="Forever, Locations tab: your own zones, with a Mulgore rule and a Desert zones rule holding The Desert Rose" width="40%">
</p>

- **One Mount row:** there's no flying, so a single Mount row is used everywhere.
- **Mount items:** the Mount row also accepts mount items dragged from your bags.
- **No special zones yet:** Ahn'Qiraj isn't open in Forever, so the Locations tab shows only your own zones. The Ahn'Qiraj row comes back once it opens.
- **Riding accessories:** drag gear that raises mount speed into this row, up to 6 pieces (Carrot on a Stick, spurred boots, Riding Skill gloves, The Desert Rose, and so on). Only gear whose tooltip mentions mount speed is accepted. Any slot works: trinkets (both slots), boots, gloves, rings and more. It's put on as soon as you're on your mount, and what you were wearing goes back when you dismount (or right after combat, if you dismount in combat). Pieces in the row go on in order, and gear you don't carry is skipped. The row starts with Carrot on a Stick.
- **Riding gear per zone:** drop riding gear into one of Your zones and it's worn only there, on top of the Riding accessories. For example, add "All desert zones" and put The Desert Rose in it. Zone types follow [Wowhead's Forever biome guide](https://www.wowhead.com/forever/guide/biomes-overview-guide).
- **Taking gear off:** a piece that went into an empty slot goes back to the bag slot it came from. If you changed a slot yourself while riding, the addon leaves it alone.

### EllesmereUI

<p>
  <img src="screenshots/retail-dark-general.png" alt="General tab with the EllesmereUI look (Retail)" width="40%">
  <img src="screenshots/retail-dark-locations.png" alt="Locations tab with the EllesmereUI look (Retail)" width="40%">
</p>
<p>
  <img src="screenshots/forever-ellesmere-general.png" alt="General tab with the EllesmereUI look (Forever)" width="40%">
  <img src="screenshots/forever-ellesmere-locations.png" alt="Locations tab with the EllesmereUI look (Forever)" width="40%">
</p>

*The One-Click Mount window with EllesmereUI: Retail, then Forever.*

- **Its own options section:** One-Click Mount gets a section in EllesmereUI's options, with the same General and Locations pages and a drag-to-bar button (`/ocm eui` opens it).
- **Matching look:** the One-Click Mount window uses EllesmereUI-style switches in your accent colour, and all text follows your EllesmereUI Global Font, live.
- **Optional:** without EllesmereUI, the addon uses the game's own look. It works the same in Retail and Forever.

## Slash commands

- `/ocm` opens the settings window.
- `/ocm eui` opens One-Click Mount's page in EllesmereUI's options.
- `/ocm debug` prints the button's current macro, for bug reports.
- `/ocm gear` shows what the riding gear swap sees (Forever), and `/ocm gear trace` logs each swap as it happens.
- `/ocm gearlog` shows the riding gear log (Forever): every mount, dismount, form change, flight path, combat change and gear swap, with what was in each slot. It's off by default: turn it on with the Riding gear log switch under Debug on the General tab, or `/ocm gearlog on` (`off` to stop). It's kept across reloads (newest 500 lines, in the SavedVariables file). `/ocm gearlog 100` shows more lines, `/ocm gearlog clear` empties it.

## FAQ

**Q: Why can't I auto-cast an extra speed buff, like Crusader Aura or a second movement spell, together with the mount?**
A: One click can only cast one spell that triggers the global cooldown. A second one would block or delay your mount or speed spell, so the button sticks to one.

**Q: Will moving into or out of one of my zones dismount me?**
A: No. Zone rules only change which mount the button picks, so the new mount is used the next time you mount. Special zones work the same way, with one catch: zone-locked mounts like the G-99 or the Qiraji tanks only work in their zone, so the game itself may dismount you when you leave it.

**Q: Can I put more than 4 mounts in a rule, or a flying mount in Ground (Retail)?**
A: Yes, through your Mount Journal favorites. Mark the mounts you want as favorites, then drop "Summon Random Favorite Mount" into the row. It picks from all your favorites, however many you have: in Flying it picks a flying favorite, and everywhere else (including Ground) it picks any favorite, flying mounts included.

## Reporting a bug

Found a bug? [Open an issue on GitHub](https://github.com/lurx/wow-addons/issues) with:
- what you clicked, where you were, and what happened
- the output of `/ocm debug`
- any Lua error text (turn errors on with `/console scriptErrors 1`)
- for riding gear problems, the output of `/ocm gear`

## Support

One-Click Mount is free. If you'd like to say thanks, you can [support me on Ko-fi](https://ko-fi.com/lurxie). There's also a "Support on Ko-fi" link in the addon window's footer.

## License

MIT, see [LICENSE](../LICENSE).
