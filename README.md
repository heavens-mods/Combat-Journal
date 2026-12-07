# Combat Journal

Track your fights in Project Eclipse. Open a report after a campaign fight, then browse your fight history, lifetime stats, and trends from the dojo.

## Install

Install the ZIP through **Mods → Install ZIP** and choose **Apply & Restart**. This development build targets Project Eclipse **1.2.1**.

## Fight reports and history

In the campaign, select **Fight stats** below the results controls. The button slides up after four seconds. If you skip the tally animation, **OK** can appear first.

The **gold trophy** in the dojo side menu opens **All-time stats**. Eclipse shows extra dojo buttons after the story tutorial.

- **All** combines Campaign and Underworld. Choose **Underworld** or **Campaign** to see just that mode’s totals, reports and charts. Both modes are recorded regardless of the selected tab.
- **Online** shows an availability message. Eclipse 1.2.1 does not provide online match results or replay access to mod Lua.
- **Clean hits / contacts** counts your non-blocked contacts out of all registered contacts, including blocks. Whiffs do not register a contact.
- With **No Idle Guard 1.0.2 or later** set to **Melee blocks: Off**, new campaign reports show **Melee landed / attempted**. A move counts once when its attack window opens. A landed move counts once even if it hits repeatedly. Misses count as attempts. Ranged and magic projectile launches are outside this metric. The combined view uses clean hits per contact when it includes Underworld fights, so both modes use the same metric. Old reports keep their original numbers.
- **First clean hit** shows which side broke through first and when.
- The card also shows the outcome, mode, rounds played, profile weapon type, best displayed combo, best style, critical hits, incoming near misses and active time. Average damage dealt and taken are shown per round. **100% HP** represents one standard health bar.
- **Fight history** opens on the latest ten saved reports. Use the arrows to browse older and newer pages. **Damage trends** switches the charts on the current page between hits and combos and damage dealt and taken per round. Each chart title shows the mean of the values on that page. Fights without data for a metric show a dash and are excluded from its mean. Gold bars mark wins and red bars mark other results. Select a fight number to see its report.

## Saves and compatibility

Eclipse writes the journal and its individual fight reports to the current campaign’s `.esav` file. Upgrading from a development build preserves the lifetime totals and readable reports. Older individual reports roll out when the archive fills. All-time totals keep accumulating.

Training Room, base dojo sparring, tutorials and Versus do not generate reports in this build.

The interface follows the game language. Combat Journal supports Simplified Chinese, English, French, German, Italian, Japanese, Korean, Portuguese, Romanian, Russian, Spanish and Turkish.

## Screenshots

### Dojo shortcut

![The gold trophy button that opens Combat Journal in the dojo](https://raw.githubusercontent.com/heavens-mods/Combat-Journal/3cafe8b22aa9ed8cd9f1f0111613b7cceed08946/docs/screenshots/dojo-shortcut.png)

### All-time stats

![Lifetime win rate, combat records, and round averages](https://raw.githubusercontent.com/heavens-mods/Combat-Journal/3cafe8b22aa9ed8cd9f1f0111613b7cceed08946/docs/screenshots/all-time-stats.png)

### Fight history

![Damage dealt and taken per round across ten saved fights](https://raw.githubusercontent.com/heavens-mods/Combat-Journal/3cafe8b22aa9ed8cd9f1f0111613b7cceed08946/docs/screenshots/fight-history.png)

### Last fight

![A campaign fight report showing melee accuracy, first hit, and damage](https://raw.githubusercontent.com/heavens-mods/Combat-Journal/3cafe8b22aa9ed8cd9f1f0111613b7cceed08946/docs/screenshots/last-fight.png)
