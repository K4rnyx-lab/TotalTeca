# Reports

Creates lists of your catalog (Excel, Word, text files…) to print them, share them or open them in other programs.

![Reports screen](capturas/informes.png)

## Report types

- **Report by drive**: one row per drive with name, media, files, size and dates. In the “Which drives” tree you check the catalog, groups or drives; if you check nothing, all of them are included.
- **File list**: the contents of a drive or folder, with or without subfolders. It is chosen in the “What to list” tree (it starts with the one you have open in the catalog). With subfolders it can come out **as a tree** (by levels, folders in bold) or **as a list** with a “Folder” column.
- **Space used**: how much each drive takes up and how much is left free, with the same “Which drives” tree.
- **Your selection**: one or several catalogs, groups, drives, folders or files that you check with checkboxes (also what is checked in the catalog with **Select**{{, Ctrl+click or right-click|}}). It can combine several open catalogs.
- **Duplicates** and **Statistics** are created from their screens.

## Formats

Excel (.xlsx), Word (.docx), Text (.txt), CSV, Web page (HTML), RTF, LibreOffice Calc (.ods) and LibreOffice Writer (.odt). On the screen they all appear{{ on one row|}} with their short name (**Excel**, **Word**, **Text**, **CSV**, **Web (HTML)**, **RTF**, **Calc (.ods)**, **Writer (.odt)**){{; when you leave the mouse over one you see the full name|}}. {{With the window maximized, the options fit without a scroll bar: the list of drives or folders gets longer or shorter according to the height of the window.|On a phone, the list of report types folds and unfolds when you tap its title.}} All of them with accents and easy-to-read sizes (in decimal units: 1 GB = 1000 MB), and with dates and numbers in the program’s language. Word, RTF and LibreOffice come out in **A4 portrait**, with the columns fitted (Excel, when printing, fitted to the width of the sheet).

With several catalogs open, above the tree there is a button per catalog to choose which one is shown.

## Creating a report, step by step

**Example: a list of everything on the drive “Movie disk”, to print it.**

1. {{Click|Tap}} **Reports** on the module bar at the top.
2. Choose the **File list** type.
3. In the **What to list** tree, expand the catalog and {{click|tap}} “Movie disk”.
4. Check **Include subfolders** if you want them and choose how they come out: **As a tree** (by levels, folders in bold) or as a list with a “Folder” column.
5. Choose the format, for example **Word (.docx)**.
6. {{Click|Tap}} **Create report**, choose the folder and type the file name.
7. The **Report created** window appears: {{click|tap}} **Open report** to see it, **Open folder** to go to where it is, or **Close**.

The **Open the report when finished** box (at the bottom, always visible next to **Create report**; in Statistics and Duplicates, in the **Create report…** window) is remembered (even if you change format or close the program) and it is the same in Reports, Statistics and Duplicates: if you uncheck it, the report does not open by itself.

**Example: a report of several separate drives (“Your selection”).**

1. In the catalog, {{click|tap}} **Select** and check the boxes of the drives or folders you want{{ (or use Ctrl+click)|}}.
2. {{Right-click|Touch and hold}} one of them → **Create a report of the selection (N)…**, or go to **Reports** and choose **Your selection**: they come already checked.
3. In **What to include** you can check or uncheck more things, also from other open catalogs (button for each catalog above the tree). To uncheck everything, press {{**Esc**; another **Esc**|**Back**; another **Back**}} goes back to the catalog.
4. Choose the format and {{click|tap}} **Create report**.

**Example: a list of only the movies on a disc.**

1. In **Reports**, choose **File list** (or **Your selection**).
2. In **Which files**, type “*.mkv *.mp4 *.avi” (it is written just like in [Search](#buscar); empty = all).
3. Choose the drive or folder (or check them) and the format.
4. {{Click|Tap}} **Create report**. Only those files appear and the folders that have one of them inside; the others do not appear. Under the title it says **Only: *.mkv, *.mp4, *.avi**.

The report is a new file: deleting it changes nothing in the catalog. If you make a mistake, create it again with another name or over the previous one.

You can also start {{from the right-click of|by touching and holding}} a group, a drive or a folder: **Create a report of this…** (or **Create a report of the selection**, if you already have other things checked).
