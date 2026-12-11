import 'package:flutter/material.dart';

import 'state/app_state.dart';
import 'ui/login_screen.dart';
import 'ui/plants_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.init();
  runApp(PlantApp(state: state));
}

class PlantApp extends StatelessWidget {
  const PlantApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) => MaterialApp(
        key: ValueKey(state.isSignedIn),
        title: 'Уход за растениями',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
        home: state.isSignedIn
            ? PlantsScreen(state: state)
            : LoginScreen(
                onLogin: state.signIn,
                initialBaseUrl: state.api.baseUrl,
                onSaveBaseUrl: state.setBaseUrl,
              ),
      ),
    );
  }
}
