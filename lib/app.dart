import 'package:flutter/material.dart';

import 'screens/bootstrap.dart';
import 'theme.dart';
import 'widgets/soft_keyboard.dart';

class SalonApp extends StatelessWidget {
  const SalonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salon',
      debugShowCheckedModeBanner: false,
      theme: SalonTheme.dark,
      builder: (context, child) {
        return SoftKeyboardHost(
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const Bootstrap(),
    );
  }
}
