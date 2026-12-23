class Proveedor {
  final int? id;
  final String nombre;
  final String? telefono;
  final String? direccion;
  final String? rfc;
  final String? correo;
  final String? notas;
  final bool activo;
  final DateTime? creadoEn;

  const Proveedor({
    this.id,
    required this.nombre,
    this.telefono,
    this.direccion,
    this.rfc,
    this.correo,
    this.notas,
    this.activo = true,
    this.creadoEn,
  });

  factory Proveedor.fromMap(Map<String, dynamic> map) => Proveedor(
    id: map['id'] as int?,
    nombre: map['nombre'] as String,
    telefono: map['telefono'] as String?,
    direccion: map['direccion'] as String?,
    rfc: map['rfc'] as String?,
    correo: map['correo'] as String?,
    notas: map['notas'] as String?,
    activo: (map['activo'] as int? ?? 1) == 1,
    creadoEn: map['creado_en'] != null
        ? DateTime.tryParse(map['creado_en'] as String)
        : null,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'nombre': nombre,
    'telefono': telefono,
    'direccion': direccion,
    'rfc': rfc,
    'correo': correo,
    'notas': notas,
    'activo': activo ? 1 : 0,
  };
}
