# Adding and updating drives

A **drive** is a disk, USB drive, card, CD, DVD or Blu-ray (or a folder) read and stored in the catalog.

## Adding

1. Connect the disk or insert the CD.
2. {{Click|Tap}} **Add drive**{{ (Ctrl+D)|}}, or **Add** in the notice that appears when you connect it, or in the [Connected drives](#conectadas) panel.
3. Choose the drive or folder.
4. In the reading window, check:
   - **Name in the catalog**: the one you will see in the tree. If the disk has no label, type a name.
   - **Catalog** and **group** where it is added (you can create a new group or choose another open catalog). If you did not have a group selected in the tree, TotalTeca **suggests one according to the disc**: if it already exists, it comes selected; if not, it is created when adding. You can change it or choose “Ungrouped”.
     - A **CD, DVD or Blu-ray** goes according to what it has: **Music** if it is an audio CD (or mixed), **Movies** if it is a video disc (DVD-Video, Blu-ray movie or Video CD) and **Data** otherwise.
     - A **hard disk**, a **USB drive or card** and the other drives go according to their type: “Hard disks”, “USB drives and cards” or “Other drives” (what they contain is not known until they are read).
     - In the tree and in the list, video discs have a **movie** icon (in the color of their media) and in Properties and on the details card they say “DVD-Video”, “Blu-ray (movie)” or “Video CD”. The tracks of an audio CD have a **musical note**.
   - **What to read**: the whole drive or only some folders or files (with checkboxes). The chosen folders can go together, as a single drive that remembers the selection, or each one as a separate drive.
   - **Include system folders**: Windows, macOS and Android keep their own internal folders at the first level of each drive (System Volume Information, the $RECYCLE.BIN recycle bin, .Trashes, Android’s LOST.DIR…). They are no use for finding anything, so if you do not check this box, **they are not read**. If you choose one of them by hand in “What to read”, it is read. The program remembers the box, and **Update** and **Compare** do the same.
   - **Audio and video files**: what is read from each song or video. Only the beginning of each file is read, and never the covers:
     - **Do not read anything (fastest)**.
     - **Duration and quality only**: length, codecs, resolution, channels, sample rate and bitrate.
     - **Duration, quality and tags**: the above plus title, artist, album, year and genre (the default option).
5. {{Click|Tap}} **Add**.

![Reading window](capturas/anadir.png)

### Adding several in a row

When it finishes reading a drive, TotalTeca asks **Add another?**, like CD Bank. The next one goes **to the same catalog and group**, with the same options, so there is nothing to choose again:

- **Discs in the drive (CD, DVD, Blu-ray)**: the window says “Take the disc out and put the next one in”. As soon as you put the next one in, it is read automatically (an audio CD looks up its details in MusicBrainz if that is ticked). This way you catalog a box of discs one after another. The other connected drives are listed below too, in case the next one is a flash drive or a hard drive.
- **USB sticks, cards and hard disks**: the list of connected drives appears. Connect the next one (it appears in the list by itself) and {{click|tap}} it. Those already in an open catalog say so: if you choose one, you are offered to update it.
- **Another folder…** chooses a specific folder.
- **Finish** closes the window. The last one added stays selected in the tree.

While it is open, the drive-connected notices do not appear. Each drive added is **undone separately** (↶{{ or Ctrl+Z|}}): if one goes wrong, the earlier ones are not lost.

TotalTeca notes the serial number of the disk: that way it recognizes it the next time you connect it, even if {{the drive letter changes|it is plugged into another port or device}}.

## Updating

If the contents of the disk have changed, choose the drive and {{click|tap}} **Update drive**{{ (F5)|}}. TotalTeca finds the disk by its serial number, reads it again and tells you what is **new**, **modified** and **removed**. Comments, tags and ratings are kept.

If the drive was added with only some folders, **Update** rereads only those. To **extend it** (or reduce it), {{click|tap}} **Choose what is read…** in the Update window: the ones it already had come checked; check more folders or files, or uncheck some, and the drive remembers it for next time. **The whole drive** reads it entirely again. It works for any drive or folder.

To merge two drives that are already in the catalog, use **Merge with another drive…** (see [Organizing the catalog](#organizar)).

When a disc is examined, only what is there is looked at (it is quick); audio and video properties are read afterwards, when adding. While it reads, a box shows how many items have been read, the time and **Cancel**.

## Audio CDs

For an audio CD its tracks are stored with their length. If the box **Look up the disc details in MusicBrainz (Internet)** is checked (an Internet connection is needed), TotalTeca looks up the disc on musicbrainz.org and sets the title, artist, album, year and genre of each track and the barcode. If there are several releases, it lets you choose from a list: when open, each release is shown in full (on two lines if needed); when closed, the chosen one is shown on one line and, if it does not fit, ends in “…”. The tracks are then called **“01 - Title”** (without Internet data, “Pista 01”, the Spanish word for track, in both languages), and **“Artist - Album - Year”** is suggested as the drive name, with the first letter of each word in capitals (“ (CD 2)” after it if the release has several discs). To see the cover, the details and the tracks before adding it, {{click|tap}} **See the disc details…**.

If MusicBrainz is very busy (it happens often), TotalTeca tries again a few times by itself before warning you; if it still warns you, wait a minute and try again.

In the list, an audio CD shows the **Title**, **Artist** and **Duration** columns. In the CD’s [Properties](#organizar) there is the **track list** and, if there is a connection, the cover.

## USB CD, DVD and Blu-ray drives on Android

Android does not read disc drives connected over USB, but TotalTeca does: it talks to them directly.

1. Connect the drive to the device with an **OTG** cable (if the drive is powered through USB, you may need a **powered hub**).
2. Android asks whether TotalTeca may use the drive: tap **OK**.
3. Insert a disc. After a few seconds it shows up in **Connected drives**, as on Windows: an audio CD (with its tracks and **Disc details in MusicBrainz…**), a data CD or DVD, or a movie DVD or Blu-ray (with **Movie details in TMDb…**).
4. Add it, update it or read it in **Quick view** like any other drive. **Eject** opens the tray.

A disc is recognized as a movie by its folders (**VIDEO_TS** on DVDs, **BDMV** on Blu-rays) even if the drive says it is a data disc, and also if it holds video files (.mkv, .avi, .mp4…). Console game discs are recognized by their contents (PlayStation 1, 2 and 3, PSP, Saturn, Mega-CD, Dreamcast, Neo Geo CD, 3DO…): they offer **Game details…** and are proposed in the group **Games › console**. A data CD or DVD with programs (.exe) is proposed in **Games › PC** (if it is another program, change the group when adding it). Missing groups are created when you add it. Any other data disc can be looked up with **Find the game…**.

From the details windows (**MusicBrainz**, **TMDb** or the game) you can add the disc directly with **Add to a catalog…** or **Add the disc to the catalog…**, with the name the database gives, without going through the quick session.

While the disc spins up, the drive shows **Reading the disc…**.

**Power.** Many drives (and 2.5" disks) are powered only through USB. If the drive disconnects and reconnects by itself when you insert a disc (Android asks for permission again, it appears and disappears), it lacks power: TotalTeca warns that **it probably lacks power**. Connect it to a **powered USB hub** or use a **Y cable**. Some devices supply plenty of power and do not need it.

Not every device allows a USB drive to be used: if it does not show up, the device may not allow it.

## NTFS or exFAT flash drives and disks that Android cannot read

Many Android devices (for example, Samsung devices with Android 5) cannot read flash drives and disks formatted as **NTFS** in Windows, and some cannot read **exFAT** either. Android says it cannot use them (and sometimes offers to format them: **do not accept**, everything would be erased). TotalTeca can read them on its own:

1. Connect the flash drive or disk over **OTG** (a large disk may need a **powered hub**).
2. After a few seconds, Android asks whether TotalTeca may use the USB device: tap **OK**.
3. It shows up in **Connected drives** with its label and serial number, the same as in Windows (so it recognizes what you already cataloged on the PC). If it has several NTFS or exFAT partitions, each one appears.
4. Add it, update it or read it in **Quick view** like any other drive. **Safely remove** releases it and you can then unplug it.

TotalTeca only reads: it never writes anything to the drive. It reads names, sizes and dates; the duration and tags of music and videos on these drives are not read.

## Adding a CD from MusicBrainz (without having it in the drive)

If the CD is not at hand (you lent it, it is stored in another house…), you can add it by looking it up in MusicBrainz: it comes in with its tracks, lengths and details, as if you had read it. An Internet connection is needed.

**Example: adding “Mecano – Descanso dominical” to the “Music” group.**

1. **{{Right-click|Touch and hold}}** the catalog name in the tree and choose **Add a disc, movie, book or game…** and then **Music disc**. To put it straight into a group, {{right-click|touch and hold}} the group and choose **Add a disc, movie, book or game to this group…**.
2. At the top you choose how to search:
   - **Artist and album**: type “Mecano” in **Artist** and “Descanso dominical” in **Album** (one of the two is enough).
   - **Barcode**: type the number under the bars, on the back of the case (EAN or UPC).
   - **Legal deposit**: for discs published in Spain, which often (especially old ones) have no barcode but do have “D.L. M-24507-1993” or similar. Type it as it appears (“M-24.507-93” also works). TotalTeca looks it up in the catalog of the **National Library of Spain**, which gives the exact edition (title, artist, label, catalog number, year and format), and with that data it finds that release in MusicBrainz. If MusicBrainz does not have it, you see the National Library’s record, which can also be **Exported**.
3. {{Click|Tap}} **Search**{{ (or press Enter)|}}. The list of matching **releases** appears, with the year, country, format and number of tracks. If there are many, the 50 most similar ones are shown: if yours is not there, type something more.
4. {{Click|Tap}} yours and {{click|tap}} **Next** (or {{double-click|tap}} it).
5. In the second step you see its details (artist, album, year, genre, country, label, barcode) and the **track list** with their lengths. Here you can:
   - change the **Drive name** (“Artist - Album - Year” is suggested, with the first letter of each word in capitals: “Mecano - Descanso Dominical - 1988”);
   - choose the **Group**: **Ungrouped**, **Music** (it is created if it does not exist), any of your groups or **New group…**. With **New group…** the **Name of the new group** box appears below: type the name, for example “Soundtracks” (if you already have a group with that name, that one is used);
   - if the release has **several discs**, check the ones you want: each one is added as a separate drive, with “ (CD 1)”, “ (CD 2)”… after the name.
6. {{Click|Tap}} **Add**. To go back to the list, {{click|tap}} **Back**; to add nothing, **Cancel**{{ (or Esc)|}}.
7. TotalTeca asks **Do you want to add another one?**: **Add another disc** goes back to the search, for the same catalog and group; **Finish** closes.

### Finding it with photos of the disc

Instead of typing, you can {{click|tap}} **From a photo…** (below “Artist and album / Barcode”). The **Recognize the disc from photos** window appears:

1. {{Click|Tap}} **Take a photo** (on a phone or tablet, it opens the camera) or **Choose images…** (on a phone, **Choose from the gallery…**). Take or choose a photo of the **back** (with the barcode and the songs) and, if you like, another one of the **front cover**. You can add several.
   - On Android, **Camera with all its modes** opens the device's normal camera, with macro mode (for the barcode and small print), zoom and the rest. Take the photo, go back to TotalTeca with **Back** and tap the photo you just took in the gallery.
2. TotalTeca reads each photo: the **barcode** from the bars and the **text** (on Windows, with Windows’ own text recognition; on Android, with one built into the program; no connection is needed). Under each photo it says what it found.
3. Under **Information to search with** it suggests the **Barcode**, the label’s **Catalog number**, the **Artist** and the **Album** (the largest letters on the front cover). On discs published in Spain, also the **Legal deposit** (“D.L. …”). You can change them, or {{click|tap}} a line under **Text read** and choose **Use as the artist**, **Use as the album title**, **Use as the catalog number** or **Use as the legal deposit**.
4. {{Click|Tap}} **Search**. It searches by the barcode first; if nothing is found, by the catalog number, then by the legal deposit (in the National Library of Spain) and finally by artist and album (together and, if that gives nothing, each on its own), so there is always a list to choose from.
5. If you added a photo of the front cover (the **Front cover** box of that photo, checked automatically on the first photo without a barcode), TotalTeca compares your photo with the cover art of each release found and puts the most similar one first (“The cover art most similar to your photo”). If it read the songs on the back, releases with that number of tracks also come first.

Tips: take the photo straight on, in good light and without glare; the barcode must be fully visible and sharp.

The CD appears in the tree with its tracks (“01 - Title”…), just like one read from the drive. As it has not been read, **it has no serial number**: if later you want to update or compare it, insert the CD in the drive and choose it when TotalTeca asks which one it is. To remove it, {{**Ctrl+Z**|**↶**}} or {{right-click|touch and hold}} → **Delete…**.

## Exporting or copying a disc’s details from MusicBrainz

In the windows with the details of a disc from MusicBrainz (the second step of **Find a disc in MusicBrainz**, the details window that appears when reading a CD in the quick session, **See the disc details…**, **Disc details in MusicBrainz…** in a drive’s menu and Properties of an audio CD in the catalog) there is the **Export** button. MusicBrainz only has music; for movie DVDs and Blu-ray discs there is [TMDb](#anadir) (further down).

**Example: saving the cover, the details and the tracks of a CD in Word.**

1. {{Click|Tap}} **Export** and choose **Export everything (Word, Excel, text…)…**.
2. Choose the format, for example **Word**. They are the same as for [reports](#informes): Excel, Word, Text, CSV, web page, RTF, LibreOffice Calc and LibreOffice Writer.
3. Leave **With the cover** checked so that it goes inside (only in Word, LibreOffice Writer, RTF and web page; it is downloaded from Cover Art Archive and an Internet connection is needed).
4. {{Click|Tap}} **Export…**, choose the folder and the name (“Artist - Album - Year” is suggested) and {{click|tap}} **Create report**.
5. The **Report created** notice appears, with **Open folder** and **Open report**.

The report contains, as on screen: the disc details (artist, album, year, genre, country, format, label, barcode and the link to the release in MusicBrainz), the cover and the track list with their number, title, artist (if different) and length, and the total.

**Copying or saving as text:**

- **Export → Copy all**: copies all the details and the tracks. When you paste{{ (Ctrl+V)|}} in Notepad, Word or Excel, each detail goes on its own line and is separated from its value by a tab (in Excel, each thing in its own cell).
- To copy **only a part**, {{select it by dragging the mouse over the text and press **Ctrl+C**|touch and hold the text, adjust the selection with the handles and tap **Copy**}}. The separations on the screen are kept, as in Properties. To save **everything** as text, use **Export everything** with the **Text** format.

## Finding in MusicBrainz the album of a folder of MP3s

If you have albums turned into files (MP3, FLAC, M4A…) in folders with names like **“Artist - Album - Year”**, you can look up that album in MusicBrainz and check whether the files match its tracks or find out what they are called. It is only a lookup: **it changes nothing**, neither the files nor the catalog. An Internet connection is needed.

**Example: checking the folder “Queen - A Night at the Opera - 1975”.**

1. **{{Right-click|Touch and hold}}** the folder, in the tree, in the list on the right or in the [Search](#buscar) results, and choose **Find the disc in MusicBrainz…**. It only appears on folders that contain audio files (inside them or in their subfolders, such as “CD1” and “CD2”).
2. The search opens with **Artist** (“Queen”) and **Album** (“A Night at the Opera”) taken from the folder name, and it searches by itself. It understands “Artist - Album - Year”, “Artist - Album (Year)”, “Artist - Album [Year]”, “Year - Artist - Album” and “Artist - Album”. If it gets it wrong, correct the boxes and {{click|tap}} **Search**.
3. The list shows first the releases from the folder’s **year** and with **as many tracks as files** it has. {{Click|Tap}} yours and {{click|tap}} **Next**.
4. You see the cover, the details and the tracks of the album, with **Export**. If the release has several discs, check the ones that are in the folder.
5. {{Click|Tap}} **Compare with the files in the folder**. A table appears with each MusicBrainz track next to its file, paired by the track number in the name (“01 - …”, “1-01 …”) or, if they do not have one, by order:
   - **✔** it matches: similar name and, if known, a length less than 3 seconds different;
   - **⚠** something is different: the name or the length (it says by how much);
   - **✖** the file for that track is missing;
   - **＋** a file that is not on the album.
6. The summary appears at the top, for example “15 of 17 tracks match · 1 no file · 1 extra file”. With **Export** you save it in Word, Excel, etc., or copy it all. **Close** goes back to the album details.

**Multi-disc albums.** If the album is in one folder and inside there is a folder per disc (“CD1”, “CD 2”, “Disc 1”, “Album (CD2)”…), you can:

- {{Right-click|Touch and hold}} the **album** folder: all the discs you check are compared, each one with the files in its folder;
- or {{click|tap}} the folder of **a single disc**: the artist and album come from the outer folder and only that disc is checked.

The **lengths** of the files are only known if the drive was added (or updated) with **Audio and video files** set to **Duration and quality only** or **Duration, quality and tags**. Otherwise, only the number and name are compared, and the window says so. With **Duration, quality and tags**, the title in the file’s tag is compared instead of its name.

## Movie details in TMDb

For DVDs, Blu-ray discs and video files, TotalTeca looks up the movie in **TMDb** (themoviedb.org): poster, title and original title, year, length, genres, director, writers, cast, overview in English and rating. An Internet connection is needed. DVDs are not recognized automatically like audio CDs: the search is always by **title**, which comes from the name.

**Where it is:**

- {{Right-click|Touch and hold}} a **movie DVD or Blu-ray** in the catalog: **Movie details in TMDb…**.
- With the disc inserted: in the **Connected drives** menu and in the **Details in TMDb…** button of the notice.
- {{Right-click|Touch and hold}} a **folder with videos** or a **video file**: **Find the movie in TMDb…**.
- Without the disc: **Quick view → Find a movie in TMDb…**.

In each place only what applies appears: MusicBrainz for music (audio CDs, folders with audio) and TMDb for video.

**Example: the details of “The Godfather” from a file “The.Godfather.1972.1080p.BluRay.x264.mkv”.**

1. {{Right-click|Touch and hold}} the file → **Find the movie in TMDb…**.
2. The search opens with **Title** “The Godfather” and **Year** “1972”: TotalTeca removes from the name what is not part of the title (quality, source, codecs, languages…) and understands the year after or before it (“(1972) - The Godfather”). Correct them if needed and {{click|tap}} **Search**. The year helps, but it is not required.
3. The matching movies appear, with their poster and original title, the ones most similar to what you typed first (even if the words are in another order) and from the same year. {{Click|Tap}} yours and {{click|tap}} **Next** (or {{double-click|tap}}).

   If nothing comes up with the title as it is, TotalTeca tries other forms by itself: it separates words that are stuck together (“BLADERUNNER”, “MatrixReloaded”), removes what is typical of labels (“Disc 1”, “Special edition”…), searches only with the words that mean something (without articles or prepositions such as “the”, “of”, “a”…) and tries with fewer words. Those words do not count either when deciding which movie is most similar. If it still does not come up, type just one or two words of the title, or the original title.
4. You see all its details. You can select text and copy it{{ with Ctrl+C|}}, and you have:
   - **Export**: all the details in Word, Excel, etc. (with the poster inside in Word, LibreOffice Writer, RTF and web page) or **Copy all**;
   - **Save the poster…**: in its original size, as JPG.

   If the window was opened from a file, a folder or a disc, it is only a lookup: it changes nothing in the catalog. If you searched for the movie by hand, with photos or from Quick view, you also have **Add to catalog…** (see below).
5. **Back** returns to the results; **Close**{{ (or Esc)|}} closes the window.

**The TMDb key.** TMDb only answers programs that have a key. TotalTeca includes one, so normally you do not have to do anything. If it does not include one or TMDb rejects it, TotalTeca asks you for one with the steps to get it for free and saves it for next time. It is changed or removed in the options menu (the theme one, top right) → **TMDb key (movies)…**; if you leave it empty, the program’s key is used again.

The data and images come from TMDb. This product uses the TMDB API but is not endorsed or certified by TMDB.

### Finding the movie with a photo of the cover

In the search window, {{click|tap}} **From a photo…**. On Android you can **Take a photo** with the camera; on both systems, **Choose** an image.

1. Photograph the **cover** from the front, in good light.
2. TotalTeca reads the text and puts the line with the biggest letters in **Title**. If it is not the title, {{tap (or click)|tap}} the right line in **Text read** and choose **Use as the title**, or type it.
3. {{Click|Tap}} **Search**. The matching movies appear and TotalTeca compares your photo with their posters: the one most like it comes **first**, with the note “The poster most like your photo”.
4. Even if the title is misread or missing words, you always get a list to choose from (TotalTeca also tries with fewer words).
5. Movies published in Spain (DVD, Blu-ray, VHS) usually have the **Legal deposit** on the back (“D.L. M-5576-2003”). If it is read (or you type it in its field), TotalTeca looks it up in the **National Library of Spain**, which gives the title and year of that edition: they are used if no title was read or if the one read finds nothing.

### Adding a movie to the catalog

A DVD or Blu-ray in the drive is added like any other drive (**Add**), with its files. Movies you do not want to, or cannot, read in the drive (a VHS tape, a box, someone else’s disc…) are added from their TMDb details, without files. From a video file, a folder or a disc in the catalog this button does not appear, so that each movie is not there twice.

1. Find the movie (by title, barcode, the Spanish legal deposit number of editions from Spain, or with photos) from **Quick view → Find a movie in TMDb…** and open its details. You can also start by **{{right-clicking|touching and holding}}** the catalog or a group → **Add a disc, movie, book or game…** → **Movie**: that catalog and group are then already chosen.
2. {{Click|Tap}} **Add to catalog…**.
3. Choose the **Format**: DVD, Blu-ray, 4K Ultra HD, VHS or Other. TotalTeca remembers the last one for the next.
4. Check the **Name in the catalog** (“Title (Year)” is suggested), the **Catalog** and the **Group**: **Movies › format** is suggested (for example “Movies › Blu-ray”; with “Other”, just “Movies”); whatever is missing says “(new)” and is created when adding. You can choose another group, **Ungrouped** or **New group…**.
5. {{Click|Tap}} **Add**. It is added as a **Movie** item (with a clapperboard icon): the format and the details (original title, year, length, genres, director, cast, overview, links to TMDb and IMDb) go into the **Notes** and the barcode into its field. The poster is not stored: Properties shows it if there is a connection.
6. TotalTeca asks **Do you want to add another one?**: **Add another movie** clears the search for the next one, with the same format and in the same catalog; **Finish** closes the window.

It is undone in one go (↶{{ or Ctrl+Z|}}). **Update** and **Compare** do not appear in its menu.

## Book and magazine details

TotalTeca finds **books and publications** by their **ISBN** (books), their **ISSN** (magazines) or by **title and author**, and shows the cover, title, author, publisher, date, ISBN-13 and ISBN-10, pages, language, subjects and summary. An Internet connection is needed. Searching changes nothing in the catalog; **printed** books and magazines can be added to it from their details (see below).

**Where it is:**

- **Quick view → Find a book or a magazine…** (and {{right-clicking|touching and holding}} **Quick session**).
- {{Right-click|Touch and hold}} an **e-book or comic** (EPUB, MOBI, AZW3, FB2, DJVU, CBZ, CBR…) or a **folder** that has them: **Find the book…**. TotalTeca takes the ISBN from the name, if it has one, or the author and title (“Author - Title”, as Calibre names them).

**Where it searches.** First in **Open Library** (openlibrary.org), then in the catalog of the **National Library of Spain** (very complete for books published in Spain, but without covers) and, if needed, in **Google Books**. As soon as one database gives the **complete** book (title, author, publisher, year and cover), it stops searching. If you want to see what the others have, {{click|tap}} **Search more databases**: in the results list it adds those from the databases not consulted yet, and in a book’s details it completes its data with them (for example, the summary, which is often only on Google Books).

**Example: a book with its ISBN.**

1. Open **Find a book or a magazine…**.
2. In **ISBN, ISSN or legal deposit** type the number on the back cover, next to the barcode, or on the copyright page. Both the 13-digit one (“978-84-376-0494-7”) and the old 10-digit one (“84-376-0494-X”) work, with or without hyphens. If the number is mistyped, the field says so: “Not a valid ISBN, ISSN or legal deposit”. Books published in Spain without an ISBN (many old ones) have the **Legal deposit** on the copyright page (“D.L. M-1234-1975”): type it like that and TotalTeca looks it up in the National Library of Spain. It is also read from photos.
3. {{Click|Tap}} **Search**: with the ISBN, the book’s details appear directly.
4. You have **Export** (Word, Excel, etc., with the cover inside in Word, LibreOffice Writer, RTF and web page, or **Copy all**) and **Save the cover…** (in the largest size available, as JPG). **Back** returns to the results.

**By title and author.** Type the **Title**, the **Author** or both and {{click|tap}} **Search**. A list appears with the cover, author, publisher, year and ISBN of each one: choose yours and {{click|tap}} **Next** (or {{double-click|tap}}; on the phone, tap it). If both together give nothing (for example, because one is misspelled), TotalTeca tries with all the words loose.

**Magazines.** Type the **ISSN** (8 digits, like “0378-5955”) or read its barcode, which starts with **977**, with a photo. Magazines are searched in the National Library of Spain and Google Books.

### Finding the book with photos

1. In the search window, {{click|tap}} **From a photo…**.
2. **Take a photo** (on Android) or **Choose** images. These work:
   - the **back cover**, with the **barcode** (978 or 979 for books, 977 for magazines) or the ISBN written;
   - the **copyright page**, where “ISBN: …” is;
   - the **front cover**: it is marked as **Front cover** by itself and gives the **Title** (the biggest letters) and the **Author**.
3. Check the data: if something is wrong, tap (or {{click|tap}}) a line in **Text read** and choose **Use as the title**, **Use as the author** or **Use as the ISBN or ISSN**, or type it.
4. {{Click|Tap}} **Search**. It searches by the ISBN or ISSN first; if there is none, by title and author, and if that gives nothing, by each piece on its own, so there is always a list to choose from. If you marked the cover, the book whose cover looks most like your photo comes **first**.

**The Google Books key.** Without a key, Google Books allows few searches a day among everyone using it without a key. If one day it does not let you search, TotalTeca says so and offers **Enter a Google Books key…**, with the steps to get one for free. It is changed or removed in the options menu (the theme one, top right) → **Google Books key (books)…**.

### Adding a printed book or magazine to the catalog

Books and magazines on the shelf are not read from any drive, so they are added from their details. The e-books and comics you have on a disk are already in the catalog as files: from them ({{right-click|touch and hold}} → **Find the book…**) this button does not appear.

1. Find the book (by hand, by ISBN or with photos) from **Quick view → Find a book or a magazine…** and open its details. Also by **{{right-clicking|touching and holding}}** the catalog or a group → **Add a disc, movie, book or game…** → **Printed book or magazine**.
2. {{Click|Tap}} **Add to catalog…**.
3. Check the **Name in the catalog** (“Title - Author (Year)” is suggested), the **Catalog** (any open one, the quick session too) and the **Group**: **Books** is suggested, or **Magazines** if it only has an ISSN; if it does not exist, it says “(new)” and is created when adding. You can choose another group, **Ungrouped** or **New group…**.
4. {{Click|Tap}} **Add**. It is added as a **Book or magazine** item (with a book icon): its details go into the item’s **Notes** (in Properties) and the ISBN into **Barcode**. The cover is not stored: Properties shows it if there is a connection.
5. TotalTeca asks **Do you want to add another one?**: **Add another book or magazine** clears the search for the next one, in the same catalog; **Finish** closes the window.

It is undone in one go (↶{{ or Ctrl+Z|}}), including the group if it was created for it. It can be lent, given a location, rated and found by name like any other item.

Data from Open Library, the National Library of Spain and Google Books.

## Game details

TotalTeca searches for console and computer **games** by **title** (and, if you like, **console**), by the **barcode** or **legal deposit** number on the box, by the **ROM file** or with **photos**, and shows the cover, console, release date, publisher, developer, genres, players, age rating and description. An Internet connection is needed (except to recognize a ROM with your DATs). Searching changes nothing in the catalog; **physical** games (cartridge, disc or box) can be added to it from their details (see below).

**Where it is:**

- **Quick view → Find a game…** (and {{right-clicking|touching and holding}} **Quick session**).
- {{Right-click|Touch and hold}} a **ROM** (NES, Super Nintendo, Game Boy, Mega Drive, PSP, Wii…) or a **folder** that has them: **Find the game…**. TotalTeca takes the title from the name, without the No-Intro and Redump tags (“(Europe)”, “(Rev 1)”, “[!]”…), and the console from the extension (.sfc = Super Nintendo, .gba = Game Boy Advance…).

**Where it searches.** In **ScreenScraper**, **IGDB**, **TheGamesDB**, **RAWG** and the **National Library of Spain** (games published in Spain, with their legal deposit number). As soon as one database finds it, it stops; **Search more databases** asks the remaining ones, in the list and on the details page. What the databases return (details and box art) is stored on the device: if you search for the same thing again, it appears at once without asking again (this saves the searches each database allows per day or per month).

**The keys.** Game databases require registration (free, for personal use). One is enough. If the program does not include keys, TotalTeca only searches the National Library and says so with **Enter the keys…**. They are entered in the options menu (the palette) → **Game database keys and DATs…** (or with the key button in the search window), which has the steps to get each one:

- **ScreenScraper** (screenscraper.fr): the best one for ROMs. It requires developer credentials, requested in its forum; your website username and password are optional and give more searches per day.
- **IGDB** (igdb.com): with a Twitch account, register the application at dev.twitch.tv and copy the “Client ID” and “Client Secret”.
- **TheGamesDB** (thegamesdb.net): API key requested on its website.
- **RAWG** (rawg.io): API key at rawg.io/apidocs.

**Example: by title.**

1. Open **Find a game…**.
2. Type the **Title** and, if you like, the **Console or computer** (type it or choose it with the arrow in the field).
3. Press **Search**. A list appears with the cover, console, year and publisher of each one, with those of the chosen console first. Choose yours and press **Next** (or {{double-click|tap}}; on a phone, tap it).
4. On the details page you have **Export** (with the cover inside in Word, LibreOffice Writer, RTF and web page, or **Copy all**) and **Save the cover…**. **Back** returns to the results.

**By barcode or legal deposit.** Type it in **Barcode or legal deposit**. The barcode gives the game title from the National Library or UPCitemdb (game databases do not search by code); the legal deposit number (“D.L. M-12345-2003”, on boxes and manuals published in Spain) gives the National Library record.

**By the ROM file.** Press **ROM file…** and choose the file (also inside a .zip or a .7z holding a single ROM: the hash stored inside is read, without unpacking it). TotalTeca computes its **hashes** (CRC32, MD5 and SHA-1) and:

- if you have the **No-Intro and Redump DATs** for its console in the DAT folder (see below), it looks up its official name there, without Internet (“It is in “Nintendo - Game Boy” as “…””);
- with the **ScreenScraper** keys, it searches by its hashes: it is exactly that file, so it goes straight to the details.

Very large files (DVD or Blu-ray images over 1 GB) are not read in full: they are searched by name.

**DATs: downloading and updating them.** DATs are lists of the good ROMs and discs of each console with their checksums (**No-Intro** for cartridges and consoles without discs, **Redump** for discs). TotalTeca has its own **DAT** folder, which it creates by itself: {{in the portable version, next to the program; when installed, in Documents\TotalTeca\DAT|in Documents › TotalTeca › DAT in the device storage}}.

1. Open the options menu (the palette) → **Game database keys and DATs…**. At the bottom it says which folder is used.
2. Press **Download or update the DATs…**. TotalTeca checks the list on libretro-database (GitHub), which always has them up to date.
3. Check the consoles you have (you can type one in **Search for a console**, or use **Check all** in No-Intro or Redump). Next to each one you see its size and whether you already have it **Up to date** or **New version available** (these come already checked).
4. Press **Download**. Only what is missing or has changed is downloaded; **Stop** stops after the one being downloaded.

Come back to **Download or update the DATs…** whenever you like to bring them up to date. If you already have DATs downloaded by hand (.dat or .xml from datomatic.no-intro.org and redump.org), put them in the DAT folder (or in subfolders), or choose your own folder with **Choose another folder…**; **Use the usual one** goes back to TotalTeca's DAT folder.{{ A new portable version next to the previous one copies its DATs.|}}

**Arcade and Neo Geo games.** They come in a .zip (or .7z) with the MAME short name (for example “mslug.zip” = Metal Slug). TotalTeca carries the list of about 19,000 MAME and FinalBurn Neo games, so it recognizes that name offline and without keys (“thoop.zip” = Thunder Hoop) and searches with the full title; with the **ScreenScraper** keys it also recognizes it by that name and searches the other databases with the full title. The console comes from the folder holding the .zip (“MAME”, “FBNeo”, “Arcade”, “Neo Geo”…): {{right-click|touch and hold}} the .zip or the folder → **Find the game…**. The No-Intro and Redump DATs do not work for these games.

### Finding the game with photos

1. In the search window, press **From a photo…** (or use **Search with photos…**: TotalTeca recognizes it is a game by words such as PlayStation, Nintendo, Xbox, PEGI or “cartridge”).
2. **Take a photo** (on Android) or **Choose** images: the **cover**, the **back of the box** (with the barcode) or the **cartridge** or **disc**.
3. TotalTeca suggests the **Barcode**, the **Legal deposit**, the **Title** (the biggest letters, without the console or the PEGI rating) and the **Console or computer**. If something is wrong, tap (or {{click|tap}}) a line of **Text read** and choose **Use as the title** or **Use as the console**, or type it.
4. Press **Search**. If you marked the cover as **Front cover**, the game whose cover looks most like your photo comes **first**.

### Adding a game to the catalog

Cartridges, discs and boxes on the shelf are not read from any drive, so they are added from their details. The ROMs and ISOs you have on a disk are already in the catalog as files: from them ({{right-click|touch and hold}} → **Find the game…**, or with **ROM file…**) this button does not appear, so that each game is not there twice.

1. Find the game (by title, the box barcode or with photos) from **Quick view → Find a game…** and open its details. Also by **{{right-clicking|touching and holding}}** the catalog or a group → **Add a disc, movie, book or game…** → **Game**.
2. {{Click|Tap}} **Add to catalog…**.
3. Check the **Name in the catalog** (“Title (Console, Year)” is suggested), the **Catalog** and the **Group**: **Games › console** is suggested (for example “Games › Super Nintendo”); whatever is missing says “(new)” and is created when adding. You can choose another group, **Ungrouped** or **New group…**.
4. {{Click|Tap}} **Add**. It is added as a **Game** item (with a gamepad icon): its details (console, year, publisher, developer, genres, players, description, links) go into the item’s **Notes** and the barcode into its field. The cover is not stored: Properties shows it if there is a connection.
5. TotalTeca asks **Do you want to add another one?**: **Add another game** clears the search for the next one, with the **same console** and in the same catalog; **Finish** closes the window.

It is undone in one go (↶{{ or Ctrl+Z|}}). Games and books added this way have nothing to **Update** or **Compare**: those options do not appear in their menu.

Data from ScreenScraper, IGDB, TheGamesDB, RAWG and the National Library of Spain.

## Blank discs

If you insert an empty writable disc, TotalTeca tells you: there is nothing to read.
