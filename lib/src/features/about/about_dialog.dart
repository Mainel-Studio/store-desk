import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/store_theme.dart';
import '../../l10n.dart';

/// Store Desk's version as the bundle reports it (pubspec.yaml `version:`).
class DeskVersion {
  const DeskVersion({required this.version, required this.build});

  /// Reads the arguments of the native `openAbout` menu command.
  factory DeskVersion.fromArguments(Object? arguments) {
    final map = arguments is Map ? arguments : const {};
    String read(String key) => (map[key] as String?)?.trim() ?? '';
    return DeskVersion(version: read('version'), build: read('build'));
  }

  final String version;
  final String build;

  /// `1.0.2 (1)`; only the part the bundle gave when one is missing.
  String get label => [
        if (version.isNotEmpty) version,
        if (build.isNotEmpty) '($build)',
      ].join(' ');
}

/// Store Desk › About Store Desk: the app's own About screen.
Future<void> showDeskAbout(BuildContext context, DeskVersion version) =>
    showDialog<void>(
      context: context,
      builder: (_) => DeskAboutDialog(version: version),
    );

/// Mainel Studio's website, linked from the About screen.
final Uri mainelStudioSite = Uri.https('mainelstudio.com');

/// Opens [uri] in the system browser; tests swap it for a fake.
typedef DeskUrlOpener = Future<bool> Function(Uri uri);

Future<bool> openInBrowser(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class DeskAboutDialog extends StatelessWidget {
  const DeskAboutDialog({
    super.key,
    required this.version,
    this.openUrl = openInBrowser,
  });

  final DeskVersion version;
  final DeskUrlOpener openUrl;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              DeskSpace.xl, DeskSpace.xxl, DeskSpace.xl, DeskSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/branding/app_icon.png',
                  width: 96, height: 96, excludeFromSemantics: true),
              const SizedBox(height: DeskSpace.md),
              Semantics(
                header: true,
                child: Text('Store Desk', style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: DeskSpace.xxs),
              if (version.label.isNotEmpty)
                SelectableText(l.aboutVersion(version.label),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
              const SizedBox(height: DeskSpace.md),
              Text(l.aboutDescription,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium),
              const SizedBox(height: DeskSpace.md),
              Text(l.aboutCopyright,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              Tooltip(
                message: l.aboutWebsiteTooltip,
                child: Semantics(
                  link: true,
                  child: TextButton(
                    onPressed: () => openUrl(mainelStudioSite),
                    child: Text(mainelStudioSite.host),
                  ),
                ),
              ),
              const SizedBox(height: DeskSpace.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'Store Desk',
                      applicationVersion: version.label,
                    ),
                    child: Text(l.aboutLicenses),
                  ),
                  const SizedBox(width: DeskSpace.xs),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.aboutClose),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
