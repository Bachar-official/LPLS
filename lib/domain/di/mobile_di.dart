import 'package:material_ui/material_ui.dart';
import 'package:lpls/constants/audio.dart';
import 'package:lpls/domain/entiy/manager_deps.dart';
import 'package:lpls/feature/mobile_project/mobile_project_holder.dart';
import 'package:lpls/feature/mobile_project/mobile_project_manager.dart';
// ignore: depend_on_referenced_packages
import 'package:logger/logger.dart';
import 'package:minisound/player.dart' as minisound;

class MobileDI {
  late final MobileProjectHolder projectHolder;
  late final MobileProjectManager projectManager;

  final Logger logger = Logger();
  final GlobalKey<ScaffoldMessengerState> scaffoldKey =
      GlobalKey<ScaffoldMessengerState>();
  late final MobileManagerDeps deps;

  late final minisound.Player audioEngine;

  MobileDI() {
    audioEngine = minisound.Player();
    deps = (logger: logger, scaffoldKey: scaffoldKey);

    projectHolder = MobileProjectHolder(engine: audioEngine);
    projectManager = MobileProjectManager(holder: projectHolder, deps: deps);
  }

  Future<void> init() async {
    logger.d('Initializing mobile DI...');
    await audioEngine.init(audioPeriodMs);
    await audioEngine.start();
    await projectManager.getDevices();
    await projectManager.restoreLastProject();
  }
}

final mobileDI = MobileDI();

