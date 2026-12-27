# Import from CD Bank and export to CD Bank

TotalTeca reads **CD Bank Cataloguer** catalogs (.cba) with their groups, drives, folders, files, dates and comments, and it can also create .cba files to open them in CD Bank.

1. {{Click|Tap}} **Import CD Bank**{{ (Ctrl+I)|}} and choose the .cba file.
2. If you already have a catalog open, TotalTeca asks whether you want the data **into a new catalog** or **added to the open catalog**.
3. For a new catalog, choose where to save it and with what name.
4. Wait until it finishes. You can **cancel**: if you cancel, nothing is left half done.

When it finishes, a summary is shown (groups, drives, folders and files) and the catalog stays open and already saved.

## If a catalog with that name already exists

You may have imported that same .cba before. TotalTeca asks what to do:

- **Cancel**: nothing is imported.
- **Add the data anyway**: they are added to that catalog (if they were already there, they will be repeated).
- **Replace it**: the old catalog goes to the Recycle Bin and a new one is created with the data from the .cba.

## What is brought in and what is not

- Groups and subgroups are brought in, and the drives with their contents, sizes, dates and comments.
- Also the location, barcode, price and code of each drive, the alternative names of the files, the people and the loans (CD Bank “from” loans appear as **It is lent to me**).
- What TotalTeca does not keep separately goes to the drive notes, on a line of its own: the **copies** (“Ejemplares en CD Bank: …”) and the **extra groups** (“También en los grupos de CD Bank: …”). These lines are always written in Spanish. Do not delete them if you later want to export to CD Bank again: that way they go back to their place.
- Some dates do not exist in CD Bank: in [Properties](#organizar) they appear as “No date (imported from CD Bank)”.
- Your .cba file is not modified.
- If a name comes out with broken accents (“SÃ©nÃ©gal”, “â€“”…), fix it with [Repair garbled names](#organizar).

## Export to CD Bank

It is used to move one or several TotalTeca catalogs to CD Bank. CD Bank works with one catalog at a time, so **each catalog is saved in its own file**, with the same name and “(CDBANK)” at the end.

**Example: moving “My disks” to CD Bank.**

1. Go to **Home** and, at the very bottom, {{click|tap}} **Export to CD Bank…**.
2. In the “Export to CD Bank” window check **My disks**. The open and recent catalogs are listed; if the one you want is not there, {{click|tap}} **Choose another catalog…**. You can check several.
3. In **Where to save them**, leave **Each one next to its catalog** or choose **In another folder…**.
4. {{Click|Tap}} **Export**. If the file already existed, TotalTeca asks: **Replace** (the previous one goes to the Recycle Bin), **Another name…** (“Save as” opens with a free name suggested, for example “My disks (CDBANK) (2).cba”) or **Cancel**.
5. When it finishes, the window says where “My disks (CDBANK).cba” is, how many groups, drives, folders and files it has and what has not been carried over to CD Bank. **Show in folder** opens File Explorer on that file.

Your TotalTeca catalogs do not change. If an open catalog has unsaved changes, it is exported just as you see it.

### Opening it in CD Bank

1. In CD Bank, first save what you have: **File → Archives → Save to archive**.
2. Open the exported file: **File → Archives → Open from archive** and choose “My disks (CDBANK).cba”. CD Bank replaces what it had loaded with that catalog.
3. To go back to yours, use **Open from archive** to open the file you saved in step 1.

### What goes to CD Bank and what does not

- Groups and subgroups are carried over, the drives (name, label, serial number, file system, notes, location, barcode, price and code), the folders and files with their sizes and dates, the first alternative name of each file, the people and the loans (**It is lent to me** goes as a “from” loan).
- The copies and extra groups noted in the notes (“Ejemplares en CD Bank: …”, “También en los grupos de CD Bank: …”) become copies and extra groups again.
- CD Bank does not have, and therefore does not receive: tags, ratings, audio and video details, comments on folders and files, alternative names of folders and drives, the contact and notes of people or the descriptions of locations. Letters that CD Bank cannot write (other alphabets, emojis, some symbols) come out as “?”. When it finishes, TotalTeca says how many of each.
- If a name or text changes, {{click|tap}} **See which…** in the result window: the list shows **Where** it is, **What it is** (file, folder, drive, notes…), how it is **In TotalTeca** and how it ends up **In CD Bank**. You can filter it, export it with **Export** and, if you want, change those names in TotalTeca and export again.
- Drives that are not in any group go to the “Ungrouped” group, because in CD Bank every disc is in a group.
