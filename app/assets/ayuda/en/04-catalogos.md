# Catalogs

A catalog is a **.tteca** file with the list of your drives. You can have several (for example, one for home and another for work) and open several at once.

## Creating a new catalog

1. {{Click **New catalog** (on Home or on the toolbar) or press **Ctrl+N**|Tap **New catalog** (on Home or on the top bar)}}.
2. Choose {{the folder where it will be saved|where it will be saved (the device memory, the card or a cloud such as Google Drive, OneDrive or Dropbox)}} and type the name, for example “Home disks”. The .tteca extension is added automatically.
3. {{Click|Tap}} **Save**. The catalog appears in the tree, empty and with its name in bold.
4. Now you can [add drives](#anadir) or [create groups](#organizar).

## Opening a catalog

1. {{Click **Open catalog** or press **Ctrl+O** and choose the .tteca file.|Tap **Open catalog** and choose the .tteca file in the Android picker: in the memory, on the card or in a cloud (Google Drive, OneDrive, Dropbox, MEGA… if you have its app installed and signed in).}}
2. If you already have another one open, TotalTeca asks:
   - **Open it alongside the open ones**: both appear in the tree.
   - **Close the open ones and open only that one**.
   - **Cancel**: nothing is opened.
   If you check **Don’t ask again**, next time it will do the same without asking (this is changed in [Options](#opciones)).
3. While it opens, a bar shows the progress.{{| A catalog from a cloud is first copied to the device; when you save, the copy goes back to its place.}}

**Recent** (the clock button, or the “Recent catalogs” tab on Home): the last catalogs used. From that menu you can remove the ones that no longer exist or empty the list (it asks for confirmation).

## Saving

- **Save**{{ (Ctrl+S)|}}: writes the changes to the file of the active catalog.{{| If it was opened from a cloud, it sends it back there and tells you that the cloud is uploading it (with a poor connection it can take a few minutes).}}
- **Save as**{{ (Ctrl+Shift+S)|}}: saves a copy with another name or in another folder; from then on you work with that copy, as in Word.
- **Dated copy** (on the toolbar and on the catalog’s {{right-click |}}menu, **Save as a dated copy…**): the same as Save as, but it suggests the same name with today’s date, in the same folder.

While you work, TotalTeca uses a copy in the {{Windows|device}} temporary folder: **the catalog file only changes when you {{click|tap}} Save**. In the tree, a catalog with pending changes shows “unsaved”.

When you close the program or a catalog with changes, it asks “Save the changes to …?”:

- **Save**: saves and closes.
- **Don’t save**: closes and loses the changes made since the last time you saved.
- **Save as a dated copy…**: saves the changes in a new copy (see below) and closes; the original catalog stays as it was.
- **Cancel**: closes nothing and you keep working.

## Keeping the original catalog

If you want to keep a catalog just as it is (for example, before making many changes), save the changes in another file with **Dated copy**:

1. Make the changes you want in the catalog, for example “Disks”.
2. {{Click|Tap}} **Dated copy** on the toolbar (or {{right-click the catalog|touch and hold the catalog}} → **Save as a dated copy…**).
3. The save window opens with the name **“Disks (12-12-2026).tteca”**, in the same folder as the original. You can change the name or the folder.
4. {{Click|Tap}} **Save copy**. The notice “Copy saved to…” appears at the bottom.
5. “Disks.tteca” stays **as it was**; from now on you work in the copy (its name appears in the tree).

If you already made a copy that day, it suggests “Disks (12-12-2026) (2).tteca”. If you make a copy of a copy, it changes the date instead of adding another one.

The same can be done when closing: in the question “Save the changes to …?”, {{click|tap}} **Save as a dated copy…**.

At startup, TotalTeca reminds you of this in the **Keep your original catalogs** window. So that it does not appear again, check **Don’t show again** and {{click|tap}} **Got it**. To make it appear again: **Theme and notices** button ({{top right|at the bottom of the module column, or under **More** on a phone}}) → check **Remind me at startup how to keep the originals**. CD Bank files (.cba) are never changed.

## The .tteca format

Catalogs are always saved compressed, in a single format (.tteca), so that they take little space and open and save quickly (compression uses all the processor cores). The search index is not saved: it is rebuilt when opening, in tenths of a second. When saving a large catalog a progress bar appears.

## Backups

Every time you save, the previous version is kept as a backup. By default **the last 2** are kept; you can choose between none and 3 in the [Options](#opciones) menu.

::: pc
- In the portable version, backups are saved in the “Copias de seguridad” folder next to the program.
- In the installed version, in “Documents\TotalTeca\Copias de seguridad”.
:::
::: tactil
- On Android, backups are saved in the device memory, in “Documents/TotalTeca/Copias de seguridad” (you can see them with **My Files** or any file manager). If TotalTeca has no permission for that folder, they go to “Android/data/es.k4rnyx.totalteca/files”.
:::

(The folder keeps its Spanish name, “Copias de seguridad”, in both languages.)

To recover a backup:

1. {{Click|Tap}} **Open catalog** and go to the “Copias de seguridad” folder.
2. Choose the backup (its name has the date and time) and open it like any catalog.
3. If it is the one you want, {{click|tap}} **Save as** and save it with the name you want (or over the damaged catalog).

## Several catalogs open

All open catalogs appear in the tree, each with its name in bold. The one you are using is the **active** one: {{click|tap}} any row of another catalog to switch to it. Search, Duplicates, Statistics and Loans work with the active catalog; “Your selection” reports can combine several.

With the **padlock** open you can change the order of the catalogs by dragging them{{| (touch and hold the row and move it with your finger)}}. At startup, TotalTeca reopens the ones that were open (you can turn this off in [Options](#opciones)).

## Collections (.ttcol)

A **collection** stores the list of catalogs you have open so you can open them all at once another day (for example, “Home” with three catalogs and “Work” with another two).

To create a collection:

1. Open the catalogs you want to keep together, for example “Home disks”, “Photos” and “Music”.
2. {{Right-click one of them (or the empty space of the tree)|Touch and hold one of them}} → **Save the open catalogs as a collection…**.
3. Type the name, for example “Home”, choose where the **.ttcol** file is saved and {{click|tap}} **Save**.

To open it another day: **Open collection…** on Home{{ (or in the empty space of the tree)|}} and choose “Home.ttcol”; the three catalogs open. On Home, the **Recent collections** tab keeps them handy.

- The collection **does not copy** the catalogs: it only points to their .tteca files, and each catalog is still saved in its own. If they are on the same USB drive as the collection, it finds them even if the drive letter changes.
- If a catalog is missing (moved, deleted or on a disconnected disk), it tells you and you choose **Remove it from the collection** (or **Remove them from the collection**, if more than one is missing) or **Leave it as it is**.

## Combining catalogs

**Combine catalogs…** ({{right-click a catalog or the empty space of the tree|touch and hold a catalog}}) joins several open catalogs into one:

1. Check **which catalogs** are combined.
2. Choose **where**: in a new catalog or in one of them (the others do not change).
3. Choose **how**: **Each catalog as a group** (with its name and everything it has inside) or **Merge their groups** (groups with the same name are merged; a repeated drive becomes “Name (2)”).
4. If you want, check **Close the source catalogs when finished** (their files are not touched).

The result stays unsaved until you {{click|tap}} Save.

## {{Right-click on|The menu of}} a catalog

- **Paste** what was copied or cut (see [Organizing the catalog](#organizar)).
- **Rename catalog…**: changes the file name.
- **Save as a dated copy…** (see [Keeping the original catalog](#catalogos)).
- **Combine catalogs…** and **Save the open catalogs as a collection…**.
- **Close catalog**.
- **Delete…**: {{sends the catalog file to the Recycle Bin|closes the catalog and removes it from TotalTeca, with its copy on the device (the original in Drive, My Files… is not deleted: if you want, delete it from its app)}}, after **two** confirmations.
- **Properties**{{ (Alt+Enter)|}}: {{path|where it is}}, size, dates and totals.
