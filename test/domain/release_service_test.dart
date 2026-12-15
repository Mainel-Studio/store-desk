import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Preparar una versión (spec gestion-de-versiones, fase 2, CA-4, CA-5, CA-7
// y CA-8). Ningún paso envía a revisión ni publica.

const _app =
    LinkedApp(id: 'a1', name: 'App', appleAppId: '111', googlePackage: 'com.x');

AppleStoreVersion _v(String id, String version, String state,
        {String? releaseType,
        AppleBuildRef? build,
        ApplePhasedRelease? phased}) =>
    AppleStoreVersion(
        id: id,
        platform: 'IOS',
        versionString: version,
        state: state,
        releaseType: releaseType,
        build: build,
        phasedRelease: phased);

final _live = _v('ver-220', '2.2.0', 'READY_FOR_DISTRIBUTION');

AppleListingSnapshot _listing({AppleVersionRef? editable, String? locId}) =>
    AppleListingSnapshot(
      liveInfo:
          const AppleInfoRef(id: 'info-1', state: 'READY_FOR_DISTRIBUTION'),
      liveVersion: const AppleVersionRef(
          id: 'ver-220',
          platform: 'IOS',
          versionString: '2.2.0',
          state: 'READY_FOR_DISTRIBUTION'),
      editableVersion: editable,
      platforms: const ['IOS'],
      platform: 'IOS',
      locales: {
        'es-ES': AppleLocaleTexts(
          values: const {ListingField.appleWhatsNew: 'Antes.'},
          infoLocId: 'il-es',
          versionLocId: locId ?? 'vl-es-220',
        ),
      },
    );

Map<String, Object?> _raw(String name, String code, String status,
        [double? fraction]) =>
    {
      'name': name,
      'versionCodes': [code],
      'status': status,
      if (fraction != null) 'userFraction': fraction,
      'countryTargeting': {
        'countries': ['ES'],
        'includeRestOfWorld': true
      },
    };

GoogleTrackRelease _rel(Map<String, Object?> raw) =>
    PlayClient.trackReleasesFromJson('production', {
      'releases': [raw]
    }).single;

GoogleTracksSnapshot _tracks({bool withDraft = false, bool withRaw = true}) {
  final live = _rel(_raw('41 (2.2.0)', '41', 'inProgress', 0.2));
  return GoogleTracksSnapshot([
    withRaw
        ? live
        : GoogleTrackRelease(
            track: 'production',
            name: live.name,
            versionCodes: live.versionCodes,
            status: live.status),
    if (withDraft) _rel(_raw('42 (old)', '42', 'draft')),
    GoogleTrackRelease(
        track: 'internal', status: 'completed', versionCodes: const ['43']),
  ], bundleVersionCodes: const [
    '41',
    '42',
    '43'
  ]);
}

ReleaseDraft _draft({String version = '2.3.0', Map<String, String>? notes}) =>
    ReleaseDraft(
      versionString: version,
      applePlatform: 'IOS',
      appleBuildId: 'build-77',
      appleBuildVersion: '77',
      appleReleaseType: 'AFTER_APPROVAL',
      applePhased: true,
      google: true,
      googleVersionCodes: const ['43'],
      googleName: '43 (2.3.0)',
      googleNotes: notes ?? const {'es-ES': 'Novedades.'},
    );

GoogleBundleFile _aab({String pkg = 'com.x', String code = '44'}) =>
    GoogleBundleFile(
        path: '/tmp/app.aab',
        packageName: pkg,
        versionCode: code,
        versionName: '2.3.0',
        size: 1000,
        sha256: 'ab' * 32);

ReleaseDraft _bundleDraft(
        {GoogleBundleFile? bundle,
        List<String> codes = const ['44'],
        String track = 'beta'}) =>
    _draft().copyWith(
        googleTrack: track,
        googleBundle: () => bundle ?? _aab(),
        googleVersionCodes: codes,
        googleName: () => '44 (2.3.0)');

ListingDraft _texts() => ListingDraft().withEdit(
    const DraftKey(
        store: Store.apple,
        platform: 'IOS',
        locale: 'es-ES',
        field: ListingField.appleWhatsNew),
    'Antes.',
    'Novedades de la 2.3.0.');

ReleasePlan _planNew({ReleaseDraft? draft, GoogleTracksSnapshot? tracks}) =>
    planRelease(
        requests: kReleaseRequests,
        _app,
        draft: draft ?? _draft(),
        texts: _texts(),
        appleListing: _listing(),
        appleVersions: [_live],
        googleTracks: tracks ?? _tracks());

bool _anySubmission(ReleasePlan p) => [
      ...p.listing.steps.map((s) => s.request),
      ...p.steps.map((s) => s.request),
    ].any((r) =>
        r.url.contains('reviewSubmission') ||
        r.url.contains('appStoreVersionSubmissions'));

void main() {
  group('planRelease', () {
    test('versión nueva: alta, novedades, pasos propios y borrador de Google',
        () {
      final p = _planNew();
      expect(p.blockers, isEmpty);
      expect(p.canApply, isTrue);
      expect(p.listing.steps.map((s) => s.kind), [
        ListingStepKind.createVersion,
        ListingStepKind.patchVersionLoc,
      ]);
      expect(p.listing.steps.first.request.body['data']['attributes'],
          {'platform': 'IOS', 'versionString': '2.3.0'});
      expect(p.steps.map((s) => s.kind), [
        ReleaseStepKind.appleReleaseType,
        ReleaseStepKind.appleAttachBuild,
        ReleaseStepKind.applePhasedOn,
        ReleaseStepKind.googleInsertEdit,
        ReleaseStepKind.googleUpdateTrack,
        ReleaseStepKind.googleCommit,
      ]);
      for (final s in p.steps.where((s) => s.store == Store.apple)) {
        expect(writeRequestHasPlaceholder(s.request), isTrue,
            reason: 'la versión aún no existe: su id se resuelve al aplicar');
      }
      final track = p.steps[4].request.body;
      expect(
          track['releases'],
          [
            _raw('41 (2.2.0)', '41', 'inProgress', 0.2),
            {
              'name': '43 (2.3.0)',
              'versionCodes': ['43'],
              'status': 'draft',
              'releaseNotes': [
                {'language': 'es-ES', 'text': 'Novedades.'}
              ],
            },
          ],
          reason: 'lo publicado va tal cual; lo nuevo, solo como borrador');
      expect(_anySubmission(p), isFalse);
    });

    test('nunca envía a revisión ni publica (ningún paso lo hace)', () {
      expect(
          ReleaseStepKind.values.map((k) => k.name).join(' '),
          isNot(
              contains(RegExp('submit|review|publish', caseSensitive: false))));
      final p = _planNew();
      final google = p.steps.where((s) => s.store == Store.google);
      final releases = google
          .expand((s) => (s.request.body['releases'] as List?) ?? const [])
          .cast<Map>();
      expect(releases.where((r) => r['name'] == '43 (2.3.0)').single['status'],
          'draft');
    });

    test('con versión editable de otro número no se prepara nada', () {
      final p = planRelease(
          requests: kReleaseRequests,
          _app,
          draft: _draft(),
          texts: _texts(),
          appleListing: _listing(
              editable: const AppleVersionRef(
                  id: 'ver-225',
                  platform: 'IOS',
                  versionString: '2.2.5',
                  state: 'PREPARE_FOR_SUBMISSION')),
          appleVersions: [
            _v('ver-225', '2.2.5', 'PREPARE_FOR_SUBMISSION'),
            _live
          ],
          googleTracks: _tracks());
      expect(
          p.blockers,
          contains(const ReleaseBlocker(
              Store.apple, 'otherEditableVersion', '2.2.5')));
      expect(p.canApply, isFalse);
      expect(p.listing.steps, isEmpty);
    });

    test('un número ya publicado no se vuelve a crear', () {
      final p = _planNew(draft: _draft(version: '2.2.0'));
      expect(
          p.blockers,
          contains(const ReleaseBlocker(
              Store.apple, 'versionAlreadyExists', '2.2.0')));
    });

    test('un «Preparar versión» distinto en Textos bloquea', () {
      final p = planRelease(
          requests: kReleaseRequests,
          _app,
          draft: _draft(),
          texts: _texts().withPendingVersion(
              const PendingVersion(platform: 'IOS', versionString: '2.4.0')),
          appleListing: _listing(),
          appleVersions: [_live],
          googleTracks: _tracks());
      expect(p.blockers.single.reason, 'textsPendingVersionDiffers');
    });

    test('versión editable del mismo número: id real y sin repetir lo igual',
        () {
      final p = planRelease(
          requests: kReleaseRequests,
          _app,
          draft: _draft(),
          texts: _texts(),
          appleListing: _listing(
              editable: const AppleVersionRef(
                  id: 'ver-230',
                  platform: 'IOS',
                  versionString: '2.3.0',
                  state: 'PREPARE_FOR_SUBMISSION'),
              locId: 'vl-es-230'),
          appleVersions: [
            _v('ver-230', '2.3.0', 'PREPARE_FOR_SUBMISSION',
                releaseType: 'AFTER_APPROVAL',
                build: const AppleBuildRef(id: 'build-76', version: '76'),
                phased:
                    const ApplePhasedRelease(id: 'ph-1', state: 'INACTIVE')),
            _live,
          ],
          googleTracks: _tracks());
      expect(p.appleVersion?.id, 'ver-230');
      expect(p.listing.steps.map((s) => s.kind),
          [ListingStepKind.patchVersionLoc]);
      final apple = p.steps.where((s) => s.store == Store.apple).toList();
      expect(apple.map((s) => s.kind), [ReleaseStepKind.appleAttachBuild]);
      expect(apple.single.request.url,
          endsWith('/appStoreVersions/ver-230/relationships/build'));
      expect(apple.single.before, '76');
      expect(
          p.skipped,
          containsAll(const [
            ReleaseSkip(Store.apple, 'releaseTypeUnchanged'),
            ReleaseSkip(Store.apple, 'phasedUnchanged'),
          ]));
    });

    test('quitar un despliegue que no ha empezado; uno empezado no se toca',
        () {
      ReleasePlan plan(String state) => planRelease(
              requests: kReleaseRequests,
              _app,
              draft: ReleaseDraft(
                  versionString: '2.3.0',
                  applePlatform: 'IOS',
                  applePhased: false),
              appleListing: _listing(),
              appleVersions: [
                _v('ver-230', '2.3.0', 'DEVELOPER_REJECTED',
                    phased: ApplePhasedRelease(id: 'ph-1', state: state)),
              ]);
      expect(
          plan('INACTIVE').steps.single.kind, ReleaseStepKind.applePhasedOff);
      expect(plan('INACTIVE').steps.single.request.url,
          endsWith('/appStoreVersionPhasedReleases/ph-1'));
      expect(plan('ACTIVE').steps, isEmpty);
      expect(plan('ACTIVE').skipped.single.reason, 'phasedStarted');
    });

    test('Google: notas de más de 500, versionCode sin subir o ya publicado',
        () {
      final long = 'a' * (kGoogleReleaseNotesLimit + 1);
      final p = _planNew(
          draft: _draft(notes: {'es-ES': long, 'en-US': 'ok'})
              .copyWith(googleVersionCodes: ['99', '41']));
      expect(
          p.blockers,
          containsAll(const [
            ReleaseBlocker(Store.google, 'notesTooLong', 'es-ES'),
            ReleaseBlocker(Store.google, 'unknownVersionCode', '99'),
            ReleaseBlocker(Store.google, 'alreadyInProduction', '41'),
          ]));
      expect(p.steps.where((s) => s.store == Store.google), isEmpty);
      expect(p.canApply, isFalse);

      final exact = _planNew(
          draft: _draft(notes: {'es-ES': 'a' * kGoogleReleaseNotesLimit}));
      expect(exact.blockers, isEmpty, reason: '500 justos caben');
    });

    test('un borrador anterior de producción se sustituye y se dice', () {
      final p = _planNew(tracks: _tracks(withDraft: true));
      expect(p.googleReplacedDraft?.name, '42 (old)');
      final update = p.steps
          .firstWhere((s) => s.kind == ReleaseStepKind.googleUpdateTrack);
      expect(update.before, '42 (old)');
      expect((update.request.body['releases'] as List).map((r) => r['name']),
          ['41 (2.2.0)', '43 (2.3.0)']);
    });

    test('una lectura de Google sin el JSON original pide releer', () {
      final p = _planNew(tracks: _tracks(withRaw: false));
      expect(p.blockers,
          contains(const ReleaseBlocker(Store.google, 'readingOutdated')));
    });

    test('.aab: se sube en la edición y el borrador va al carril elegido', () {
      final p = _planNew(draft: _bundleDraft(), tracks: _tracks());
      expect(p.blockers, isEmpty);
      final google = p.steps.where((s) => s.store == Store.google).toList();
      expect(google.map((s) => s.kind), [
        ReleaseStepKind.googleInsertEdit,
        ReleaseStepKind.googleUploadBundle,
        ReleaseStepKind.googleUpdateTrack,
        ReleaseStepKind.googleCommit,
      ]);
      final upload = google[1].request;
      expect(upload.url,
          'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/com.x/edits/$kGoogleEditId/bundles?uploadType=resumable');
      expect(upload.body['versionCode'], '44');
      final put = google[2];
      expect(put.track, 'beta');
      expect(put.request.url, endsWith('/edits/$kGoogleEditId/tracks/beta'));
      expect(put.request.body['releases'], [
        {
          'name': '44 (2.3.0)',
          'versionCodes': ['44'],
          'status': 'draft',
          'releaseNotes': [
            {'language': 'es-ES', 'text': 'Novedades.'}
          ],
        }
      ]);
      expect(_anySubmission(p), isFalse);
    });

    test('.aab de otra app, ya subido o sin marcar: bloquea', () {
      ReleasePlan plan(GoogleBundleFile b, List<String> codes) => _planNew(
          draft: _bundleDraft(bundle: b, codes: codes), tracks: _tracks());
      expect(
          plan(_aab(pkg: 'com.other'), ['44']).blockers,
          contains(const ReleaseBlocker(
              Store.google, 'bundleOtherPackage', 'com.other')));
      expect(
          plan(_aab(code: '43'), ['43']).blockers,
          contains(const ReleaseBlocker(
              Store.google, 'bundleAlreadyUploaded', '43')));
      expect(
          plan(_aab(), ['43']).blockers,
          contains(const ReleaseBlocker(
              Store.google, 'bundleCodeNotInRelease', '44')));
    });

    test('un .aab no deja el plan vacío aunque el borrador sea igual', () {
      final d = _bundleDraft(track: 'production');
      final same = _rel({...googleDraftRelease(d)});
      final p = _planNew(
          draft: d,
          tracks: GoogleTracksSnapshot([..._tracks().releases, same],
              bundleVersionCodes: const ['41', '42', '43']));
      expect(p.skipped,
          isNot(contains(const ReleaseSkip(Store.google, 'unchanged'))));
      expect(p.steps.map((s) => s.kind),
          contains(ReleaseStepKind.googleUploadBundle));
    });

    test('en otro carril, lo de producción no cuenta y viceversa', () {
      // El 41 está en producción, no en beta: se puede usar en beta.
      final p = _planNew(
          draft: _draft()
              .copyWith(googleTrack: 'beta', googleVersionCodes: const ['41']));
      expect(p.blockers, isEmpty);
      // En un carril que ya lo tiene, bloquea con su propio motivo.
      final q = _planNew(
          draft: _draft()
              .copyWith(googleTrack: 'qa', googleVersionCodes: const ['41']),
          tracks: GoogleTracksSnapshot([
            ..._tracks().releases,
            PlayClient.trackReleasesFromJson('qa', {
              'releases': [_raw('41 (2.2.0)', '41', 'completed')]
            }).single,
          ], bundleVersionCodes: const [
            '41',
            '42',
            '43'
          ]));
      expect(q.blockers,
          [const ReleaseBlocker(Store.google, 'alreadyInTrack', '41')]);
    });

    test('sin lecturas no hay plan', () {
      final p = planRelease(requests: kReleaseRequests, _app, draft: _draft());
      expect(p.blockers.map((b) => b.reason),
          ['noAppleReading', 'noGoogleReading']);
    });
  });

  group('applyRelease', () {
    late List<String> sent;
    late List<String> deleted;
    late bool trackChanged;
    late int? commitStatus;
    late bool createFails;
    late String? uploadedCode;

    setUp(() {
      uploadedCode = null;
      sent = [];
      deleted = [];
      trackChanged = false;
      commitStatus = null;
      createFails = false;
    });

    Future<ReleaseApplyResult> apply(ReleasePlan p) => applyRelease(
          requests: kReleaseRequests,
          p,
          appleSend: (w) async {
            sent.add('${w.method} ${w.url}');
            if (w.url.endsWith('/v1/appStoreVersions') && w.method == 'POST') {
              if (createFails) throw ApiException(409, 'ya existe');
              return {
                'data': {'id': 'ver-230'}
              };
            }
            return {};
          },
          appleListingReread: () async => _listing(
              editable: const AppleVersionRef(
                  id: 'ver-230',
                  platform: 'IOS',
                  versionString: '2.3.0',
                  state: 'PREPARE_FOR_SUBMISSION'),
              locId: 'vl-es-230'),
          appleVersions: () async =>
              [_v('ver-230', '2.3.0', 'PREPARE_FOR_SUBMISSION'), _live],
          googleSend: (w) async {
            sent.add('${w.method} ${w.url}');
            if (w.url.endsWith(
                    ':commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW') &&
                commitStatus != null) {
              throw ApiException(commitStatus!, 'fallo');
            }
            return w.url.endsWith('/edits') ? {'id': 'edit-9'} : {};
          },
          googleUpload: (id, file, {onBytes}) async {
            expect(id, 'edit-9');
            sent.add('UPLOAD ${file.path}');
            onBytes?.call(file.size ~/ 2, file.size);
            return uploadedCode ?? file.versionCode;
          },
          googleTrack: (id, track) async {
            expect(id, 'edit-9');
            if (track != 'production') return [];
            return [
              _rel(_raw(
                  '41 (2.2.0)', '41', 'inProgress', trackChanged ? 0.5 : 0.2)),
            ];
          },
          googleDeleteEdit: (id) async => deleted.add(id),
        );

    test('todo bien: la versión nueva se resuelve releyendo', () async {
      final r = await apply(_planNew());
      expect(r.listing.perStep.map((s) => s.outcome),
          everyElement(ListingStepOutcome.ok));
      expect(
          r.perStep.map((s) => s.outcome), everyElement(ReleaseStepOutcome.ok));
      expect(sent,
          contains(endsWith('/appStoreVersions/ver-230/relationships/build')));
      expect(sent.where((s) => s.contains('{')), isEmpty,
          reason: 'ningún marcador llega a la tienda');
      expect(
          sent.last,
          endsWith(
              '/edits/edit-9:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW'));
      expect(deleted, isEmpty);
      expect(releaseDraftAfterApply(_draft(), r), isNull,
          reason: 'todo aplicado: no queda borrador');
    });

    test('si la pista cambió, Google no envía nada y borra la edición',
        () async {
      trackChanged = true;
      final r = await apply(_planNew());
      final google = r.perStep.where((s) => s.step.store == Store.google);
      expect(google.map((s) => s.outcome), [
        ReleaseStepOutcome.skipped,
        ReleaseStepOutcome.conflict,
        ReleaseStepOutcome.skipped,
      ]);
      expect(sent.where((s) => s.startsWith('PUT')), isEmpty);
      expect(sent.where((s) => s.contains(':commit')), isEmpty);
      expect(deleted, ['edit-9']);
      final left = releaseDraftAfterApply(_draft(), r)!;
      expect(left.google, isTrue, reason: 'lo de Google sigue en el borrador');
      expect(left.apple, isFalse);
    });

    test('si crear la versión falla, sus pasos se omiten y Google sigue',
        () async {
      createFails = true;
      final r = await apply(_planNew());
      final apple = r.perStep.where((s) => s.step.store == Store.apple);
      expect(apple.map((s) => s.reason), everyElement('createVersionFailed'));
      expect(sent.where((s) => s.contains('{')), isEmpty);
      expect(r.perStep.last.outcome, ReleaseStepOutcome.ok);
      final left = releaseDraftAfterApply(_draft(), r)!;
      expect(left.apple, isTrue);
      expect(left.appleBuildId, 'build-77');
      expect(left.google, isFalse);
    });

    test('un commit sin respuesta clara no borra la edición', () async {
      commitStatus = 503;
      final r = await apply(_planNew());
      expect(r.perStep.last.reason, 'commitOutcomeUnknown');
      expect(deleted, isEmpty);
    });

    test('un commit rechazado (4xx) borra la edición', () async {
      commitStatus = 400;
      final r = await apply(_planNew());
      expect(r.perStep.last.outcome, ReleaseStepOutcome.failed);
      expect(deleted, ['edit-9']);
    });

    test('.aab: sube, pone el borrador en el carril y confirma', () async {
      final progress = <WriteProgress>[];
      final r = await applyRelease(
        requests: kReleaseRequests,
        _planNew(draft: _bundleDraft()),
        appleSend: (w) async => w.url.endsWith('/v1/appStoreVersions')
            ? {
                'data': {'id': 'ver-230'}
              }
            : {},
        appleListingReread: () async => _listing(
            editable: const AppleVersionRef(
                id: 'ver-230',
                platform: 'IOS',
                versionString: '2.3.0',
                state: 'PREPARE_FOR_SUBMISSION'),
            locId: 'vl-es-230'),
        appleVersions: () async =>
            [_v('ver-230', '2.3.0', 'PREPARE_FOR_SUBMISSION'), _live],
        googleSend: (w) async {
          sent.add('${w.method} ${w.url}');
          return w.url.endsWith('/edits') ? {'id': 'edit-9'} : {};
        },
        googleUpload: (id, file, {onBytes}) async {
          sent.add('UPLOAD ${file.path}');
          onBytes?.call(file.size ~/ 2, file.size);
          return file.versionCode;
        },
        googleTrack: (id, track) async {
          expect(track, 'beta');
          return [];
        },
        googleDeleteEdit: (id) async => deleted.add(id),
        onProgress: progress.add,
      );
      final google = r.perStep.where((s) => s.step.store == Store.google);
      expect(google.map((s) => s.outcome), everyElement(ReleaseStepOutcome.ok));
      expect(sent.where((s) => !s.contains('appstoreconnect')).toList(), [
        'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.x/edits',
        'UPLOAD /tmp/app.aab',
        'PUT https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.x/edits/edit-9/tracks/beta',
        'POST https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.x/edits/edit-9:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW',
      ]);
      expect(progress.map((p) => p.target), contains('.aab 50 %'));
      expect(deleted, isEmpty);
      final left = releaseDraftAfterApply(_bundleDraft(), r);
      expect(left?.googleBundle, isNull);
      expect(left?.googleTrack ?? 'production', 'production');
    });

    test('si Google lee otro versionCode en el .aab, no se cambia nada',
        () async {
      uploadedCode = '45';
      final r = await apply(_planNew(draft: _bundleDraft()));
      final google =
          r.perStep.where((s) => s.step.store == Store.google).toList();
      expect(google[1].outcome, ReleaseStepOutcome.conflict);
      expect(google[1].reason, 'bundleCodeChanged');
      expect(google.skip(2).map((s) => s.reason),
          everyElement('bundleCodeChanged'));
      expect(sent.where((s) => s.contains('/tracks/') || s.contains(':commit')),
          isEmpty);
      expect(deleted, ['edit-9']);
    });

    test('un plan con bloqueos no se aplica', () async {
      await expectLater(
          apply(planRelease(requests: kReleaseRequests, _app, draft: _draft())),
          throwsStateError);
      expect(sent, isEmpty);
    });
  });
}
