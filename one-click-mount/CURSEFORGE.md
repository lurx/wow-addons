<!-- CurseForge project description. CurseForge has no API for descriptions, so paste this file into the project's Description (Markdown) by hand when it changes. -->

# One-Click Mount

**One action bar button that picks the right mount or movement spell for where you are.** Works in **WoW Retail (Midnight)** and **WoW Forever**, from the same download.

Type `/ocm`, drag your mounts into the rows, drag the button onto your action bar, and you're done.

![Retail, General tab](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/retail-default-general.png) ![Forever, General tab](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/forever-default-general.png)

## What the button does, in order

1. **In combat or indoors:** your class speed spell (Ghost Wolf, Aspect of the Cheetah, Travel Form, Divine Steed, Sprint...), picked automatically for your class and spec.
2. **Holding Shift, Ctrl or Alt:** whatever you put in that row: a mount, a spell or an item.
3. **Special zones (Retail):** Qiraji tanks in Ahn'Qiraj, the G-99 Breakneck in Undermine, underwater mounts in Vashj'ir.
4. **Your own zones:** give any zone, or a whole type of zone, its own mounts.
5. **Otherwise:** your mount. On Retail, your flying mount where you can fly and your ground mount everywhere else.

Click again to get off: it dismounts you, cancels Ghost Wolf or Travel Form, or leaves a vehicle.

## Features

- **Drag and drop:** drag mounts from the Mount Journal, spells from your spellbook and items from your bags. Several mounts in one row are picked at random, and "Summon Random Favorite Mount" works too.
- **Instant spells from a mount:** if the spell on a modifier key is instant for you (like Ghost Wolf with the right talents), holding that key while mounted casts it in one click.
- **Characters that can't ride yet:** the mount rows lock, and your speed spell becomes the button's default until the character learns to ride.
- **Shared or per-character settings:** shared across your characters by default. Each character only sees what it has: another class's spells, items it doesn't carry and mounts it can't ride stay hidden.
- **Zone rules without travelling:** "Add zone" lists your current zone, every zone by continent, and zones by type (desert, forest and grassland, snowy, haunted...). Add "All desert zones" as a single rule. On Retail, zone types include every expansion's zones.
- **Combat-safe:** the settings window closes in combat and reopens afterwards.

## Retail

![Retail, General tab: Flying, Ground, Combat / indoors and modifiers](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/retail-default-general.png) ![Retail, Locations tab: Ahn'Qiraj, Undermine, Vashj'ir and your zones](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/retail-default-locations.png)

- Separate **Flying** and **Ground** rows. Where you can't fly, Ground takes over.
- Optional **Dismount while flying**, off by default so a click in the air never drops you out of the sky.
- **No-mount areas** like the Trading Post: the button switches to your speed spell, and back when you leave.

## WoW Forever

![Forever, General tab: Mount, Riding accessories, Combat / indoors and modifiers](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/forever-default-general.png) ![Forever, Locations tab: your zones, including a Desert zones rule](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/forever-default-locations.png)

- A single **Mount** row (no flying), which also takes mount items from your bags.
- **Riding accessories:** drag in gear that raises mount speed (Carrot on a Stick, spurred boots, Riding Skill gloves, The Desert Rose...). It's put on when you mount and your own gear comes back when you dismount, into the same bag slot.
- **Riding gear per zone:** drop gear into a zone rule to wear it only there. For example, The Desert Rose in "All desert zones".

## EllesmereUI Support

Optional. With EllesmereUI, One-Click Mount gets its own page in EllesmereUI's options (`/ocm eui`), and its window uses your accent colour and font.

![General tab with EllesmereUI](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/retail-dark-general.png) ![Locations tab with EllesmereUI (Forever)](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/forever-ellesmere-locations.png)

![One-Click Mount's page in EllesmereUI's options](https://raw.githubusercontent.com/lurx/wow-addons/main/one-click-mount/screenshots/retail-ellesmere-general.png)

## FAQ

**The button won't go on my bar, or chat says my macro slots are full.**
The button is a character macro, so it needs one free character macro slot. Delete or move a character macro, then type `/ocm` and drag the icon at the top right again.

**What do "Wrong" and "Skipped" on a slot mean?**
"Wrong" means the thing in that slot doesn't belong in that row, such as a ground mount in the Flying row. "Skipped" means this character can't use it, for example a mount of the other faction. Skipped entries stay saved for your other characters.

**I put Ghost Wolf on Shift on my shaman. Will my mage see it?**
No. With shared settings, each character only sees and uses what it has. Your mage gets the rest of the row and the shaman keeps Ghost Wolf.

**The special zones are empty. Is that a bug?**
No. Each empty row has a sensible default: a random Qiraji tank in Ahn'Qiraj, the G-99 in Undermine, and the Vashj'ir Seahorse (or any underwater mount) in Vashj'ir. Drop mounts in only if you want something else.

**Will clicking in the air drop me out of the sky?**
Not unless you want it to. "Dismount while flying" is off by default.

**Does the riding gear always come off again? (Forever)**
Yes. When you dismount, your own gear goes back on. A piece that went into an empty slot goes back to the bag slot it came from. If you dismount in combat, the swap waits until combat ends. If you change that slot yourself while riding, the addon leaves it alone.

**Can I use different gear in different zones? (Forever)**
Yes. Add a zone rule (for example "All desert zones") and drop the gear into it. It's worn only there, on top of the Riding accessories row.

**Chat says "Unknown macro option".**
That comes from a macro, not from One-Click Mount's own settings. Type `/ocm debug` to print One-Click Mount's macro and compare. Usually the message comes from another macro on your bars with a missing comma, like `[combatexists]` instead of `[combat,exists]`.

**Does it work with Bartender, Dominos or ElvUI bars?**
Yes. It's a normal macro, so any action bar can hold it.

## Commands

- `/ocm`: open the settings
- `/ocm eui`: open the EllesmereUI page
- `/ocm debug`: print the button's macro (for bug reports)
- `/ocm gear`: show what the riding gear swap sees (Forever)

## Bugs and feedback

Open an issue on GitHub: https://github.com/lurx/wow-addons/issues
Please include what happened, the output of `/ocm debug`, and any Lua error (turn them on with `/console scriptErrors 1`).

## Support

One-Click Mount is free. If you'd like to say thanks: https://ko-fi.com/lurxie
