# Quick view (without saving anything)

Sometimes you only want to **look** at something: what is in a catalog someone gave you, get a report of a borrowed USB drive or see the details of a CD, **without adding anything to your catalogs**. That is what **Quick view** is for.

- The **catalogs you view** (.tteca or .cba) open **separately**, each with its name, like one more catalog.
- What you **read on the spot** (drives, folders, discs or a CD found in MusicBrainz) goes to a temporary catalog called **Quick session**.

In all of them you can do the same as in any catalog: search, make reports, see statistics, look for duplicates, open Properties, add tags… But **when you close them nothing is saved**: no recent list, no backups, no Search history. Your real catalogs and the files you view do not change.

## How to recognize them

![The quick session with a viewed catalog](capturas/rapida.png)

- They appear first in the tree, with an **amber lightning bolt** and the name in italics: first **Quick session** and then each viewed catalog, with its name and the word “view” on the right.
- Above the screen there is an **amber strip** with the buttons **View more…**, **Save to a catalog…** and **Close the quick session** (or **Close the view**). In the quick session it says “Quick session: nothing is saved when you close it”; in a view, “View only: it is not saved and the original file does not change”.
- Notices (for example, “2 drives read in the quick session”) appear to the right of the amber strip and go away by themselves.
- **Save**, **Save as** and **Dated copy** are turned off while you work in them. If you {{press Ctrl+S|tap Save}}, the strip reminds you that it is not saved and that you can use **Save to a catalog…**.

You can have your catalogs open at the same time: {{click|tap}} a row of any of them to work with it.

## Starting a quick view

1. On **Home**, {{click|tap}} the **Quick view** card. There is also the **Quick** button (the lightning bolt) on the toolbar, and **View more…** on the amber strip.
2. The **Quick view** window opens with these options:
   - **View catalogs…**
   - **Read drives or folders…**
   - **Read discs in the drive…**
   - **Search with photos…** (see [Searching with photos](#rapida))
   - **Find a disc in MusicBrainz…**
   - **Find a movie in TMDb…**
   - **Find a book or a magazine…** (see [Book and magazine details](#anadir))
   - **Find a game…** (see [Game details](#anadir))
3. Choose one. You can repeat step 1 as many times as you want: what you read on the spot keeps adding up in the same quick session, and each viewed catalog opens separately.

## Viewing catalogs

**Example: seeing what is in “Ann’s disks.cba” and in “Movies.tteca”.**

1. {{Click|Tap}} **Quick view** and choose **View catalogs…**.
2. Find the files. You can choose **several at once** {{with Ctrl+click|by touching and holding the first one and tapping the others}}: TotalTeca catalogs (.tteca), CD Bank catalogs (.cba) or collections (.ttcol, which bring all their catalogs).
3. {{Click|Tap}} **View** and wait until it finishes (the progress bar appears).
4. Two new catalogs with the lightning bolt appear in the tree: “Ann’s disks” and “Movies”, each with its groups and drives, just like in the original.

If you view the same one twice, the second appears as “Movies (2)”. The files you chose **are not modified**.

## Reading drives or folders on the spot

**Example: getting a report of a borrowed USB drive and of a folder on the computer.**

1. Connect the USB drive.
2. {{Click|Tap}} **Quick view** and choose **Read drives or folders…**.
3. The connected drives are listed. **Check the box** of each one you want to read.
4. To read separate folders, {{click|tap}} **Add folders…**, choose them and they appear in the list already checked.
5. Below, you can choose what to read from **audio and video files** (nothing, only length and quality, or the tags too), whether to **include system folders** and whether to **look up audio CD details in MusicBrainz**. These options only apply to this reading.
6. {{Click|Tap}} **Read** (or **Read 3**, if you checked three).
7. Each drive or folder is placed in the quick session inside a group according to its type (“Hard disks”, “USB drives and cards”, “Music”, “Movies”, “Data”…).

Then go to **Reports** and make the report you want, as with any catalog. See [Reports](#informes).

## Reading discs in the drive

1. Insert the CD, DVD or Blu-ray.
2. {{Click|Tap}} **Quick view** and choose **Read discs in the drive…** (or **Quick view…** in the notice that appears at the top when you insert the disc). The discs in the drives appear **already checked**.
3. {{Click|Tap}} **Read**.
4. If it is an **audio CD** and it is in MusicBrainz:
   1. If there are several releases of the same album, choose yours (or **No MusicBrainz data** to read it without them).
   2. The window with the **disc details** appears: cover, artist, album, year, genre, barcode and the track list with their lengths. **Nothing has been added yet.**
   3. If you only wanted to see them, {{click|tap}} **Don’t add it**. To read it with those details, {{click|tap}} **Add to the quick session**. If you picked the wrong release, {{click|tap}} **Another release**.
   4. To save or copy those details (with the cover) without adding anything, {{click|tap}} **Export**. See [Exporting or copying a disc’s details](#anadir).
5. The added disc is called **“Artist - Album - Year”**, with the first letter of each word in capitals (for example, “Mecano - Descanso Dominical - 1988”).

## Searching with photos

Use it to search for a **record, a movie, a book, a magazine or a game** with photos, without saying first what it is. Searching needs an Internet connection (reading the photos does not).

1. {{Click|Tap}} **Quick view** and choose **Search with photos…** (or, {{right-clicking|touching and holding}} **Quick session**, **Search with photos…**).
2. {{Click|Tap}} **Take a photo** (on a phone or tablet) or **Choose images…** (on a phone, **Choose from the gallery…**). Take or choose the **back** (with the barcode) and, if you like, the **cover**.
   On Android, **Camera with all its modes** opens the device's normal camera (with macro and zoom); take the photo, go back with **Back** and tap the photo in the gallery.
3. TotalTeca reads the barcode and the text and **recognizes what it is**:
   - a code starting with **978** or **979** (ISBN) or **977** (ISSN), or a written ISBN: **book or magazine**;
   - movie words («DVD», «Blu-ray», age ratings, «16:9»…): **movie**;
   - record words («Compact Disc», «℗», «CD», «LP») or a track list with durations: **record**;
   - game words («PlayStation», «Nintendo», «Xbox», «PEGI», «cartridge»…): **game**;
   - any other barcode with no more clues (a product code): TotalTeca looks it up in the **National Library of Spain**, in **UPCitemdb** and, if you add your key, in **Discogs**. The one that has it also gives the **title** (TMDb only searches by title). If none has it, it is tried as a **record**, because CDs carry codes like that; for movies it asks you for a photo of the cover to read the title.
   The recognized type is selected at the top (**Disk**, **Movie**, **Book or magazine** or **Game**) and below the details it says «TotalTeca thinks it is: …».
4. If it got it wrong, **tap the right type at the top**: the details are filled in again for that type from what was already read, without taking the photo again.
5. Check the details and {{click|tap}} **Search**. The matching search opens (MusicBrainz, TMDb, books or games) and searches with those details.

The single-type windows («From a photo…» in MusicBrainz, TMDb or books) also have the buttons at the top. If the photos look like something else, it says so («The photos look like: Movie.») with a button to search for it that way. In the book window, if the barcode is not an ISBN (for example sheet music or a notebook with a product code), it warns you and offers **Search for it as a record** or **Search for it as a movie**.

### Discogs key

Discogs (www.discogs.com) has many DVDs, Blu-rays and records with their barcode. Searching it needs a personal key, free:

1. Go to www.discogs.com and create an account (or sign in).
2. Tap your picture (top right) → **Settings** → **Developers**.
3. Tap **Generate new token** and copy the token.
4. In TotalTeca, open the options menu (the palette) → **Discogs key (barcodes)…**, paste it and tap **Save**.

### If you search for something of another type

In the search windows (MusicBrainz, TMDb, books and games), TotalTeca warns you if what you are searching for is of another type and takes you to its window with the details:

- **By the code, at once**: an ISBN or an ISSN in the record or movie window («This code is an ISBN: it is a book.», with **Search for it in books**); a product code in the book window («This code is not from a book or a magazine…», with **Search for it as a record** and **Search for it as a movie**).
- **By the National Library**: with a barcode or a legal deposit number, while searching, it asks the BNE what it is. If it is of another type, it says so («According to the National Library of Spain, this is a movie: «…» (2004).») with a button to search for it in its place with the BNE title.
- **No results**: «Not a record?» (or whatever applies) with **Search for it as…** the other types and **Search with photos…**, so that TotalTeca recognizes what it is.

Going to another window closes the current one (nothing is added).

## Finding a disc in MusicBrainz

It is used to see the details of a CD **without having it in the drive**. It needs an Internet connection.

1. {{Click|Tap}} **Quick view** and choose **Find a disc in MusicBrainz…** (or, {{right-clicking|touching and holding}} **Quick session**, **Find a disc in MusicBrainz…**).
2. Search by **Artist and album** or by **Barcode** and {{click|tap}} **Search**.
3. Choose your release in the list and {{click|tap}} **Next**.
4. Check the details and the tracks. If you only wanted to see them, {{click|tap}} **Cancel**: nothing is added.
5. To have it in the quick session (and be able to make a report), {{click|tap}} **Add**: it comes in with its tracks, lengths and details.

The steps, in detail, are in [Adding a CD from MusicBrainz](#anadir). In your real catalogs it is done the same way, {{right-clicking|touching and holding}} the catalog or a group.

## Saving to a real catalog

If in the end you want to keep something from the quick session or from a view, save it to a catalog. First {{click|tap}} a row of the one you want to save from.

1. If you only want a part, {{click|tap}} **Select** and **check** what you want to save (groups, drives or folders). If you check nothing, **everything** is saved.
2. {{Click|Tap}} **Save to a catalog…** on the amber strip (or {{right-click|touch and hold}} its name in the tree).
3. In **Catalog**, choose an **open** one, a **recent** one, **Another catalog…** (one you have saved) or **New catalog…**.
4. In **Group**, choose where to put it or **＋ New group…**.
5. {{Click|Tap}} **Save**.

If the destination catalog was open, it is left with **unsaved** changes ({{click|tap}} Save in it). If it was not open, it is saved automatically. What you saved also stays where it was. Checked loose files are not saved: check the folder that contains them.

You can also copy a drive or folder with **Copy** and **Paste**, or by dragging it to another open catalog ({{with the padlock open and the **Shift** key held down|with the padlock open, touching and holding the row and dropping it on the catalog}}), just like between catalogs. See [Organizing the catalog](#organizar).

## Closing a view

{{Click|Tap}} **Close the view** on the amber strip (or the **X** in **Open** on Home, or {{right-click|touch and hold}} its name → **Close the view**). It closes without asking: the file you viewed stays as it was. When you exit the program, views close by themselves.

## Closing the quick session

1. {{Click|Tap}} **Close the quick session** on the amber strip (or the **X** in **Open** on Home, or {{right-click|touch and hold}} **Quick session** → **Close the quick session**).
2. If it has something, TotalTeca asks:
   - **Cancel**: it stays open.
   - **Save to a catalog…**: opens the window above and then asks again.
   - **Close without saving**: it closes and everything is deleted.

When you **exit the program** with the quick session open it asks the same. The next time you open TotalTeca it will not be there: the quick session never reopens by itself.
