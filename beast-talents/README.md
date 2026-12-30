# Beast Talents

Turns the Beast Training window in WoW Forever into a talent tree for your pet. Every rank of a skill is a square at the pet level it needs, and only the skills your pet's family can learn are shown.

Created by Lurx.

> **In development.** This is a dev build. The tree opens in the game, but training a rank from it hasn't been confirmed yet.

## How it works

- Cast **Beast Training** with your pet out and the tree opens in place of Blizzard's window.
- Each skill shows the ranks your pet has and the next one: the lowest it doesn't have. If that one is out of reach but a higher one can be trained, it shows that one. The small arrow under a square shows all ranks of the skill, and folds them again.
- Expanded, a skill's ranks are in one line with arrows from rank to rank. The further down a square is, the higher the pet level it needs. The number in its corner is that level.
  - **Green frame:** can be trained now. Pets can skip ranks, so more than one can be green.
  - **Gold frame:** your pet has this rank.
  - **Grey frame:** not available now. Hover to see why. The darkest ones need a higher pet level, or you haven't learned them yet.
- The number on each branch is the training points your pet has spent there.
- Under the training points: your pet's exact happiness, with marks where it turns Content and Happy, and its loyalty. A green arrow means it's gaining loyalty, a red one that it's losing it. No arrow means it isn't changing.
- Click a green rank to add it, like a talent. It gets a small plus, and its cost is taken off the points shown. Right-click it to take it back.
- **Train** teaches your pet everything you added. The number on the button is how many abilities that is.
- Pets can skip ranks, and a rank's cost covers the ones below it. So you add one rank per ability, the highest you want.
- `/beast` opens the tree anywhere, to look around without training.

## Where to learn a rank

Every skill except Growl and the passives is learned by taming a beast that has them. For a rank you haven't learned, the addon lists the beasts that teach it, with their level, family, zone and the spot where most of them are.

- In the Pet tab, pick the rank. The list is on the right, use the mouse wheel for more.
- In the Beast Training window, hover the rank's square for a table of them.
- A red level means the beast is still too high for you to tame.
- Beast names are in English.

The list comes from [Tamed!](https://github.com/moody/Tamed) 2.3.0 by moody (MIT license, included in `Beasts.lua`). You don't need Tamed installed, but it does more: every pet family, map pins, and a finder for your level.

When you learn a rank, the game's own chat line ("You have learned a new spell: ...") also shows on screen for a second. If that was during a fight, it shows once more when the fight is over.

## The Pet tab

Hunters also get a **Pet** tab in the Talents window, next to Primary and Secondary. It shows the same tree, with your pet's current ranks and points.

- Training still needs Beast Training. **Open Beast Training** at the bottom of the tab casts it for you, and the normal tree opens with the ranks you added.
- The tab always wears the Talents window's look.
- Turn it off with **Show a Pet tab in the Talents window** in the options.

## The zone tracker

Click **Show zone tracker** at the bottom of the Beast Talents window, or turn on **Track pet abilities in this zone** on the **Zone Tracker** page of the options, to get a list next to the quest tracker: the abilities you haven't learned yet that a beast in your current zone teaches, for every pet family and not just your pet's.

- Each ability shows its icon, the pet families that can use it, and up to three beasts you can tame, with their level and where most of them are. Hover it for all of them.
- It only lists beasts up to your own level. The last line says how many more abilities come from beasts above it.
- Click the header to fold the list, drag it to move it.
- The X on the header hides the tracker, also when its position is locked. The same button brings it back.
- A list longer than **Max height** scrolls with the mouse wheel, also in combat. The bar on the right shows where you are.
- Click the pet icon on the header to choose whose abilities it shows, remembered for each character:
  - **All pet types**
  - **All stabled pet types**, with your current pet. This is what you start with.
  - **Specific pet:** one of your pets, by name.
  - **Current pet**, also while it's dismissed. You start with this one if your stable is empty.
- Hover the stable icon on the header for the stable masters your faction can use in this zone, with their town and coordinates. If there are several, the closest to you is green, except on a flight path. If there's none, it shows the zone with the closest one on this continent.
- Click the Beast Training icon next to it to cast Beast Training and open the tree, even if you kept Blizzard's window in the options. Without a pet out it opens the tree for browsing. In combat it says "Available after combat".
- An ability leaves the list when you learn it, or a higher rank of it. In cities and zones with nothing for you it says so. **Hide when there's nothing to learn** in the options hides the tracker there instead.
- Sonic Blast stays listed until you've learned it with the addon on, or have opened Beast Training with a bat out. The game doesn't tell addons about that one any other way.

The same page sets how it looks:

- **Tracker:** its max height and width, lock or reset its position, hide it in combat or in dungeons and raids, or put its look back to how it came.
- **Background:** opacity, color, and a border with its own size and color.
- **Header:** its style, text size and color (custom, class color, or EllesmereUI's accent).
- **Text:** font, outline, two text sizes, and a color each for abilities, pet types, beasts and coordinates. Fonts shared by other addons (LibSharedMedia) are in the list.
- **Layout:** growing down from the header or up from it, icon size and spacing.
- **Content:** icons, pet types, coordinates, how many beasts per ability, and whether to list or count the ones above your level.

## For EllesmereUI's data bars

Beast Talents has two segments for the bars, the mini tracker and your pet's status. Add a **Broker Plugin** segment for each one you want.

### Mini tracker

The zone's abilities as a row of icons on a data bar, next to the Beast Training and stable master icons. It works with the zone tracker on or off.

1. In EllesmereUI's settings, open DataBars and add a **Broker Plugin** segment to a bar.
2. Under **Plugin**, pick **Beast Talents**.

- Hover an icon for the same details as in the zone tracker.
- Click the pet icon to choose whose abilities it shows. The zone tracker shares that choice.
- Click the Beast Training icon to open the tree. In combat it's dimmed and says "Available after combat".
- The bar draws the segment, so placement, size, visibility, profiles and Unlock Mode are the bar's own. Text Scale sizes the icons. **Show Icon** is the Beast Training icon, **Show Text** the rest.

### Pet status

Pick **Beast Talents: pet status** under **Plugin**. It shows a smiley and a bar for your pet's happiness, its loyalty with an arrow while that goes up or down, a purple bar for its experience, and a food icon. Hover the food for what your pet eats, the purple bar for the exact experience, and the rest for the details.

- A pet at your own level can't gain experience until you level up. The purple bar is then full and darker.
- The happiness bar shows the same amount as the one in the window. On another addon's data bar, move the mouse over the segment once first: until then it only shows the third for your pet's mood.
- Move the mouse over it once if the bars don't have the size of the text, for example after changing the bar's Text Scale.
- Without a pet out it says so. The food icon stays for your current pet.

Other addons that show LibDataBroker sources can list both.

## Looks

- By default the tree looks like Blizzard's Talents window.
- With EllesmereUI loaded, it wears EllesmereUI's look instead, with your theme, font and accent colour. Switch it off with **Use the EllesmereUI look** in the options. The change shows right away.
- The options are under **Options** in the window, `/beast options`, Esc > Options > AddOns, and in EllesmereUI's own settings.

## What starts expanded

**When the tree opens, show** in the options sets what you see first:

- **My pet's ranks and the next one** (default)
- **All ranks of trainer-taught abilities**: Growl and the passives
- **All ranks of abilities I can train now**: any ability with a rank your pet can train right away
- **All ranks of every ability**

What you expand or collapse by hand lasts until you close the tree. Turn on **Remember my last view** to keep it, separately for each pet family. Picking another starting view clears what was remembered.

## Good to know

- The game doesn't let addons train pets. So your click on **Train** is passed on to Blizzard's window, which stays open underneath: for each rank you added, the addon clicks its row and then Blizzard's Train button. Up to 7 abilities go in one press.
- If something you added stays untrained, press **Train** again. **Show Blizzard's list** brings out the original list, and training there always works.
- Ranks hidden by the Filter in Blizzard's list can't be trained from the tree.
- Pick any of the 18 families in the dropdown to look at its tree. When you call a pet, its own tree comes up.
- A cost marked "about" or "probably" isn't confirmed. Beast Training shows the real one.
- The tree closes in combat and comes back afterwards.
- On Retail the addon does nothing, because Beast Training doesn't exist there.

## Commands

- `/beast` opens or closes the tree.
- `/beast auto` switches between the tree and Blizzard's window for Beast Training.
- `/beast options` opens the options.
- `/beast test` shows a sample of the on-screen message for a learned rank.
- `/beast debug` prints what the addon sees, for bug reports.

## Install

Copy the `BeastTalents` folder into `World of Warcraft/_forever_/Interface/AddOns/`, then start the game. When updating, restart it too: `/reload` misses new files.

## Reporting a bug

[Open an issue on GitHub](https://github.com/lurx/wow-addons/issues) with what you clicked, the output of `/beast debug`, and any Lua error text.

## Support

Beast Talents is free. If you'd like to say thanks, you can [support me on Ko-fi](https://ko-fi.com/lurxie).

## Updating the beast list

From this folder, with a checkout of Tamed: `python3 -I tools/beasts.py <Tamed checkout> <version> <commit>`.

## License

MIT, see [LICENSE](../LICENSE). The beast data is © moody, and the stable masters are © Shagu, both also MIT.
