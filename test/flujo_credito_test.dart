// Producto nuevo con presentación → pedido por paquete a crédito con
// anticipo → abono en Deudores → navegación con el botón atrás.
// Con CAPTURAS=1 guarda imágenes en test/capturas/.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_notas/app.dart';
import 'package:app_notas/data/database/app_database.dart';
import 'package:app_notas/data/repositories/credito_repository.dart';
import 'package:app_notas/data/repositories/producto_repository.dart';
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

Future<void> _atras(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await _esperar(tester);
}

Future<void> _escribir(
  WidgetTester tester,
  String etiqueta,
  String texto,
) async {
  final campo = find.widgetWithText(TextFormField, etiqueta);
  await tester.ensureVisible(campo);
  await tester.enterText(campo, texto);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _esperar(tester);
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

  testWidgets('producto, venta a crédito con anticipo, abono y atrás', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const App());
    await _esperar(tester);

    // --- Alta de producto -------------------------------------------------
    await tester.tap(find.byTooltip('Menú'));
    await _esperar(tester);
    await tester.tap(find.text('Productos'));
    await _esperar(tester);
    await tester.tap(find.text('Nuevo producto'));
    await _esperar(tester);

    await _escribir(tester, 'Nombre del producto', 'Jabón líquido');
    // Llega por caja de 6 que cuesta $60: la pieza sale en $10.
    await _tocar(tester, find.text('Por caja, bulto…'));
    await _escribir(tester, '¿Cuántas piezas trae?', '6');
    await _escribir(tester, '¿Cuánto te cuesta la caja?', '60');
    expect(find.text(r'Cada pieza te sale en $10.00'), findsOneWidget);
    // Sugeridos: pieza 10 + 30 % = 13; caja 6 × 13 = 78.
    expect(find.widgetWithText(TextFormField, '13'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '78'), findsOneWidget);
    await _captura(tester, '10_producto_por_caja');

    await _tocar(tester, find.text('Inventario'));
    await _escribir(tester, '¿Cuántas piezas tienes ahora?', '30');
    expect(find.text('Equivale a 5 caja(s)'), findsOneWidget);
    await _captura(tester, '11_producto_secciones');
    await _tocar(tester, find.text('Guardar producto'));

    final productos = ProductoRepository();
    final jabon = (await tester.runAsync(
      () => productos.obtenerProductos(),
    ))!.firstWhere((p) => p.nombre == 'Jabón líquido');
    expect(jabon.codigo, 'JAB-001'); // código asignado automáticamente
    expect(jabon.precioActual, 13);
    expect(jabon.costoActual, 10);
    expect(jabon.existencia, 30);
    expect(jabon.unidadNombre, 'Pieza');
    final caja = (await tester.runAsync(
      () => productos.obtenerConversiones(jabon.id!),
    ))!.single;
    expect(caja.unidadNombre, 'Caja');
    expect(caja.factor, 6);
    expect(caja.precio, 78);

    // Atrás desde Productos regresa a Inicio.
    await _atras(tester);
    expect(find.text('¿A quién le vas a vender?'), findsOneWidget);

    // --- Pedido: una caja y una pieza suelta, a crédito con anticipo ------
    await tester.tap(find.text('Restaurante El Buen Sabor'));
    await _esperar(tester);
    await tester.tap(find.text('Agregar productos'));
    await _esperar(tester);
    await tester.tap(find.textContaining('Caja de 6'));
    await tester.pump();
    await tester.tap(find.text('Jabón líquido').last);
    await tester.pump();
    await _captura(tester, '12_catalogo_pieza_y_caja');
    await tester.tap(find.text('Listo, ver pedido'));
    await _esperar(tester);
    expect(find.text('Son 6 pz'), findsOneWidget);
    expect(find.text('2 productos'), findsOneWidget);

    await tester.tap(find.text('Revisar pedido'));
    await _esperar(tester);
    await tester.tap(find.text('A crédito'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'Anticipo (opcional)'),
      '28',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(r'Quedará debiendo $63.00'), findsOneWidget);
    await _captura(tester, '13_credito_anticipo');
    await _tocar(tester, find.text('Guardar pedido'));

    final venta = (await tester.runAsync(
      () => VentaRepository().obtenerVentas(),
    ))!.single;
    expect(venta.total, 91);
    final detalle = (await tester.runAsync(
      () => VentaRepository().obtenerDetalle(venta.id!),
    ))!;
    final renglonCaja = detalle.firstWhere((d) => d.presentacion != null);
    expect(renglonCaja.presentacion, 'Caja');
    expect(renglonCaja.cantidadVendida, 1);
    expect(renglonCaja.precioVendido, 78);
    expect(renglonCaja.cantidad, 6); // el inventario se descuenta en piezas
    expect(
      (await tester.runAsync(
        () => productos.obtenerProducto(jabon.id!),
      ))!.existencia,
      23,
    );

    // --- Deudores ----------------------------------------------------------
    await tester.tap(find.byTooltip('Menú'));
    await _esperar(tester);
    await tester.tap(find.text('Deudores'));
    await _esperar(tester);
    expect(find.text(r'$63.00'), findsWidgets);
    await _captura(tester, '14_deudores');

    await tester.tap(find.text('Restaurante El Buen Sabor'));
    await _esperar(tester);
    await tester.tap(find.text('Registrar abono'));
    await _esperar(tester);
    await tester.enterText(
      find.widgetWithText(TextField, '¿Cuánto abona?'),
      '20',
    );
    await tester.pump();
    await _captura(tester, '15_abono');
    await tester.tap(find.textContaining('Registrar abono de'));
    await _esperar(tester);
    expect(find.text(r'$43.00'), findsWidgets);

    await tester.tap(find.text('Abonos (2)'));
    await _esperar(tester);
    await _captura(tester, '16_historial_abonos');
    final abonos = await tester.runAsync(
      () => CreditoRepository().historialAbonos(venta.clienteId!),
    );
    expect(abonos!.map((a) => a.monto), [20, 28]);

    // --- Atrás: detalle → Deudores → Pedido → Inicio → aviso para salir ----
    await _atras(tester);
    expect(find.text('Te deben en total'), findsOneWidget);
    await _atras(tester);
    expect(find.text('Nuevo pedido'), findsWidgets);
    await _atras(tester);
    expect(find.text('¿A quién le vas a vender?'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Presiona atrás otra vez para salir'), findsOneWidget);
    await _esperar(tester);

    await tester.runAsync(() => AppDatabase.instance.close());
  });
}
