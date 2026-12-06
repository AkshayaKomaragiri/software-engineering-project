import 'package:material_ui/material_ui.dart';

abstract final class RepRankColors {
  static const ink = Color(0xFF1C1F23);
  static const paper = Color(0xFFF5F4F0);
  static const border = Color(0xFFE2DFD9);
  static const muted = Color(0xFF6B7078);
  static const accent = Color(0xFF9C3B26);
  static const success = Color(0xFF2F6A4F);
  static const warning = Color(0xFF8A6417);
  static const error = Color(0xFFA12A2A);
}

class RepRankPalette extends ThemeExtension<RepRankPalette> {
  const RepRankPalette({
    required this.paper,
    required this.surface,
    required this.ink,
    required this.border,
    required this.muted,
    required this.accent,
    required this.success,
    required this.warning,
    required this.error,
  });

  static const light = RepRankPalette(
    paper: RepRankColors.paper,
    surface: Colors.white,
    ink: RepRankColors.ink,
    border: RepRankColors.border,
    muted: RepRankColors.muted,
    accent: RepRankColors.accent,
    success: RepRankColors.success,
    warning: RepRankColors.warning,
    error: RepRankColors.error,
  );

  static const dark = RepRankPalette(
    paper: Color(0xFF121416),
    surface: Color(0xFF1C2024),
    ink: Color(0xFFF5F4F0),
    border: Color(0xFF3B4148),
    muted: Color(0xFFB3B9C2),
    accent: Color(0xFFE38E74),
    success: Color(0xFF8CC9A3),
    warning: Color(0xFFE4BD6C),
    error: Color(0xFFF4A1A1),
  );

  final Color paper;
  final Color surface;
  final Color ink;
  final Color border;
  final Color muted;
  final Color accent;
  final Color success;
  final Color warning;
  final Color error;

  static RepRankPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<RepRankPalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  RepRankPalette copyWith({
    Color? paper,
    Color? surface,
    Color? ink,
    Color? border,
    Color? muted,
    Color? accent,
    Color? success,
    Color? warning,
    Color? error,
  }) => RepRankPalette(
    paper: paper ?? this.paper,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    border: border ?? this.border,
    muted: muted ?? this.muted,
    accent: accent ?? this.accent,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    error: error ?? this.error,
  );

  @override
  RepRankPalette lerp(RepRankPalette? other, double t) {
    if (other == null) return this;
    return RepRankPalette(
      paper: Color.lerp(paper, other.paper, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      border: Color.lerp(border, other.border, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
}

ThemeData repRankTheme({Brightness brightness = Brightness.light}) {
  final colors = brightness == Brightness.dark
      ? RepRankPalette.dark
      : RepRankPalette.light;
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );
  final scheme =
      ColorScheme.fromSeed(
        seedColor: RepRankColors.ink,
        brightness: brightness,
      ).copyWith(
        primary: colors.ink,
        onPrimary: brightness == Brightness.dark ? colors.paper : Colors.white,
        surface: colors.surface,
        onSurface: colors.ink,
        onSurfaceVariant: colors.muted,
        outline: colors.border,
        error: colors.error,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [colors],
    scaffoldBackgroundColor: colors.paper,
    canvasColor: colors.surface,
    cardColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.paper,
      foregroundColor: colors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: colors.ink,
        fontSize: 21,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.border),
      ),
      labelStyle: TextStyle(color: colors.muted),
      hintStyle: TextStyle(color: colors.muted),
      contentPadding: const EdgeInsets.all(16),
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size(48, 52),
        shape: rounded,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 52),
        shape: rounded,
        side: BorderSide(color: colors.border),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 48),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 48),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.accent.withValues(
        alpha: brightness == Brightness.dark ? 0.16 : 0.12,
      ),
      height: 72,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.accent.withValues(
        alpha: brightness == Brightness.dark ? 0.16 : 0.12,
      ),
      selectedIconTheme: IconThemeData(color: colors.accent),
    ),
    dividerColor: colors.border,
    listTileTheme: ListTileThemeData(
      minTileHeight: 64,
      textColor: colors.ink,
      iconColor: colors.muted,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      modalBackgroundColor: colors.surface,
    ),
    dialogTheme: DialogThemeData(backgroundColor: colors.surface),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.ink,
      selectionColor: colors.accent.withValues(alpha: 0.25),
      selectionHandleColor: colors.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.accent),
  );
}
