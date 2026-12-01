import 'package:material_ui/material_ui.dart';

abstract final class DeskSpace {
  static const xxs = 4.0, xs = 8.0, sm = 12.0, md = 16.0, lg = 20.0;
  static const xl = 24.0, xxl = 32.0, s40 = 40.0, s48 = 48.0, s64 = 64.0;
}

abstract final class DeskRadius {
  static const xs = 4.0, sm = 6.0, md = 8.0, lg = 12.0, xl = 16.0;
  static const icon = 14.0;
}

abstract final class DeskSize {
  static const compactButton = 32.0, button = 36.0, largeButton = 44.0;
  static const input = 36.0, row = 40.0, compactRow = 32.0;
  static const sidebar = 224.0, collapsedSidebar = 64.0;
  static const icon = 18.0, smallIcon = 16.0, largeIcon = 24.0;
}

abstract final class DeskMotion {
  static const fast = Duration(milliseconds: 120);
  static const standard = Duration(milliseconds: 160);
  static const slow = Duration(milliseconds: 200);
}

abstract final class DeskBrand {
  static const primary = Color(0xff4da3ff);
  static const onPrimaryDark = Color(0xff0b1a2c);
  static const blue = Color(0xff0066cc);
  static const graphite = Color(0xff1e1e1e);
  static const accent = Color(0xff30d158);
}

/// Surfaces that Material roles do not name: the source-list sidebar and the
/// rounded section blocks that group content.
class DeskSurfaces extends ThemeExtension<DeskSurfaces> {
  const DeskSurfaces(this.sidebar, this.section, this.selection);
  final Color sidebar, section, selection;

  static DeskSurfaces of(BuildContext context) =>
      Theme.of(context).extension<DeskSurfaces>()!;

  @override
  DeskSurfaces copyWith({Color? sidebar, Color? section, Color? selection}) =>
      DeskSurfaces(sidebar ?? this.sidebar, section ?? this.section,
          selection ?? this.selection);

  @override
  DeskSurfaces lerp(DeskSurfaces? other, double t) => other == null
      ? this
      : DeskSurfaces(
          Color.lerp(sidebar, other.sidebar, t)!,
          Color.lerp(section, other.section, t)!,
          Color.lerp(selection, other.selection, t)!);
}

class DeskStatus extends ThemeExtension<DeskStatus> {
  const DeskStatus(this.success, this.warning, this.info);
  final Color success, warning, info;

  static DeskStatus of(BuildContext context) =>
      Theme.of(context).extension<DeskStatus>()!;

  @override
  DeskStatus copyWith({Color? success, Color? warning, Color? info}) =>
      DeskStatus(
          success ?? this.success, warning ?? this.warning, info ?? this.info);

  @override
  DeskStatus lerp(DeskStatus? other, double t) => other == null
      ? this
      : DeskStatus(
          Color.lerp(success, other.success, t)!,
          Color.lerp(warning, other.warning, t)!,
          Color.lerp(info, other.info, t)!);
}

abstract final class DeskType {
  static const technical = TextStyle(
    fontFamily: 'JetBrains Mono',
    fontSize: 12,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const numeric = TextStyle(
    fontSize: 13,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static TextStyle bold(double size) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        fontVariations: const [FontVariation('wght', 700)],
      );

  static TextStyle semibold(double size) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        fontVariations: const [FontVariation('wght', 600)],
      );
}

ThemeData storeTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  // Neutral graphite surfaces and the macOS system blue accent.
  final background = dark ? DeskBrand.graphite : Colors.white;
  final surface = dark ? const Color(0xff252527) : Colors.white;
  final secondarySurface =
      dark ? const Color(0xff2c2c2e) : const Color(0xfff5f5f7);
  final sidebar = dark ? const Color(0xff2a2a2c) : const Color(0xffececee);
  final text = dark ? const Color(0xfff5f5f7) : const Color(0xff1d1d1f);
  final muted = dark ? const Color(0xff98989d) : const Color(0xff636366);
  final border = dark ? const Color(0xff3a3a3c) : const Color(0xffe5e5ea);
  final selection = dark ? const Color(0xff16304d) : const Color(0xffe3eefc);
  final primary = dark ? DeskBrand.primary : DeskBrand.blue;
  final error = dark ? const Color(0xffff6961) : const Color(0xffc8102e);

  final scheme = ColorScheme.fromSeed(
    seedColor: DeskBrand.primary,
    brightness: brightness,
  ).copyWith(
    primary: primary,
    onPrimary: dark ? DeskBrand.onPrimaryDark : Colors.white,
    primaryContainer: selection,
    onPrimaryContainer: text,
    secondaryContainer: selection,
    onSecondaryContainer: text,
    surface: surface,
    onSurface: text,
    onSurfaceVariant: muted,
    surfaceContainerLowest: background,
    surfaceContainerLow: secondarySurface,
    surfaceContainer: secondarySurface,
    surfaceContainerHigh: secondarySurface,
    surfaceContainerHighest: secondarySurface,
    outline: muted,
    outlineVariant: border,
    error: error,
    onError: Colors.white,
  );
  final radius = BorderRadius.circular(DeskRadius.md);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    dividerColor: border,
    focusColor: primary.withValues(alpha: .20),
    hoverColor: primary.withValues(alpha: .08),
    highlightColor: primary.withValues(alpha: .14),
    fontFamily: 'Inter',
    visualDensity: VisualDensity.compact,
    extensions: [
      dark
          ? const DeskStatus(
              Color(0xff30d158), Color(0xffff9f0a), Color(0xff64d2ff))
          : const DeskStatus(
              Color(0xff1f7a34), Color(0xffa04800), Color(0xff00669e)),
      DeskSurfaces(sidebar, secondarySurface, selection),
    ],
  );
  return base.copyWith(
    textTheme: base.textTheme
        .copyWith(
          displaySmall: DeskType.bold(32),
          headlineMedium: DeskType.bold(26),
          headlineSmall: DeskType.semibold(20),
          titleMedium: DeskType.semibold(16),
          bodyLarge: const TextStyle(fontSize: 14),
          bodyMedium: const TextStyle(fontSize: 14),
          bodySmall: const TextStyle(fontSize: 12),
          labelLarge:
              const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        )
        .apply(fontFamily: 'Inter', bodyColor: text, displayColor: text),
    dividerTheme: DividerThemeData(color: border, thickness: 1),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: shape.copyWith(side: BorderSide(color: border)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DeskRadius.lg),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      isDense: true,
      filled: true,
      fillColor: secondarySurface,
      border: OutlineInputBorder(
          borderRadius: radius, borderSide: BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: radius, borderSide: BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: primary, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: secondarySurface,
      selectedColor: selection,
      side: BorderSide(color: border),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(fontFamily: 'Inter', color: text, fontSize: 13),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DeskRadius.md),
        side: BorderSide(color: border),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? const Color(0xff3a3a3c) : const Color(0xff1d1d1f),
        borderRadius: BorderRadius.circular(DeskRadius.sm),
      ),
      textStyle: const TextStyle(
          fontFamily: 'Inter', color: Colors.white, fontSize: 12),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: sidebar,
      indicatorColor: selection,
      indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DeskRadius.sm)),
      selectedIconTheme: IconThemeData(color: primary, size: DeskSize.icon),
      unselectedIconTheme: IconThemeData(color: muted, size: DeskSize.icon),
      useIndicator: false,
      selectedLabelTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: primary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          fontVariations: const [FontVariation('wght', 600)]),
      unselectedLabelTextStyle:
          TextStyle(fontFamily: 'Inter', color: text, fontSize: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(DeskSize.button, DeskSize.button),
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(DeskSize.button, DeskSize.button),
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(DeskSize.button, DeskSize.button),
        shape: shape,
      ),
    ),
  );
}
