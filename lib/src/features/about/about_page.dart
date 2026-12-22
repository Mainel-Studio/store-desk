import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/desk_layout.dart';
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

/// pubspec.yaml `version:`, repeated here so every platform can show it
/// (only macOS hands the bundle's version over, from its menu). A test
/// keeps both equal.
const deskAppVersion = DeskVersion(version: '1.0.5', build: '1');

/// Links shown on the About screen.
abstract final class DeskLinks {
  static final site = Uri.https('mainelstudio.com');
  static final repo = Uri.https('github.com', '/Mainel-Studio/store-desk');
  static final newIssue =
      Uri.https('github.com', '/Mainel-Studio/store-desk/issues/new');
  static final issues =
      Uri.https('github.com', '/Mainel-Studio/store-desk/issues');
  static final discussions =
      Uri.https('github.com', '/Mainel-Studio/store-desk/discussions');
  static final security = Uri.https(
      'github.com', '/Mainel-Studio/store-desk/security/advisories/new');
  static final contributing = Uri.https(
      'github.com', '/Mainel-Studio/store-desk/blob/main/CONTRIBUTING.md');
  static final license =
      Uri.https('github.com', '/Mainel-Studio/store-desk/blob/main/LICENSE');

  /// The site has Spanish and English pages; any other language gets English.
  static String _siteLanguage(String language) =>
      language == 'es' ? 'es' : 'en';
  static Uri games(String language) =>
      Uri.https('mainelstudio.com', '/${_siteLanguage(language)}/games');
  static Uri apps(String language) =>
      Uri.https('mainelstudio.com', '/${_siteLanguage(language)}/apps');
}

/// Opens [uri] in the system browser; tests swap it for a fake.
typedef DeskUrlOpener = Future<bool> Function(Uri uri);

Future<bool> openInBrowser(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Acerca de: who makes Store Desk, its code, where to report errors, how to
/// contribute and, as thanks, Mainel Studio's games and apps. Its own page in
/// the sidebar; Store Desk › About Store Desk on macOS opens it too.
class AboutPage extends StatelessWidget {
  const AboutPage({
    super.key,
    this.version = deskAppVersion,
    this.openUrl = openInBrowser,
  });

  final DeskVersion version;
  final DeskUrlOpener openUrl;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final language = Localizations.localeOf(context).languageCode;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    Widget link(String key, IconData icon, String title, String subtitle,
            Uri uri) =>
        DeskRow(
          key: ValueKey('about-$key'),
          leading: Icon(icon, size: DeskSize.icon, color: muted),
          title: title,
          subtitle: subtitle,
          trailing: Tooltip(
            message: l.aboutOpenInBrowser,
            child: Icon(Icons.open_in_new, size: DeskSize.icon, color: muted),
          ),
          onTap: () => openUrl(uri),
        );

    const gap = SizedBox(height: DeskSpace.xl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPageHeader(title: l.aboutTitle, subtitle: l.aboutSubtitle),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
                DeskSpace.xl, DeskSpace.xs, DeskSpace.xl, DeskSpace.xl),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Identity(version: version),
                    gap,
                    DeskGroup(
                      header: 'Mainel Studio',
                      footer: l.aboutStudioBody,
                      children: [
                        link('site', Icons.language, l.aboutSiteTitle,
                            DeskLinks.site.host, DeskLinks.site),
                      ],
                    ),
                    gap,
                    DeskGroup(
                      header: l.aboutOpenSourceTitle,
                      footer: l.aboutOpenSourceBody,
                      children: [
                        link(
                            'repo',
                            Icons.code,
                            l.aboutRepoTitle,
                            'github.com/Mainel-Studio/store-desk',
                            DeskLinks.repo),
                        link(
                            'license',
                            Icons.gavel_outlined,
                            l.aboutLicenseTitle,
                            l.aboutLicenseSubtitle,
                            DeskLinks.license),
                        DeskRow(
                          key: const ValueKey('about-licenses'),
                          leading: Icon(Icons.description_outlined,
                              size: DeskSize.icon, color: muted),
                          title: l.aboutLicenses,
                          subtitle: l.aboutLicensesSubtitle,
                          trailing: Icon(Icons.chevron_right,
                              size: DeskSize.icon, color: muted),
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: 'Store Desk',
                            applicationVersion: version.label,
                          ),
                        ),
                      ],
                    ),
                    gap,
                    DeskGroup(
                      header: l.aboutCommunityTitle,
                      footer: l.aboutCommunityBody,
                      children: [
                        link(
                            'new-issue',
                            Icons.bug_report_outlined,
                            l.aboutReportBug,
                            l.aboutReportBugSubtitle,
                            DeskLinks.newIssue),
                        link('issues', Icons.list_alt, l.aboutIssues,
                            l.aboutIssuesSubtitle, DeskLinks.issues),
                        link(
                            'discussions',
                            Icons.forum_outlined,
                            l.aboutDiscussions,
                            l.aboutDiscussionsSubtitle,
                            DeskLinks.discussions),
                        link('security', Icons.shield_outlined, l.aboutSecurity,
                            l.aboutSecuritySubtitle, DeskLinks.security),
                      ],
                    ),
                    gap,
                    DeskGroup(
                      header: l.aboutContributeTitle,
                      footer: l.aboutContributeAlso,
                      children: [
                        _Steps(steps: [
                          l.aboutContributeStep1,
                          l.aboutContributeStep2,
                          l.aboutContributeStep3,
                        ]),
                        link(
                            'contributing',
                            Icons.menu_book_outlined,
                            l.aboutContributeGuide,
                            l.aboutContributeGuideSubtitle,
                            DeskLinks.contributing),
                      ],
                    ),
                    gap,
                    DeskGroup(
                      header: l.aboutThanksTitle,
                      footer: l.aboutThanksBody,
                      children: [
                        link(
                            'games',
                            Icons.sports_esports_outlined,
                            l.aboutGames,
                            l.aboutGamesSubtitle,
                            DeskLinks.games(language)),
                        link('apps', Icons.apps, l.aboutApps,
                            l.aboutAppsSubtitle, DeskLinks.apps(language)),
                      ],
                    ),
                    gap,
                    Text(l.aboutCopyright,
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: muted)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Icon, name, version and what Store Desk does.
class _Identity extends StatelessWidget {
  const _Identity({required this.version});

  final DeskVersion version;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(DeskRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DeskSpace.lg),
        child: Row(children: [
          Image.asset('assets/branding/app_icon.png',
              width: 72, height: 72, excludeFromSemantics: true),
          const SizedBox(width: DeskSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child:
                      Text('Store Desk', style: theme.textTheme.headlineSmall),
                ),
                if (version.label.isNotEmpty)
                  SelectableText(l.aboutVersion(version.label),
                      style:
                          theme.textTheme.bodyMedium?.copyWith(color: muted)),
                const SizedBox(height: DeskSpace.xs),
                Text(l.aboutDescription, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// Numbered steps inside a [DeskGroup].
class _Steps extends StatelessWidget {
  const _Steps({required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 13);
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: DeskSpace.md, vertical: DeskSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : DeskSpace.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 20, child: Text('${i + 1}.', style: style)),
                  Expanded(child: Text(steps[i], style: style)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
