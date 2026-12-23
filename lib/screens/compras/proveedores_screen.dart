import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/proveedor.dart';

class ProveedoresScreen extends StatefulWidget {
  const ProveedoresScreen({super.key});

  @override
  State<ProveedoresScreen> createState() => _ProveedoresScreenState();
}

class _ProveedoresScreenState extends State<ProveedoresScreen> {
  late Future<List<Proveedor>> _proveedores;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _proveedores = context
        .read<AppProvider>()
        .proveedorRepository
        .obtenerProveedores();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBarConMenu(title: Text('Proveedores')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _editarProveedor(null),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo proveedor'),
      ),
      body: FutureBuilder<List<Proveedor>>(
        future: _proveedores,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final proveedores = snapshot.data ?? [];
          if (proveedores.isEmpty) {
            return const EmptyState(
              icono: Icons.local_shipping_outlined,
              titulo: 'Sin proveedores',
              subtitulo: 'Agrega a tus proveedores para registrar compras',
            );
          }
          return ListView.separated(
            itemCount: proveedores.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final p = proveedores[i];
              return ListTile(
                leading: CircleAvatar(child: Text(_iniciales(p.nombre))),
                title: Text(
                  p.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  p.telefono?.isNotEmpty == true
                      ? p.telefono!
                      : (p.direccion?.isNotEmpty == true
                            ? p.direccion!
                            : 'Sin datos de contacto'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editarProveedor(p),
                ),
                onTap: () => _editarProveedor(p),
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

  Future<void> _editarProveedor(Proveedor? proveedor) async {
    final nombre = TextEditingController(text: proveedor?.nombre ?? '');
    final telefono = TextEditingController(text: proveedor?.telefono ?? '');
    final direccion = TextEditingController(text: proveedor?.direccion ?? '');
    final rfc = TextEditingController(text: proveedor?.rfc ?? '');
    final correo = TextEditingController(text: proveedor?.correo ?? '');
    final notas = TextEditingController(text: proveedor?.notas ?? '');

    final guardado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(proveedor == null ? 'Nuevo proveedor' : 'Editar proveedor'),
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

    await context.read<AppProvider>().proveedorRepository.guardarProveedor(
      Proveedor(
        id: proveedor?.id,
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
