One-Click Mount 1.0.2 for WoW Retail (Midnight) and WoW Forever.

**Fixed in 1.0.2**
- Riding accessories (Forever): Carrot on a Stick could still show as "Wrong" right after logging in or `/reload`. Right after login the game can give back an item's tooltip before its "Equip:" line is there, and the addon kept that early "not riding gear" answer for the whole session. It now checks again instead of remembering a "no", and Carrot on a Stick, the Riding Crop and The Desert Rose are always recognised.
- `/ocm gear` now prints the tooltip text the addon sees for any riding gear it doesn't recognise, to help with bug reports.

**Fixed in 1.0.1**
- Riding accessories (Forever): a piece of riding gear, such as Carrot on a Stick, could show as "Wrong" when the game hadn't loaded the item's details yet. The addon now waits for the item to load before checking it, and the row updates on its own.

**About One-Click Mount**
One action bar button that picks the right mount or movement spell for where you are.

**Install:** download `OneClickMount-1.0.2.zip`, unzip it, and put the `OneClickMount` folder in your AddOns folder: `World of Warcraft/_retail_/Interface/AddOns/` or `World of Warcraft/_forever_/Interface/AddOns/`. The same files work in both games. Then type `/ocm`, drag your mounts into the rows, and drag the icon at the top right onto your action bar. You need one free character macro slot.

**Everywhere**
- In combat or indoors, the button casts your class speed spell (Ghost Wolf, Aspect of the Cheetah, Travel Form, Divine Steed...), picked for your class and spec.
- Shift, Ctrl and Alt rows hold any mount, spell or item.
- Mount rows: drag mounts from the Mount Journal. Several mounts in one row are picked at random, and "Summon Random Favorite Mount" works too.
- One click ends what's active: it dismounts you, cancels Ghost Wolf or Travel Form, or leaves a vehicle.
- Your own zone rules: "Add zone" offers your current zone, any zone by continent, or zones by type (desert, snowy, haunted...), with no travelling needed. Up to 5 zone rules.
- Settings are shared across characters, or kept per character. Each character sees only the spells, items and mounts it can use.
- Characters that can't ride yet get their speed spell until they learn to ride.
- Drag slots to move them, hold Ctrl to copy, right-click to clear. Every rule has an on/off switch.

**Retail**
- Flying mounts where you can fly, Ground mounts elsewhere. Dismounting in mid-air is optional and off by default.
- Special zones: Qiraji tanks in Ahn'Qiraj, the G-99 Breakneck in Undermine, underwater mounts in Vashj'ir.
- Where mounting isn't allowed outdoors (Trading Post, Lorewalking areas), the button switches to your speed spell.
- Zone types include every expansion's zones.

**Forever**
- One Mount row, which also takes mount items from your bags.
- Riding accessories: drag gear that raises mount speed (Carrot on a Stick, spurred boots, Riding Skill gloves, The Desert Rose...). The addon puts it on once you're mounted and puts your own gear back when you dismount. Pieces in empty slots go back to the bag slot they came from.
- Riding gear per zone, for example The Desert Rose in desert zones only. Zone types follow Wowhead's Forever biome guide.

**EllesmereUI Support**
- One-Click Mount gets its own section in EllesmereUI's options (`/ocm eui`), with matching switches in your accent colour and your EllesmereUI font.

---

## Support & Feature requests
Found a bug or have a suggestion? Open an issue at https://github.com/lurx/wow-addons/issues with what happened, the output of `/ocm debug`, and any Lua error.
