import 'package:material_ui/material_ui.dart';

/// The forge look: warm charcoal, an ember accent (the anvil's glow), Space Grotesk for headings.
class Forge {
  static const ember = Color(0xFFFF7A1A);
  static const emberLight = Color(0xFFFFB061);
  static const emberDeep = Color(0xFFE2530A);
  static const ok = Color(0xFF34D399);
  static const okDeep = Color(0xFF059669);
  static const bad = Color(0xFFFF5D5D);
  static const heading = 'SpaceGrotesk';

  /// the ember gradient (buttons, the hero card's glow)
  static const glow = LinearGradient(colors: [emberLight, ember, emberDeep], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static TextStyle head(double size, {FontWeight weight = FontWeight.w600, Color? color, double spacing = -0.2}) => TextStyle(
    fontFamily: heading,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    letterSpacing: spacing,
    color: color,
    height: 1.15,
  );

  /// a colour per web app, so the tiles can be told apart at a glance
  static Color app(String name) =>
      const {
        'jellyfin': Color(0xFF8E5CF6),
        'jellyseerr': Color(0xFF6366F1),
        'navidrome': Color(0xFF3B82F6),
        'audiobookshelf': Color(0xFFF59E0B),
        'photos': Color(0xFFEC4899),
        'sonarr': Color(0xFF06B6D4),
        'radarr': Color(0xFFEAB308),
        'lidarr': Color(0xFF22C55E),
        'prowlarr': Color(0xFFF97316),
        'bazarr': Color(0xFF14B8A6),
        'qbittorrent': Color(0xFF2563EB),
        'vaultwarden': Color(0xFF64748B),
        'syncthing': Color(0xFF0EA5E9),
        'paperless': Color(0xFF16A34A),
        'forgejo': Color(0xFFF97316),
        'dns': Color(0xFF10B981),
        'portainer': Color(0xFF0284C7),
      }[name.toLowerCase()] ??
      ember;

  static ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final base = ColorScheme.fromSeed(seedColor: ember, brightness: b, dynamicSchemeVariant: DynamicSchemeVariant.vibrant);
    final cs = dark
        ? base.copyWith(
            primary: const Color(0xFFFF8A3D),
            onPrimary: const Color(0xFF1A0E05),
            primaryContainer: const Color(0xFF4A2410),
            onPrimaryContainer: const Color(0xFFFFD2B0),
            secondaryContainer: const Color(0xFF3A2A22),
            surface: const Color(0xFF131116),
            surfaceContainerLowest: const Color(0xFF0E0C10),
            surfaceContainerLow: const Color(0xFF19161C),
            surfaceContainer: const Color(0xFF1F1B23),
            surfaceContainerHigh: const Color(0xFF27222C),
            surfaceContainerHighest: const Color(0xFF302A36),
            onSurface: const Color(0xFFF3EEF2),
            onSurfaceVariant: const Color(0xFFB4ACB6),
            outline: const Color(0xFF6E6672),
            outlineVariant: const Color(0xFF3A343F),
            error: bad,
          )
        : base.copyWith(
            primary: emberDeep,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFFFE2CC),
            onPrimaryContainer: const Color(0xFF5A2304),
            surface: const Color(0xFFFBF7F3),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFF6F0EA),
            surfaceContainer: const Color(0xFFF1E9E2),
            surfaceContainerHigh: const Color(0xFFEBE2DA),
            surfaceContainerHighest: const Color(0xFFE4DAD1),
            outlineVariant: const Color(0xFFE3D8CE),
          );
    final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
    final text = (dark ? Typography.material2021().white : Typography.material2021().black).apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);
    return ThemeData(
      colorScheme: cs,
      useMaterial3: true,
      scaffoldBackgroundColor: cs.surface,
      textTheme: text.copyWith(
        displaySmall: head(34, weight: FontWeight.w700),
        headlineMedium: head(28, weight: FontWeight.w700),
        headlineSmall: head(24),
        titleLarge: head(21),
        titleMedium: head(16.5),
        titleSmall: head(14.5),
        labelLarge: const TextStyle(fontWeight: FontWeight.w600, letterSpacing: 0.1),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: head(22, weight: FontWeight.w700, color: cs.onSurface),
      ),
      cardTheme: CardThemeData(color: cs.surfaceContainer, elevation: 0, shape: round, margin: EdgeInsets.zero),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerHigh,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: cs.primary, width: 1.6),
        ),
      ),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: cs.outlineVariant),
        selectedColor: cs.primaryContainer,
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(cs.surfaceContainerHigh),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: cs.primaryContainer,
          selectedForegroundColor: cs.onPrimaryContainer,
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: cs.surfaceContainerLow,
        indicatorColor: cs.primaryContainer,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: head(15, weight: FontWeight.w700),
        unselectedLabelStyle: head(15, weight: FontWeight.w500),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: cs.surfaceContainerLow, showDragHandle: true),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
