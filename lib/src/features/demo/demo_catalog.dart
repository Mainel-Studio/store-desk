// Catálogo del modo demo: las apps de ejemplo y todo lo que las pantallas
// leen de las tiendas (fichas, versiones, lanzamientos, capturas, anuncios)
// y de los datos locales (borradores e historial). Son datos inventados y
// fijos; solo las fechas se calculan desde hoy.

import 'package:store_desk_core/store_desk_core.dart';

import 'demo_games.dart';
import 'demo_images.dart';

/// Una app de la demo con su color, su figura de icono y sus idiomas.
class DemoApp {
  const DemoApp(this.app, {required this.color, required this.glyph});
  final LinkedApp app;
  final DemoRgb color;
  final int glyph;

  String get id => app.id;
}

const demoApps = [
  DemoApp(
    LinkedApp(
      id: 'demo-notes',
      name: 'Demo Notes',
      appleAppId: '111',
      bundleId: 'com.example.demonotes',
      googlePackage: 'com.example.demonotes',
      microsoftStoreId: demoMicrosoftStoreId,
    ),
    color: 0x2A1AAE,
    glyph: 0,
  ),
  DemoApp(
    LinkedApp(
      id: 'demo-focus',
      name: 'Demo Focus',
      appleAppId: '222',
      bundleId: 'com.example.demofocus',
      googlePackage: 'com.example.demofocus',
      isGame: true,
      playGamesId: demoPlayGamesId,
    ),
    color: 0xE0602A,
    glyph: 1,
  ),
  DemoApp(
    LinkedApp(
      id: 'demo-habits',
      name: 'Demo Habits',
      appleAppId: '333',
      bundleId: 'com.example.demohabits',
    ),
    color: 0x16876B,
    glyph: 2,
  ),
  DemoApp(
    LinkedApp(
      id: 'demo-budget',
      name: 'Demo Budget',
      googlePackage: 'com.example.demobudget',
    ),
    color: 0x1F6FD1,
    glyph: 3,
  ),
];

List<LinkedApp> get demoLinkedApps => [for (final d in demoApps) d.app];

DemoApp? demoAppById(String id) =>
    demoApps.where((d) => d.id == id).firstOrNull;

// ------------------------------------------------------------- Textos

/// Idiomas de las fichas, con el mismo código en las dos tiendas.
const demoLocales = ['en-US', 'es-ES', 'de-DE', 'fr-FR', 'nl-NL', 'pt-BR'];
const demoAppleLocales = demoLocales;
const demoGoogleLocales = demoLocales;

String _lang(String locale) => locale.split('-').first;

/// (subtítulo, descripción, texto promocional, novedades) por idioma.
typedef _Copy = (String, String, String, String);

const _notesCopy = <String, _Copy>{
  'en': (
    'Organize your day',
    'Capture ideas, plan your week, and keep track of what matters. '
        'Notes sync across your devices and work offline.',
    'New: shared notebooks for families and teams.',
    'Shared notebooks, faster search and a new dark theme.',
  ),
  'es': (
    'Organiza tu día',
    'Anota ideas, planifica tu semana y ten a mano lo importante. '
        'Las notas se sincronizan entre tus dispositivos y funcionan sin '
        'conexión.',
    'Novedad: cuadernos compartidos para familias y equipos.',
    'Cuadernos compartidos, búsqueda más rápida y un tema oscuro nuevo.',
  ),
  'de': (
    'Organisiere deinen Tag',
    'Halte Ideen fest, plane deine Woche und behalte den Überblick. '
        'Notizen werden auf allen Geräten synchronisiert.',
    'Neu: geteilte Notizbücher für Familien und Teams.',
    'Geteilte Notizbücher, schnellere Suche und ein neues dunkles Design.',
  ),
  'fr': (
    'Organisez votre journée',
    'Notez vos idées, planifiez votre semaine et gardez l’essentiel sous '
        'la main. Vos notes sont synchronisées sur tous vos appareils.',
    'Nouveau : carnets partagés pour les familles et les équipes.',
    'Carnets partagés, recherche plus rapide et nouveau thème sombre.',
  ),
  'nl': (
    'Organiseer je dag',
    'Leg ideeën vast, plan je week en houd bij wat belangrijk is. '
        'Notities worden gesynchroniseerd op al je apparaten.',
    'Nieuw: gedeelde notitieboeken voor gezinnen en teams.',
    'Gedeelde notitieboeken, sneller zoeken en een nieuw donker thema.',
  ),
  'pt': (
    'Organize o seu dia',
    'Anote ideias, planeje a semana e tenha à mão o que importa. '
        'As notas sincronizam entre os seus dispositivos.',
    'Novidade: cadernos compartilhados para famílias e equipes.',
    'Cadernos compartilhados, busca mais rápida e um novo tema escuro.',
  ),
};

const _focusCopy = <String, _Copy>{
  'en': (
    'Deep work timer',
    'Plan focus sessions, block distractions and see how your week went. '
        'Gentle reminders help you take real breaks.',
    'Try the new weekly focus report.',
    'Weekly focus report and custom session lengths.',
  ),
  'es': (
    'Temporizador de concentración',
    'Planifica sesiones de concentración, bloquea distracciones y mira '
        'cómo fue tu semana. Recordatorios para descansar de verdad.',
    'Prueba el nuevo informe semanal de concentración.',
    'Informe semanal de concentración y sesiones de duración libre.',
  ),
  'de': (
    'Timer für Fokuszeit',
    'Plane Fokuseinheiten, blockiere Ablenkungen und sieh, wie deine '
        'Woche lief.',
    'Probiere den neuen Wochenbericht aus.',
    'Wochenbericht und frei wählbare Sitzungsdauer.',
  ),
  'fr': (
    'Minuteur de concentration',
    'Planifiez vos sessions, bloquez les distractions et voyez comment '
        's’est passée votre semaine.',
    'Découvrez le nouveau bilan hebdomadaire.',
    'Bilan hebdomadaire et sessions de durée libre.',
  ),
  'nl': (
    'Timer voor diep werk',
    'Plan focussessies, blokkeer afleidingen en zie hoe je week ging.',
    'Probeer het nieuwe weekrapport.',
    'Weekrapport en sessies met een vrije duur.',
  ),
  'pt': (
    'Timer de foco',
    'Planeje sessões de foco, bloqueie distrações e veja como foi a sua '
        'semana.',
    'Experimente o novo relatório semanal.',
    'Relatório semanal e sessões com duração livre.',
  ),
};

const _habitsCopy = <String, _Copy>{
  'en': (
    'Small steps, every day',
    'Build habits that last with streaks, reminders and widgets.',
    'Start a 30-day challenge today.',
    'Streak widgets for the Lock Screen.',
  ),
  'es': (
    'Pequeños pasos cada día',
    'Crea hábitos que duren con rachas, recordatorios y widgets.',
    'Empieza hoy un reto de 30 días.',
    'Widgets de rachas para la pantalla de bloqueo.',
  ),
  'de': (
    'Jeden Tag ein kleiner Schritt',
    'Baue Gewohnheiten auf – mit Serien, Erinnerungen und Widgets.',
    'Starte heute eine 30-Tage-Challenge.',
    'Serien-Widgets für den Sperrbildschirm.',
  ),
  'fr': (
    'Un petit pas chaque jour',
    'Créez des habitudes durables avec séries, rappels et widgets.',
    'Lancez un défi de 30 jours dès aujourd’hui.',
    'Widgets de séries pour l’écran verrouillé.',
  ),
  'nl': (
    'Elke dag een kleine stap',
    'Bouw blijvende gewoontes op met reeksen, herinneringen en widgets.',
    'Begin vandaag een uitdaging van 30 dagen.',
    'Reekswidgets voor het toegangsscherm.',
  ),
  'pt': (
    'Pequenos passos, todos os dias',
    'Crie hábitos duradouros com sequências, lembretes e widgets.',
    'Comece hoje um desafio de 30 dias.',
    'Widgets de sequência para a tela bloqueada.',
  ),
};

const _budgetCopy = <String, _Copy>{
  'en': (
    'Know where money goes',
    'Track spending, set monthly budgets and get a clear picture of your '
        'finances.',
    '',
    'Recurring expenses and CSV export.',
  ),
  'es': (
    'Sabe a dónde va tu dinero',
    'Controla tus gastos, fija presupuestos mensuales y entiende tus '
        'finanzas de un vistazo.',
    '',
    'Gastos recurrentes y exportación a CSV.',
  ),
  'de': (
    'Wissen, wohin das Geld geht',
    'Ausgaben erfassen, Monatsbudgets festlegen und Finanzen im Blick.',
    '',
    'Wiederkehrende Ausgaben und CSV-Export.',
  ),
  'fr': (
    'Savoir où va votre argent',
    'Suivez vos dépenses, fixez des budgets mensuels et y voir clair.',
    '',
    'Dépenses récurrentes et export CSV.',
  ),
  'nl': (
    'Weet waar je geld heen gaat',
    'Houd uitgaven bij, stel maandbudgetten in en krijg overzicht.',
    '',
    'Terugkerende uitgaven en export naar CSV.',
  ),
  'pt': (
    'Saiba para onde vai o dinheiro',
    'Registre gastos, defina orçamentos mensais e entenda suas finanças.',
    '',
    'Despesas recorrentes e exportação CSV.',
  ),
};

_Copy _copy(LinkedApp app, String locale) {
  final table = switch (app.id) {
    'demo-focus' => _focusCopy,
    'demo-habits' => _habitsCopy,
    'demo-budget' => _budgetCopy,
    _ => _notesCopy,
  };
  return table[_lang(locale)] ?? table['en']!;
}

/// Versión de App Store que se prepara y la que está publicada.
({String editing, String live}) demoAppleVersions(LinkedApp app) =>
    switch (app.id) {
      'demo-focus' => (editing: '1.8.0', live: '1.7.2'),
      'demo-habits' => (editing: '3.1.0', live: '3.0.4'),
      _ => (editing: '2.4.0', live: '2.3.1'),
    };

AppleListingSnapshot demoAppleListing(LinkedApp app, String? platform) {
  final p = platform ?? 'IOS';
  final v = demoAppleVersions(app);
  return AppleListingSnapshot(
    platform: p,
    platforms: app.id == 'demo-notes' ? const ['IOS', 'MAC_OS'] : const ['IOS'],
    editableInfo:
        AppleInfoRef(id: '${app.id}-info', state: 'PREPARE_FOR_SUBMISSION'),
    editableVersion: AppleVersionRef(
      id: '${app.id}-$p-${v.editing}',
      platform: p,
      versionString: v.editing,
      state: 'PREPARE_FOR_SUBMISSION',
    ),
    locales: {
      for (final locale in demoAppleLocales)
        locale: () {
          final (subtitle, description, promo, _) = _copy(app, locale);
          return AppleLocaleTexts(
            infoLocId: '${app.id}-info-$locale',
            versionLocId: '${app.id}-$p-$locale',
            values: {
              ListingField.appleName: app.name,
              ListingField.appleSubtitle: subtitle,
              ListingField.appleDescription: description,
              ListingField.appleKeywords: switch (app.id) {
                'demo-focus' => 'focus,timer,pomodoro,study',
                'demo-habits' => 'habits,streaks,routine,goals',
                _ => 'notes,planner,ideas,lists',
              },
              ListingField.applePromotionalText: promo,
              ListingField.appleSupportUrl: 'https://example.com/support',
              ListingField.applePrivacyPolicyUrl: 'https://example.com/privacy',
              // El neerlandés aún no tiene novedades: sale como pendiente.
              if (locale != 'nl-NL')
                ListingField.appleWhatsNew: _copy(app, locale).$4,
            },
          );
        }(),
    },
  );
}

GoogleListingSnapshot demoGoogleListing(LinkedApp app) => GoogleListingSnapshot(
      defaultLanguage: 'en-US',
      locales: {
        for (final locale in demoGoogleLocales)
          locale: {
            ListingField.googleTitle: app.name,
            ListingField.googleShortDescription: _copy(app, locale).$1,
            ListingField.googleFullDescription: _copy(app, locale).$2,
          },
      },
    );

/// Store ID de Microsoft Store de Demo Notes (la única en las tres tiendas).
const demoMicrosoftStoreId = '9NDEMONOTES1';

/// Ficha de Microsoft Store de ejemplo: del envío sin enviar.
MicrosoftListingSnapshot demoMicrosoftListing(LinkedApp app) =>
    MicrosoftListingSnapshot(
      storeId: app.microsoftStoreId ?? demoMicrosoftStoreId,
      submissionId: '1152921505699999999',
      pendingSubmissionId: '1152921505699999999',
      pendingStatus: 'PendingCommit',
      locales: {
        for (final (ms, from) in const [('en-us', 'en-US'), ('es-es', 'es-ES')])
          ms: {
            ListingField.microsoftDescription: _copy(app, from).$2,
            ListingField.microsoftShortDescription: _copy(app, from).$1,
            ListingField.microsoftFeatures: ms == 'en-us'
                ? 'Shared notebooks\nFast search\nDark theme'
                : 'Cuadernos compartidos\nBúsqueda rápida\nTema oscuro',
            ListingField.microsoftKeywords: ms == 'en-us'
                ? 'notes\nnotebook\njournal'
                : 'notas\ncuaderno\ndiario',
          },
      },
    );

/// Envíos de Microsoft Store de ejemplo: uno sin enviar con el MSIX nuevo y
/// el último publicado.
MicrosoftSubmissionPair demoMicrosoftSubmissions() => MicrosoftSubmissionPair(
      pending: MicrosoftSubmission.fromJson(const {
        'id': '1152921505699999999',
        'status': 'PendingCommit',
        'targetPublishMode': 'Manual',
        'applicationPackages': [
          {
            'fileName': 'DemoNotes_2.4.0.0_x64.msix',
            'version': '2.4.0.0',
            'architecture': 'X64',
          }
        ],
      }),
      published: MicrosoftSubmission.fromJson(const {
        'id': '1152921505688888888',
        'status': 'Published',
        'applicationPackages': [
          {
            'fileName': 'DemoNotes_2.3.1.0_x64.msix',
            'version': '2.3.1.0',
            'architecture': 'X64',
          }
        ],
      }),
    );

/// Borrador de textos de Demo Notes: un texto promocional nuevo y las
/// novedades en neerlandés, para que «Textos» y el Resumen tengan pendientes.
ListingDraft demoListingDraft(LinkedApp app) {
  final v = demoAppleVersions(app);
  DraftKey apple(String locale, ListingField field) => DraftKey(
      store: Store.apple, platform: 'IOS', locale: locale, field: field);
  return ListingDraft()
      .withEdit(
          apple('es-ES', ListingField.applePromotionalText),
          _copy(app, 'es-ES').$3,
          'Novedad: cuadernos compartidos y plantillas para tu semana.')
      .withEdit(
          apple('nl-NL', ListingField.appleWhatsNew),
          '',
          'Versie ${v.editing}: gedeelde notitieboeken, sneller zoeken en een '
              'nieuw donker thema.')
      .withEdit(
          const DraftKey(
              store: Store.google,
              locale: 'de-DE',
              field: ListingField.googleShortDescription),
          _copy(app, 'de-DE').$1,
          'Notizen, Listen und Pläne an einem Ort');
}

// ----------------------------------------------------------- Versiones

List<AppleStoreVersion> demoAppleStoreVersions(LinkedApp app, DateTime now) {
  if (app.appleAppId == null) return const [];
  final v = demoAppleVersions(app);
  final build = switch (app.id) {
    'demo-focus' => 31,
    'demo-habits' => 88,
    _ => 57,
  };
  return [
    AppleStoreVersion(
      id: '${app.id}-IOS-${v.editing}',
      platform: 'IOS',
      versionString: v.editing,
      state: app.id == 'demo-focus'
          ? 'WAITING_FOR_REVIEW'
          : 'PREPARE_FOR_SUBMISSION',
      releaseType: 'AFTER_APPROVAL',
      createdDate: now.subtract(const Duration(days: 3)),
      build: AppleBuildRef(
          id: '${app.id}-build-${build + 1}',
          version: '${build + 1}',
          uploadedDate: now.subtract(const Duration(days: 1)),
          processingState: 'VALID'),
    ),
    AppleStoreVersion(
      id: '${app.id}-IOS-${v.live}',
      platform: 'IOS',
      versionString: v.live,
      state: 'READY_FOR_DISTRIBUTION',
      releaseType: 'AFTER_APPROVAL',
      createdDate: now.subtract(const Duration(days: 24)),
      build: AppleBuildRef(id: '${app.id}-build-$build', version: '$build'),
      phasedRelease: app.id == 'demo-notes'
          ? ApplePhasedRelease(
              id: '${app.id}-phased',
              state: 'ACTIVE',
              currentDayNumber: 4,
              startDate: now.subtract(const Duration(days: 4)))
          : null,
    ),
    if (app.id == 'demo-notes')
      AppleStoreVersion(
        id: '${app.id}-MAC_OS-${v.live}',
        platform: 'MAC_OS',
        versionString: v.live,
        state: 'READY_FOR_DISTRIBUTION',
        releaseType: 'MANUAL',
        createdDate: now.subtract(const Duration(days: 24)),
        build: AppleBuildRef(id: '${app.id}-mac-$build', version: '$build'),
      ),
  ];
}

/// Builds válidas de una versión de App Store en la demo.
List<AppleBuildRef> demoAppleBuilds(LinkedApp app, DateTime now) {
  final base = switch (app.id) {
    'demo-focus' => 31,
    'demo-habits' => 88,
    _ => 57,
  };
  return [
    for (var i = 2; i >= 1; i--)
      AppleBuildRef(
        id: '${app.id}-build-${base + i}',
        version: '${base + i}',
        uploadedDate: now.subtract(Duration(days: 3 - i)),
        processingState: 'VALID',
      ),
  ];
}

GoogleTracksSnapshot? demoGoogleTracks(LinkedApp app) {
  if (app.googlePackage == null) return null;
  final v = demoAppleVersions(app);
  final code = app.id == 'demo-budget' ? 140 : 57;
  final live = app.id == 'demo-budget' ? '5.2.0' : v.live;
  final next = app.id == 'demo-budget' ? '5.3.0' : v.editing;
  Map<String, String> notes(int which) => {
        for (final l in ['en-US', 'es-ES', 'de-DE'])
          l: _copy(app, l).$4.isEmpty ? 'Bug fixes.' : _copy(app, l).$4,
        if (which == 0) 'fr-FR': _copy(app, 'fr-FR').$4,
      };
  return GoogleTracksSnapshot(
    [
      GoogleTrackRelease(
        track: 'production',
        name: '$code ($live)',
        versionCodes: ['$code'],
        status: 'inProgress',
        userFraction: 0.2,
        releaseNotes: notes(0),
      ),
      GoogleTrackRelease(
        track: 'beta',
        name: '${code + 1} ($next)',
        versionCodes: ['${code + 1}'],
        status: 'completed',
        releaseNotes: notes(1),
      ),
      GoogleTrackRelease(
        track: 'internal',
        name: '${code + 2} ($next)',
        versionCodes: ['${code + 2}'],
        status: 'completed',
      ),
    ],
    bundleVersionCodes: [for (var i = code - 3; i <= code + 2; i++) '$i'],
    trackNames: const ['production', 'beta', 'alpha', 'internal'],
  );
}

/// Lanzamiento ya preparado de Demo Notes: build elegida, despliegue en 7
/// días y el lanzamiento de Google Play con sus notas.
ReleaseDraft demoReleaseDraft(LinkedApp app) {
  final v = demoAppleVersions(app);
  return ReleaseDraft(
    versionString: v.editing,
    applePlatform: 'IOS',
    appleBuildId: '${app.id}-build-58',
    appleBuildVersion: '58',
    appleReleaseType: 'AFTER_APPROVAL',
    applePhased: true,
    google: true,
    googleVersionCodes: const ['58'],
    googleName: '58 (${v.editing})',
    googleNotes: {
      for (final l in ['en-US', 'es-ES', 'de-DE', 'fr-FR']) l: _copy(app, l).$4,
    },
    googleTrack: 'production',
  );
}

// ------------------------------------------------------------- Capturas

const _iphone = 'IPHONE_61';
const _ipad = 'IPAD_PRO_3GEN_129';

const demoAppleShotGroups = [
  AppleShotGroup(
    id: _iphone,
    platform: 'IPHONE_APP_STORE',
    displayClass: 'IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY',
    maxCount: 10,
    specs: [
      AppleImageSpec(
          specId: 'iphone-63',
          minWidth: 1206,
          maxWidth: 1206,
          minHeight: 2622,
          maxHeight: 2622),
      AppleImageSpec(
          specId: 'iphone-63-land',
          minWidth: 2622,
          maxWidth: 2622,
          minHeight: 1206,
          maxHeight: 1206),
    ],
  ),
  AppleShotGroup(
    id: _ipad,
    platform: 'IPAD_APP_STORE',
    displayClass: 'IPAD_13_DISPLAY',
    maxCount: 10,
    specs: [
      AppleImageSpec(
          specId: 'ipad-13',
          minWidth: 2064,
          maxWidth: 2064,
          minHeight: 2752,
          maxHeight: 2752),
    ],
  ),
];

/// Asset de App Store que corresponde a una imagen de la biblioteca.
String _asset(LibraryImage img) => 'asset-${img.id.substring(0, 12)}';

DemoShotSet demoShotsOf(DemoApp d, DateTime now) =>
    demoShotSet(d.id, d.color, d.glyph, demoAppleLocales, now);

/// Lo que hay en App Store en la versión que se prepara: el iPhone en todos
/// los idiomas menos neerlandés (va en el borrador) y el iPad en todos menos
/// neerlandés y portugués (falta, obligatoria).
AppleShotsState demoAppleShots(DemoApp d, String? platform, DateTime now) {
  final app = d.app;
  final v = demoAppleVersions(app);
  final p = platform ?? 'IOS';
  final shots = demoShotsOf(d, now);
  AppleShotPlacement place(String locale, String group, DemoImage img, int i) =>
      AppleShotPlacement(
        id: '${app.id}-$locale-$group-$i',
        group: group,
        imageId: _asset(img.image),
        state: 'COMPLETE',
        thumbTemplate: img.uri,
        fileName: img.image.fileName,
      );
  return AppleShotsState(
    versionId: '${app.id}-$p-${v.editing}',
    versionString: v.editing,
    platform: p,
    editable: true,
    localeIds: {for (final l in demoAppleLocales) l: '${app.id}-$p-$l'},
    groups: p == 'IOS'
        ? demoAppleShotGroups
        : const [
            AppleShotGroup(
              id: 'DESKTOP',
              platform: 'MAC_APP_STORE',
              maxCount: 10,
              specs: [
                AppleImageSpec(
                    specId: 'mac',
                    minWidth: 2880,
                    maxWidth: 2880,
                    minHeight: 1800,
                    maxHeight: 1800),
              ],
            ),
          ],
    placements: {
      for (final l in demoAppleLocales)
        '${app.id}-$p-$l': [
          if (p == 'IOS' && l != 'nl-NL')
            for (final (i, img) in shots.iphone[l]!.indexed)
              place(l, _iphone, img, i),
          if (p == 'IOS' && l != 'nl-NL' && l != 'pt-BR')
            for (final (i, img) in shots.ipad[l]!.indexed)
              place(l, _ipad, img, i),
        ],
    },
  );
}

/// Lo que hay en Google Play: capturas de teléfono en todos los idiomas
/// menos portugués y el gráfico destacado en inglés.
GoogleShotsSnapshot demoGoogleShots(
    DemoApp d, List<(String, String)> slots, DateTime now) {
  final shots = demoShotsOf(d, now);
  List<GoogleShot> of(String locale, String type) => switch (type) {
        'phoneScreenshots' when locale != 'pt-BR' => [
            for (final img in shots.android[locale] ?? const [])
              GoogleShot(
                  id: 'g-${img.image.id.substring(0, 10)}',
                  url: img.uri,
                  sha256: img.image.id),
          ],
        'featureGraphic' when locale == 'en-US' => [
            GoogleShot(
                id: 'g-feature',
                url: shots.feature.uri,
                sha256: shots.feature.image.id),
          ],
        _ => const [],
      };
  return GoogleShotsSnapshot(
    {for (final (locale, type) in slots) (locale, type): of(locale, type)},
    locales: demoGoogleLocales.toSet(),
  );
}

/// Biblioteca y borrador de capturas: todo lo pintado está en la biblioteca
/// y hay cambios pendientes (neerlandés en App Store, portugués en Google
/// Play).
AppScreenshots demoScreenshots(DemoApp d, DateTime now) {
  final shots = demoShotsOf(d, now);
  final app = d.app;
  return AppScreenshots(
    library: shots.library,
    appleAssets: {
      for (final img in shots.library)
        if (!img.fileName.startsWith('android') &&
            !img.fileName.startsWith('feature'))
          img.id: _asset(img),
    },
    draft: {
      if (app.appleAppId != null)
        ShotSlot(Store.apple, 'nl-NL', _iphone): [
          for (final i in shots.iphone['nl-NL']!) i.image.id
        ],
      if (app.googlePackage != null)
        ShotSlot(Store.google, 'pt-BR', 'phoneScreenshots'): [
          for (final i in shots.android['pt-BR']!.take(3)) i.image.id
        ],
    },
  );
}

// ------------------------------------------------------------ Historial

List<HistoryEntry> demoHistory(DateTime now) {
  DateTime ago(int days, int hour) =>
      DateTime(now.year, now.month, now.day - days, hour, 12);
  final notes = demoApps[0].app, focus = demoApps[1].app;
  return [
    HistoryEntry(
      date: ago(0, 9),
      appId: notes.id,
      productKey: 'texts',
      productName: notes.name,
      store: Store.apple,
      changed: 3,
      failed: 0,
      kind: 'texts',
      details: [
        for (final l in ['en-US', 'es-ES', 'fr-FR'])
          {
            'locale': l,
            'field': ListingField.applePromotionalText.name,
            'before': '',
            'after': _copy(notes, l).$3,
            'ok': true,
            'message': '',
          },
      ],
    ),
    HistoryEntry(
      date: ago(1, 18),
      appId: notes.id,
      productKey: 'screenshots',
      productName: notes.name,
      store: Store.google,
      changed: 2,
      failed: 1,
      kind: 'screenshots',
      details: [
        for (final (l, ok) in [
          ('en-US', true),
          ('es-ES', true),
          ('nl-NL', false)
        ])
          {
            'store': 'google',
            'locale': l,
            'slot': 'phoneScreenshots',
            'before': 3,
            'after': 4,
            'ok': ok,
            'message': ok ? '' : 'Google Play: 429 Too Many Requests',
          },
      ],
    ),
    for (final (i, app) in [notes, focus].indexed)
      HistoryEntry(
        date: ago(i + 1, 12),
        appId: app.id,
        productKey: '${app.id}-monthly',
        productName: '${app.name} Plus Monthly',
        store: Store.apple,
        changed: 2,
        failed: 0,
        rateTableName: 'PPP',
        rateTableVersion: 0,
        details: const [
          {
            'iso2': 'US',
            'from': 4.99,
            'to': 5.99,
            'currency': 'USD',
            'ok': true
          },
          {
            'iso2': 'ES',
            'from': 3.99,
            'to': 4.49,
            'currency': 'EUR',
            'ok': true
          },
        ],
      ),
    HistoryEntry(
      date: ago(3, 10),
      appId: focus.id,
      productKey: 'versions',
      productName: focus.name,
      store: Store.apple,
      changed: 2,
      failed: 0,
      kind: 'versions',
      details: const [
        {
          'store': 'apple',
          'step': 'appleAttachBuild',
          'version': '1.8.0',
          'before': '',
          'after': '32',
          'ok': true,
          'message': '',
        },
        {
          'store': 'apple',
          'step': 'appleReleaseType',
          'version': '1.8.0',
          'before': 'MANUAL',
          'after': 'AFTER_APPROVAL',
          'ok': true,
          'message': '',
        },
      ],
    ),
    HistoryEntry(
      date: ago(5, 16),
      appId: notes.id,
      productKey: '${notes.id}-lifetime',
      productName: '${notes.name} Plus Lifetime',
      store: Store.google,
      changed: 5,
      failed: 0,
      rateTableName: 'PPP',
      rateTableVersion: 0,
      details: const [
        {
          'iso2': 'US',
          'from': 14.99,
          'to': 18.99,
          'currency': 'USD',
          'ok': true
        },
        {
          'iso2': 'DE',
          'from': 12.99,
          'to': 14.99,
          'currency': 'EUR',
          'ok': true
        },
        {'iso2': 'BR', 'from': 39.9, 'to': 44.9, 'currency': 'BRL', 'ok': true},
        {
          'iso2': 'IN',
          'from': 499.0,
          'to': 549.0,
          'currency': 'INR',
          'ok': true
        },
        {
          'iso2': 'MX',
          'from': 199.0,
          'to': 229.0,
          'currency': 'MXN',
          'ok': true
        },
      ],
    ),
    HistoryEntry(
      date: ago(8, 11),
      appId: focus.id,
      productKey: 'versions',
      productName: focus.name,
      store: Store.google,
      changed: 2,
      failed: 0,
      kind: 'versions',
      details: const [
        {
          'store': 'google',
          'step': 'googleUpdateTrack',
          'version': '1.7.2',
          'before': '',
          'after': '57 (1.7.2)',
          'track': 'production',
          'ok': true,
          'message': '',
        },
        {
          'store': 'google',
          'step': 'googleCommit',
          'version': '1.7.2',
          'before': '',
          'after': '',
          'ok': true,
          'message': '',
        },
      ],
    ),
    // Con sus 7 días posteriores ya publicados: el Resumen los compara.
    for (final store in [Store.apple, Store.google])
      HistoryEntry(
        date: ago(12, 10),
        appId: notes.id,
        productKey: '${notes.id}-lifetime',
        productName: '${notes.name} Plus Lifetime',
        store: store,
        changed: 2,
        failed: 0,
        rateTableName: 'PPP',
        rateTableVersion: 0,
        details: const [
          {
            'iso2': 'FR',
            'from': 12.99,
            'to': 14.99,
            'currency': 'EUR',
            'ok': true
          },
          {
            'iso2': 'JP',
            'from': 1500,
            'to': 1800,
            'currency': 'JPY',
            'ok': true
          },
        ],
      ),
    HistoryEntry(
      date: ago(20, 17),
      appId: focus.id,
      productKey: 'texts',
      productName: focus.name,
      store: Store.google,
      changed: 1,
      failed: 0,
      kind: 'texts',
      details: [
        {
          'locale': 'en-US',
          'field': ListingField.googleShortDescription.name,
          'before': '',
          'after': 'Stay focused, one session at a time.',
          'ok': true,
          'message': '',
        },
      ],
    ),
    HistoryEntry(
      date: ago(26, 11),
      appId: focus.id,
      productKey: 'games',
      productName: focus.name,
      store: Store.apple,
      changed: 1,
      failed: 0,
      kind: 'games',
      details: const [
        {
          'store': 'apple',
          'step': 'item',
          'itemKind': 'leaderboard',
          'title': 'This week',
          'isNew': true,
          'changes': 9,
          'ok': true,
          'message': '',
        },
      ],
    ),
    HistoryEntry(
      date: ago(27, 10),
      appId: notes.id,
      productKey: 'pages',
      productName: notes.name,
      store: Store.apple,
      changed: 1,
      failed: 0,
      kind: 'pages',
      details: const [
        {
          'store': 'apple',
          'step': 'create',
          'title': 'Meetings',
          'after': 'Meetings',
          'ok': true,
          'message': '',
        },
      ],
    ),
  ];
}

// ------------------------------------------------------------- AdMob

const demoAdPublisher = 'pub-0000000000000000';

/// Ganancias de AdMob de los últimos 540 días: Demo Focus en iOS y
/// Android, Demo Budget en Android, y una app de AdMob sin asociar.
AdHistory demoAdHistory(DateTime now) {
  final today = DateTime.utc(now.year, now.month, now.day);
  MetricSeries<Map<String, double>> earnings(double base, int seed) =>
      MetricSeries(spans: [
        for (var i = 540; i >= 1; i--)
          () {
            final day = today.subtract(Duration(days: i));
            final weekly = day.weekday >= 6 ? 1.18 : 1.0;
            final growth = 1 + (540 - i) / 900;
            final wobble = ((i * 37 + seed * 11) % 17) / 40;
            return Span(day, day, {
              'USD': double.parse(
                  (base * weekly * growth * (0.8 + wobble)).toStringAsFixed(2))
            });
          }(),
      ]);
  return AdHistory(
    publisherId: demoAdPublisher,
    syncedAt: now,
    apps: {
      'ca-app-pub-0000000000000000~1002': AdApp(
          name: 'Demo Focus',
          platform: AdPlatform.ios,
          storeId: '222',
          earnings: earnings(14, 1)),
      'ca-app-pub-0000000000000000~2002': AdApp(
          name: 'Demo Focus',
          platform: AdPlatform.android,
          storeId: 'com.example.demofocus',
          earnings: earnings(19, 2)),
      'ca-app-pub-0000000000000000~2004': AdApp(
          name: 'Demo Budget',
          platform: AdPlatform.android,
          storeId: 'com.example.demobudget',
          earnings: earnings(23, 3)),
      'ca-app-pub-0000000000000000~9001': AdApp(
          name: 'Prototype (old)',
          platform: AdPlatform.android,
          earnings: earnings(0.4, 4)),
    },
  );
}
