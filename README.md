# PvP Alt Tracker

**1.0.0** · by Karvel · WoW Retail · Midnight Season 2

Track PvP ratings, daily wins, weekly quests and gear costs across your alts. Built for 12.1.7.71586, Interface 120107. No libraries or other addons required.

## Install

1. Exit WoW. Extract the PvP Alt Tracker release ZIP into `World of Warcraft\_retail_\Interface\AddOns\`.
2. Check for exactly one `PvPAltTracker\PvPAltTracker.toc` under AddOns. Enable **PvP Alt Tracker** on the character screen.
3. Log in on each alt. Visit the PvP quest giver and open the personal bank once per character. Switch specs to populate separate Shuffle and Blitz ratings. Log out normally to save.

| Command | Action |
| --- | --- |
| `/pvat` | Toggle the window. Opens on Overview. |
| `/pvat refresh` | Request updated PvP data and rescan the current character. |
| `/pvat debug` | Print build, season, reset times, daily sources, raw rated flags, weekly IDs, stock and gear diagnostics. |
| `/pvat demo` | Enter or leave a disposable 24-alt example. Edits, layout and prices stay separate. Live event collection continues. |

## Use

**Settings** opens **Options > AddOns > PvP Alt Tracker**. Choose a section on the left to edit its settings on the right. **General** switches between Blizzard (default), Custom and [EllesmereUI](https://github.com/EllesmereGaming/EllesmereUI/blob/main/SKINNING_API.md). The latter requires EllesmereUI with third-party skins enabled. The selected theme covers column headers, row backgrounds, highlights and progress bars across the tracker. EllesmereUI uses your chosen UI font, panel and accent colours. The window falls back to Blizzard when unavailable. Settings in demo mode are temporary.

**Shown Columns** controls Overview, Daily Wins and Weekly Activities. Choose **Balance** or **Needed** for each currency. Honor and Bloody Tokens can also be hidden. Needed subtracts eligible credits and the current balance. Honor Needed covers settings only and excludes optional reagent purchases.

**Overview** displays PvP iLvl. Hover for equipped iLvl, both timestamps and last visit. Visit each alt to populate missing values. Conq Needed is the default for Conquest. Gear shows Conquest ownership and Jeweler's Settings left to buy. Hover numbers for their source or breakdown. Group headings are static tabs. Click the column labels below them to sort, right-click a name to add it to **Favourites** or hide it, and use **Settings > General** to bring them back. Drag the title, resize from the bottom right, wheel through rows and use the upper arrows for more columns in a narrow window.

**Activities** has two buttons centred in the top row. **Daily Wins** groups Unrated / Random and Rated queues. **Weekly Activities** shows objectives and hand-ins. Green means Done. Yellow means a daily win is open or a quest is ready to hand in. Red means a quest is offered or in progress. Unknown and unavailable cells keep the normal row background. Click a daily cell to correct it until reset or restore automatic tracking. `Unranked` means no games or rounds played in that bracket this season, `0` is recorded zero, `?` is unresolved and `-` is unavailable. `Win?` means a win was observed and credit is unconfirmed. An asterisk on a daily marks a correction. Totals exclude unavailable activities and give the unresolved count separately. Enshrouded quests occupy one unrated and one rated slot. Each cell shows the recorded variant. The extra PvP bonus event is excluded unless a sign or quest confirms it for that character. Only hand-ins for **Current** count toward the weekly total.

**Previous** adds a column for each kind of unfinished weekly carried by a visible character. Hide a weekly in Shown Columns to hide it for both periods. Hover for details, including any additional older variants. A trailing `?` marks progress saved before reset and awaiting a fresh log. The column disappears once the last carryover is turned in, abandoned or removed from the log.

Retail provides no general quest acceptance date. If the tracker first sees a single quest after reset, it assumes Current until a different current variant is confirmed. Multiple undated variants remain unresolved on hover. The tooltip labels inferred carryovers. For a preview, open `/pvat demo` and select **Activities > Weekly Activities**.

**Gear** opens from any character. Hover over **PvP iLvl** for the character's precise equipped and PvP averages. Each item has its own level beside Equipped and Best owned. Wide windows also show the known seasonal PvP scaling level. Hover for both in compact mode. A question mark means the current level is unavailable. Log in on each alt and reopen its bank to refresh older records.

Click a target to change it, require a new instance, override the unit cost or reset to Auto. Hover over gear to see its detected type and evidence. Click an owned piece to pin or unpin it. Gear types and sockets are detected automatically. Auto accepts Conquest, PvP tier and qualifying PvP crafts. Keep follows the equipped slot. A pin follows an exact item GUID. Separate plans use the last visited spec. Choose your weapon layout above the slots.

**Sockets** tracks the necklace, both rings and every other equipped piece. Hover the gem total for the slots with empty sockets. A piece with multiple sockets shows how many are filled. The separate armour count covers head, wrists and waist. Only those slots can increase Jeweler's Settings and Honor Needed.

Hover **Conq Gear**, **Plan** and the three earnings figures for ownership, completion and itemized shopping lists. Gross slot prices precede credits. Craft overrides are Heraldry units. Trinkets default to Medallion then Insignia. Select the Fury Battleaxe explicitly for its special exchange. A partial amount needs review. A socket asterisk means defer until the replacement is equipped. Only carried resources are credited. Bank gear uses its last accessible snapshot.

## Evidence and limits

| Check | Evidence | Verify in game |
| --- | --- | --- |
| Random BG, Epic BG, Skirmish | Direct API daily flags | Reset timing |
| Brawl | API win flag and availability | Special events and lockout |
| 2v2, 3v3, RBG, Blitz | Active bracket flag, inferred rated field, observed wins | Shared reward lockouts and ninth return |
| Shuffle | Server bracket flags only | Actual daily threshold. No round heuristic |
| Weekly Activities | Offer, quest log and hand-in APIs | Rotation and prerequisites per alt |
| Equipment, bags, bank | Item GUIDs, item IDs, scaling bonuses and unique groups | Converted tier, alternate spec eligibility and bank refresh |
| Settings and gems | Socket counts, gem IDs, links and structured tooltips | Crafted and converted item eligibility, multi-socket gear and gem updates |
| Prices | Seasonal data, carried stock and editable targets | Current vendor costs and Fury exception |

You can correct daily wins until reset and adjust planned purchases. Unverified items are flagged in the gear estimate. A changed season flags historical rows and suspends scans for an unsupported catalog. Once supported, a new visit archives the previous snapshot and flags retained plans for review. Preferences are account-wide in `PvPAltTrackerDB`.

Functional references were [PvP HUB](https://www.curseforge.com/wow/addons/pvp-hub) and [EnjoyPvPTracker](https://www.curseforge.com/wow/addons/enjoypvptracker).

## In-game checks

1. Run `/pvat demo`. Sort the 24 characters, favourite one, switch themes and resize the window. Hover over rows and check that names and ratings stay visible.
2. In **Activities**, check the daily colours and try a manual correction. Under **Weekly Activities**, Cinder's 8/12 Shuffle progress belongs under **Previous** and stays out of the current total.
3. Open Cinder's **Gear**. The crafted weapon requires 10 Heraldry. With four held, the remaining six cost 1,050 Conquest. The balance of 425 leaves 625 to earn. Check for 3/5 gems, 2/3 armour pieces socketed and zero settings to buy.
4. Exit demo with `/pvat demo`. Compare ratings, currency, item levels and sockets against the character and PvP panels. Open the personal bank, switch alts and reload to check saved data.
5. After a first win, a weekly hand-in and a reset, compare the tracker with the game. Use `/pvat debug` to check the recorded sources and reset times. Check that an unfinished weekly moves to **Previous** if the game keeps it in the log.

## Development and releases

The repository root is the addon root. [PvPAltTracker.toc](PvPAltTracker.toc) loads the [Lua modules](src/) in order. For a local build from the repository root, run the following commands.

```sh
python -m pip install --target .luaenv lupa==2.9 PyYAML
python tests/run.py
python package.py
```

The tests run in separate Lua 5.1 VMs. The build compares the files selected by [.pkgmeta](.pkgmeta) with the manifest, checks the ZIP layout and verifies all bytes and CRCs. The local build uses [VERSION](VERSION) and produces `PvPAltTracker-1.0.0.zip` for the first release.

For [CurseForge automatic packaging](https://support.curseforge.com/support/solutions/articles/9000197281-automatic-packaging), link the repository and configure the webhook for tagged releases. Keep credentials out of the repository. The first release tag is `1.0.0`. CurseForge replaces `@project-version@` in the TOC with the pushed tag. Check that the published ZIP contains a single `PvPAltTracker/` folder with the TOC and `src/`.
