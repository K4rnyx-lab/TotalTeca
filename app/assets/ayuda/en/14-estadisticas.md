# Statistics

Charts of the active catalog: how much you have of each type, on which media, from which years and which drives take up the most.

## Seeing them, step by step

1. {{Click **Statistics** on the module bar at the top|Tap **Statistics** on the module bar (on a phone, under **More**)}} (or {{right-click|touch and hold}} the catalog → **Statistics…**).
2. {{Click|Tap}} **Calculate**. In a large catalog it may take a few seconds.
3. At the top, choose whether the charts count **Files** or **Size**.
4. In **Sections**, leave checked only the ones you are interested in (for example, uncheck “Years” and “Groups”).
::: pc
5. Hover the mouse over a bar to see its exact value.
:::
{{6|5}}. To go back to the catalog, {{click|tap}} **Close** or **← Back to catalog**{{ (or press **Esc**)| (or press **Back**)}}. What was calculated stays for next time.

**Example: how much space music takes on each media type and which years it is from.**

1. In **Which files**, type “*.mp3 *.flac *.m4a” (or any filter as in [Search](#buscar): “-*.tmp”, “*.mp?”…).
2. {{Click|Tap}} **Calculate** (or **Recalculate**{{, or press **Enter** in the field|}}).
3. **Only: *.mp3 *.flac *.m4a** appears at the top: everything you see counts only those files. Drives that have none of them do not appear in media types, groups or largest drives.
4. If you change what is written, a notice reminds you that you need to recalculate to see it.
5. To see everything again, {{click|tap}} the field’s **X** and **Recalculate**.

The statistics report comes out with the filter used to calculate what you see (and it says so under the title).

## What is shown

- **Totals**: groups, drives, folders, files and size.
- **By file type**: video, music, images, documents (including texts and code), archives, programs and others.
- **Extensions** with the most files and with the most size.
- **By media type**: hard disk, USB drive, CD, DVD, Blu-ray…
- **By group** and **by modification year**.
- **Largest drives**.

![Statistics screen](capturas/estadisticas.png)

At the top you choose whether the charts count **files** or **size**.

Below, in **Sections**, check or uncheck the sections you want to see (Totals, File types, Extensions, Media types, Groups, Years and Largest drives). The program remembers what you choose. At least one always stays checked: the last one cannot be removed. {{Hover the mouse over a bar to see its exact value.|The exact figures appear in the report.}} The colors can also be told apart easily with color blindness.

A drive that is in two groups counts in both.

Statistics **are not calculated automatically**: when you enter, {{click|tap}} **Calculate**. What was calculated stays even if you go to another screen and come back, until you {{click|tap}} **Clear** or calculate again.

- **Calculate** (or **Recalculate**, if there is already data): calculates them with what the catalog has now. If the catalog has changed since last time (for example, you have added drives), a notice appears at the top so that you calculate them again.
- **Clear** removes what was calculated from the screen.
- **Create report…** (see below) saves in a table the sections you have checked, sorted as on the screen (by files or by size), with their figures and percentages.

## Creating the statistics report, step by step

1. Check the sections you want at the top and choose **Files** or **Size**.
2. {{Click|Tap}} **Create report…**, choose the format and {{click|tap}} **Create report…** again.
3. Choose the folder and the file name, for example “Home statistics”.
4. When it finishes, TotalTeca offers to **open the report** or **the folder** where it is.

What each format contains:
- **Word**, **LibreOffice Writer**, **RTF** and **Web page (HTML)**: the **same charts as on the screen** (the ring of file types, the bars, the year columns and the total cards), each one under the title of its section, and below them their figures in the table. The charts always come out in light colors, even if you use the dark theme, so that they are easy to read when printed.
- **Text**: a bar made of characters on each row (**Chart** column). The longest bar in each section is the one with the most files or size.
- **Excel**, **LibreOffice Calc** and **CSV**: only the figures, so that you can do calculations or make your own charts with them.
