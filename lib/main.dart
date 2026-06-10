import 'package:counter_test_clean/screens/single_image_screen.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const YOLOExampleApp());
}

class YOLOExampleApp extends StatelessWidget {
  const YOLOExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'test',
      themeMode: ThemeMode.dark,
      theme: ThemeData.dark(useMaterial3: true),
      initialRoute: '/single',
      routes: {'/single': (_) => const SingleImageScreen()},
    );
  }
}
