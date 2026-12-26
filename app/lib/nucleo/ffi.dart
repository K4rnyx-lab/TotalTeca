// TotalTeca 2026 – enlace con el núcleo en C++ (totalteca.dll / libtotalteca.so).
//
// Reglas de capi.h: cadenas UTF-8; lo que devuelve char* es JSON y se libera
// con tt_free; tt_last_error vale hasta la siguiente llamada del mismo hilo.
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import '../idioma/idioma.dart';

final class TTCatalog extends Opaque {}

typedef VersionC = Pointer<Utf8> Function();
typedef FreeC = Void Function(Pointer<Utf8>);
typedef FreeD = void Function(Pointer<Utf8>);
typedef OpenC = Pointer<TTCatalog> Function(Pointer<Utf8>);
typedef OpenCompC = Pointer<TTCatalog> Function(Pointer<Utf8>, Pointer<Utf8>);
typedef CloseC = Void Function(Pointer<TTCatalog>);
typedef CloseD = void Function(Pointer<TTCatalog>);
typedef SaveAsC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int32);
typedef SaveAsD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int);
typedef GroupAddC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64);
typedef GroupAddD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int);
typedef GroupUnitC = Int32 Function(Pointer<TTCatalog>, Int64, Int64);
typedef GroupUnitD = int Function(Pointer<TTCatalog>, int, int);
typedef RenameC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64, Pointer<Utf8>);
typedef RenameD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int, Pointer<Utf8>);
typedef CopyUnitC = Int64 Function(Pointer<TTCatalog>, Pointer<TTCatalog>, Int64, Int64, Int64, Pointer<Utf8>);
typedef CopyUnitD = int Function(Pointer<TTCatalog>, Pointer<TTCatalog>, int, int, int, Pointer<Utf8>);
typedef MergeUnitC = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<TTCatalog>, Int64, Int64, Int64);
typedef MergeUnitD = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<TTCatalog>, int, int, int);
typedef MergeIntoC = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<TTCatalog>, Int64, Int64, Int64, Int64);
typedef MergeIntoD = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<TTCatalog>, int, int, int, int);
typedef IdC = Int32 Function(Pointer<TTCatalog>, Int64);
typedef IdD = int Function(Pointer<TTCatalog>, int);
typedef DelGroupC = Int32 Function(Pointer<TTCatalog>, Int64, Int32);
typedef DelGroupD = int Function(Pointer<TTCatalog>, int, int);
typedef JsonC = Pointer<Utf8> Function(Pointer<TTCatalog>);
typedef ChildrenC = Pointer<Utf8> Function(Pointer<TTCatalog>, Int64, Int64);
typedef ChildrenD = Pointer<Utf8> Function(Pointer<TTCatalog>, int, int);
typedef RenameComC = Int32 Function(Pointer<TTCatalog>, Int64, Pointer<Utf8>);
typedef RenameComD = int Function(Pointer<TTCatalog>, int, Pointer<Utf8>);
typedef PathOfC = Pointer<Utf8> Function(Pointer<TTCatalog>, Int64);
typedef PathOfD = Pointer<Utf8> Function(Pointer<TTCatalog>, int);
typedef SearchExC =
    Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64, Int64, Pointer<Utf8>, Int32, Int32, Int64, Int64);
typedef SearchExD =
    Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, int, int, Pointer<Utf8>, int, int, int, int);
typedef SearchMarksC =
    Pointer<Utf8> Function(
      Pointer<TTCatalog>,
      Pointer<Utf8>,
      Int64,
      Int64,
      Pointer<Utf8>,
      Int32,
      Int32,
      Int64,
      Int64,
      Pointer<Utf8>,
      Int32,
    );
typedef SearchMarksD =
    Pointer<Utf8> Function(
      Pointer<TTCatalog>,
      Pointer<Utf8>,
      int,
      int,
      Pointer<Utf8>,
      int,
      int,
      int,
      int,
      Pointer<Utf8>,
      int,
    );
typedef TagAddC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64);
typedef TagAddD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int);
typedef TagUpdC = Int32 Function(Pointer<TTCatalog>, Int64, Pointer<Utf8>, Int64);
typedef TagUpdD = int Function(Pointer<TTCatalog>, int, Pointer<Utf8>, int);
typedef SetTagC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64, Int32);
typedef SetTagD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int, int);
typedef SetRatingC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int32);
typedef SetRatingD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int);
typedef OpenVolC = Pointer<Utf8> Function(Pointer<Utf8>);
typedef RomHashesC = Pointer<Utf8> Function(Pointer<Utf8>, Int64);
typedef RomHashesD = Pointer<Utf8> Function(Pointer<Utf8>, int);
typedef DatFindC = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Int64);
typedef DatFindD = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, int);
typedef JsonPathC = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>);
typedef JsonPath2C = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef ScanAddExC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Int64, Pointer<Utf8>);
typedef ScanAddExD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, int, Pointer<Utf8>);
typedef AddAudioCdC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64, Pointer<Utf8>);
typedef AddAudioCdD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int, Pointer<Utf8>);
typedef AddItemC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64, Int32, Pointer<Utf8>);
typedef AddItemD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int, int, Pointer<Utf8>);
typedef ScanAddC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Int64);
typedef ScanAddD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, int);
typedef ScanUpdC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64);
typedef ScanUpdD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int);
typedef ScanUpdExC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64, Pointer<Utf8>);
typedef ScanUpdExD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, int, Pointer<Utf8>);
typedef ReportC =
    Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Int64, Int64, Int32, Int32);
typedef ReportSelC =
    Int32 Function(
      Pointer<Pointer<TTCatalog>>,
      Pointer<Utf8>,
      Int32,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Int32,
    );
typedef ReportSelD =
    int Function(Pointer<Pointer<TTCatalog>>, Pointer<Utf8>, int, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, int);
typedef ReportD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, int, int, int, int);

typedef DupC = Pointer<Utf8> Function(Pointer<TTCatalog>, Int32, Int64, Int64, Pointer<Utf8>, Int32);
typedef DupD = Pointer<Utf8> Function(Pointer<TTCatalog>, int, int, int, Pointer<Utf8>, int);
typedef ReportDupC =
    Int32 Function(Pointer<TTCatalog>, Int32, Int64, Int64, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Int32);
typedef ReportStatsC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef ReportUnitsC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef ReportUnitsD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef ReportStatsD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef ReportStatsExC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Uint32, Int32);
typedef ReportStatsExD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, int, int);
typedef ReportStatsImgC =
    Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Uint32, Int32, Pointer<Utf8>);
typedef ReportStatsImgD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, int, int, Pointer<Utf8>);
typedef ReportTableC = Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef ReportTableD = int Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef ReportDupD = int Function(Pointer<TTCatalog>, int, int, int, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, int);

// Ubicaciones, personas y préstamos; comparar una unidad con lo catalogado.
typedef TxtTxtIdC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef TxtTxtIdD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef IdTxtTxtC = Int32 Function(Pointer<TTCatalog>, Int64, Pointer<Utf8>, Pointer<Utf8>);
typedef IdTxtTxtD = int Function(Pointer<TTCatalog>, int, Pointer<Utf8>, Pointer<Utf8>);
typedef Txt3IdC = Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef Txt3IdD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef IdTxt3C = Int32 Function(Pointer<TTCatalog>, Int64, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef IdTxt3D = int Function(Pointer<TTCatalog>, int, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef LendC = Int64 Function(Pointer<TTCatalog>, Int64, Int64, Pointer<Utf8>, Int32, Pointer<Utf8>);
typedef LendD = int Function(Pointer<TTCatalog>, int, int, Pointer<Utf8>, int, Pointer<Utf8>);
typedef LoansC = Pointer<Utf8> Function(Pointer<TTCatalog>, Int32, Int64, Pointer<Utf8>);
typedef LoansD = Pointer<Utf8> Function(Pointer<TTCatalog>, int, int, Pointer<Utf8>);
typedef ExportC = Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef ExportD = int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>);
typedef ImportC = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, Int32);
typedef ImportD = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, int);
typedef CompareC = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, Int64);
typedef CompareD = Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, int);

/// Error del núcleo, con el mensaje en castellano que da tt_last_error().
class ErrorNucleo implements Exception {
  ErrorNucleo(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Funciones de la biblioteca. Cada isolate carga la suya con [Nucleo.cargar].
class Nucleo {
  Nucleo._(DynamicLibrary l)
    : version = l.lookupFunction<VersionC, VersionC>('tt_version'),
      lastError = l.lookupFunction<VersionC, VersionC>('tt_last_error'),
      free = l.lookupFunction<FreeC, FreeD>('tt_free'),
      open = l.lookupFunction<OpenC, OpenC>('tt_open'),
      openCompressed = l.lookupFunction<OpenCompC, OpenCompC>('tt_open_compressed'),
      openCompressedEx = l
          .lookupFunction<
            Pointer<TTCatalog> Function(Pointer<Utf8>, Pointer<Utf8>, Int32),
            Pointer<TTCatalog> Function(Pointer<Utf8>, Pointer<Utf8>, int)
          >('tt_open_compressed_ex'),
      rebuildIndexAt = l.lookupFunction<Int32 Function(Pointer<Utf8>), int Function(Pointer<Utf8>)>(
        'tt_rebuild_index_at',
      ),
      openProgress = l.lookupFunction<Int32 Function(), int Function()>('tt_open_progress'),
      saveProgress = l.lookupFunction<Int32 Function(), int Function()>('tt_save_progress'),
      scanProgress = l.lookupFunction<Int64 Function(), int Function()>('tt_scan_progress'),
      cancelScan = l.lookupFunction<Void Function(), void Function()>('tt_cancel_scan'),
      setReadMedia = l.lookupFunction<Void Function(Int32), void Function(int)>('tt_set_read_media'),
      setIncludeSystem = l.lookupFunction<Void Function(Int32), void Function(int)>('tt_set_include_system'),
      setLanguage = l.lookupFunction<Void Function(Int32), void Function(int)>('tt_set_language'),
      setNameFilter = l
          .lookupFunction<
            Void Function(Pointer<TTCatalog>, Pointer<Utf8>),
            void Function(Pointer<TTCatalog>, Pointer<Utf8>)
          >('tt_set_name_filter'),
      close = l.lookupFunction<CloseC, CloseD>('tt_close'),
      saveAs = l.lookupFunction<SaveAsC, SaveAsD>('tt_save_as'),
      groupAdd = l.lookupFunction<GroupAddC, GroupAddD>('tt_group_add'),
      groupAddUnit = l.lookupFunction<GroupUnitC, GroupUnitD>('tt_group_add_unit'),
      rename = l.lookupFunction<RenameC, RenameD>('tt_rename'),
      copyUnit = l.lookupFunction<CopyUnitC, CopyUnitD>('tt_copy_unit'),
      mergeUnit = l.lookupFunction<MergeUnitC, MergeUnitD>('tt_merge_unit'),
      mergeInto = l.lookupFunction<MergeIntoC, MergeIntoD>('tt_merge_into'),
      deleteUnit = l.lookupFunction<IdC, IdD>('tt_delete_unit'),
      deleteGroup = l.lookupFunction<DelGroupC, DelGroupD>('tt_delete_group'),
      deleteEntry = l.lookupFunction<IdC, IdD>('tt_delete_entry'),
      unitSetGroup = l.lookupFunction<GroupUnitC, GroupUnitD>('tt_unit_set_group'),
      groupSetParent = l.lookupFunction<GroupUnitC, GroupUnitD>('tt_group_set_parent'),
      setOrder = l
          .lookupFunction<
            Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>),
            int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>)
          >('tt_set_order'),
      stats = l.lookupFunction<JsonC, JsonC>('tt_stats'),
      groups = l.lookupFunction<JsonC, JsonC>('tt_groups'),
      units = l.lookupFunction<JsonC, JsonC>('tt_units'),
      children = l.lookupFunction<ChildrenC, ChildrenD>('tt_children'),
      pathOf = l.lookupFunction<PathOfC, PathOfD>('tt_path_of'),
      entry = l.lookupFunction<PathOfC, PathOfD>('tt_entry'),
      folderTotals = l.lookupFunction<PathOfC, PathOfD>('tt_folder_totals'),
      unitNewest = l.lookupFunction<PathOfC, PathOfD>('tt_unit_newest'),
      opticalDrives = l.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('tt_optical_drives'),
      eject = l.lookupFunction<Int32 Function(Pointer<Utf8>), int Function(Pointer<Utf8>)>('tt_eject'),
      setComment = l.lookupFunction<RenameComC, RenameComD>('tt_set_comment'),
      setAliases = l.lookupFunction<RenameComC, RenameComD>('tt_set_aliases'),
      setMedia = l.lookupFunction<RenameComC, RenameComD>('tt_set_media'),
      unitSetBarcode = l.lookupFunction<RenameComC, RenameComD>('tt_unit_set_barcode'),
      discId = l.lookupFunction<OpenVolC, OpenVolC>('tt_disc_id'),
      videoDiscKind = l.lookupFunction<OpenVolC, OpenVolC>('tt_video_disc_kind'),
      gameDiscKind = l.lookupFunction<OpenVolC, OpenVolC>('tt_game_disc_kind'),
      usbDriveAttach = l
          .lookupFunction<
            Pointer<Utf8> Function(Pointer<Utf8>, Int32, Int32, Int32, Int32),
            Pointer<Utf8> Function(Pointer<Utf8>, int, int, int, int)
          >('tt_usb_drive_attach'),
      usbTestAttach = l
          .lookupFunction<
            Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>),
            Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>)
          >('tt_usb_test_attach'),
      usbDriveDetach = l.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>(
        'tt_usb_drive_detach',
      ),
      usbTestAttachDisk = l
          .lookupFunction<
            Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>),
            Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>)
          >('tt_usb_test_attach_disk'),
      usbDiskVolumes = l.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('tt_usb_disk_volumes'),
      listVirtualDir = l.lookupFunction<Pointer<Utf8> Function(Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Utf8>)>(
        'tt_list_virtual_dir',
      ),
      romHashes = l.lookupFunction<RomHashesC, RomHashesD>('tt_rom_hashes'),
      datFind = l.lookupFunction<DatFindC, DatFindD>('tt_dat_find'),
      search = l.lookupFunction<SearchExC, SearchExD>('tt_search_ex'),
      searchMarks = l.lookupFunction<SearchMarksC, SearchMarksD>('tt_search_marks'),
      tags = l.lookupFunction<JsonC, JsonC>('tt_tags'),
      tagAdd = l.lookupFunction<TagAddC, TagAddD>('tt_tag_add'),
      tagUpdate = l.lookupFunction<TagUpdC, TagUpdD>('tt_tag_update'),
      tagDelete = l.lookupFunction<IdC, IdD>('tt_tag_delete'),
      setTag = l.lookupFunction<SetTagC, SetTagD>('tt_set_tag'),
      setRating = l.lookupFunction<SetRatingC, SetRatingD>('tt_set_rating'),
      unitSetNotes = l.lookupFunction<RenameComC, RenameComD>('tt_unit_set_notes'),
      undoEnable = l.lookupFunction<SaveAsC, SaveAsD>('tt_undo_enable'),
      undoBegin = l
          .lookupFunction<
            Int32 Function(Pointer<TTCatalog>, Pointer<Utf8>),
            int Function(Pointer<TTCatalog>, Pointer<Utf8>)
          >('tt_undo_begin'),
      undoPause = l.lookupFunction<Int32 Function(Pointer<TTCatalog>), int Function(Pointer<TTCatalog>)>(
        'tt_undo_pause',
      ),
      undo = l.lookupFunction<JsonC, JsonC>('tt_undo'),
      redo = l.lookupFunction<JsonC, JsonC>('tt_redo'),
      undoState = l.lookupFunction<JsonC, JsonC>('tt_undo_state'),
      importCdbank = l.lookupFunction<JsonPathC, JsonPathC>('tt_import_cdbank'),
      exportCdbank = l.lookupFunction<JsonPathC, JsonPathC>('tt_export_cdbank'),
      nameRepairs = l.lookupFunction<JsonC, JsonC>('tt_name_repairs'),
      repairNames = l
          .lookupFunction<
            Int64 Function(Pointer<TTCatalog>, Pointer<Utf8>),
            int Function(Pointer<TTCatalog>, Pointer<Utf8>)
          >('tt_repair_names'),
      loanSetDirection = l.lookupFunction<DelGroupC, DelGroupD>('tt_loan_set_direction'),
      scanPlan = l.lookupFunction<JsonPath2C, JsonPath2C>('tt_scan_plan_ex'),
      volumeOf = l.lookupFunction<OpenVolC, OpenVolC>('tt_volume_of'),
      setVolumeHints = l.lookupFunction<Int32 Function(Pointer<Utf8>), int Function(Pointer<Utf8>)>(
        'tt_set_volume_hints',
      ),
      scanAdd = l.lookupFunction<ScanAddExC, ScanAddExD>('tt_scan_add_ex'),
      addAudioCd = l.lookupFunction<AddAudioCdC, AddAudioCdD>('tt_add_audio_cd'),
      addItem = l.lookupFunction<AddItemC, AddItemD>('tt_add_item'),
      scanUpdate = l.lookupFunction<ScanUpdC, ScanUpdD>('tt_scan_update'),
      scanUpdateEx = l.lookupFunction<ScanUpdExC, ScanUpdExD>('tt_scan_update_ex'),
      report = l.lookupFunction<ReportC, ReportD>('tt_report_ex'),
      reportSelection = l.lookupFunction<ReportSelC, ReportSelD>('tt_report_selection'),
      duplicates = l.lookupFunction<DupC, DupD>('tt_duplicates'),
      reportDuplicates = l.lookupFunction<ReportDupC, ReportDupD>('tt_report_duplicates'),
      statsDetail = l.lookupFunction<JsonC, JsonC>('tt_stats_detail'),
      reportStats = l.lookupFunction<ReportStatsC, ReportStatsD>('tt_report_stats'),
      reportStatsEx = l.lookupFunction<ReportStatsExC, ReportStatsExD>('tt_report_stats_ex'),
      reportStatsImg = l.lookupFunction<ReportStatsImgC, ReportStatsImgD>('tt_report_stats_img'),
      reportUnits = l.lookupFunction<ReportUnitsC, ReportUnitsD>('tt_report_units'),
      reportTable = l.lookupFunction<ReportTableC, ReportTableD>('tt_report_table'),
      locations = l.lookupFunction<JsonC, JsonC>('tt_locations'),
      locationAdd = l.lookupFunction<TxtTxtIdC, TxtTxtIdD>('tt_location_add'),
      locationUpdate = l.lookupFunction<IdTxtTxtC, IdTxtTxtD>('tt_location_update'),
      locationDelete = l.lookupFunction<IdC, IdD>('tt_location_delete'),
      unitSetLocation = l.lookupFunction<GroupUnitC, GroupUnitD>('tt_unit_set_location'),
      borrowers = l.lookupFunction<JsonC, JsonC>('tt_borrowers'),
      borrowerAdd = l.lookupFunction<Txt3IdC, Txt3IdD>('tt_borrower_add'),
      borrowerUpdate = l.lookupFunction<IdTxt3C, IdTxt3D>('tt_borrower_update'),
      borrowerDelete = l.lookupFunction<IdC, IdD>('tt_borrower_delete'),
      lend = l.lookupFunction<LendC, LendD>('tt_lend'),
      loanReturn = l.lookupFunction<RenameComC, RenameComD>('tt_loan_return'),
      loanUpdate = l.lookupFunction<IdTxtTxtC, IdTxtTxtD>('tt_loan_update'),
      loanDelete = l.lookupFunction<IdC, IdD>('tt_loan_delete'),
      loans = l.lookupFunction<LoansC, LoansD>('tt_loans'),
      loansExport = l.lookupFunction<ExportC, ExportD>('tt_loans_export'),
      loansImport = l.lookupFunction<ImportC, ImportD>('tt_loans_import'),
      compareUnit = l.lookupFunction<CompareC, CompareD>('tt_compare_unit');

  final Pointer<Utf8> Function() version;
  final Pointer<Utf8> Function() lastError;
  final FreeD free;
  final Pointer<TTCatalog> Function(Pointer<Utf8>) open;
  final Pointer<TTCatalog> Function(Pointer<Utf8>, Pointer<Utf8>) openCompressed;
  final Pointer<TTCatalog> Function(Pointer<Utf8>, Pointer<Utf8>, int) openCompressedEx;
  final int Function(Pointer<Utf8>) rebuildIndexAt;
  final int Function() openProgress, scanProgress, saveProgress;
  final void Function() cancelScan;
  final void Function(int) setReadMedia;
  final void Function(int) setIncludeSystem;
  final void Function(int) setLanguage;
  final void Function(Pointer<TTCatalog>, Pointer<Utf8>) setNameFilter;
  final CloseD close;
  final SaveAsD saveAs;
  final GroupAddD groupAdd;
  final GroupUnitD groupAddUnit;
  final RenameD rename;
  final CopyUnitD copyUnit;
  final MergeUnitD mergeUnit;
  final MergeIntoD mergeInto;
  final IdD deleteUnit;
  final DelGroupD deleteGroup;
  final IdD deleteEntry;
  final GroupUnitD unitSetGroup;
  final GroupUnitD groupSetParent;
  final int Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>) setOrder;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) stats;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) groups;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) units;
  final ChildrenD children;
  final PathOfD pathOf;
  final PathOfD entry;
  final PathOfD folderTotals;
  final PathOfD unitNewest;
  final Pointer<Utf8> Function() opticalDrives;
  final int Function(Pointer<Utf8>) eject;
  final RenameComD setComment;
  final RenameComD setAliases;
  final RenameComD setMedia;
  final RenameComD unitSetBarcode;
  final Pointer<Utf8> Function(Pointer<Utf8>) discId;
  final Pointer<Utf8> Function(Pointer<Utf8>) gameDiscKind;
  final Pointer<Utf8> Function(Pointer<Utf8>) videoDiscKind;
  final Pointer<Utf8> Function(Pointer<Utf8>, int, int, int, int) usbDriveAttach;
  final Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>) usbTestAttach;
  final void Function(Pointer<Utf8>) usbDriveDetach;
  final Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>) usbTestAttachDisk;
  final Pointer<Utf8> Function() usbDiskVolumes;
  final Pointer<Utf8> Function(Pointer<Utf8>) listVirtualDir;
  final RomHashesD romHashes;
  final DatFindD datFind;
  final SearchExD search;
  final SearchMarksD searchMarks;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) tags;
  final TagAddD tagAdd;
  final TagUpdD tagUpdate;
  final IdD tagDelete;
  final SetTagD setTag;
  final SetRatingD setRating;
  final RenameComD unitSetNotes;
  final SaveAsD undoEnable;
  final int Function(Pointer<TTCatalog>, Pointer<Utf8>) undoBegin;
  final int Function(Pointer<TTCatalog>) undoPause;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) undo;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) redo;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) undoState;
  final Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>) importCdbank;
  final Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>) exportCdbank;

  /// «Reparar nombres mal leídos»: lo que se puede reparar (JSON) y repararlo («tipo:id» por línea; '' = todo).
  final Pointer<Utf8> Function(Pointer<TTCatalog>) nameRepairs;
  final int Function(Pointer<TTCatalog>, Pointer<Utf8>) repairNames;
  final DelGroupD loanSetDirection;
  final Pointer<Utf8> Function(Pointer<TTCatalog>, Pointer<Utf8>, Pointer<Utf8>) scanPlan;
  final Pointer<Utf8> Function(Pointer<Utf8>) volumeOf;

  /// Android: nombre y número de serie de las unidades, dados por el sistema (una por línea, con tabuladores).
  final int Function(Pointer<Utf8>) setVolumeHints;
  final ScanAddExD scanAdd;
  final AddAudioCdD addAudioCd;
  final AddItemD addItem;
  final ScanUpdD scanUpdate;
  final ScanUpdExD scanUpdateEx;
  final ReportD report;
  final ReportUnitsD reportUnits;
  final ReportSelD reportSelection;
  final DupD duplicates;
  final ReportDupD reportDuplicates;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) statsDetail;
  final ReportStatsD reportStats;
  final ReportStatsExD reportStatsEx;
  final ReportStatsImgD reportStatsImg;
  final ReportTableD reportTable;
  final Pointer<Utf8> Function(Pointer<TTCatalog>) locations, borrowers;
  final TxtTxtIdD locationAdd;
  final IdTxtTxtD locationUpdate, loanUpdate;
  final IdD locationDelete, borrowerDelete, loanDelete;
  final GroupUnitD unitSetLocation;
  final Txt3IdD borrowerAdd;
  final IdTxt3D borrowerUpdate;
  final LendD lend;
  final RenameComD loanReturn;
  final LoansD loans;
  final ExportD loansExport;
  final ImportD loansImport;
  final CompareD compareUnit;

  static Nucleo? _instancia;

  /// Carga la biblioteca (una vez por isolate). La variable de entorno
  /// TOTALTECA_LIB permite indicar otra ruta (pruebas).
  static Nucleo cargar() => _instancia ??= Nucleo._(_abrirBiblioteca());

  static DynamicLibrary _abrirBiblioteca() {
    final propia = Platform.environment['TOTALTECA_LIB'];
    if (propia != null && propia.isNotEmpty) return DynamicLibrary.open(propia);
    // Junto al programa: en Windows, totalteca.dll en la carpeta del .exe;
    // en Linux, lib/libtotalteca.so (dlopen no mira el RUNPATH del programa).
    final dir = File(Platform.resolvedExecutable).parent.path;
    if (Platform.isWindows) {
      final junto = '$dir\\totalteca.dll';
      return DynamicLibrary.open(File(junto).existsSync() ? junto : 'totalteca.dll');
    }
    if (Platform.isAndroid) return DynamicLibrary.open('libtotalteca.so');
    final junto = '$dir/lib/libtotalteca.so';
    return DynamicLibrary.open(File(junto).existsSync() ? junto : 'libtotalteca.so');
  }

  String ultimoError() {
    final m = lastError().toDartString();
    return m.isEmpty ? tr('Error desconocido del núcleo.') : m;
  }

  /// Convierte un char* JSON del núcleo en texto y lo libera.
  String tomar(Pointer<Utf8> p) {
    if (p == nullptr) throw ErrorNucleo(ultimoError());
    try {
      return p.toDartString();
    } finally {
      free(p);
    }
  }
}

/// Ejecuta [f] con cadenas UTF-8 temporales que se liberan al terminar.
T conCadenas<T>(List<String?> textos, T Function(List<Pointer<Utf8>> p) f) {
  final ps = [for (final t in textos) t == null ? nullptr.cast<Utf8>() : t.toNativeUtf8()];
  try {
    return f(ps);
  } finally {
    for (final p in ps) {
      if (p != nullptr) malloc.free(p);
    }
  }
}
