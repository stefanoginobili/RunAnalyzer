import 'package:flutter/material.dart';

import 'state/app_controller.dart';
import 'ui/dashboard_screen.dart';
import 'ui/theme/lab_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  await controller.initialize();

  runApp(RunAnalyzerApp(controller: controller));
}

class RunAnalyzerApp extends StatelessWidget {
  final AppController controller;

  const RunAnalyzerApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RunAnalyzer — Running Biomechanics Lab',
      color: LabTheme.background,
      debugShowCheckedModeBanner: false,
      theme: LabTheme.darkTheme,
      home: DashboardScreen(controller: controller),
    );
  }
}
