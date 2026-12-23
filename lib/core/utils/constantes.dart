/// Constantes globales de la aplicación.
class AppConstantes {
  AppConstantes._();

  static const String nombreApp = 'P & G-PRINT';

  static const String sinCliente = 'Público general';

  static const List<String> metodosPago = [
    'EFECTIVO',
    'TARJETA',
    'TRANSFERENCIA',
    'CREDITO',
  ];

  static const List<String> tiposMovimiento = [
    'COMPRA',
    'VENTA',
    'DEVOLUCION_VENTA',
    'DEVOLUCION_COMPRA',
    'AJUSTE',
    'MERMA',
  ];
}
