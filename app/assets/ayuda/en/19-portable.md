<!-- solo pc -->
# Installing, the portable version and where everything is stored

TotalTeca 2026 can be used in two ways, with the same programs and features: **installed** on the PC or as the **portable version**, without installing anything. Both include everything they need (also the Visual C++ libraries) and run on 64-bit Windows 10 and 11.

## Installing TotalTeca

1. Open the installer, **TotalTeca 2026 1.1 - Instalador (Windows 64 bits).exe** (the file name is in Spanish, but the installer also speaks English).
2. If Windows says **“Windows protected your PC”**, click **More info** and then **Run anyway**. It appears because the program has no digital signature (signatures cost money), not because anything is wrong with it.
3. First, the installer asks for its language (**Español** or **English**), with the Windows language already selected. Choose one and click **OK**: the whole installer appears in that language and the Start menu gets the manual and the Readme in that language. The program’s language is chosen separately, the first time you open it; that window already has the one you chose in the installer selected.
4. Choose who it is installed for:
   - **Install for me only (no administrator)**: it doesn’t ask for permission. It suggests the folder **%LOCALAPPDATA%\Programs\TotalTeca 2026**.
   - **Install for all users**: Windows asks for administrator permission. It suggests **Program Files\TotalTeca 2026**.
5. In **Select Destination Location** you can keep the suggestion or click **Browse…** and choose any folder or drive (for example **D:\Programs\TotalTeca 2026**).
6. Check or uncheck the boxes (all four are checked):
   - **Create a Start menu shortcut (with the manual and the Readme)**: TotalTeca, the PDF manual and the Readme, in the **TotalTeca 2026** folder of the Start menu.
   - **Create a desktop icon**.
   - **Open TotalTeca catalogs (.tteca) with a double click**. CD Bank .cba files are not touched: they still open with whatever you had.
   - **Open catalog collections (.ttcol) with a double click**: all the catalogs of the collection are opened.
7. Click **Install** and, at the end, **Finish**. If you leave **Open TotalTeca 2026** checked, the program opens.

**Double-clicking a catalog or a collection with TotalTeca already open:** it opens in the same window, next to the ones you already have open (as in Word), and the window comes to the front.

## Updating to a new version

Open the new installer. It finds the previous installation by itself: it uses the same folder and the same mode (for you only or for everyone) without asking, and keeps your settings, recent files and catalogs.

If TotalTeca is open, the installer asks you to close it. First save the catalogs with changes, close it and click **OK**. The installer doesn’t force it to close, so you don’t lose anything.

## Uninstalling

1. Open **Windows Settings > Apps > Installed apps**, find **TotalTeca 2026**, click **⋯** and **Uninstall**. You can also right-click **TotalTeca 2026** in the Start menu and choose **Uninstall** (Windows doesn’t show uninstaller shortcuts in the Start menu).
2. At the end it asks **whether you also want to delete your settings and the automatic backups**. The default is **No**: click **No** if you are going to install it again.
3. **Your catalogs (.tteca) are never deleted**, wherever they are.

## Portable version

The portable version is not installed: unzip the ZIP into a folder (or onto a USB drive) and open **TotalTeca.exe**. It runs on 64-bit Windows 10 and 11.

As long as the file **portable.txt** is next to the program:

- The settings are stored in the **ajustes** folder next to the program, not on the PC.
- Recent catalogs on the same USB drive are remembered with relative paths, so they keep working even if the drive letter changes.
- Backups are stored in the **Copias de seguridad** folder next to the program.

These two folders keep their Spanish names in both languages, so the program finds them whatever language you choose.

If you unzip a new portable version next to another TotalTeca folder, the new one inherits its settings.

## Installed version

- Settings: **%APPDATA%\TotalTeca** (the data folder of your Windows user).
- Backups: **Documents\TotalTeca\Copias de seguridad**, in your real Documents folder (also if you moved it to another drive, for example **D:\Documents**).
- If you put a **portable.txt** file in the program folder, it behaves as portable. The installer doesn’t include it (and removes it if it finds it).

## While you work

Open catalogs are used from a copy in the Windows temporary folder (**%TEMP%\TotalTeca**). It is deleted automatically when you close.

## Google Drive

If you use **Google Drive for desktop**, your Drive appears in Windows as one more drive: you can open and save catalogs and .cba files directly there.
