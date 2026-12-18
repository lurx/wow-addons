One-Click Mount
===============

One action bar button that picks the right mount or movement spell for where
you are. For WoW Retail (Midnight) and WoW Forever: the same files work in
both, and the addon shows only the rules that apply in the game you're in.

Install
-------
1. Unzip so you have a folder called "OneClickMount".
2. Put it in your game's AddOns folder:
   Retail:  World of Warcraft/_retail_/Interface/AddOns/
   Forever: World of Warcraft/_forever_/Interface/AddOns/
3. Start the game (or /reload).

Getting started
---------------
- Type /ocm (or Esc > Options > AddOns > One-Click Mount).
- Drag mounts from the Mount Journal (Shift+P) into the rows.
- Drag the icon at the top right ("Drag to your bar") onto your action bar.
  It's a character macro, so you need one free character macro slot.

What the button does, in order
------------------------------
1. In combat or indoors: your class speed spell (Ghost Wolf, Aspect of the
   Cheetah, Travel Form, Divine Steed, ...), picked automatically.
2. Holding Shift / Ctrl / Alt: whatever is in that row (mount, spell, item).
   On Retail that's handy for vendor or passenger mounts.
3. Special zones (Retail): Ahn'Qiraj, Undermine and Vashj'ir.
4. Your own zone rules (Locations tab > Add zone: current zone, any zone
   by continent, or zones by type, like all deserts).
5. Otherwise: your mount (on Retail, Flying where you can fly, else Ground).

Everywhere
----------
- Clicking again dismounts you, cancels Ghost Wolf / Travel Form, or leaves
  a vehicle.
- Several mounts in a row = picked at random. "Summon Random Favorite Mount"
  also works in the mount rows.
- Characters that can't ride yet: mount rows are greyed out and your speed
  spell becomes the default until they learn to ride.
- Instant spells on Shift / Ctrl / Alt can be cast straight from a mount.
- Settings are shared across characters, or per character if you switch.
- Each character sees only what it has: another class's spells, items it
  doesn't carry and mounts it can't ride stay saved but hidden.
- Drag a slot to move it, hold Ctrl when you let go to copy, right-click to clear.
- Each rule has an on/off switch.
- The settings window closes during combat and reopens afterwards.

Retail
------
- Flying and Ground rows; Ground takes over where you can't fly.
- Optional "Dismount while flying" (off by default).
- Special zones: Ahn'Qiraj, Undermine (G-99), Vashj'ir (underwater).
- Where mounting isn't allowed outdoors, the button uses your speed spell.

Forever
-------
- One Mount row, used everywhere (no flying).
- Mount items can be dragged from your bags into the Mount row.
- Riding accessories: drag gear that raises mount speed (Carrot on a
  Stick, spurred boots...) into this row. It's worn while you ride, and your
  own gear comes back when you dismount.
- Riding gear dropped into one of Your zones is worn only in that zone
  (e.g. The Desert Rose in "Desert zones").
- No special zones yet: Ahn'Qiraj isn't open in Forever, so the Locations
  tab shows only your own zones.

Reporting a problem
-------------------
Open an issue on GitHub: https://github.com/lurx/wow-addons/issues
Please include:
- what you clicked, where you were, and what happened
- the output of /ocm debug
- any Lua error text (turn errors on with: /console scriptErrors 1)
