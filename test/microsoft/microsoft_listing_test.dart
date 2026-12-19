import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_desk_core/store_desk_core.dart';

// Ficha de Microsoft Store: lectura del envío, validación de las listas,
// plan sobre un envío (nuevo o pendiente) y envío con GET + PUT, sin
// confirmar nunca el envío.

const _app = LinkedApp(id: 'a1', name: 'Uno', microsoftStoreId: '9NBLGGH4R315');
const _base = 'https://manage.devcenter.microsoft.com/v1.0/my/applications/'
    '9NBLGGH4R315/submissions';

MicrosoftListingSnapshot _snap({
  String? pending,
  String? status,
  Map<String, Map<ListingField, String>>? locales,
}) =>
    MicrosoftListingSnapshot(
      storeId: '9NBLGGH4R315',
      submissionId: pending ?? '100',
      pendingSubmissionId: pending,
      pendingStatus: status,
      locales: locales ??
          {
            'en-us': {
              ListingField.microsoftDescription: 'Old',
              ListingField.microsoftFeatures: 'One\nTwo',
            },
          },
    );

DraftKey _k(String locale, ListingField f) =>
    DraftKey(store: Store.microsoft, locale: locale, field: f);

ListingDraft _edit(String locale, ListingField f, String base, String v) =>
    ListingDraft().withEdit(_k(locale, f), base, v);

Map<String, dynamic> _submission(String id,
        {String status = 'PendingCommit'}) =>
    {
      'id': id,
      'status': status,
      'applicationCategory': 'Productivity',
      'listings': {
        'en-us': {
          'baseListing': {
            'description': 'Old',
            'features': ['One', 'Two'],
            'images': [
              {'fileName': 'a.png', 'imageType': 'Screenshot'}
            ],
          },
          'platformOverrides': {},
        },
      },
    };

void main() {
  group('lectura', () {
    test('las listas de la API quedan una por línea', () {
      final t = microsoftListingTexts({
        'baseListing': {
          'description': 'Hola',
          'features': ['A', 'B'],
          'keywords': ['prices', 'stores'],
          'releaseNotes': 'Nuevo',
        }
      });
      expect(t[ListingField.microsoftDescription], 'Hola');
      expect(t[ListingField.microsoftFeatures], 'A\nB');
      expect(t[ListingField.microsoftKeywords], 'prices\nstores');
      expect(t[ListingField.microsoftReleaseNotes], 'Nuevo');
      expect(microsoftApiValue(ListingField.microsoftFeatures, ' A \n\nB'),
          ['A', 'B']);
    });

    test('MsClient lee el envío pendiente si lo hay', () async {
      final seen = <String>[];
      final ms = MsClient(const MicrosoftCredentials('t', 'c', 's'),
          httpClient: MockClient((r) async {
        seen.add('${r.method} ${r.url.path}');
        if (r.url.host == 'login.microsoftonline.com') {
          return http.Response(
              jsonEncode({'access_token': 'x', 'expires_in': '3600'}), 200);
        }
        if (r.url.path.endsWith('/applications/9NBLGGH4R315')) {
          return http.Response(
              jsonEncode({
                'id': '9NBLGGH4R315',
                'lastPublishedApplicationSubmission': {'id': '100'},
                'pendingApplicationSubmission': {'id': '200'},
              }),
              200);
        }
        return http.Response(jsonEncode(_submission('200')), 200);
      }));
      final s = await ms.listing('9NBLGGH4R315');
      expect(
          seen.last, 'GET /v1.0/my/applications/9NBLGGH4R315/submissions/200');
      expect(s.submissionId, '200');
      expect(s.pendingStatus, 'PendingCommit');
      expect(s.editable, isTrue);
      expect(s.locales['en-us']![ListingField.microsoftFeatures], 'One\nTwo');
    });
  });

  group('validación', () {
    test('características: 20 como mucho, de 200 caracteres', () {
      final many = List.generate(21, (i) => 'f$i').join('\n');
      final long = 'x' * 201;
      final issues = validateListing(
          microsoft: _snap(),
          draft: _edit(
              'en-us', ListingField.microsoftFeatures, '', '$many\n$long'));
      final kinds = issues[_k('en-us', ListingField.microsoftFeatures)]!
          .map((i) => i.kind);
      expect(kinds, contains(ListingIssueKind.tooManyLines));
      expect(kinds, contains(ListingIssueKind.lineTooLong));
    });

    test('palabras clave: 7 de 40 y 21 palabras en total', () {
      final words = List.generate(7, (i) => 'a b c$i d').join('\n');
      final issues = validateListing(
          microsoft: _snap(),
          draft: _edit('en-us', ListingField.microsoftKeywords, '', words));
      expect(
          issues[_k('en-us', ListingField.microsoftKeywords)]!
              .map((i) => i.kind),
          [ListingIssueKind.tooManyWords]);
      final ok = validateListing(
          microsoft: _snap(),
          draft: _edit('en-us', ListingField.microsoftKeywords, '',
              'store prices\nregional pricing'));
      expect(ok[_k('en-us', ListingField.microsoftKeywords)], isNull);
    });
  });

  group('plan', () {
    test('sin envío en curso: crea uno y cambia el idioma sobre él', () {
      final plan = previewListingPlan(_app,
              microsoft: _snap(),
              draft: _edit(
                  'en-us', ListingField.microsoftDescription, 'Old', 'New'),
              requests: kListingRequests)
          .plan;
      expect(plan.steps.map((s) => s.kind), [
        ListingStepKind.createSubmission,
        ListingStepKind.updateSubmissionListing,
      ]);
      expect(plan.steps.first.request.method, 'POST');
      expect(plan.steps.first.request.url, _base);
      final put = plan.steps.last.request;
      expect(put.method, 'PUT');
      expect(put.url, '$_base/{envío}');
      expect(put.body, {
        'targetPublishMode': 'Manual',
        'listings': {
          'en-us': {
            'baseListing': {'description': 'New'}
          }
        }
      });
      expect(plan.steps.any((s) => s.request.url.endsWith('/commit')), isFalse);
    });

    test('con un envío pendiente sin confirmar: lo reutiliza', () {
      final plan = previewListingPlan(_app,
              microsoft: _snap(pending: '200', status: 'PendingCommit'),
              draft: _edit('en-us', ListingField.microsoftFeatures, 'One\nTwo',
                  'One\nTwo\nThree'),
              requests: kListingRequests)
          .plan;
      expect(plan.steps, hasLength(1));
      expect(plan.steps.single.request.url, '$_base/200');
      expect((plan.steps.single.request.body['listings'] as Map)['en-us'], {
        'baseListing': {
          'features': ['One', 'Two', 'Three']
        }
      });
    });

    test('con un envío en certificación no se envía nada', () {
      final p = previewListingPlan(_app,
          microsoft: _snap(pending: '200', status: 'Certification'),
          draft:
              _edit('en-us', ListingField.microsoftDescription, 'Old', 'New'),
          requests: kListingRequests);
      expect(p.plan.steps, isEmpty);
      expect(p.skipped.single.reason, 'microsoftSubmissionBusy: Certification');
    });

    test('sin app de Microsoft vinculada no se envía nada', () {
      final p = previewListingPlan(const LinkedApp(id: 'a1', name: 'Uno'),
          microsoft: _snap(),
          draft:
              _edit('en-us', ListingField.microsoftDescription, 'Old', 'New'),
          requests: kListingRequests);
      expect(p.plan.steps, isEmpty);
      expect(p.skipped.single.reason, 'noMicrosoftApp');
    });

    test('lo que cambió en la tienda desde que se leyó es conflicto', () {
      final plan = planListingChanges(_app,
          microsoft: _snap(),
          draft:
              _edit('en-us', ListingField.microsoftDescription, 'Old', 'New'),
          requests: kListingRequests);
      final fresh = reconcile(plan,
          microsoft: _snap(locales: {
            'en-us': {ListingField.microsoftDescription: 'Otro'}
          }));
      expect(fresh.steps, isEmpty);
      expect(fresh.conflicts.single.current, 'Otro');
    });

    test('un idioma nuevo necesita la descripción', () {
      final draft = ListingDraft()
          .withNewLocale(Store.microsoft, 'es-es', null)
          .withEdit(
              _k('es-es', ListingField.microsoftShortDescription), '', 'Corta');
      final p = previewListingPlan(_app,
          microsoft: _snap(), draft: draft, requests: kListingRequests);
      expect(p.plan.steps, isEmpty);
      expect(p.plan.skipped.single.reason,
          startsWith('newLocaleIncomplete: microsoftDescription'));
      expect(p.missing.single.reason, 'missingRequired: microsoftDescription');
    });
  });

  group('envío', () {
    test('crea el envío, pone los textos y lo sustituye entero con PUT',
        () async {
      final plan = previewListingPlan(_app,
              microsoft: _snap(),
              draft: _edit(
                      'en-us', ListingField.microsoftDescription, 'Old', 'New')
                  .withNewLocale(Store.microsoft, 'es-es', null)
                  .withEdit(_k('es-es', ListingField.microsoftDescription), '',
                      'Nueva'),
              requests: kListingRequests)
          .plan;
      final sent = <WriteRequest>[];
      final r = await applyListingChanges(plan,
          appleSend: (_) async => throw StateError('no'),
          googleSend: (_) async => throw StateError('no'),
          microsoftSend: (w) async {
            sent.add(w);
            return w.method == 'POST' ? _submission('300') : {};
          },
          appleReread: () async => throw StateError('no'),
          requests: kListingRequests);
      expect(sent.map((w) => '${w.method} ${w.url}'),
          ['POST $_base', 'PUT $_base/300']);
      final body = sent.last.body;
      expect(body['applicationCategory'], 'Productivity');
      expect(body['targetPublishMode'], 'Manual');
      final listings = body['listings'] as Map;
      expect(listings['en-us']['baseListing']['description'], 'New');
      expect(listings['en-us']['baseListing']['images'], hasLength(1));
      expect(listings['es-es']['baseListing'],
          {'description': 'Nueva', 'images': []});
      expect(
          r.perStep.map((s) => s.outcome), everyElement(ListingStepOutcome.ok));
      final after = draftAfterApply(
          ListingDraft().withNewLocale(Store.microsoft, 'es-es', null), r);
      expect(after.newLocales, isEmpty);
    });

    test('un envío pendiente se relee y, si ya no se puede cambiar, se omite',
        () async {
      final plan = previewListingPlan(_app,
              microsoft: _snap(pending: '200', status: 'PendingCommit'),
              draft: _edit(
                  'en-us', ListingField.microsoftDescription, 'Old', 'New'),
              requests: kListingRequests)
          .plan;
      final sent = <String>[];
      final r = await applyListingChanges(plan,
          appleSend: (_) async => {},
          googleSend: (_) async => {},
          microsoftSend: (w) async {
            sent.add('${w.method} ${w.url}');
            return _submission('200', status: 'Certification');
          },
          appleReread: () async => throw StateError('no'),
          requests: kListingRequests);
      expect(sent, ['GET $_base/200']);
      expect(r.perStep.single.outcome, ListingStepOutcome.skipped);
      expect(r.perStep.single.reason, 'microsoftSubmissionBusy: Certification');
    });

    test('un PUT rechazado deja los cambios como fallidos', () async {
      final plan = previewListingPlan(_app,
              microsoft: _snap(pending: '200', status: 'PendingCommit'),
              draft: _edit(
                  'en-us', ListingField.microsoftDescription, 'Old', 'New'),
              requests: kListingRequests)
          .plan;
      final r = await applyListingChanges(plan,
          appleSend: (_) async => {},
          googleSend: (_) async => {},
          microsoftSend: (w) async => w.method == 'GET'
              ? _submission('200')
              : throw ApiException(400, 'Invalid listing'),
          appleReread: () async => throw StateError('no'),
          requests: kListingRequests);
      expect(r.perStep.single.outcome, ListingStepOutcome.failed);
      expect('${r.perStep.single.error}', contains('Invalid listing'));
    });
  });
}
