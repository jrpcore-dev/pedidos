import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Petición para abrir el módulo de pedido con un cliente ya elegido.
/// Cada petición es un objeto nuevo, así que tocar dos veces el mismo
/// cliente también se notifica.
class SolicitudPedido {
  final int? clienteId;
  SolicitudPedido(this.clienteId);
}

/// Expone al resto de pantallas el control del shell: abrir el menú lateral,
/// cambiar de módulo, iniciar un pedido y saber qué módulo está visible.
class MenuScope extends InheritedWidget {
  final VoidCallback abrirMenu;
  final ValueChanged<int> irA;
  final ValueChanged<int?> nuevoPedido;
  final ValueListenable<int> indiceActual;
  final ValueListenable<SolicitudPedido?> solicitudPedido;

  const MenuScope({
    super.key,
    required this.abrirMenu,
    required this.irA,
    required this.nuevoPedido,
    required this.indiceActual,
    required this.solicitudPedido,
    required super.child,
  });

  static MenuScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MenuScope>();

  @override
  bool updateShouldNotify(MenuScope oldWidget) =>
      abrirMenu != oldWidget.abrirMenu ||
      irA != oldWidget.irA ||
      nuevoPedido != oldWidget.nuevoPedido ||
      indiceActual != oldWidget.indiceActual ||
      solicitudPedido != oldWidget.solicitudPedido;
}
