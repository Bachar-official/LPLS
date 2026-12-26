import 'package:material_ui/material_ui.dart';
import 'package:lpls/domain/di/mobile_di.dart';
import 'package:lpls/feature/mobile_project/mobile_project_screen.dart';

class MobileApp extends StatelessWidget {
  const MobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: const MobileProjectScreen(),
      scaffoldMessengerKey: mobileDI.scaffoldKey,
      theme: ThemeData.from(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.red),
      ),
    );
  }
}

