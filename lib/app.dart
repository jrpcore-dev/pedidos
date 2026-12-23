import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/providers/app_provider.dart';
import 'core/services/ajustes_service.dart';
import 'core/services/impresora_service.dart';
import 'core/theme.dart';
import 'core/utils/constantes.dart';
import 'screens/pantalla_carga.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppProvider()..iniciar()),
        ChangeNotifierProvider(create: (_) => ImpresoraService()..cargar()),
        ChangeNotifierProvider(create: (_) => AjustesService()..cargar()),
      ],
      child: Consumer<AjustesService>(
        builder: (context, ajustes, _) {
          return MaterialApp(
            title: AppConstantes.nombreApp,
            debugShowCheckedModeBanner: false,
            theme: AppTema.light(),
            darkTheme: AppTema.dark(),
            themeMode: ajustes.themeMode,
            home: const PantallaCarga(),
          );
        },
      ),
    );
  }
}
