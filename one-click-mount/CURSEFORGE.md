<!-- CurseForge project description. CurseForge has no API for descriptions, so paste this file into the project's Description (Markdown) by hand when it changes. -->

# One-Click Mount

**One action bar button that picks the right mount or movement spell for where you are.** Works in **WoW Retail (Midnight)** and **WoW Forever**, from the same download.

Type `/ocm`, drag your mounts into the rows, drag the button onto your action bar, and you're done.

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

- Separate **Flying** and **Ground** rows. Where you can't fly, Ground takes over.
- Optional **Dismount while flying**, off by default so a click in the air never drops you out of the sky.
- **No-mount areas** like the Trading Post: the button switches to your speed spell, and back when you leave.

## WoW Forever

- A single **Mount** row (no flying), which also takes mount items from your bags.
- **Riding accessories:** drag in gear that raises mount speed (Carrot on a Stick, spurred boots, Riding Skill gloves, The Desert Rose...). It's put on when you mount and your own gear comes back when you dismount, into the same bag slot.
- **Riding gear per zone:** drop gear into a zone rule to wear it only there. For example, The Desert Rose in "All desert zones".

## EllesmereUI Support

Optional. With EllesmereUI, One-Click Mount gets its own page in EllesmereUI's options (`/ocm eui`), and its window uses your accent colour and font.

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
