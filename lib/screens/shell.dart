import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../core/utils/constantes.dart';
import '../core/widgets/menu_scope.dart';
import 'compras/compras_screen.dart';
import 'compras/proveedores_screen.dart';
import 'configuracion/configuracion_screen.dart';
import 'configuracion/impresora_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'deudores/deudores_screen.dart';
import 'inventario/inventario_screen.dart';
import 'productos/productos_screen.dart';
import 'reportes/reportes_screen.dart';
import 'ventas/clientes_screen.dart';
import 'ventas/nueva_venta_screen.dart';

/// Índices de los módulos del shell, para navegar con `MenuScope.irA`.
class Modulo {
  Modulo._();
  static const inicio = 0;
  static const pedido = 1;
  static const deudores = 2;
  static const compras = 3;
  static const productos = 4;
  static const inventario = 5;
  static const clientes = 6;
  static const proveedores = 7;
  static const reportes = 8;
  static const impresora = 9;
  static const configuracion = 10;
}

/// Ícono + etiqueta para el menú de navegación.
class Destino {
  final IconData icono;
  final IconData iconoSeleccionado;
  final String titulo;
  final Widget pantalla;

  const Destino({
    required this.icono,
    required this.iconoSeleccionado,
    required this.titulo,
    required this.pantalla,
  });
}

/// Grupo de destinos con su encabezado en el menú lateral.
class _Seccion {
  final String titulo;
  final List<Destino> destinos;

  const _Seccion(this.titulo, this.destinos);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<int> _indice = ValueNotifier(Modulo.inicio);
  final ValueNotifier<SolicitudPedido?> _solicitudPedido = ValueNotifier(null);
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Módulos visitados, para que "atrás" regrese al anterior.
  final List<int> _historial = [];

  /// Módulos ya abiertos. Los demás no se construyen (ni consultan la base)
  /// hasta que el usuario entra: el arranque es mucho más ligero.
  final Set<int> _visitados = {Modulo.inicio};
  DateTime? _ultimoAtras;

  late final AnimationController _transicion = AnimationController(
    vsync: this,
    duration: AppTema.duracionTransicion,
    value: 1,
  );
  late final Animation<double> _curva = CurvedAnimation(
    parent: _transicion,
    curve: Curves.easeOutCubic,
  );

  // El orden debe coincidir con los índices de [Modulo].
  static const List<_Seccion> _secciones = [
    _Seccion('Operación', [
      Destino(
        icono: Icons.space_dashboard_outlined,
        iconoSeleccionado: Icons.space_dashboard,
        titulo: 'Inicio',
        pantalla: DashboardScreen(),
      ),
      Destino(
        icono: Icons.edit_note_outlined,
        iconoSeleccionado: Icons.edit_note,
        titulo: 'Nuevo pedido',
        pantalla: NuevaVentaScreen(),
      ),
      Destino(
        icono: Icons.account_balance_wallet_outlined,
        iconoSeleccionado: Icons.account_balance_wallet,
        titulo: 'Deudores',
        pantalla: DeudoresScreen(),
      ),
      Destino(
        icono: Icons.shopping_bag_outlined,
        iconoSeleccionado: Icons.shopping_bag,
        titulo: 'Compras',
        pantalla: ComprasScreen(),
      ),
    ]),
    _Seccion('Catálogo', [
      Destino(
        icono: Icons.sell_outlined,
        iconoSeleccionado: Icons.sell,
        titulo: 'Productos',
        pantalla: ProductosScreen(),
      ),
      Destino(
        icono: Icons.inventory_2_outlined,
        iconoSeleccionado: Icons.inventory_2,
        titulo: 'Inventario',
        pantalla: InventarioScreen(),
      ),
    ]),
    _Seccion('Contactos', [
      Destino(
        icono: Icons.people_outline,
        iconoSeleccionado: Icons.people,
        titulo: 'Clientes',
        pantalla: ClientesScreen(),
      ),
      Destino(
        icono: Icons.local_shipping_outlined,
        iconoSeleccionado: Icons.local_shipping,
        titulo: 'Proveedores',
        pantalla: ProveedoresScreen(),
      ),
    ]),
    _Seccion('Análisis', [
      Destino(
        icono: Icons.insights_outlined,
        iconoSeleccionado: Icons.insights,
        titulo: 'Reportes',
        pantalla: ReportesScreen(),
      ),
    ]),
    _Seccion('Ajustes', [
      Destino(
        icono: Icons.print_outlined,
        iconoSeleccionado: Icons.print,
        titulo: 'Impresora',
        pantalla: ImpresoraScreen(),
      ),
      Destino(
        icono: Icons.settings_outlined,
        iconoSeleccionado: Icons.settings,
        titulo: 'Configuración',
        pantalla: ConfiguracionScreen(),
      ),
    ]),
  ];

  late final List<Destino> _destinos = [
    for (final s in _secciones) ...s.destinos,
  ];

  @override
  void dispose() {
    _transicion.dispose();
    _indice.dispose();
    _solicitudPedido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // El menú siempre se despliega como hamburguesa: no ocupa ancho del
    // contenido, por lo que las pantallas nunca se ven comprimidas.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _alPresionarAtras();
      },
      child: MenuScope(
        abrirMenu: _abrirMenu,
        irA: _seleccionarDestino,
        nuevoPedido: _nuevoPedido,
        indiceActual: _indice,
        solicitudPedido: _solicitudPedido,
        child: Scaffold(
          key: _scaffoldKey,
          drawer: ValueListenableBuilder<int>(
            valueListenable: _indice,
            builder: (context, indice, _) => _menuLateral(indice),
          ),
          // IndexedStack conserva el estado de cada módulo (carrito, filtros);
          // la animación solo afecta la entrada visual del módulo elegido.
          body: FadeTransition(
            opacity: _curva,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.025),
                end: Offset.zero,
              ).animate(_curva),
              child: ValueListenableBuilder<int>(
                valueListenable: _indice,
                builder: (context, indice, _) => IndexedStack(
                  index: indice,
                  children: [
                    for (var i = 0; i < _destinos.length; i++)
                      _visitados.contains(i)
                          ? _destinos[i].pantalla
                          : const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Atrás: cierra el menú, regresa al módulo anterior o, ya en Inicio,
  /// pide una segunda pulsación para salir de la app.
  void _alPresionarAtras() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isDrawerOpen ?? false) {
      scaffold!.closeDrawer();
      return;
    }
    if (_historial.isNotEmpty) {
      _mostrar(_historial.removeLast());
      return;
    }
    if (_indice.value != Modulo.inicio) {
      _mostrar(Modulo.inicio);
      return;
    }
    final ahora = DateTime.now();
    if (_ultimoAtras != null &&
        ahora.difference(_ultimoAtras!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _ultimoAtras = ahora;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Presiona atrás otra vez para salir'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  void _mostrar(int i) {
    _visitados.add(i);
    _indice.value = i;
    _transicion.forward(from: 0);
  }

  void _abrirMenu() => _scaffoldKey.currentState?.openDrawer();

  void _nuevoPedido(int? clienteId) {
    _solicitudPedido.value = SolicitudPedido(clienteId);
    _seleccionarDestino(Modulo.pedido);
  }

  void _seleccionarDestino(int i) {
    _scaffoldKey.currentState?.closeDrawer();
    if (i == _indice.value) return;
    // Ir a Inicio reinicia el recorrido; si el módulo ya estaba en el
    // historial se recorta para no dar vueltas al regresar.
    if (i == Modulo.inicio) {
      _historial.clear();
    } else {
      final previo = _historial.indexOf(i);
      if (previo >= 0) _historial.removeRange(previo, _historial.length);
      _historial.add(_indice.value);
    }
    _mostrar(i);
  }

  Widget _menuLateral(int indice) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return NavigationDrawer(
      selectedIndex: indice,
      onDestinationSelected: _seleccionarDestino,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 20, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstantes.nombreApp,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Pedidos y notas de venta',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final s in _secciones) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 16, 6),
            child: Text(
              s.titulo,
              style: textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final d in s.destinos)
            NavigationDrawerDestination(
              icon: Icon(d.icono),
              selectedIcon: Icon(d.iconoSeleccionado),
              label: Text(d.titulo),
            ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}
