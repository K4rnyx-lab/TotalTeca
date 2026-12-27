# Connected drives

Under the tree (and on the Home screen) is the **Connected drives** panel, with the disks, USB drives, cards and CD/DVD drives connected right now. For each one you see the {{letter|name}}, the label, the media, the space and whether it is already in an open catalog.

## What you can do

- {{**One click** on a drive selects it (it is highlighted), as in Windows File Explorer. **Right-clicking** selects it and opens its menu with everything that can be done with it. **Double-clicking** does nothing: that way a drive is not read by accident.|**Tapping** a drive selects it (it is highlighted). **Touching and holding** it selects it and opens its menu (it comes up from the bottom) with everything that can be done with it.}}
- **Disk properties** (in the menu): label, media, file system, serial number and free space.
- With no catalog open (for example, on Home): **Add to a new catalog…** or **Add to a catalog I already have…** (choose among the recent ones or another file); the catalog opens and the drive is added.
- **Add to catalog…** if it is not there yet.
- **See in catalog** or **Update** if it is already there.
- **Eject** a CD/DVD or **Safely remove** a USB drive or USB disk {{(like the Windows icon)|(Android does not let apps eject: TotalTeca takes you to where it is done; see below)}}.
- In the menu: {{open in File Explorer, |}}add it again as a new drive or [compare with what is cataloged](#prestamos).
- With an **audio CD** in the drive, **Disc details in MusicBrainz…**: it looks up the disc and shows you the cover, the details and the tracks, to see them or [export them](#anadir) without adding anything. If it does not find it, you can search for it by hand. From that window you can also read it in the [quick session](#rapida).
- With a **movie DVD or Blu-ray** in the drive, **Movie details in TMDb…**: it looks up the movie by its title (taken from the disc label) and shows you its poster and details. See [Movie details in TMDb](#anadir).
- **Quick view: read it without adding it…**: reads it in the [quick session](#rapida).
- If it is already in an open catalog, also **Create a report of this drive…** (goes to Reports with it selected) and **Properties in the catalog** (the same as in the tree).
- **Look again** (the circular arrow) refreshes the list at once.

The panel can be collapsed with the arrow in its title.

## Step-by-step examples

**Adding a disk that is not in the catalog yet** (for example “USB Disk 2 TB”):

1. Open the catalog where you want to keep it.
2. In the panel, **{{right-click|touch and hold}}** “USB Disk 2 TB” and choose **Add to catalog…**.
3. Check the name and the group in the reading window (see [Adding and updating drives](#anadir)) and {{click|tap}} **Add**.
4. In the panel, the drive now says that it is already in the catalog.

**Updating a USB drive you have copied new things to:**

1. Connect it. In the panel (and in the notice at the top) you can see that it is already cataloged.
2. **{{Right-click|Touch and hold}}** it and choose **Update**.
3. TotalTeca reads it again and tells you what is new, changed and removed.

**Safely removing a USB drive:**

1. **{{Right-click|Touch and hold}}** it and choose **Safely remove** (for a CD or DVD: **Eject**).
2. {{When Windows allows it, it disappears from the panel and you can unplug it.|On Android, TotalTeca opens the **Storage** settings or the notification shade: tap the ˅ arrow of the drive's notification and then **Eject**. The drives that TotalTeca reads itself (NTFS or exFAT that Android does not mount, and CD/DVD drives) are released at once: you see “You can now safely remove …”.}}

## Order

With the panel’s sort button you choose:

- **{{Letter or path|Name}}**.
- **Free space** (from most to least).
- **Manual**: open the **padlock** and drag each drive by its ⠿ handle {{|with your finger }}to move it up or down. TotalTeca remembers the order (by serial number).

## Notices when connecting

When you connect a disk or insert a CD, a notice appears at the top of the window:

- If it is not in the catalog, with **Add to catalog…**.
- If it is already there, with **See in catalog**, **Add other folders…** and **Update**. If it has not been updated for a long time, it says so (“Not updated for 7 months”).
- If no catalog is open, with **Open catalog and add…** and **New catalog and add…**.
- If it is not in the catalog (or no catalog is open), also with **Quick view…**: it reads it in the [quick session](#rapida), to look at it or make a report without adding it to any catalog. The **Read** window opens with that disc already checked; {{click|tap}} **Read**.
- With an audio CD, also with **Details in MusicBrainz…**, and with a movie DVD or Blu-ray, with **Details in TMDb…** (as in the panel menu).
- **{{Right-clicking|Touching and holding}}** the notice shows the same menu as in the panel.

The notices stay until you close them with the X or remove the disc. {{Cloud drives (such as Google Drive for desktop) and empty disc drives do not give notices.|Empty disc drives do not give notices.}} You can turn the notices off and choose the “not updated” time in [Options](#opciones).

If a disk is **almost full**, the panel marks it.

::: tactil
## On Android

- USB drives, disks and disc drives are connected with an **OTG adapter** (USB-C or micro-USB). Spinning disks and CD/DVD drives need more power than the device gives: connect them to a **powered USB hub** or use a Y cable. If a drive or a disk disconnects and comes back by itself when it spins up, TotalTeca tells you that it is probably short of power.
- The first time, TotalTeca asks for the **All files access** permission (on Android 5 to 10, the storage one) to be able to read the drives. Without it, the panel says so and has a button to grant it.
- Android does not give the letter and, on some devices, not the label either: drives appear as **SD card**, **USB storage** or with their label. TotalTeca still recognizes them by their **serial number**, the same as on Windows, so a drive cataloged on the computer is recognized on the phone and the other way round.
- **NTFS** or **exFAT** drives that Android cannot read and **CD, DVD and Blu-ray drives** are read by TotalTeca itself: Android first asks whether you allow TotalTeca to access the USB device. See [Adding and updating drives](#anadir).
- When you connect a drive, some tablets open their file manager on top of TotalTeca. With the **Return to TotalTeca when a drive is connected** option of the **Theme and notices** menu (up to Android 9), TotalTeca comes back to the front if it was on screen. See [Options](#opciones).
:::
