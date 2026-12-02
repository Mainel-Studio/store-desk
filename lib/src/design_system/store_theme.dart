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
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        fontVariations: const [FontVariation('wght', 700)],
      );

  static TextStyle semibold(double size) => TextStyle(
        fontFamily: 'Inter',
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
  // macOS controls: text fields sit lighter than the group they live in,
  // secondary buttons are a soft grey fill, not an outline.
  final field = dark ? const Color(0xff1c1c1e) : Colors.white;
  final fieldBorder = dark ? const Color(0xff48484a) : const Color(0xffd2d2d7);
  final quiet = dark ? const Color(0xff3a3a3c) : const Color(0xffe8e8ed);
  final track = dark ? const Color(0xff48484a) : const Color(0xffd1d1d6);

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
  final controlText = DeskType.semibold(13);
  OutlineInputBorder fieldOutline(Color color, [double width = 1]) =>
      OutlineInputBorder(
          borderRadius: BorderRadius.circular(DeskRadius.sm + 1),
          borderSide: BorderSide(color: color, width: width));
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    canvasColor: surface,
    dividerColor: border,
    focusColor: primary.withValues(alpha: .20),
    hoverColor: text.withValues(alpha: .05),
    highlightColor: text.withValues(alpha: .08),
    splashFactory: NoSplash.splashFactory,
    fontFamily: 'Inter',
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
          headlineSmall: DeskType.bold(20),
          titleLarge: DeskType.semibold(17),
          titleMedium: DeskType.semibold(15),
          titleSmall: DeskType.semibold(13),
          bodyLarge: const TextStyle(fontSize: 14),
          bodyMedium: const TextStyle(fontSize: 14),
          bodySmall: TextStyle(fontSize: 12, color: muted),
          labelLarge:
              const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          labelMedium: TextStyle(
              fontSize: 11,
              color: muted,
              fontWeight: FontWeight.w600,
              fontVariations: const [FontVariation('wght', 600)]),
        )
        .apply(fontFamily: 'Inter', bodyColor: text, displayColor: text),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: secondarySurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DeskRadius.lg)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? secondarySurface : surface,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: .18),
      titleTextStyle: DeskType.bold(17).copyWith(color: text),
      contentTextStyle: TextStyle(
          fontFamily: 'Inter', fontSize: 13, color: text, height: 1.4),
      actionsPadding: const EdgeInsets.fromLTRB(
          DeskSpace.lg, 0, DeskSpace.lg, DeskSpace.lg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DeskRadius.lg + 2),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      isDense: true,
      filled: true,
      fillColor: field,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: DeskSpace.sm - 2, vertical: DeskSpace.xs + 1),
      labelStyle: TextStyle(fontSize: 13, color: muted),
      floatingLabelStyle: TextStyle(fontSize: 13, color: muted),
      hintStyle: TextStyle(fontSize: 13, color: muted),
      helperStyle: TextStyle(fontSize: 11, color: muted),
      prefixIconColor: muted,
      suffixStyle: TextStyle(fontSize: 13, color: muted),
      prefixIconConstraints:
          const BoxConstraints(minWidth: DeskSize.button, minHeight: 28),
      border: fieldOutline(fieldBorder),
      enabledBorder: fieldOutline(fieldBorder),
      disabledBorder: fieldOutline(border),
      focusedBorder: fieldOutline(primary.withValues(alpha: .7), 2),
      errorBorder: fieldOutline(error),
      focusedErrorBorder: fieldOutline(error, 2),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: quiet,
      selectedColor: selection,
      side: BorderSide.none,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: DeskSpace.xxs),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DeskRadius.md)),
      labelStyle: TextStyle(fontFamily: 'Inter', color: text, fontSize: 13),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? secondarySurface : surface,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: .25),
      menuPadding: const EdgeInsets.all(DeskSpace.xxs + 1),
      textStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, color: text),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DeskRadius.md + 2),
        side: BorderSide(color: border, width: .5),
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
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xff3a3a3c) : const Color(0xff1d1d1f),
      contentTextStyle: const TextStyle(
          fontFamily: 'Inter', color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DeskRadius.lg)),
      width: 420,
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
    listTileTheme: ListTileThemeData(
      shape: shape,
      dense: true,
      selectedColor: primary,
      selectedTileColor: selection,
      iconColor: muted,
      minLeadingWidth: DeskSpace.lg,
      horizontalTitleGap: DeskSpace.sm,
      contentPadding: const EdgeInsets.symmetric(horizontal: DeskSpace.sm),
      titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13,
          color: text,
          fontWeight: FontWeight.w500,
          fontVariations: const [FontVariation('wght', 500)]),
      subtitleTextStyle:
          TextStyle(fontFamily: 'Inter', fontSize: 12, color: muted),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      shape: const RoundedRectangleBorder(side: BorderSide.none),
      collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
      tilePadding: const EdgeInsets.symmetric(horizontal: DeskSpace.sm),
      childrenPadding: const EdgeInsets.only(bottom: DeskSpace.xs),
      iconColor: muted,
      collapsedIconColor: muted,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DeskRadius.xs)),
      side: WidgetStateBorderSide.resolveWith((states) => states
              .contains(WidgetState.selected)
          ? BorderSide.none
          : BorderSide(
              color:
                  states.contains(WidgetState.disabled) ? border : fieldBorder,
              width: 1.2)),
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return states.contains(WidgetState.disabled)
              ? primary.withValues(alpha: .4)
              : primary;
        }
        return field;
      }),
      checkColor: const WidgetStatePropertyAll(Colors.white),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      splashRadius: 0,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : track),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: primary,
      inactiveTrackColor: track,
      thumbColor: Colors.white,
      disabledThumbColor: Colors.white,
      overlayColor: Colors.transparent,
      overlayShape: SliderComponentShape.noOverlay,
      thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 10, elevation: 2, pressedElevation: 3),
      tickMarkShape: SliderTickMarkShape.noTickMark,
      valueIndicatorColor:
          dark ? const Color(0xff3a3a3c) : const Color(0xff1d1d1f),
      valueIndicatorTextStyle: const TextStyle(
          fontFamily: 'Inter', color: Colors.white, fontSize: 12),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: track,
      linearMinHeight: 4,
      borderRadius: BorderRadius.circular(2),
      circularTrackColor: Colors.transparent,
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(4),
      thickness: const WidgetStatePropertyAll(6),
      thumbColor: WidgetStatePropertyAll(muted.withValues(alpha: .45)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const WidgetStatePropertyAll(Size(0, 28)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: DeskSpace.sm)),
        textStyle: WidgetStatePropertyAll(controlText),
        iconSize: const WidgetStatePropertyAll(DeskSize.smallIcon),
        side: WidgetStatePropertyAll(BorderSide(color: quiet, width: 2)),
        shape: WidgetStatePropertyAll(shape),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? (dark ? const Color(0xff636366) : Colors.white)
                : quiet),
        foregroundColor: WidgetStatePropertyAll(text),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: muted,
        iconSize: DeskSize.icon,
        minimumSize: const Size(DeskSize.compactButton, DeskSize.compactButton),
        padding: const EdgeInsets.all(DeskSpace.xs - 2),
        shape: shape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(DeskSize.compactButton, DeskSize.compactButton),
        padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md - 2),
        iconSize: DeskSize.smallIcon,
        textStyle: controlText,
        elevation: 0,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(DeskSize.compactButton, DeskSize.compactButton),
        padding: const EdgeInsets.symmetric(horizontal: DeskSpace.md - 2),
        iconSize: DeskSize.smallIcon,
        textStyle: controlText,
        foregroundColor: text,
        backgroundColor: quiet,
        disabledBackgroundColor: quiet.withValues(alpha: .5),
        side: BorderSide.none,
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(DeskSize.compactButton, DeskSize.compactButton),
        padding: const EdgeInsets.symmetric(horizontal: DeskSpace.sm),
        iconSize: DeskSize.smallIcon,
        textStyle: controlText,
        shape: shape,
      ),
    ),
  );
}
