# Organizing the catalog

This section explains, step by step, how to arrange what you have cataloged: create groups, rename, move, copy, merge, delete, undo and drag. **None of this touches your disks**: it only changes the catalog. And the catalog file does not change until you {{click|tap}} **Save**{{ (Ctrl+S)|}}.

## Groups

Groups are like folders for arranging your drives: for example “Music”, “Backups” or “PC games”. A group can have other groups inside.

### Creating a group

1. In the tree on the left, {{click|tap}} the **catalog name**.
2. {{Click|Tap}} **New group** on the toolbar{{ (or press **Ctrl+G**)|}}. To create it inside another group, **{{right-click|touch and hold}}** that group and choose **New group inside…**.
3. Type the name, for example “Photos”, and {{click|tap}} **Create**.
4. You will see the new group in the tree, with a folder icon.

To remove it: {{**Ctrl+Z**|**↶**}} (undo) or {{right-click|touch and hold}} → **Delete group…**.

### Ungrouped drives

Drives that are not in any group appear together under **Ungrouped**. {{Right-clicking|Touching and holding}} “Ungrouped” gives you:

- **Move all to a group…**: you choose the group (for example “Hard disks”) and they all go there.
- **Copy or move all to another catalog…**.
- **Delete all from the catalog…** (it always asks first).

## {{The right-click menu|The menu (touch and hold)}}

**{{Right-click|Touch and hold}}** a group, a drive, a folder or a file and you will see what you can do with it. What cannot be done at that moment is shown in gray.

{{![Menu of a drive](capturas/menu.png)|![Menu of a drive](capturas/android/tableta-menu.png)}}

- On a **drive**: Update drive, Compare with what is cataloged, Copy / Cut / Paste, Rename, Move to another group, Merge with another drive, Copy or Move to another catalog or group, Delete drive from catalog, Tags, Rating, Lend, Location, Check for report, Create a report of this and Properties. If it is an audio CD, also **Disc details in MusicBrainz…**: if it is in the drive it looks it up by the disc and, if not, with the MusicBrainz details stored when it was added; you see the cover, the details and the tracks, and they can be exported. If it is a movie DVD or Blu-ray, **Movie details in TMDb…** (see [Movie details in TMDb](#anadir)).
- On a **group**: New group inside, Add drive to this group, Find duplicates in this group, Rename, Move to another group, Copy or move to another catalog or group, Delete group and Properties.
- On a **folder or a file**: Open, Copy path, Rename, Comment and alternative names, Tags, Rating, Check for report, Create a report of this and Properties. On a folder with audio files, also **Find the disc in MusicBrainz…** (see [Finding in MusicBrainz the album of a folder of MP3s](#anadir)); on a folder with videos or a video file, **Find the movie in TMDb…**; on an e-book or comic, or a folder that has them, **Find the book…** (see [Book and magazine details](#anadir)).

Tags and Rating are explained in [Tags, stars and notes](#marcas); Lend and Location, in [Loans and locations](#prestamos).

## Renaming

::: pc
1. Choose the drive, group, folder or file (one click).
2. Press **F2**, or click **once** again on the name already selected (as in Windows File Explorer), or right-click → **Rename…**.
3. The name becomes editable on the same row. Type the new one, for example “Photo disk 2025”, and press **Enter**.
4. To leave it as it was, press **Esc** while typing. If you had already changed it, **Ctrl+Z**.
:::
::: tactil
1. Touch and hold the drive, group, folder or file and choose **Rename…**.
2. The name becomes editable on the same row. Type the new one, for example “Photo disk 2025”, and tap ✓ (done).
3. To leave it as it was, tap outside the name without changing it or press **Back**. If you had already changed it, **↶**.
:::

## Moving to another group

1. {{Right-click|Touch and hold}} the drive (or the group) → **Move to another group…**.
2. In the window, choose the destination group, for example “Backups”, or **Ungrouped**, and accept.
3. The drive now appears inside that group.

It is undone with {{**Ctrl+Z**|**↶**}}. Groups are moved whole, with their subgroups and drives.

## Copying or moving to another catalog or group

It is used to move drives, folders or groups from one catalog to another (or to another group in the same one).

1. {{Right-click|Touch and hold}} the drive → **Copy to another catalog or group…** or **Move to another catalog or group…** (on a group: **Copy or move to another catalog or group…**).
2. Choose the **catalog**: this one, another open one, another saved one or a new one.
3. Choose the destination **group** (or create a new one).
4. The box **Remove … from the source (move)** decides whether it is moved (checked) or copied (unchecked).
5. {{Click|Tap}} **Copy** or **Move**.

When you copy a **folder** to a group, it becomes a **new drive** with the folder’s name. If there is already a drive with the same name in the destination, you choose **Merge with the existing one**, **Rename to “Name (2)”** or **Cancel**.

## Copy, cut and paste

It works {{just like in Windows File Explorer|as in any file manager}}, with groups, drives and folders.

**Example: copying the drive “Blue USB drive” to the “Copies” group.**

1. {{Click|Touch and hold}} “Blue USB drive” in the tree or in the list{{.| and choose **Copy**. To move it instead of copying it, choose **Cut**.}}
::: pc
2. Press **Ctrl+C** (or right-click → **Copy**). To move it instead of copying it, use **Ctrl+X** (**Cut**).
:::
3. {{Click|Touch and hold}} the “Copies” group. The catalog, “Ungrouped”, a drive or folder of that group, or even another open catalog also work.
4. {{Press **Ctrl+V** (or right-click → **Paste**)|Choose **Paste**}}.
5. TotalTeca **always asks** before pasting: accept to paste or {{click|tap}} **Cancel** to do nothing.
6. You will see the copy inside “Copies”. If the copy ends up next to the original, it is called “Blue USB drive (2)”.

If where you paste there is already **another** drive with that name, you choose **Merge with the existing one**, **Rename to “Name (2)”** or **Cancel**. If you paste a drive into its **same group**, merging it with itself is not offered: you choose **Rename to “Name (2)”** or **Cancel**. **Loose files** are not copied (TotalTeca tells you).

::: pc
While you are typing in a text box, Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+Z and Ctrl+Y act on the text, not on the catalog.
:::

## Merging two drives

Useful when you have the same disk cataloged twice, or two parts of something you want to see as a single drive.

**Example: merging “Photos 2024 (copy)” with “Photos 2024”.**

1. {{Right-click|Touch and hold}} “Photos 2024 (copy)” → **Merge with another drive…**.
2. A tree opens with all the open catalogs (the name of each one in bold), their groups, drives and folders. The source drive is shown in gray. Expand what you need with **▸**.
3. {{Click|Tap}} “Photos 2024” (or one of its folders, if you want the contents to go there). At the top you can read **From:** and **To:** with the full path: check that it is what you want.
4. {{Click|Tap}} **Merge**.
5. Folders with the same name are merged into one; if a file is in both, the most recent one is kept; the rest is added.
6. Afterwards you can delete “Photos 2024 (copy)” so that only one remains.

It is undone with {{**Ctrl+Z**|**↶**}} (all at once).

## Deleting from the catalog

1. {{Choose what you want to remove and press **Del** (or right-click → **Delete…**)|Touch and hold what you want to remove and choose **Delete…**}}.
2. **It always asks first**. Read the notice and {{click|tap}} **Delete** or **Cancel**.
3. When deleting a **group**, you choose **Delete only the group** (its drives move up a level) or **Delete the group and its drives**.

It is only removed from the catalog: **your disks and files are not touched**. If you make a mistake, {{**Ctrl+Z**|**↶**}}.

## Comment and alternative names

1. On a file or folder, {{right-click|touch and hold}} → **Comment and alternative names…**.
2. Type a comment (“Movie watched in 2023”) and, if you want, alternative names (for example “The Godfather” for “El Padrino.mkv”).
3. {{Click|Tap}} **OK**.

The search will also find the file by those names.

## Properties

1. {{Choose something and press **Alt+Enter** (or right-click → **Properties**)|Touch and hold something and choose **Properties**}}.{{| On a phone it opens full screen.}}
2. You will see all its details: size, dates, serial number, free space, media, tracks of a CD, audio and video details…
3. If there is a **cover** (audio CD or song with MusicBrainz details), it stays fixed on the left and the details on its right, in one or two columns depending on the width of the window{{| (on a phone held upright, the cover on top and the details below)}}; the track list goes in its own column. Without an Internet connection, a gray disc is shown instead of the cover.
4. Close it with **Close**{{ or with **Esc**| or with **Back**}}.

::: pc
**Copying a detail.** All the text can be selected, including the names of the details: {{click|tap}} at the beginning of the text, drag to the end and release; then **Ctrl+C**. {{Double-click|Tap}} selects a word and **Ctrl+A**, the whole window. When you paste it, each detail goes on its own line with its name and value separated by a tab (in Excel, each one in its own column); only the text is copied, without colors or bold.

**Moving around the window.** If not everything fits (with a small program window; if it fits, there is nothing to move), use the mouse wheel, the bar on the right or **drag from an empty space** without text (the margins, the space between rows or the cover): the contents move with the mouse. Dragging **over text** selects it. To move the whole window aside, drag it by its **title** (see [Moving a window](#ventana)).
:::
::: tactil
**Copying a detail.** All the text can be selected: touch and hold a word, adjust the selection with the handles and tap **Copy** (or **Select all**). When you paste it, each detail goes on its own line with its name and value separated by a tab; only the text is copied, without colors or bold.

**Moving around the window.** If not everything fits, slide your finger over the window; while it moves you see the bar on the right.
:::

**Saving the cover.** Under the cover is the **Save cover…** button (an Internet connection is needed):

1. {{Click|Tap}} **Save cover…**.
2. Choose the **size**: **Medium** (500 pixels), **Large** (1200 pixels) or **Original** (just as it is in MusicBrainz; it can be very large).
3. Choose the **format**: **JPG** (takes little space) or **PNG** (no quality lost when converting it; takes more space).
4. {{Click|Tap}} **Save…**, choose the folder and the name (it suggests “Artist - Album (Large).jpg”) and {{click|tap}} **Save**.
5. “Cover saved in…” appears at the bottom. If there is no connection, TotalTeca tells you and nothing is saved.

![Properties of a drive](capturas/propiedades.png)

## Repairing garbled names

Some catalogs brought from CD Bank have names with broken accents, such as “SÃ©nÃ©gal” instead of “Sénégal” or “Track â€“ 1” instead of “Track – 1”. TotalTeca fixes them without having the disks connected:

1. {{Right-click|Touch and hold}} the **catalog name** (the first row of the tree) and choose **Repair garbled names…**.
2. TotalTeca searches groups, drives, folders, files and alternative names. If it does not find any, it says so and changes nothing.
3. If it finds them, a list appears with each name: **Where** it is, **What it is**, how it is **Now** and how it **Will be**. The **Certain** column says **Yes** if the fix is certain or **Likely** (in red) if a letter was missing and TotalTeca has put the most likely one.
4. They all come checked. Uncheck the ones you do not want to change ({{click|tap}} the row or its checkbox). You can type in **Filter** to see only some, use **Check all** / **Uncheck all**, or **Uncheck the “Likely” ones** to leave only the certain ones. With **Export** you get the list as a report.
5. {{Click|Tap}} **Repair N names…** and confirm with **Repair**.
6. “N names repaired” appears at the bottom with the **Undo** button. {{**Ctrl+Z**|**↶**}} also leaves everything as it was. The catalog does not really change until you **save** it.

## Undo and redo

- {{**Ctrl+Z** undoes the last change in the catalog; **Ctrl+Y** (or Ctrl+Shift+Z) redoes it. Also with the **arrows** on the toolbar: when you hover the mouse over them they say what will be undone.|**↶** (at the top) undoes the last change in the catalog and **↷** redoes it. Touching and holding the arrow shows what will be undone.}}
- It does not ask, as in Word: a notice appears at the bottom (“Undone: “Create the group “Photos”””) with the **Redo** button (and, after redoing, **Undo**).
- The **last 20 actions** of each open catalog can be undone, even after saving.
- What is done at once (adding a drive with its new group and its MusicBrainz details, copying a whole group, merging, combining catalogs, deleting several things…) is undone at once.

## Sorting

1. Above the tree, {{click|tap}} the **Sort** menu.
2. Choose how groups and drives are sorted: **Name** (alphabetical), **Size**, **Date**, **Type** (media) or **Manual** (the order you set by dragging).
3. The tree is re-sorted at once and the program remembers it.

When sorting by name, **numbers go by their value**, everywhere (tree, lists, Search, reports…): “USB drive 2” goes before “USB drive 10”, and “1”, “01” and “001” go together, as in Windows File Explorer.

Shortcut: a {{click|tap}} on the title of a tree column (**Name**, **Size**, **Date** or **Media type**) sorts by it. The ▾ arrow next to the title shows that this is the chosen order. **Another {{click|tap}} on the same title reverses it** (Z-A, smallest first, oldest first…) and the arrow changes to ▴{{, as in Windows File Explorer|}}. Choosing an order in the **Sort** menu puts it back in the normal direction.

## Dragging (the padlock)

So that nothing is moved by accident, dragging is **locked** by default.

::: pc
Dragging has two uses: **on its own, it only changes the order**; **with the Shift key held down, it moves or copies** to another place. That way nothing is moved to another group by accident.

1. {{Click|Tap}} the **padlock** above the tree to open it. Each row shows a **⠿ handle** on the left.
2. **To change the order**: press on the row’s handle and, without releasing, take it to another row **on the same level** (a group among groups, a drive among the drives of its group, a catalog among the open catalogs). A blue line shows where it will land: on the top half of the row, before; on the bottom half, after. Release the button: it stays there, without asking. The tree order changes to **Manual** by itself (**Sort** menu), so that it stays as you left it.
3. **To move or copy to another place**: do the same, but **hold down the Shift key** while you drag and when you release. If you pass over a closed branch, it expands after a moment (as in File Explorer). Release:
   - **On another group**, on “Ungrouped” or on the catalog: TotalTeca asks whether you want to move it there (or, with a drive, **Move**, **Copy** or **Cancel**). **Cancel** changes nothing.
   - **On another open catalog**: you choose **Copy**, **Move** or **Cancel**. If there is already a drive (or a group) with that name there, it offers **Merge with the existing one** or renaming it.
   - A **folder** can only be dragged with Shift: it becomes a new drive in the group or catalog where you drop it.
4. When you finish, {{click|tap}} the padlock again to lock it.

Everything done by dragging is undone with **Ctrl+Z**.
:::
::: tactil
With your finger, dragging is used to **change the order** and to **move or copy** to another place:

1. Tap the **padlock** above the tree to open it. Each row shows a **⠿ handle** on the left. With the padlock open, touching and holding a row no longer opens its menu: it picks the row up to move it.
2. **To change the order**: touch and hold the row (the handle or the name) until it lifts and, without raising your finger, take it to the edge of another row **on the same level** (a group among groups, a drive among the drives of its group, a catalog among the open catalogs). A blue line shows where it will land. Lift your finger: it stays there, without asking. The tree order switches to **Manual** by itself (**Sort** menu).
3. **To move or copy to another place**: do the same, but drop it **in the middle** of another group, of “Ungrouped”, of the catalog or of another open catalog. TotalTeca asks whether you want to move it there (or, with a drive, **Move**, **Copy** or **Cancel**). **Cancel** changes nothing. A **folder** becomes a new drive where you drop it.
4. When you finish, tap the padlock again to lock it.

Everything done by dragging is undone with **↶**.
:::
