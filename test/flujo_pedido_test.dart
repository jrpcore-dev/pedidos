// Recorre la interfaz real para levantar un pedido de principio a fin.
// Con CAPTURAS=1 además guarda imágenes de cada paso en test/capturas/.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_notas/app.dart';
import 'package:app_notas/data/database/app_database.dart';
import 'package:app_notas/data/repositories/venta_repository.dart';

final _capturas = Platform.environment['CAPTURAS'] == '1';

Future<void> _cargarFuentes() async {
  final cache = File(
    Platform.resolvedExecutable,
  ).parent.parent.parent.parent.path;
  final dir = '$cache/artifacts/material_fonts';
  Future<void> cargar(String familia, List<String> archivos) async {
    final loader = FontLoader(familia);
    for (final a in archivos) {
      final f = File('$dir/$a');
      if (f.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await cargar('Roboto', [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
  ]);
  await cargar('MaterialIcons', ['materialicons-regular.otf']);
}

Future<void> _esperar(WidgetTester tester) async {
  // La base corre en otro hilo: se le da tiempo real y luego se pintan frames.
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _captura(WidgetTester tester, String nombre) async {
  if (!_capturas) return;
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('capturas/$nombre.png'),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_MX');
    if (_capturas) await _cargarFuentes();
  });

  setUp(() async {
    sqfliteFfiInit();
    await AppDatabase.instance.close();
    await AppDatabase.instance.abrirEnMemoria(databaseFactoryFfi);
  });

  testWidgets('levantar un pedido desde Inicio', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const App());
    await _esperar(tester);

    expect(find.text('¿A quién le vas a vender?'), findsOneWidget);
    expect(find.text('Abarrotes López'), findsOneWidget);
    await _captura(tester, '1_inicio');

    // Paso 1: elegir cliente desde Inicio.
    await tester.tap(find.text('Abarrotes López'));
    await _esperar(tester);
    expect(find.text('Nuevo pedido'), findsWidgets);
    expect(find.text('Abarrotes López'), findsWidgets);
    await _captura(tester, '2_pedido_vacio');

    // Paso 2: agregar productos desde el catálogo.
    await tester.tap(find.text('Agregar productos'));
    await _esperar(tester);
    final bolsa = find.ancestor(
      of: find.text('Bolsa negra 60x90'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: bolsa, matching: find.byIcon(Icons.add)).last,
    );
    await tester.pump();
    await tester.tap(
      find.descendant(of: bolsa, matching: find.byIcon(Icons.add)).last,
    );
    await tester.pump();
    await tester.tap(find.text('Escoba cerdas duras'));
    await _esperar(tester);
    await _captura(tester, '3_catalogo');
    await tester.tap(find.text('Listo, ver pedido'));
    await _esperar(tester);
    expect(find.text('2 productos'), findsOneWidget);
    await _captura(tester, '4_pedido');

    // Paso 3: confirmar y guardar.
    await tester.tap(find.text('Revisar pedido'));
    await _esperar(tester);
    expect(find.text('Nota de pedido'), findsOneWidget);
    await _captura(tester, '5_confirmar');
    await tester.tap(find.text('A crédito'));
    await tester.pump();
    await tester.ensureVisible(find.text('Guardar pedido'));
    await tester.tap(find.text('Guardar pedido'));
    await _esperar(tester);

    final ventas = await tester.runAsync(
      () => VentaRepository().obtenerVentas(),
    );
    expect(ventas, hasLength(1));
    expect(ventas!.first.total, 2 * 4 + 40);
    expect(ventas.first.clienteNombre, 'Abarrotes López');
    expect(ventas.first.estado, 'CREDITO');
    expect(find.text('El pedido está vacío'), findsOneWidget);

    // Inicio refleja el pedido al volver.
    await tester.tap(find.byTooltip('Menú'));
    await _esperar(tester);
    await _captura(tester, '6_menu');
    await tester.tap(find.text('Inicio'));
    await _esperar(tester);
    expect(find.text('Pedidos de hoy'), findsOneWidget);
    expect(find.text('Debe \$48.00'), findsOneWidget);
    await _captura(tester, '7_inicio_con_pedido');

    await tester.runAsync(() => AppDatabase.instance.close());
  });
}
