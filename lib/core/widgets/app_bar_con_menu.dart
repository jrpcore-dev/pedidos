import 'package:flutter/material.dart';

import 'menu_scope.dart';

/// AppBar que muestra el botón de hamburguesa para abrir el menú lateral
/// cuando la app corre en pantallas angostas. En pantallas anchas no agrega
/// ningún leading y el menú queda como barra lateral fija.
class AppBarConMenu extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  const AppBarConMenu({super.key, this.title, this.actions, this.bottom});

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final menu = MenuScope.of(context);
    return AppBar(
      leading: menu == null
          ? null
          : IconButton(
              icon: const Icon(Icons.menu),
              tooltip: 'Menú',
              onPressed: menu.abrirMenu,
            ),
      title: title,
      actions: actions,
      bottom: bottom,
    );
  }
}
