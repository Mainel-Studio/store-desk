import 'package:material_ui/material_ui.dart';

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
          child: Text(title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
        const SizedBox(height: DeskSpace.xs),
        DecoratedBox(
          decoration: BoxDecoration(
            color: DeskSurfaces.of(context).section,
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
