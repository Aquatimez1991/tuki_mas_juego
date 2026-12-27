import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'app/home_screen.dart';
import 'app/theme.dart';
import 'core/app_state.dart';
import 'core/sound.dart';
import 'core/voice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final app = AppState(
    directory: await getApplicationDocumentsDirectory(),
    voice: Voice(DeviceVoice()),
    sound: DeviceSound(),
  );
  // Nada suena al salir de la aplicación.
  AppLifecycleListener(onHide: app.hush);
  runApp(TukiMasJuegos(app: app));
  await app.load();
}

class TukiMasJuegos extends StatelessWidget {
  final AppState app;
  const TukiMasJuegos({super.key, required this.app});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tuki Más Juegos',
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: HomeScreen(app: app),
  );
}
