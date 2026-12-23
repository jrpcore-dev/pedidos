import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/cliente_repository.dart';
import '../../data/repositories/compra_repository.dart';
import '../../data/repositories/credito_repository.dart';
import '../../data/repositories/dashboard_repository.dart';
import '../../data/repositories/inventario_repository.dart';
import '../../data/repositories/precio_cliente_repository.dart';
import '../../data/repositories/producto_repository.dart';
import '../../data/repositories/proveedor_repository.dart';
import '../../data/repositories/reporte_repository.dart';
import '../../data/repositories/venta_repository.dart';

/// Estado global de la aplicación: inicializa la base de datos y expone repositorios.
class AppProvider extends ChangeNotifier {
  bool _inicializado = false;
  String? _error;

  final productoRepository = ProductoRepository();
  final clienteRepository = ClienteRepository();
  final proveedorRepository = ProveedorRepository();
  final ventaRepository = VentaRepository();
  final compraRepository = CompraRepository();
  final creditoRepository = CreditoRepository();
  final inventarioRepository = InventarioRepository();
  final dashboardRepository = DashboardRepository();
  final reporteRepository = ReporteRepository();
  final precioClienteRepository = PrecioClienteRepository();

  bool get inicializado => _inicializado;
  String? get error => _error;

  Future<void>? _iniciando;

  /// Abre la base una sola vez; se puede esperar desde varios lugares.
  Future<void> iniciar() => _iniciando ??= _iniciar();

  Future<void> _iniciar() async {
    try {
      await AppDatabase.instance.database;
      _inicializado = true;
      _error = null;
    } catch (e) {
      _error = e.toString();
    }
    notifyListeners();
  }
}
