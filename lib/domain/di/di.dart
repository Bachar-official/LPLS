import 'package:material_ui/material_ui.dart';
import 'package:lpls/constants/audio.dart';
import 'package:lpls/domain/entiy/manager_deps.dart';
import 'package:lpls/domain/service/settings_service.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_file_manager.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_holder.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_manager.dart';
import 'package:lpls/feature/effect_editor/effect_holder.dart';
import 'package:lpls/feature/effect_editor/effect_manager.dart';
import 'package:lpls/feature/home/home_holder.dart';
import 'package:lpls/feature/home/home_manager.dart';
import 'package:lpls/feature/project/project_holder.dart';
import 'package:lpls/feature/project/project_manager.dart';
// ignore: depend_on_referenced_packages
import 'package:logger/logger.dart';
import 'package:lpls/feature/track_editor/track_holder.dart';
import 'package:lpls/feature/track_editor/track_manager.dart';
import 'package:minisound/player_flutter.dart' as minisound;

class DI {
  late final ProjectHolder projectHolder;
  late final ProjectManager projectManager;

  late final HomeHolder homeHolder;
  late final HomeManager homeManager;

  late final EffectHolder effectHolder;
  late final EffectManager effectManager;

  late final TrackHolder trackHolder;
  late final TrackManager trackManager;

  late final AudioSlicerHolder audioSlicerHolder;
  late final AudioSlicerManager audioSlicerManager;

  late final SettingsService settingsService;

  final Logger logger = Logger();
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  late final ManagerDeps deps;

  late final minisound.Player audioEngine;

  DI() {
    audioEngine = minisound.Player();
    deps = (logger: logger, navigatorKey: navigatorKey);
    settingsService = SettingsService();

    homeHolder = HomeHolder();
    homeManager = HomeManager(deps: deps, holder: homeHolder);

    effectHolder = EffectHolder();
    effectManager = EffectManager(
      deps: deps,
      holder: effectHolder,
      homeManager: homeManager,
    );

    trackHolder = TrackHolder();
    trackManager = TrackManager(
      deps: deps,
      holder: trackHolder,
      homeManager: homeManager,
    );

    audioSlicerHolder = AudioSlicerHolder();
    audioSlicerManager = AudioSlicerManager(
      holder: audioSlicerHolder,
      fileManager: AudioSlicerFileManager(settings: settingsService),
      settings: settingsService,
      deps: deps,
      homeManager: homeManager,
      audioEngine: audioEngine,
    );

    projectHolder = ProjectHolder(engine: audioEngine);
    projectManager = ProjectManager(
      holder: projectHolder,
      deps: deps,
      effectManager: effectManager,
      trackManager: trackManager,
      homeManager: homeManager,
    );
  }

  Future<void> init() async {
    await settingsService.load();
    homeHolder.setTheme(settingsService.settings.theme);
    homeHolder.setLocale(settingsService.settings.locale);
    audioSlicerHolder.setBpm(settingsService.settings.bpm);
    audioSlicerHolder.setVolume(settingsService.settings.volume);

    await audioEngine.init(audioPeriodMs);
    await audioEngine.start();
    await projectManager.getDevices();
  }
}

final di = DI();
