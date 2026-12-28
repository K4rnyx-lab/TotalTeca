<!-- solo tactil -->
# TotalTeca on Android

TotalTeca for Android does almost everything the Windows version does, adapted to your finger. Here is what is specific to Android.

## Installing it

1. Download the **.apk** file from the TotalTeca page on GitHub (**Releases** section).
2. Open it on the device. Android asks for permission to install apps from that app (the browser, **My Files**…): grant it.
3. If **Play Protect** says it does not know the app, tap **More details** → **Install without scanning**. TotalTeca is not on Google Play.
4. To update it, install the new APK over it: catalogs and settings are kept.

It works from **Android 5.0** onwards, on phones and tablets.

## Permissions

- **All files access** (on Android 5 to 10, **Storage**): to read the USB drives, cards and disks you connect and to save the backups. It is requested the first time it is needed.
- **Camera**: only to **Take a photo** of a disc, a movie, a book or a game. It is requested when you tap that button; with **Camera with all its modes** it is not needed.
- **USB device**: Android asks every time you connect a CD/DVD drive or a disk that TotalTeca reads itself (NTFS or exFAT that Android does not mount).

If you refused a permission and Android no longer asks, TotalTeca offers **Open settings** to grant it there.

## Catalogs in the cloud

Catalogs (.tteca) and CD Bank catalogs (.cba) are opened with the Android file picker. It shows the memory, the card and the clouds you have installed and signed in to: **Google Drive**, **OneDrive**, **Dropbox**, **MEGA**, **Box**…

1. Tap **Open catalog** and, in the picker, tap the ☰ menu to choose the cloud.
2. Choose the file. TotalTeca makes a copy on the device and works with it.
3. When you tap **Save**, the copy goes back to its place in the cloud. A notice says that the cloud is uploading it: with a poor connection it can take a few minutes.

To create a new catalog or use **Save as**, the picker only shows the clouds whose app lets you save new files (Google Drive and Dropbox do; OneDrive, for now, does not). A catalog that is already in OneDrive opens and saves without problems.

**Save as**, reports and exports (CD Bank, loans…) also ask where to save them, with the same picker. In the lists (Recent, Open…) you can see where each catalog comes from: “Google Drive”, “On this device”…

## USB drives, disks and disc drives

- They are connected with an **OTG adapter** (USB-C or micro-USB).
- Spinning hard disks, large SSDs and CD/DVD drives may need more power than the device gives: use a **powered USB hub** or a Y cable. If a drive or a disk disconnects and comes back by itself when it starts, TotalTeca tells you.
- Android reads FAT32 and exFAT on almost all devices, but **NTFS** not on many (for example, on Android 5). What Android does not mount is read by TotalTeca itself: disks and USB drives in **NTFS** or **exFAT** and **CD, DVD and Blu-ray drives** (audio CDs, movie DVDs, data and game discs).
- Drives are recognized by their **serial number**, the same as on Windows: what was cataloged on the computer is recognized on the phone and the other way round.
- Android does not let apps safely remove a drive: TotalTeca takes you to **Storage** or to the notification shade, where **Eject** is. What TotalTeca reads itself is released at once.

More details in [Connected drives](#conectadas) and [Adding and updating drives](#anadir).

## The screen

- **Phone**: one panel at a time. The modules are on the bottom bar (**Home**, **Catalog**, **Search**, **Reports** and **More**, with Duplicates, Statistics, Loans, **Theme and notices** and Help). In landscape, on the left. The catalog has three tabs: **Tree**, **Contents** and **Drives**.
![The catalog on a phone, with its tabs and the module bar at the bottom](capturas/android/movil-catalogo.png)

- **Tablet**: the module column on the left and the tree and the list side by side, as on Windows.
- **Touching and holding** opens the menu of each item (it comes up from the bottom).
- **↶** and **↷**, on the top bar, undo and redo.
- **System bars**: in **Theme and notices** you choose full screen (the default) or keep the status bar, the navigation bar or both visible. See [Options](#opciones).

## The Back button

**Back** removes the check marks, turns off **Select**, goes up a level in the catalog and closes windows and menus. When there is nothing left to do, it goes back to **Home**. On Home, the first **Back** says “Press Back again to exit” and the second one (within 2 seconds) exits; if there are unsaved changes, it asks first.

## Backups

When you save, the previous version is kept in the device memory, in **Documents/TotalTeca/Copias de seguridad** (you can see it with **My Files** or any file manager). If TotalTeca has no permission for that folder, they go to **Android/data/es.k4rnyx.totalteca/files**. See [Catalogs](#catalogos).

## The PDF manual

This same text, with screenshots, is in the **TotalTeca 2026 Manual for Android** in PDF. To get it: in the Help window, tap the PDF button (at the top, next to the X), choose where to save it (Downloads, Google Drive…) and open it with any PDF reader. It is also on the TotalTeca page on GitHub, next to the APK.
