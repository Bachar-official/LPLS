// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get file => 'File';

  @override
  String get screen => 'Screen';

  @override
  String get project => 'Project';

  @override
  String get effect => 'Effect editor';

  @override
  String get theme => 'Theme';

  @override
  String get theme_light => 'Light';

  @override
  String get theme_dark => 'Dark';

  @override
  String get theme_system => 'System';

  @override
  String get open => 'Open...';

  @override
  String get save => 'Save';

  @override
  String get save_as => 'Save as...';

  @override
  String get exit => 'Exit';

  @override
  String get export => 'Export';

  @override
  String get import => 'Import';

  @override
  String get effect_clear => 'Clear effect';

  @override
  String get locale => 'Language';

  @override
  String get locale_en => 'English';

  @override
  String get locale_ru => 'Русский';

  @override
  String get no_device => 'No device';

  @override
  String current_page(int pageNumber) {
    return 'Current page: $pageNumber';
  }

  @override
  String get select_midi => 'Select MIDI Device';

  @override
  String get no_devices => 'Devices not found';

  @override
  String get audio => 'Audio';

  @override
  String get midi => 'MIDI';

  @override
  String get no_connected =>
      'No devices connected or incompatible device connected';

  @override
  String get no_effect => 'No effect';

  @override
  String frame_number(int frameNumber) {
    return 'Effect editor - frame #$frameNumber';
  }

  @override
  String get no_effect_body =>
      'There is no effect yet.\nPlease edit effect from Project screen, or create one by clicking on the \"+\" icon.';

  @override
  String get no_frames => 'No frames for this effect';

  @override
  String get no_files => 'No files attached yet';

  @override
  String track_editor(String mode) {
    return 'Track editor ($mode)';
  }

  @override
  String get audio_slicer => 'Audio slicer';

  @override
  String get slicer_drop_hint => 'Drop a WAV or MP3 file here';

  @override
  String get slicer_razor => 'Razor';

  @override
  String get slicer_listen => 'Listen';

  @override
  String get slicer_delete_tool => 'Delete';

  @override
  String get slicer_snap => 'Snap';

  @override
  String get slicer_snap_bar => '1';

  @override
  String get slicer_snap_half => '1/2';

  @override
  String get slicer_snap_quarter => '1/4';

  @override
  String get slicer_snap_eighth => '1/8';

  @override
  String get slicer_snap_none => 'None';

  @override
  String get slicer_bpm => 'BPM';

  @override
  String get slicer_tap => 'Tap';

  @override
  String get slicer_tap_beats => 'Beats';

  @override
  String get slicer_tap_bars => 'Bars';

  @override
  String get slicer_tap_hint =>
      'Tap in time with the selected unit (beats = quarter notes, bars = full 4/4 bars). Press 2–8 times.';

  @override
  String get slicer_stop => 'Stop';

  @override
  String get slicer_undo_cut => 'Undo cut';

  @override
  String get slicer_no_file => 'No audio file loaded';

  @override
  String get slicer_samples => 'samples';

  @override
  String get slicer_output_dir => 'Output';

  @override
  String get slicer_output_not_set => 'Output directory is not set';

  @override
  String get slicer_pick_output_dir => 'Select samples output directory';

  @override
  String get slicer_volume => 'Volume';

  @override
  String get slicer_zoom => 'Zoom';

  @override
  String get slicer_nav_hint =>
      'LMB: cut · RMB: remove cut · Wheel: zoom · Shift+Wheel or MMB drag: scroll';

  @override
  String get slicer_listen_hint =>
      'LMB: play sample · RMB: stop · Del: remove/restore sample · Wheel: zoom';

  @override
  String get slicer_delete_hint =>
      'LMB: remove/restore sample (marked with hatching) · Wheel: zoom · Shift+Wheel: scroll';

  @override
  String get slicer_restore_samples => 'Restore removed';

  @override
  String get slicer_all_excluded =>
      'All samples are removed. Restore at least one sample to export.';

  @override
  String get slicer_unsupported_format =>
      'Only WAV and MP3 files are supported';

  @override
  String slicer_saved(int count) {
    return 'Saved $count samples';
  }
}
