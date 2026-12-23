class Unidad {
  final int? id;
  final String nombre;
  final String abreviatura;
  final bool activo;

  const Unidad({
    this.id,
    required this.nombre,
    required this.abreviatura,
    this.activo = true,
  });

  factory Unidad.fromMap(Map<String, dynamic> map) => Unidad(
    id: map['id'] as int?,
    nombre: map['nombre'] as String,
    abreviatura: map['abreviatura'] as String,
    activo: (map['activo'] as int? ?? 1) == 1,
  );

  Map<String, dynamic> toMap() => {
    'nombre': nombre,
    'abreviatura': abreviatura,
    'activo': activo ? 1 : 0,
  };

  String get etiqueta => '$nombre ($abreviatura)';
}
