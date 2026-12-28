import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';

/// Entry point for embedding Crop Doctor inside another Flutter application.
/// The nested navigator keeps Crop's existing routes inside the host route.
class CropModule extends StatelessWidget {
  const CropModule({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crop Doctor'),
        leading: BackButton(onPressed: () => Navigator.of(context).pop()),
      ),
      body: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => const SplashScreen(),
        ),
      ),
    );
  }
}
