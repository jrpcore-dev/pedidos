import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Colores semanticos alineados a la paleta rojo/naranja/blanco.
@immutable
class ColoresEstado extends ThemeExtension<ColoresEstado> {
  final Color aviso;
  final Color avisoFondo;
  final Color exito;
  final Color exitoFondo;
  final Color peligro;
  final Color peligroFondo;

  const ColoresEstado({
    required this.aviso,
    required this.avisoFondo,
    required this.exito,
    required this.exitoFondo,
    required this.peligro,
    required this.peligroFondo,
  });

  static const claro = ColoresEstado(
    aviso: Color(0xFFF28C28),
    avisoFondo: Color(0xFFFFF1E3),
    exito: Color(0xFF258653),
    exitoFondo: Color(0xFFE7F3EC),
    peligro: Color(0xFFD92D32),
    peligroFondo: Color(0xFFFBEAEA),
  );

  static const oscuro = ColoresEstado(
    aviso: Color(0xFFF3A85A),
    avisoFondo: Color(0xFF4A321B),
    exito: Color(0xFF7CC89F),
    exitoFondo: Color(0xFF1F3A2D),
    peligro: Color(0xFFF07A7E),
    peligroFondo: Color(0xFF4A2426),
  );

  @override
  ColoresEstado copyWith({
    Color? aviso,
    Color? avisoFondo,
    Color? exito,
    Color? exitoFondo,
    Color? peligro,
    Color? peligroFondo,
  }) {
    return ColoresEstado(
      aviso: aviso ?? this.aviso,
      avisoFondo: avisoFondo ?? this.avisoFondo,
      exito: exito ?? this.exito,
      exitoFondo: exitoFondo ?? this.exitoFondo,
      peligro: peligro ?? this.peligro,
      peligroFondo: peligroFondo ?? this.peligroFondo,
    );
  }

  @override
  ColoresEstado lerp(ColoresEstado? other, double t) {
    if (other == null) return this;
    return ColoresEstado(
      aviso: Color.lerp(aviso, other.aviso, t)!,
      avisoFondo: Color.lerp(avisoFondo, other.avisoFondo, t)!,
      exito: Color.lerp(exito, other.exito, t)!,
      exitoFondo: Color.lerp(exitoFondo, other.exitoFondo, t)!,
      peligro: Color.lerp(peligro, other.peligro, t)!,
      peligroFondo: Color.lerp(peligroFondo, other.peligroFondo, t)!,
    );
  }
}

extension ColoresEstadoContext on BuildContext {
  ColoresEstado get estados =>
      Theme.of(this).extension<ColoresEstado>() ?? ColoresEstado.claro;
}

class AppTema {
  AppTema._();

  static const Color rojo = Color(0xFFD92D32);
  static const Color naranja = Color(0xFFF28C28);
  static const Color blancoPerla = Color(0xFFF8F7F3);
  static const Color blanco = Color(0xFFFFFFFF);
  static const Color texto = Color(0xFF252525);
  static const Color textoSecundario = Color(0xFF707070);
  static const Color borde = Color(0xFFE8E6E1);

  static const Duration duracionTransicion = Duration(milliseconds: 280);

  static ThemeData light() {
    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: rojo,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFFDE7E7),
      onPrimaryContainer: const Color(0xFF7A1418),
      secondary: naranja,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFFFF0DF),
      onSecondaryContainer: const Color(0xFF7A3E00),
      tertiary: const Color(0xFF258653),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE7F3EC),
      onTertiaryContainer: const Color(0xFF11452A),
      error: rojo,
      onError: Colors.white,
      errorContainer: const Color(0xFFFBEAEA),
      onErrorContainer: const Color(0xFF7A1418),
      surface: blanco,
      onSurface: texto,
      onSurfaceVariant: textoSecundario,
      outline: const Color(0xFFB9B6AF),
      outlineVariant: borde,
      shadow: const Color(0x1A000000),
      scrim: Colors.black54,
      inverseSurface: const Color(0xFF2D2D2D),
      onInverseSurface: Colors.white,
      inversePrimary: const Color(0xFFFFB3B5),
      surfaceTint: rojo,
      surfaceContainerLowest: blanco,
      surfaceContainerLow: const Color(0xFFFCFBF9),
      surfaceContainer: const Color(0xFFF6F4F0),
      surfaceContainerHigh: const Color(0xFFF1EFEB),
      surfaceContainerHighest: const Color(0xFFEAE8E3),
    );
    return _base(scheme, ColoresEstado.claro);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFFFF6B70),
      onPrimary: Color(0xFF3A0003),
      primaryContainer: Color(0xFF7A1C20),
      onPrimaryContainer: Color(0xFFFFDADB),
      secondary: Color(0xFFFFB36A),
      onSecondary: Color(0xFF3A1F00),
      secondaryContainer: Color(0xFF6A3A10),
      onSecondaryContainer: Color(0xFFFFE2C7),
      tertiary: Color(0xFF7CC89F),
      onTertiary: Color(0xFF00391F),
      tertiaryContainer: Color(0xFF1F5A3A),
      onTertiaryContainer: Color(0xFFCBEED9),
      error: Color(0xFFFF7A7E),
      onError: Color(0xFF3A0003),
      errorContainer: Color(0xFF7A1C20),
      onErrorContainer: Color(0xFFFFDADB),
      surface: Color(0xFF1A1717),
      onSurface: Color(0xFFF2EFEB),
      onSurfaceVariant: Color(0xFFCFCBC5),
      outline: Color(0xFF8E8A84),
      outlineVariant: Color(0xFF4A4644),
      shadow: Colors.black,
      scrim: Colors.black87,
      inverseSurface: Color(0xFFF2EFEB),
      onInverseSurface: Color(0xFF2A2727),
      inversePrimary: Color(0xFFD92D32),
      surfaceTint: Color(0xFFFF6B70),
      surfaceContainerLowest: Color(0xFF141212),
      surfaceContainerLow: Color(0xFF1F1C1C),
      surfaceContainer: Color(0xFF252222),
      surfaceContainerHigh: Color(0xFF2F2B2B),
      surfaceContainerHighest: Color(0xFF3A3635),
    );
    return _base(scheme, ColoresEstado.oscuro);
  }

  static ThemeData _base(ColorScheme colorScheme, ColoresEstado estados) {
    final base = ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      fontFamily: 'Roboto',
    );
    final textTheme = base.textTheme.copyWith(
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      titleSmall: base.textTheme.titleSmall?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(
        fontSize: 17,
        color: colorScheme.onSurface,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        fontSize: 16,
        color: colorScheme.onSurface,
      ),
      bodySmall: base.textTheme.bodySmall?.copyWith(
        fontSize: 14,
        color: colorScheme.onSurfaceVariant,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      extensions: [estados],
      scaffoldBackgroundColor:
          colorScheme.brightness == Brightness.light ? blancoPerla : colorScheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colorScheme.brightness == Brightness.light ? blancoPerla : colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colorScheme.brightness == Brightness.light ? blanco : colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        iconColor: colorScheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: colorScheme.outlineVariant),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.brightness == Brightness.light ? blanco : colorScheme.surfaceContainerLow,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
          side: BorderSide(color: colorScheme.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        labelStyle: textTheme.bodyMedium,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        backgroundColor: colorScheme.brightness == Brightness.light ? blanco : colorScheme.surfaceContainer,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(textTheme.bodySmall),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        indicatorColor: colorScheme.primaryContainer,
        backgroundColor: colorScheme.brightness == Brightness.light ? blanco : colorScheme.surface,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          textStyle: WidgetStatePropertyAll(textTheme.bodyMedium),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }
}
