import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'theme/app_theme.dart';

class OnTimeQuestApp extends StatelessWidget {
  const OnTimeQuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OnTime Quest',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Dark status bar icons, also on screens without an app bar.
      builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: child!,
      ),
      home: const HomeShell(),
    );
  }
}
