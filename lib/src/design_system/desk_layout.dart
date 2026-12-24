import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;

import 'store_theme.dart';

class DeskPageTitle extends StatelessWidget {
  const DeskPageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.headlineMedium),
      );
}

/// On a phone the shell keeps its sidebar in a drawer and has no top bar:
/// the header of each page carries the button that opens it. [onOpen] is
/// null on desktop, and below a header that already shows the button.
class DeskNavigationMenu extends InheritedWidget {
  const DeskNavigationMenu(
      {super.key, required this.onOpen, required super.child});

  final VoidCallback? onOpen;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DeskNavigationMenu>()?.onOpen;

  @override
  bool updateShouldNotify(DeskNavigationMenu oldWidget) =>
      oldWidget.onOpen != onOpen;
}

/// The phone's menu button; nothing where [DeskNavigationMenu] gives none.
class DeskMenuButton extends StatelessWidget {
  const DeskMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final open = DeskNavigationMenu.of(context);
    if (open == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('mobile-open-navigation'),
      tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
      icon: const Icon(Icons.menu),
      onPressed: open,
    );
  }
}

class DeskEmptyState extends StatelessWidget {
  const DeskEmptyState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(DeskSpace.xxl),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
}

/// Rounded app tile with the app's initial, standing in for its icon.
class DeskAppMonogram extends StatelessWidget {
  const DeskAppMonogram({super.key, required this.name, this.size = 40});

  final String name;
  final double size;

  static const _tints = [
    Color(0xffff9f0a),
    Color(0xff30d158),
    Color(0xff0a84ff),
    Color(0xffbf5af2),
    Color(0xffff375f),
    Color(0xff64d2ff),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final tint = _tints[trimmed.hashCode.abs() % _tints.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(tint, Colors.white, .25)!, tint],
          ),
        ),
        child: Text(
          initial.toUpperCase(),
          style: TextStyle(
            color: Colors.white,
            fontSize: size * .45,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// A titled block of content on a rounded secondary surface.
class DeskSection extends StatelessWidget {
  const DeskSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: theme.textTheme.titleSmall),
        ),
        const SizedBox(height: DeskSpace.xs),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(DeskRadius.lg),
          ),
          child: Padding(
            padding: const EdgeInsets.all(DeskSpace.md),
            child: child,
          ),
        ),
      ],
    );
  }
}

/// Page header in the macOS large-title style: title, optional subtitle and
/// trailing actions on one line.
class DeskPageHeader extends StatelessWidget {
  const DeskPageHeader(
      {super.key, required this.title, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Below this width the actions go on their own line under the title.
  static const stackBelow = 520.0;

  @override
  Widget build(BuildContext context) {
    final titles = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DeskPageTitle(title),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child:
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
    // On a phone the menu button opens the line, left of the title.
    final menu = DeskNavigationMenu.of(context) != null;
    final heading = menu
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                const DeskMenuButton(),
                const SizedBox(width: DeskSpace.xxs),
                Flexible(child: titles),
              ])
        : titles;
    final start = menu ? DeskSpace.xs : DeskSpace.xl;
    final top = menu ? DeskSpace.sm : DeskSpace.xl;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
          start, top, DeskSpace.xl, DeskSpace.md),
      child: LayoutBuilder(builder: (context, c) {
        if (actions.isEmpty) {
          return Align(
              alignment: AlignmentDirectional.centerStart, child: heading);
        }
        if (c.maxWidth < stackBelow) {
          // Narrow window: title first, then the actions, wrapping if needed.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: DeskSpace.sm),
              Padding(
                padding:
                    EdgeInsetsDirectional.only(start: DeskSpace.xl - start),
                child: Wrap(
                  spacing: DeskSpace.xs,
                  runSpacing: DeskSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
              ),
            ],
          );
        }
        return Row(children: [
          Expanded(child: heading),
          for (final action in actions) ...[
            const SizedBox(width: DeskSpace.xs),
            action,
          ],
        ]);
      }),
    );
  }
}

/// An inset group of rows, like a System Settings form: a rounded secondary
/// surface with hairlines between rows, an optional header above and an
/// optional footnote below.
class DeskGroup extends StatelessWidget {
  const DeskGroup(
      {super.key, this.header, this.footer, required this.children});

  final String? header;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xxs, 0, DeskSpace.xxs, DeskSpace.xs),
            child: Semantics(
              header: true,
              child: Text(header!, style: theme.textTheme.titleSmall),
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(DeskRadius.lg),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(
                        height: 1, indent: DeskSpace.md, endIndent: 0),
                  children[i],
                ],
              ],
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xxs, DeskSpace.xs, DeskSpace.xxs, 0),
            child: Text(footer!, style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// One row of a [DeskGroup]: a title (and caption) on the leading side and
/// the control on the trailing side.
class DeskRow extends StatelessWidget {
  const DeskRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleStyle,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: titleStyle ?? const TextStyle(fontSize: 13)),
        if (subtitle != null)
          Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle!, style: theme.textTheme.bodySmall)),
      ],
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: DeskSize.largeButton),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: DeskSpace.md, vertical: DeskSpace.xs + 2),
        child: LayoutBuilder(builder: (context, constraints) {
          final platform = theme.platform;
          final phone = platform == TargetPlatform.iOS ||
              platform == TargetPlatform.android;
          if (phone &&
              constraints.maxWidth < 400 &&
              trailing != null &&
              onTap == null) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: DeskSpace.sm)
                    ],
                    Expanded(child: label),
                  ]),
                  const SizedBox(height: DeskSpace.xs),
                  ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: constraints.maxWidth),
                      child: trailing!),
                ]);
          }
          return Row(children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: DeskSpace.sm)
            ],
            Expanded(child: label),
            if (trailing != null) ...[
              const SizedBox(width: DeskSpace.md),
              trailing!
            ],
          ]);
        }),
      ),
    );
    return MergeSemantics(
      child: onTap == null ? row : InkWell(onTap: onTap, child: row),
    );
  }
}

/// A label above its control, for forms laid out in columns, with an
/// optional helper line below.
class DeskField extends StatelessWidget {
  const DeskField(
      {super.key, required this.label, required this.child, this.helper});

  final String label;
  final Widget child;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: DeskType.semibold(12).copyWith(color: muted)),
        const SizedBox(height: DeskSpace.xxs + 2),
        child,
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: DeskSpace.xxs),
            child: Text(helper!, style: TextStyle(fontSize: 11, color: muted)),
          ),
      ],
    );
  }
}

/// A field-looking button that opens a picker, such as a date.
class DeskPickerField extends StatelessWidget {
  const DeskPickerField(
      {super.key, required this.text, required this.icon, this.onTap});

  final String text;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final input = theme.inputDecorationTheme;
    final borderColor =
        (input.enabledBorder as OutlineInputBorder?)?.borderSide.color ??
            theme.dividerColor;
    final radius = BorderRadius.circular(DeskRadius.sm + 1);
    return Material(
      color: input.fillColor,
      shape: RoundedRectangleBorder(
          borderRadius: radius, side: BorderSide(color: borderColor)),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: DeskSpace.sm - 2, vertical: DeskSpace.xs - 1),
          child: Row(children: [
            Expanded(
                child: Text(text,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13))),
            Icon(icon,
                size: DeskSize.smallIcon - 2,
                color: theme.colorScheme.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

/// A rounded, hairline-bordered box that clips a list or table inside it.
class DeskListBox extends StatelessWidget {
  const DeskListBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(DeskRadius.lg);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
            color: Theme.of(context).colorScheme.surface, child: child),
      ),
    );
  }
}

/// The macOS toggle switch.
class DeskSwitch extends StatelessWidget {
  const DeskSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Transform.scale(
        scale: .8,
        child: CupertinoSwitch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: Theme.of(context).colorScheme.primary,
        ),
      );
}

/// A pop-up button: the macOS take on a dropdown.
class DeskSelect<T> extends StatelessWidget {
  const DeskSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.width,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final input = theme.inputDecorationTheme;
    final borderColor =
        (input.enabledBorder as OutlineInputBorder?)?.borderSide.color ??
            theme.dividerColor;
    return Container(
      width: width,
      height: DeskSize.compactButton - 4,
      padding: const EdgeInsetsDirectional.only(
          start: DeskSpace.sm - 2, end: DeskSpace.xxs),
      decoration: BoxDecoration(
        color: input.fillColor,
        borderRadius: BorderRadius.circular(DeskRadius.sm + 1),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: width != null,
          isDense: true,
          value: value,
          borderRadius: BorderRadius.circular(DeskRadius.md + 2),
          dropdownColor: theme.popupMenuTheme.color,
          focusColor: Colors.transparent,
          style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: theme.colorScheme.onSurface),
          icon: Padding(
            padding: const EdgeInsetsDirectional.only(start: DeskSpace.xs),
            child: Icon(Icons.unfold_more,
                size: 14, color: theme.colorScheme.onSurfaceVariant),
          ),
          items: [
            for (final MapEntry(:key, value: text) in options.entries)
              DropdownMenuItem(
                  value: key,
                  child: Text(text, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: onChanged == null
              ? null
              : (picked) {
                  if (picked != null) onChanged!(picked);
                },
        ),
      ),
    );
  }
}

/// A coloured dot with a short status, such as «Connected».
class DeskStatusLabel extends StatelessWidget {
  const DeskStatusLabel({super.key, required this.text, required this.on});

  final String text;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final color = on
        ? DeskStatus.of(context).success
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
      const SizedBox(width: DeskSpace.xs - 2),
      Text(text, style: TextStyle(fontSize: 12, color: color)),
    ]);
  }
}

/// Controls shown for reading only: no pointer, no focus, no semantic
/// actions. The page around them still scrolls. With [inert] off, [child] is
/// left as is.
class DeskInert extends StatelessWidget {
  const DeskInert({super.key, required this.inert, required this.child});

  final bool inert;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
        excluding: inert,
        child: IgnorePointer(ignoring: inert, child: child),
      );
}
