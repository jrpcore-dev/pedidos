// Prueba básica de humo: la aplicación se construye sin errores.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_notas/data/database/app_database.dart';

import 'package:app_notas/app.dart';
import 'package:app_notas/core/utils/constantes.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_MX');
    sqfliteFfiInit();
    await AppDatabase.instance.abrirEnMemoria(databaseFactoryFfi);
  });

  testWidgets('La app se construye correctamente', (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    // Primero aparece la pantalla de carga con el nombre de la app.
    expect(find.text(AppConstantes.nombreApp), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
    // El menú se abre con el botón de hamburguesa.
    expect(find.byIcon(Icons.menu), findsWidgets);
    await tester.tap(find.byIcon(Icons.menu).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(AppConstantes.nombreApp), findsOneWidget);
  });
}
