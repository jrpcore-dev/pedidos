import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/repositories/venta_repository.dart';
import '../utils/constantes.dart';
import '../utils/formatters.dart';
import 'ticket_escpos.dart';

class DispositivoBt {
  final String nombre;
  final String direccion;
  final bool emparejado;
  final bool esImpresora;

  const DispositivoBt({
    required this.nombre,
    required this.direccion,
    this.emparejado = false,
    this.esImpresora = false,
  });

  factory DispositivoBt.fromMap(Map<dynamic, dynamic> m) => DispositivoBt(
    nombre: (m['nombre'] as String?) ?? '',
    direccion: m['direccion'] as String,
    emparejado: (m['emparejado'] as bool?) ?? false,
    esImpresora: (m['esImpresora'] as bool?) ?? false,
  );

  Map<String, dynamic> toMap() => {'nombre': nombre, 'direccion': direccion};

  String get nombreVisible => nombre.isEmpty ? direccion : nombre;
}

class ImpresoraException implements Exception {
  final String mensaje;
  const ImpresoraException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Conexión con impresoras térmicas Bluetooth y configuración del ticket.
///
/// La parte nativa vive en `MainActivity.kt` (solo Android).
class ImpresoraService extends ChangeNotifier {
  static const _metodos = MethodChannel('pgprint/bluetooth');
  static const _busqueda = EventChannel('pgprint/bluetooth/busqueda');

  DispositivoBt? _guardada;
  bool _conectada = false;
  bool _ocupada = false;
  int _anchoPapel = 58;
  String _nombreNegocio = AppConstantes.nombreApp;
  String _pieTicket = '¡Gracias por su compra!';
  bool _preguntarAlVender = true;

  /// La impresión Bluetooth solo está implementada en Android.
  bool get disponible => !kIsWeb && Platform.isAndroid;
  DispositivoBt? get guardada => _guardada;
  bool get conectada => _conectada;
  bool get ocupada => _ocupada;
  int get anchoPapel => _anchoPapel;
  String get nombreNegocio => _nombreNegocio;
  String get pieTicket => _pieTicket;
  bool get preguntarAlVender => _preguntarAlVender;

  // --------------------------------------------------------- Configuración

  Future<File> _archivoConfig() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'impresora.json'));
  }

  Future<void> cargar() async {
    try {
      final f = await _archivoConfig();
      if (!await f.exists()) return;
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final g = m['guardada'];
      _guardada = g is Map ? DispositivoBt.fromMap(g) : null;
      _anchoPapel = (m['anchoPapel'] as int?) ?? 58;
      _nombreNegocio = (m['nombreNegocio'] as String?) ?? _nombreNegocio;
      _pieTicket = (m['pieTicket'] as String?) ?? _pieTicket;
      _preguntarAlVender = (m['preguntarAlVender'] as bool?) ?? true;
      notifyListeners();
    } catch (_) {
      // Configuración dañada: se conservan los valores por defecto.
    }
  }

  Future<void> _guardarConfig() async {
    final f = await _archivoConfig();
    await f.writeAsString(
      jsonEncode({
        'guardada': _guardada?.toMap(),
        'anchoPapel': _anchoPapel,
        'nombreNegocio': _nombreNegocio,
        'pieTicket': _pieTicket,
        'preguntarAlVender': _preguntarAlVender,
      }),
    );
  }

  Future<void> actualizarConfig({
    int? anchoPapel,
    String? nombreNegocio,
    String? pieTicket,
    bool? preguntarAlVender,
  }) async {
    _anchoPapel = anchoPapel ?? _anchoPapel;
    _nombreNegocio = nombreNegocio ?? _nombreNegocio;
    _pieTicket = pieTicket ?? _pieTicket;
    _preguntarAlVender = preguntarAlVender ?? _preguntarAlVender;
    notifyListeners();
    await _guardarConfig();
  }

  // -------------------------------------------------------------- Bluetooth

  /// Pide permisos y, si hace falta, solicita encender el Bluetooth.
  Future<void> preparar() async {
    if (!disponible) {
      throw const ImpresoraException(
        'La impresión Bluetooth está disponible en Android.',
      );
    }
    final estado = await _llamar<Map>('estado');
    if (estado?['soportado'] != true) {
      throw const ImpresoraException('Este equipo no tiene Bluetooth.');
    }
    if (await _llamar<bool>('pedirPermisos') != true) {
      throw const ImpresoraException(
        'Se necesita el permiso de "Dispositivos cercanos" para usar la impresora.',
      );
    }
    if (await _llamar<bool>('activar') != true) {
      throw const ImpresoraException('Enciende el Bluetooth para continuar.');
    }
  }

  Future<List<DispositivoBt>> emparejados() async {
    await preparar();
    final lista = await _llamar<List>('emparejados') ?? const [];
    return [for (final m in lista) DispositivoBt.fromMap(m as Map)];
  }

  /// Dispositivos cercanos encontrados en vivo; termina sola (~12 s) o al
  /// cancelar la suscripción.
  Stream<DispositivoBt> buscar() async* {
    await preparar();
    yield* _busqueda
        .receiveBroadcastStream()
        .map((e) => e as Map)
        .takeWhile((e) => e['fin'] != true)
        .map(DispositivoBt.fromMap)
        .handleError((Object e) => throw _traducir(e));
  }

  Future<void> conectar(DispositivoBt d) async {
    await preparar();
    _ocupada = true;
    notifyListeners();
    try {
      await _llamar<bool>('conectar', {'direccion': d.direccion});
      _conectada = true;
      _guardada = d;
      await _guardarConfig();
    } finally {
      _ocupada = false;
      notifyListeners();
    }
  }

  Future<void> desconectar() async {
    await _llamar<bool>('desconectar');
    _conectada = false;
    notifyListeners();
  }

  /// Olvida la impresora guardada.
  Future<void> olvidar() async {
    if (_conectada) await desconectar();
    _guardada = null;
    notifyListeners();
    await _guardarConfig();
  }

  Future<void> _asegurarConexion() async {
    final estado = disponible ? await _llamar<Map>('estado') : null;
    _conectada = estado?['conectado'] == true;
    if (_conectada) return;
    final g = _guardada;
    if (g == null) {
      throw const ImpresoraException(
        'No hay impresora configurada. Ve a Ajustes › Impresora.',
      );
    }
    await conectar(g);
  }

  Future<void> imprimirBytes(Uint8List datos) async {
    await _asegurarConexion();
    _ocupada = true;
    notifyListeners();
    try {
      await _llamar<bool>('imprimir', {'datos': datos});
    } catch (_) {
      _conectada = false;
      rethrow;
    } finally {
      _ocupada = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- Tickets

  Future<void> imprimirPrueba() async {
    final t = TicketEscPos(anchoPapel: _anchoPapel)
      ..alinear(Alineacion.centro)
      ..negrita(true)
      ..tamano(dobleAlto: true)
      ..texto(_nombreNegocio)
      ..tamano()
      ..negrita(false)
      ..texto('Impresion de prueba')
      ..texto(Formatters.fechaHora(DateTime.now()))
      ..separador()
      ..alinear(Alineacion.izquierda)
      ..fila('Papel', '$_anchoPapel mm')
      ..separador()
      ..alinear(Alineacion.centro)
      ..texto('Impresora lista')
      ..avanzar(3)
      ..cortar();
    await imprimirBytes(t.bytes);
  }

  Future<void> imprimirVenta(VentaRepository repo, int ventaId) async {
    final venta = await repo.obtenerVenta(ventaId);
    if (venta == null) throw const ImpresoraException('Venta no encontrada.');
    final detalle = await repo.obtenerDetalle(ventaId);
    final pagos = await repo.obtenerPagosVenta(ventaId);
    final pagado = pagos.fold(0.0, (acc, p) => acc + p.monto);

    final t = TicketEscPos(anchoPapel: _anchoPapel)
      ..alinear(Alineacion.centro)
      ..negrita(true)
      ..tamano(dobleAlto: true)
      ..parrafo(_nombreNegocio)
      ..tamano()
      ..negrita(false)
      ..texto('Nota de venta')
      ..separador()
      ..alinear(Alineacion.izquierda)
      ..fila('Folio', venta.folio)
      ..fila('Fecha', Formatters.fechaHora(venta.fecha))
      ..fila('Cliente', venta.clienteNombre ?? AppConstantes.sinCliente)
      ..fila('Pago', venta.metodoPago)
      ..separador();

    // Producto | Cant. | P. unit. | Importe, como se vendió (pieza o caja).
    t.encabezadoTabla();
    for (final d in detalle) {
      final nombre = d.productoNombre ?? 'Producto';
      t.renglonTabla(
        d.presentacion == null ? nombre : '$nombre (${d.presentacion})',
        Formatters.numero(d.cantidadVendida),
        d.precioVendido.toStringAsFixed(2),
        (d.subtotal + d.descuento).toStringAsFixed(2),
      );
      if (d.descuento > 0) {
        t.fila('  Descuento', '-${d.descuento.toStringAsFixed(2)}');
      }
    }

    t.separador();
    if (venta.descuento > 0) {
      t.fila('Subtotal', Formatters.moneda(venta.subtotal + venta.descuento));
    }
    if (venta.descuento > 0) {
      t.fila('Descuento', '-${Formatters.moneda(venta.descuento)}');
    }
    if (venta.impuestos > 0) {
      t.fila('Impuestos', Formatters.moneda(venta.impuestos));
    }
    t
      ..negrita(true)
      ..tamano(dobleAlto: true)
      ..fila('TOTAL', Formatters.moneda(venta.total))
      ..tamano()
      ..negrita(false);
    if (venta.estado == 'CREDITO') {
      final pendiente = (venta.total - pagado).clamp(0, double.infinity);
      t
        ..fila('Pagado', Formatters.moneda(pagado))
        ..fila('Pendiente', Formatters.moneda(pendiente.toDouble()));
    }
    t
      ..separador()
      ..alinear(Alineacion.centro);
    if (_pieTicket.trim().isNotEmpty) t.parrafo(_pieTicket);
    t
      ..avanzar(3)
      ..cortar();

    await imprimirBytes(t.bytes);
  }

  /// Comprobante que se entrega al cliente cuando abona a su cuenta.
  Future<void> imprimirAbono({
    required String cliente,
    required double monto,
    required String metodoPago,
    required double saldoAnterior,
    required double saldoNuevo,
    required List<String> folios,
  }) async {
    final t = TicketEscPos(anchoPapel: _anchoPapel)
      ..alinear(Alineacion.centro)
      ..negrita(true)
      ..tamano(dobleAlto: true)
      ..parrafo(_nombreNegocio)
      ..tamano()
      ..negrita(false)
      ..texto('Comprobante de abono')
      ..separador()
      ..alinear(Alineacion.izquierda)
      ..fila('Fecha', Formatters.fechaHora(DateTime.now()))
      ..fila('Cliente', cliente)
      ..fila('Pago', metodoPago)
      ..fila('Notas', folios.join(', '))
      ..separador()
      ..fila('Saldo anterior', Formatters.moneda(saldoAnterior))
      ..negrita(true)
      ..tamano(dobleAlto: true)
      ..fila('ABONO', Formatters.moneda(monto))
      ..tamano()
      ..fila('Saldo actual', Formatters.moneda(saldoNuevo))
      ..negrita(false)
      ..separador()
      ..alinear(Alineacion.centro);
    if (_pieTicket.trim().isNotEmpty) t.parrafo(_pieTicket);
    t
      ..avanzar(3)
      ..cortar();
    await imprimirBytes(t.bytes);
  }

  // --------------------------------------------------------------- Interno

  Future<T?> _llamar<T>(String metodo, [Map<String, dynamic>? args]) async {
    try {
      return await _metodos.invokeMethod<T>(metodo, args);
    } catch (e) {
      throw _traducir(e);
    }
  }

  ImpresoraException _traducir(Object e) {
    if (e is ImpresoraException) return e;
    if (e is MissingPluginException) {
      return const ImpresoraException(
        'La impresión Bluetooth está disponible en Android.',
      );
    }
    if (e is PlatformException) {
      switch (e.code) {
        case 'SIN_PERMISO':
          return const ImpresoraException(
            'Falta el permiso de Bluetooth. Concédelo en los ajustes del teléfono.',
          );
        case 'CONEXION':
          return const ImpresoraException(
            'No se pudo conectar. Verifica que la impresora esté encendida y cerca.',
          );
        case 'IMPRESION':
          return ImpresoraException('No se pudo imprimir: ${e.message ?? ''}');
      }
      return ImpresoraException(e.message ?? e.code);
    }
    return ImpresoraException(e.toString());
  }
}
