import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/cliente.dart';
import '../../models/precio_cliente.dart';
import '../../models/producto.dart';

class ClientesScreen extends StatefulWidget {
  const ClientesScreen({super.key});

  @override
  State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> {
  Future<List<Cliente>> _clientes = Future.value([]);
  final Map<int, double> _saldos = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final app = context.read<AppProvider>();
    _clientes = app.clienteRepository.obtenerClientes();
    final clientes = await _clientes;
    for (final c in clientes) {
      if (c.id != null) {
        _saldos[c.id!] = await app.clienteRepository.saldoPendiente(c.id!);
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBarConMenu(title: Text('Clientes')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _editarCliente(null),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo cliente'),
      ),
      body: FutureBuilder<List<Cliente>>(
        future: _clientes,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final clientes = snapshot.data ?? [];
          if (clientes.isEmpty) {
            return const EmptyState(
              icono: Icons.people_outline,
              titulo: 'Sin clientes',
              subtitulo: 'Agrega tus clientes para venderles',
            );
          }
          return ListView.separated(
            itemCount: clientes.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final c = clientes[i];
              final saldo = _saldos[c.id] ?? 0;
              return ListTile(
                leading: CircleAvatar(child: Text(_iniciales(c.nombre))),
                title: Text(
                  c.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  c.telefono?.isNotEmpty == true
                      ? c.telefono!
                      : (c.direccion?.isNotEmpty == true
                            ? c.direccion!
                            : 'Sin datos de contacto'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (saldo > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: context.estados.avisoFondo,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Debe ${Formatters.moneda(saldo)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.estados.aviso,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Precios especiales',
                      icon: const Icon(Icons.sell_outlined),
                      onPressed: () => _preciosEspeciales(c),
                    ),
                    IconButton(
                      tooltip: 'Editar',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editarCliente(c),
                    ),
                  ],
                ),
                onTap: () => _editarCliente(c),
              );
            },
          );
        },
      ),
    );
  }

  String _iniciales(String nombre) {
    final partes = nombre.trim().split(RegExp(r'\s+'));
    if (partes.isEmpty) return '?';
    return partes.map((p) => p[0]).take(2).join().toUpperCase();
  }

  Future<void> _preciosEspeciales(Cliente cliente) async {
    final app = context.read<AppProvider>();
    final productos = (await app.productoRepository.obtenerProductos()).where((p) => p.activo).toList();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _PreciosEspecialesSheet(cliente: cliente, productos: productos),
    );
  }

  Future<void> _editarCliente(Cliente? cliente) async {
    final nombre = TextEditingController(text: cliente?.nombre ?? '');
    final telefono = TextEditingController(text: cliente?.telefono ?? '');
    final direccion = TextEditingController(text: cliente?.direccion ?? '');
    final rfc = TextEditingController(text: cliente?.rfc ?? '');
    final correo = TextEditingController(text: cliente?.correo ?? '');
    final notas = TextEditingController(text: cliente?.notas ?? '');

    final guardado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(cliente == null ? 'Nuevo cliente' : 'Editar cliente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombre,
                decoration: const InputDecoration(labelText: 'Nombre *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: telefono,
                decoration: const InputDecoration(labelText: 'Teléfono'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: direccion,
                decoration: const InputDecoration(labelText: 'Dirección'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rfc,
                decoration: const InputDecoration(labelText: 'RFC'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: correo,
                decoration: const InputDecoration(labelText: 'Correo'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notas,
                decoration: const InputDecoration(labelText: 'Notas'),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (guardado != true || nombre.text.trim().isEmpty) return;
    if (!mounted) return;

    await context.read<AppProvider>().clienteRepository.guardarCliente(
      Cliente(
        id: cliente?.id,
        nombre: nombre.text.trim(),
        telefono: telefono.text.trim().isEmpty ? null : telefono.text.trim(),
        direccion: direccion.text.trim().isEmpty ? null : direccion.text.trim(),
        rfc: rfc.text.trim().isEmpty ? null : rfc.text.trim(),
        correo: correo.text.trim().isEmpty ? null : correo.text.trim(),
        notas: notas.text.trim().isEmpty ? null : notas.text.trim(),
      ),
    );
    _cargar();
  }
}

class _PreciosEspecialesSheet extends StatefulWidget {
  final Cliente cliente;
  final List<Producto> productos;
  const _PreciosEspecialesSheet({required this.cliente, required this.productos});

  @override
  State<_PreciosEspecialesSheet> createState() => _PreciosEspecialesSheetState();
}

class _PreciosEspecialesSheetState extends State<_PreciosEspecialesSheet> {
  late Future<List<PrecioCliente>> _precios;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _precios = context.read<AppProvider>().precioClienteRepository.obtenerPorCliente(widget.cliente.id!);
  }

  Future<void> _agregar() async {
    Producto? producto;
    final precioCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Precio especial'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Producto'),
                items: [
                  for (final p in widget.productos)
                    DropdownMenuItem(value: p.id, child: Text(p.nombre, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) {
                  setDialog(() {
                    producto = widget.productos.where((p) => p.id == id).firstOrNull;
                    precioCtrl.text = (producto?.precioActual ?? 0).toStringAsFixed(2);
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: precioCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Precio para este cliente', prefixText: r'$ '),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    final precio = double.tryParse(precioCtrl.text) ?? 0;
    if (ok != true || producto?.id == null || precio <= 0 || !mounted) return;
    await context.read<AppProvider>().precioClienteRepository.guardar(
          clienteId: widget.cliente.id!,
          productoId: producto!.id!,
          precio: precio,
        );
    if (!mounted) return;
    setState(_cargar);
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      builder: (context, scroll) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text('Precios de ', style: Theme.of(context).textTheme.titleMedium)),
                FilledButton.icon(onPressed: _agregar, icon: const Icon(Icons.add), label: const Text('Agregar')),
              ],
            ),
            const SizedBox(height: 8),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Estos precios se usan automáticamente al levantar un pedido para este cliente.'),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<PrecioCliente>>(
                future: _precios,
                builder: (context, snapshot) {
                  final datos = snapshot.data ?? [];
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (datos.isEmpty) {
                    return const Center(child: Text('Sin precios especiales. Se usará el precio normal.'));
                  }
                  return ListView.separated(
                    controller: scroll,
                    itemCount: datos.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final p = datos[i];
                      return ListTile(
                        title: Text(p.productoNombre ?? 'Producto'),
                        subtitle: Text(p.productoCodigo ?? ''),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(Formatters.moneda(p.precio), style: const TextStyle(fontWeight: FontWeight.w600)),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await context.read<AppProvider>().precioClienteRepository.eliminar(p.id!);
                                if (mounted) setState(_cargar);
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
