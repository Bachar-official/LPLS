// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @file.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get file;

  /// No description provided for @screen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get screen;

  /// No description provided for @project.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get project;

  /// No description provided for @effect.
  ///
  /// In en, this message translates to:
  /// **'Effect editor'**
  String get effect;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @theme_light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get theme_light;

  /// No description provided for @theme_dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get theme_dark;

  /// No description provided for @theme_system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get theme_system;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open...'**
  String get open;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @save_as.
  ///
  /// In en, this message translates to:
  /// **'Save as...'**
  String get save_as;

  /// No description provided for @exit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exit;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @import.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get import;

  /// No description provided for @effect_clear.
  ///
  /// In en, this message translates to:
  /// **'Clear effect'**
  String get effect_clear;

  /// No description provided for @locale.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get locale;

  /// No description provided for @locale_en.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get locale_en;

  /// No description provided for @locale_ru.
  ///
  /// In en, this message translates to:
  /// **'Русский'**
  String get locale_ru;

  /// No description provided for @no_device.
  ///
  /// In en, this message translates to:
  /// **'No device'**
  String get no_device;

  /// Current page indicator
  ///
  /// In en, this message translates to:
  /// **'Current page: {pageNumber}'**
  String current_page(int pageNumber);

  /// No description provided for @select_midi.
  ///
  /// In en, this message translates to:
  /// **'Select MIDI Device'**
  String get select_midi;

  /// No description provided for @no_devices.
  ///
  /// In en, this message translates to:
  /// **'Devices not found'**
  String get no_devices;

  /// No description provided for @audio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get audio;

  /// No description provided for @midi.
  ///
  /// In en, this message translates to:
  /// **'MIDI'**
  String get midi;

  /// No description provided for @no_connected.
  ///
  /// In en, this message translates to:
  /// **'No devices connected or incompatible device connected'**
  String get no_connected;

  /// No description provided for @no_effect.
  ///
  /// In en, this message translates to:
  /// **'No effect'**
  String get no_effect;

  /// Effect editor header
  ///
  /// In en, this message translates to:
  /// **'Effect editor - frame #{frameNumber}'**
  String frame_number(int frameNumber);

  /// No description provided for @no_effect_body.
  ///
  /// In en, this message translates to:
  /// **'There is no effect yet.\nPlease edit effect from Project screen, or create one by clicking on the \"+\" icon.'**
  String get no_effect_body;

  /// No description provided for @no_frames.
  ///
  /// In en, this message translates to:
  /// **'No frames for this effect'**
  String get no_frames;

  /// No description provided for @no_files.
  ///
  /// In en, this message translates to:
  /// **'No files attached yet'**
  String get no_files;

  /// Track editor header
  ///
  /// In en, this message translates to:
  /// **'Track editor ({mode})'**
  String track_editor(String mode);

  /// No description provided for @audio_slicer.
  ///
  /// In en, this message translates to:
  /// **'Audio slicer'**
  String get audio_slicer;

  /// No description provided for @slicer_drop_hint.
  ///
  /// In en, this message translates to:
  /// **'Drop a WAV or MP3 file here'**
  String get slicer_drop_hint;

  /// No description provided for @slicer_razor.
  ///
  /// In en, this message translates to:
  /// **'Razor'**
  String get slicer_razor;

  /// No description provided for @slicer_listen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get slicer_listen;

  /// No description provided for @slicer_delete_tool.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get slicer_delete_tool;

  /// No description provided for @slicer_snap.
  ///
  /// In en, this message translates to:
  /// **'Snap'**
  String get slicer_snap;

  /// No description provided for @slicer_snap_bar.
  ///
  /// In en, this message translates to:
  /// **'1'**
  String get slicer_snap_bar;

  /// No description provided for @slicer_snap_half.
  ///
  /// In en, this message translates to:
  /// **'1/2'**
  String get slicer_snap_half;

  /// No description provided for @slicer_snap_quarter.
  ///
  /// In en, this message translates to:
  /// **'1/4'**
  String get slicer_snap_quarter;

  /// No description provided for @slicer_snap_eighth.
  ///
  /// In en, this message translates to:
  /// **'1/8'**
  String get slicer_snap_eighth;

  /// No description provided for @slicer_snap_none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get slicer_snap_none;

  /// No description provided for @slicer_bpm.
  ///
  /// In en, this message translates to:
  /// **'BPM'**
  String get slicer_bpm;

  /// No description provided for @slicer_tap.
  ///
  /// In en, this message translates to:
  /// **'Tap'**
  String get slicer_tap;

  /// No description provided for @slicer_tap_beats.
  ///
  /// In en, this message translates to:
  /// **'Beats'**
  String get slicer_tap_beats;

  /// No description provided for @slicer_tap_bars.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get slicer_tap_bars;

  /// No description provided for @slicer_tap_hint.
  ///
  /// In en, this message translates to:
  /// **'Tap in time with the selected unit (beats = quarter notes, bars = full 4/4 bars). Press 2–8 times.'**
  String get slicer_tap_hint;

  /// No description provided for @slicer_stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get slicer_stop;

  /// No description provided for @slicer_undo_cut.
  ///
  /// In en, this message translates to:
  /// **'Undo cut'**
  String get slicer_undo_cut;

  /// No description provided for @slicer_no_file.
  ///
  /// In en, this message translates to:
  /// **'No audio file loaded'**
  String get slicer_no_file;

  /// No description provided for @slicer_samples.
  ///
  /// In en, this message translates to:
  /// **'samples'**
  String get slicer_samples;

  /// No description provided for @slicer_output_dir.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get slicer_output_dir;

  /// No description provided for @slicer_output_not_set.
  ///
  /// In en, this message translates to:
  /// **'Output directory is not set'**
  String get slicer_output_not_set;

  /// No description provided for @slicer_pick_output_dir.
  ///
  /// In en, this message translates to:
  /// **'Select samples output directory'**
  String get slicer_pick_output_dir;

  /// No description provided for @slicer_volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get slicer_volume;

  /// No description provided for @slicer_zoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get slicer_zoom;

  /// No description provided for @slicer_nav_hint.
  ///
  /// In en, this message translates to:
  /// **'LMB: cut · RMB: remove cut · Wheel: zoom · Shift+Wheel or MMB drag: scroll'**
  String get slicer_nav_hint;

  /// No description provided for @slicer_listen_hint.
  ///
  /// In en, this message translates to:
  /// **'LMB: play sample · RMB: stop · Del: remove/restore sample · Wheel: zoom'**
  String get slicer_listen_hint;

  /// No description provided for @slicer_delete_hint.
  ///
  /// In en, this message translates to:
  /// **'LMB: remove/restore sample (marked with hatching) · Wheel: zoom · Shift+Wheel: scroll'**
  String get slicer_delete_hint;

  /// No description provided for @slicer_restore_samples.
  ///
  /// In en, this message translates to:
  /// **'Restore removed'**
  String get slicer_restore_samples;

  /// No description provided for @slicer_all_excluded.
  ///
  /// In en, this message translates to:
  /// **'All samples are removed. Restore at least one sample to export.'**
  String get slicer_all_excluded;

  /// No description provided for @slicer_unsupported_format.
  ///
  /// In en, this message translates to:
  /// **'Only WAV and MP3 files are supported'**
  String get slicer_unsupported_format;

  /// Info bar after exporting samples
  ///
  /// In en, this message translates to:
  /// **'Saved {count} samples'**
  String slicer_saved(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
