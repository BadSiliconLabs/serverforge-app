import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

export 'tokens.dart';

/// The forge look: warm charcoal, an ember accent (the anvil's glow), Space Grotesk for headings.
/// The colours, radii and app colours come from tokens.dart, generated from serverforge's design/tokens.json:
/// the server's dashboard takes the same ones, so the two look alike.
class Forge {
  static const ember = Tokens.ember2;
  static const emberLight = Tokens.ember1;
  static const emberDeep = Tokens.ember3;
  static const ok = TokensDark.ok; // the status colours in their bright form (on the dark hero, rings and badges)
  static const okDeep = TokensLight.ok;
  static const warn = TokensDark.warn;
  static const bad = TokensDark.bad;
  static const heading = 'SpaceGrotesk'; // the font asset's family (pubspec.yaml): Tokens.headingFont

  /// this theme's tokens (dark or light)
  static ForgeColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? Tokens.dark : Tokens.light;

  /// the ember gradient (buttons, the hero card's glow)
  static const glow = LinearGradient(colors: Tokens.ember, begin: Alignment.topLeft, end: Alignment.bottomRight);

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
  static Color app(String name) => Tokens.apps[name.toLowerCase()] ?? ember;

  static ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final base = ColorScheme.fromSeed(seedColor: ember, brightness: b, dynamicSchemeVariant: DynamicSchemeVariant.vibrant);
    final t = dark ? Tokens.dark : Tokens.light;
    final cs = base.copyWith(
      primary: t.accent,
      onPrimary: t.accentInk,
      primaryContainer: t.accentSoft,
      onPrimaryContainer: t.accentSoftInk,
      secondaryContainer: t.surfaceHighest,
      surface: t.bg,
      surfaceContainerLowest: t.surfaceLowest,
      surfaceContainerLow: t.surfaceLow,
      surfaceContainer: t.surface,
      surfaceContainerHigh: t.surfaceHigh,
      surfaceContainerHighest: t.surfaceHighest,
      onSurface: t.text,
      onSurfaceVariant: t.muted,
      outline: t.outline,
      outlineVariant: t.line,
      error: t.bad,
      errorContainer: t.badSoft,
      tertiary: t.ok,
      tertiaryContainer: t.okSoft,
    );
    final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusCard));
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
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(Tokens.radiusField), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Tokens.radiusField), borderSide: BorderSide.none),
        disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Tokens.radiusField), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusField),
          borderSide: BorderSide(color: cs.primary, width: 1.6),
        ),
      ),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusControl)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusControl))),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: cs.outlineVariant),
        selectedColor: cs.primaryContainer,
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(cs.surfaceContainerHigh),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusField))),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusDialog)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusControl)),
      ),
    );
  }
}
