// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get file => 'Файл';

  @override
  String get screen => 'Экран';

  @override
  String get project => 'Проект';

  @override
  String get effect => 'Редактор эффекта';

  @override
  String get theme => 'Тема';

  @override
  String get theme_light => 'Светлая';

  @override
  String get theme_dark => 'Тёмная';

  @override
  String get theme_system => 'Системная';

  @override
  String get open => 'Открыть...';

  @override
  String get save => 'Сохранить';

  @override
  String get save_as => 'Сохранить как...';

  @override
  String get exit => 'Выйти';

  @override
  String get export => 'Экспортировать';

  @override
  String get import => 'Импортировать';

  @override
  String get effect_clear => 'Очистить эффект';

  @override
  String get locale => 'Язык';

  @override
  String get locale_en => 'English';

  @override
  String get locale_ru => 'Русский';

  @override
  String get no_device => 'Нет устройства';

  @override
  String current_page(int pageNumber) {
    return 'Текущая страница: $pageNumber';
  }

  @override
  String get select_midi => 'Выбрать устройство MIDI';

  @override
  String get no_devices => 'Устройства не найдены';

  @override
  String get audio => 'Аудио';

  @override
  String get midi => 'MIDI';

  @override
  String get no_connected =>
      'Нет подключённых устройств или соединено несовместимое устройство';

  @override
  String get no_effect => 'Нет эффекта';

  @override
  String frame_number(int frameNumber) {
    return 'Редкатор эффекта - кадр №$frameNumber';
  }

  @override
  String get no_effect_body =>
      'Эффекта пока нет\nПожалуйста, откройте существующий эффект или создайте первый кадр, нажав на кнопку \"+\"';

  @override
  String get no_frames => 'Нет кадров';

  @override
  String get no_files => 'Пока что нет файлов';

  @override
  String track_editor(String mode) {
    return 'Редактор трека ($mode)';
  }

  @override
  String get audio_slicer => 'Нарезка аудио';

  @override
  String get slicer_drop_hint => 'Перетащите файл WAV или MP3 сюда';

  @override
  String get slicer_razor => 'Бритва';

  @override
  String get slicer_listen => 'Прослушать';

  @override
  String get slicer_delete_tool => 'Удалить';

  @override
  String get slicer_snap => 'Снаппинг';

  @override
  String get slicer_snap_bar => '1';

  @override
  String get slicer_snap_half => '1/2';

  @override
  String get slicer_snap_quarter => '1/4';

  @override
  String get slicer_snap_eighth => '1/8';

  @override
  String get slicer_snap_none => 'Без снаппинга';

  @override
  String get slicer_bpm => 'BPM';

  @override
  String get slicer_tap => 'Тап';

  @override
  String get slicer_tap_beats => 'Доли';

  @override
  String get slicer_tap_bars => 'Такты';

  @override
  String get slicer_tap_hint =>
      'Нажимайте в темпе выбранной единицы (доли — четверти, такты — полные такты 4/4). Нажмите 2–8 раз подряд.';

  @override
  String get slicer_stop => 'Стоп';

  @override
  String get slicer_undo_cut => 'Отменить разрез';

  @override
  String get slicer_no_file => 'Аудиофайл не загружен';

  @override
  String get slicer_samples => 'сэмпл(ов)';

  @override
  String get slicer_output_dir => 'Папка';

  @override
  String get slicer_output_not_set => 'Папка сохранения не задана';

  @override
  String get slicer_pick_output_dir => 'Выберите папку для сохранения сэмплов';

  @override
  String get slicer_volume => 'Громкость';

  @override
  String get slicer_zoom => 'Масштаб';

  @override
  String get slicer_nav_hint =>
      'ЛКМ: разрез · ПКМ: удалить разрез · Колесо: масштаб · Shift+колесо или СКМ: прокрутка';

  @override
  String get slicer_listen_hint =>
      'ЛКМ: слушать сэмпл · ПКМ: стоп · Del: удалить/вернуть сэмпл · Колесо: масштаб';

  @override
  String get slicer_delete_hint =>
      'ЛКМ: удалить/вернуть сэмпл (отмечены штриховкой) · Колесо: масштаб · Shift+колесо: прокрутка';

  @override
  String get slicer_restore_samples => 'Вернуть удалённые';

  @override
  String get slicer_all_excluded =>
      'Все сэмплы удалены. Верните хотя бы один сэмпл для сохранения.';

  @override
  String get slicer_unsupported_format =>
      'Поддерживаются только файлы WAV и MP3';

  @override
  String slicer_saved(int count) {
    return 'Сохранено сэмплов: $count';
  }
}
