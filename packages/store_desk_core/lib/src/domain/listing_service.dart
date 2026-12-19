import '../core/listing_text.dart';
import '../core/write_progress.dart';
import '../core/models.dart';
import '../core/api_exception.dart';
import '../ports/listing_writing.dart';

enum ListingStepKind {
  createVersion,
  createInfoLoc,
  createVersionLoc,
  patchInfoLoc,
  patchVersionLoc,
  insertEdit,
  putListing,
  patchListing,
  validate,
  commit,

  /// Microsoft: crea el envío (copia del último publicado).
  createSubmission,

  /// Microsoft: cambia los textos de un idioma del envío.
  updateSubmissionListing,
}

/// Un cambio de una celda dentro de un paso. [before] es la base del
/// borrador (null al crear un idioma); [after] es el texto nuevo.
class ListingChange {
  const ListingChange({required this.key, this.before, required this.after});
  final DraftKey key;
  final String? before;
  final String after;

  String toText() => '${key.toKeyString()}: ${before ?? '∅'} -> $after';

  @override
  bool operator ==(Object other) =>
      other is ListingChange &&
      other.key == key &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(key, before, after);
}

class ListingStep {
  ListingStep({
    required this.store,
    required this.kind,
    required this.request,
    List<ListingChange> changes = const [],
  }) : changes = List.unmodifiable(changes);
  final Store store;
  final ListingStepKind kind;
  final WriteRequest request;
  final List<ListingChange> changes;

  String toText() => '${store.name} ${kind.name}\n${request.toText()}\n'
      '${changes.map((c) => c.toText()).join('\n')}';

  @override
  bool operator ==(Object other) =>
      other is ListingStep && other.toText() == toText();

  @override
  int get hashCode => toText().hashCode;
}

/// Celda que no entra en el plan, con el motivo.
class ListingSkip {
  const ListingSkip({required this.key, required this.reason});
  final DraftKey key;
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is ListingSkip && other.key == key && other.reason == reason;

  @override
  int get hashCode => Object.hash(key, reason);

  @override
  String toString() => 'ListingSkip($key, $reason)';
}

/// Celda cuyo valor en la tienda ya no es la base del borrador.
class ListingConflict {
  const ListingConflict({
    required this.key,
    this.base,
    this.current,
    required this.mine,
  });
  final DraftKey key;
  final String? base;
  final String? current;
  final String mine;

  @override
  bool operator ==(Object other) =>
      other is ListingConflict &&
      other.key == key &&
      other.base == base &&
      other.current == current &&
      other.mine == mine;

  @override
  int get hashCode => Object.hash(key, base, current, mine);

  @override
  String toString() => 'ListingConflict($key, $base, $current, $mine)';
}

class ListingPlan {
  ListingPlan({
    List<ListingStep> steps = const [],
    List<ListingSkip> skipped = const [],
    List<ListingConflict> conflicts = const [],
  })  : steps = List.unmodifiable(steps),
        skipped = List.unmodifiable(skipped),
        conflicts = List.unmodifiable(conflicts);
  final List<ListingStep> steps;
  final List<ListingSkip> skipped;
  final List<ListingConflict> conflicts;

  String toText() => [
        for (final s in steps) s.toText(),
        for (final s in skipped) 'skip $s',
        for (final c in conflicts) 'conflict $c',
      ].join('\n--\n');

  @override
  bool operator ==(Object other) =>
      other is ListingPlan && other.toText() == toText();

  @override
  int get hashCode => toText().hashCode;
}

// ---------------------------------------------------------------- Plan

const _appleRequired = [ListingField.appleName, ListingField.appleDescription];
const _googleRequired = [
  ListingField.googleTitle,
  ListingField.googleShortDescription,
  ListingField.googleFullDescription,
];
const _microsoftRequired = [ListingField.microsoftDescription];

int _cmpKey(DraftKey a, DraftKey b) {
  final c = a.locale.compareTo(b.locale);
  return c != 0 ? c : a.field.index.compareTo(b.field.index);
}

String _issueReason(ListingIssue i) =>
    i.detail == null ? i.kind.name : '${i.kind.name}: ${i.detail}';

/// Convierte el borrador en un plan ordenado. Solo construye peticiones.
/// Las celdas con un error de validación, bloqueadas o de un idioma nuevo
/// incompleto van a `skipped` con su motivo.
ListingPlan planListingChanges(
  LinkedApp app, {
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
  required ListingDraft draft,
  required ListingRequests requests,
}) {
  final issues = validateListing(
      apple: apple, google: google, microsoft: microsoft, draft: draft);
  final skipped = <ListingSkip>[];
  final steps = <ListingStep>[
    ..._planApple(app, apple, draft, issues, skipped, requests.apple),
    ..._planGoogle(app, google, draft, issues, skipped, requests.google),
    ..._planMicrosoft(
        app, microsoft, draft, issues, skipped, requests.microsoft),
  ];
  skipped.sort((a, b) => a.key.toKeyString().compareTo(b.key.toKeyString()));
  return ListingPlan(steps: steps, skipped: skipped);
}

String? _blocking(Map<DraftKey, List<ListingIssue>> issues, DraftKey k) {
  for (final i in issues[k] ?? const <ListingIssue>[]) {
    if (i.kind.blocking) return _issueReason(i);
  }
  return null;
}

/// Edits de una tienda y los idiomas que tocan, en orden estable.
List<MapEntry<DraftKey, DraftValue>> _editsOf(Store s, ListingDraft d) =>
    d.edits.entries.where((e) => e.key.store == s).toList()
      ..sort((a, b) => _cmpKey(a.key, b.key));

List<ListingStep> _planApple(
  LinkedApp app,
  AppleListingSnapshot? snap,
  ListingDraft draft,
  Map<DraftKey, List<ListingIssue>> issues,
  List<ListingSkip> skipped,
  AppleListingRequests requests,
) {
  final edits = _editsOf(Store.apple, draft);
  final appId = app.appleAppId;
  if (appId == null || snap == null) {
    final why = appId == null ? 'noAppleApp' : 'noAppleReading';
    for (final e in edits) {
      skipped.add(ListingSkip(key: e.key, reason: why));
    }
    return const [];
  }
  final pending = draft.pendingVersion;
  final platform = pending?.platform ?? snap.platform;
  final steps = <ListingStep>[];
  if (pending != null) {
    steps.add(ListingStep(
      store: Store.apple,
      kind: ListingStepKind.createVersion,
      request: requests.createVersion(appId, platform!, pending.versionString),
    ));
  }

  // Celdas que pasan validación, plataforma y bloqueo, por idioma.
  final byLocale = <String, List<MapEntry<DraftKey, DraftValue>>>{};
  final localesInOrder = <String>{for (final e in edits) e.key.locale}.toList()
    ..sort();
  for (final e in edits) {
    final k = e.key;
    final why = _blocking(issues, k) ??
        (k.platform != null && platform != null && k.platform != platform
            ? 'platformMismatch: ${k.platform}'
            : null) ??
        (fieldEditable(k.field, snap, draft)
            ? null
            : 'locked: ${k.field.scope.name}');
    if (why != null) {
      skipped.add(ListingSkip(key: k, reason: why));
    } else {
      (byLocale[k.locale] ??= []).add(e);
    }
  }

  ListingChange change(MapEntry<DraftKey, DraftValue> e,
          {bool create = false}) =>
      ListingChange(
          key: e.key,
          before: create ? null : e.value.base,
          after: e.value.value);
  Map<String, String> attrs(Iterable<MapEntry<DraftKey, DraftValue>> es) =>
      {for (final e in es) e.key.field.apiKey: e.value.value};

  // Con versión pendiente y sin info editable, Apple crea una info nueva con
  // la versión: sus ids solo se conocen tras createVersion. Nunca la en vivo.
  // Se mira si es editable, no solo si existe: nunca se escribe en una info
  // o versión que la tienda no deja editar.
  final newInfoPending = pending != null && !snap.infoEditable;
  final String? newInfoId = newInfoPending
      ? kNewInfoId
      : (snap.infoEditable ? snap.editableInfo?.id : null);
  final newVersionId = pending != null
      ? kNewVersionId
      : (snap.versionEditable ? snap.editableVersion?.id : null);

  final creates = <ListingStep>[];
  final patches = <ListingStep>[];
  for (final locale in localesInOrder) {
    final cells = byLocale[locale] ?? const [];
    final isNew = draft.newLocales.containsKey((Store.apple, locale)) &&
        !snap.locales.containsKey(locale);
    final info = [
      for (final e in cells)
        if (e.key.field.scope == ListingScope.appInfo) e
    ];
    final version = [
      for (final e in cells)
        if (e.key.field.scope != ListingScope.appInfo) e
    ];
    if (isNew) {
      // Alta incompleta: falta un obligatorio (también los que no se
      // escribieron): no se crea nada y todo el idioma queda omitido.
      final infoId = newInfoId;
      final versionId =
          pending != null ? kNewVersionId : snap.editableVersion?.id;
      final have = {for (final e in cells) e.key.field};
      final missing = [
        for (final f in _appleRequired)
          if (!have.contains(f)) f
      ];
      final String? why = missing.isNotEmpty
          ? 'newLocaleIncomplete: ${missing.map((f) => f.name).join(', ')}'
          : (infoId == null || versionId == null)
              ? 'newLocaleNoTarget'
              : null;
      if (why != null) {
        final reported = {for (final s in skipped) s.key};
        for (final e in cells) {
          skipped.add(ListingSkip(key: e.key, reason: why));
        }
        // Los obligatorios que faltan en el borrador, con el aviso de la validación.
        for (final k in issues.keys) {
          if (k.store == Store.apple &&
              k.locale == locale &&
              !reported.contains(k) &&
              !cells.any((e) => e.key == k)) {
            skipped
                .add(ListingSkip(key: k, reason: _blocking(issues, k) ?? why));
          }
        }
        continue;
      }
      creates.add(ListingStep(
        store: Store.apple,
        kind: ListingStepKind.createInfoLoc,
        request: requests.createInfoLoc(infoId!, locale, attrs(info)),
        changes: [for (final e in info) change(e, create: true)],
      ));
      creates.add(ListingStep(
        store: Store.apple,
        kind: ListingStepKind.createVersionLoc,
        request: requests.createVersionLoc(versionId!, locale, attrs(version)),
        changes: [for (final e in version) change(e, create: true)],
      ));
      continue;
    }
    final loc = snap.locales[locale];
    if (loc == null) {
      for (final e in cells) {
        skipped.add(ListingSkip(key: e.key, reason: 'unknownLocale'));
      }
      continue;
    }
    if (info.isNotEmpty) {
      final id = loc.infoLocId == null
          ? null
          : (newInfoPending ? newInfoLocId(locale) : loc.infoLocId);
      if (id != null) {
        patches.add(ListingStep(
          store: Store.apple,
          kind: ListingStepKind.patchInfoLoc,
          request: requests.patchInfoLoc(id, attrs(info)),
          changes: [for (final e in info) change(e)],
        ));
      } else if (newInfoId == null) {
        for (final e in info) {
          skipped.add(ListingSkip(key: e.key, reason: 'noLocalizationId'));
        }
      } else if (!_hasValue(info, ListingField.appleName)) {
        for (final e in info) {
          skipped.add(ListingSkip(
              key: e.key, reason: 'newLocaleIncomplete: appleName'));
        }
      } else {
        creates.add(ListingStep(
          store: Store.apple,
          kind: ListingStepKind.createInfoLoc,
          request: requests.createInfoLoc(newInfoId, locale, attrs(info)),
          changes: [for (final e in info) change(e, create: true)],
        ));
      }
    }
    if (version.isNotEmpty) {
      final id = loc.versionLocId == null
          ? null
          : (pending != null ? newVersionLocId(locale) : loc.versionLocId);
      if (id != null) {
        patches.add(ListingStep(
          store: Store.apple,
          kind: ListingStepKind.patchVersionLoc,
          request: requests.patchVersionLoc(id, attrs(version)),
          changes: [for (final e in version) change(e)],
        ));
      } else if (newVersionId == null) {
        for (final e in version) {
          skipped.add(ListingSkip(key: e.key, reason: 'noLocalizationId'));
        }
      } else if (!_hasValue(version, ListingField.appleDescription)) {
        for (final e in version) {
          skipped.add(ListingSkip(
              key: e.key, reason: 'newLocaleIncomplete: appleDescription'));
        }
      } else {
        creates.add(ListingStep(
          store: Store.apple,
          kind: ListingStepKind.createVersionLoc,
          request:
              requests.createVersionLoc(newVersionId, locale, attrs(version)),
          changes: [for (final e in version) change(e, create: true)],
        ));
      }
    }
  }
  return [...steps, ...creates, ...patches];
}

bool _hasValue(
        Iterable<MapEntry<DraftKey, DraftValue>> cells, ListingField f) =>
    cells.any((e) => e.key.field == f && e.value.value.trim().isNotEmpty);

List<ListingStep> _planGoogle(
  LinkedApp app,
  GoogleListingSnapshot? snap,
  ListingDraft draft,
  Map<DraftKey, List<ListingIssue>> issues,
  List<ListingSkip> skipped,
  GoogleListingRequests requests,
) {
  final edits = _editsOf(Store.google, draft);
  final pkg = app.googlePackage;
  if (pkg == null || snap == null) {
    final why = pkg == null ? 'noGoogleApp' : 'noGoogleReading';
    for (final e in edits) {
      skipped.add(ListingSkip(key: e.key, reason: why));
    }
    return const [];
  }
  final byLocale = <String, List<MapEntry<DraftKey, DraftValue>>>{};
  for (final e in edits) {
    final why = _blocking(issues, e.key);
    if (why != null) {
      skipped.add(ListingSkip(key: e.key, reason: why));
    } else {
      (byLocale[e.key.locale] ??= []).add(e);
    }
  }
  final puts = <ListingStep>[];
  final patches = <ListingStep>[];
  for (final locale in byLocale.keys.toList()..sort()) {
    final cells = byLocale[locale]!;
    final isNew = draft.newLocales.containsKey((Store.google, locale)) &&
        !snap.locales.containsKey(locale);
    if (isNew) {
      final have = {for (final e in cells) e.key.field};
      final missing = [
        for (final f in _googleRequired)
          if (!have.contains(f)) f
      ];
      if (missing.isNotEmpty) {
        for (final e in cells) {
          skipped.add(ListingSkip(
              key: e.key,
              reason:
                  'newLocaleIncomplete: ${missing.map((f) => f.name).join(', ')}'));
        }
        continue;
      }
      puts.add(ListingStep(
        store: Store.google,
        kind: ListingStepKind.putListing,
        request: requests.putListing(pkg, kGoogleEditId, locale,
            {for (final e in cells) e.key.field.apiKey: e.value.value}),
        changes: [
          for (final e in cells) ListingChange(key: e.key, after: e.value.value)
        ],
      ));
    } else if (!snap.locales.containsKey(locale)) {
      for (final e in cells) {
        skipped.add(ListingSkip(key: e.key, reason: 'unknownLocale'));
      }
    } else {
      patches.add(ListingStep(
        store: Store.google,
        kind: ListingStepKind.patchListing,
        request: requests.patchListing(pkg, kGoogleEditId, locale,
            {for (final e in cells) e.key.field.apiKey: e.value.value}),
        changes: [
          for (final e in cells)
            ListingChange(
                key: e.key, before: e.value.base, after: e.value.value)
        ],
      ));
    }
  }
  if (puts.isEmpty && patches.isEmpty) return const [];
  return [
    ListingStep(
        store: Store.google,
        kind: ListingStepKind.insertEdit,
        request: requests.insertEdit(pkg)),
    ...puts,
    ...patches,
    ListingStep(
        store: Store.google,
        kind: ListingStepKind.validate,
        request: requests.validate(pkg, kGoogleEditId)),
    ListingStep(
        store: Store.google,
        kind: ListingStepKind.commit,
        request: requests.commit(pkg, kGoogleEditId)),
  ];
}

/// Microsoft: un paso por idioma sobre un envío. Si no hay envío en curso,
/// el primero lo crea; si hay uno ya confirmado (en certificación o
/// publicándose), no se puede cambiar nada hasta que acabe.
List<ListingStep> _planMicrosoft(
  LinkedApp app,
  MicrosoftListingSnapshot? snap,
  ListingDraft draft,
  Map<DraftKey, List<ListingIssue>> issues,
  List<ListingSkip> skipped,
  MicrosoftListingRequests requests,
) {
  final edits = _editsOf(Store.microsoft, draft);
  final storeId = app.microsoftStoreId;
  final why = storeId == null || storeId.isEmpty
      ? 'noMicrosoftApp'
      : snap == null
          ? 'noMicrosoftReading'
          : snap.submissionId == null
              ? 'microsoftNotPublished'
              : !snap.editable
                  ? 'microsoftSubmissionBusy: ${snap.pendingStatus}'
                  : null;
  if (why != null) {
    for (final e in edits) {
      skipped.add(ListingSkip(key: e.key, reason: why));
    }
    return const [];
  }
  final id = storeId!;
  final byLocale = <String, List<MapEntry<DraftKey, DraftValue>>>{};
  for (final e in edits) {
    final blocked = _blocking(issues, e.key);
    if (blocked != null) {
      skipped.add(ListingSkip(key: e.key, reason: blocked));
    } else {
      (byLocale[e.key.locale] ??= []).add(e);
    }
  }
  final steps = <ListingStep>[];
  for (final locale in byLocale.keys.toList()..sort()) {
    final cells = byLocale[locale]!;
    final isNew = !snap!.locales.containsKey(locale);
    if (isNew && !draft.newLocales.containsKey((Store.microsoft, locale))) {
      for (final e in cells) {
        skipped.add(ListingSkip(key: e.key, reason: 'unknownLocale'));
      }
      continue;
    }
    if (isNew) {
      final have = {
        for (final e in cells)
          if (e.value.value.trim().isNotEmpty) e.key.field
      };
      final missing = [
        for (final f in _microsoftRequired)
          if (!have.contains(f)) f
      ];
      if (missing.isNotEmpty) {
        for (final e in cells) {
          skipped.add(ListingSkip(
              key: e.key,
              reason:
                  'newLocaleIncomplete: ${missing.map((f) => f.name).join(', ')}'));
        }
        continue;
      }
    }
    steps.add(ListingStep(
      store: Store.microsoft,
      kind: ListingStepKind.updateSubmissionListing,
      request: requests.updateSubmission(
          id, snap.pendingSubmissionId ?? kMicrosoftSubmissionId, {
        // Store Desk no publica: tras certificarse, sale cuando Manel diga.
        'targetPublishMode': kMicrosoftManualPublish,
        'listings': {
          locale: {
            'baseListing': {
              for (final e in cells)
                e.key.field.apiKey:
                    microsoftApiValue(e.key.field, e.value.value),
            },
          },
        },
      }),
      changes: [
        for (final e in cells)
          ListingChange(
              key: e.key,
              before: isNew ? null : e.value.base,
              after: e.value.value)
      ],
    ));
  }
  if (steps.isEmpty) return const [];
  return [
    if (snap!.pendingSubmissionId == null)
      ListingStep(
          store: Store.microsoft,
          kind: ListingStepKind.createSubmission,
          request: requests.createSubmission(id)),
    ...steps,
  ];
}

// ------------------------------------------------------------ Reconcile

const _createKinds = {
  ListingStepKind.createInfoLoc,
  ListingStepKind.createVersionLoc,
  ListingStepKind.putListing,
};

/// Valor actual de la celda en la lectura fresca; [exists] dice si la
/// localización de ese paso existe: en un alta es conflicto que exista, en un
/// cambio es conflicto que ya no exista.
({bool exists, String? value}) _fresh(
  ListingStepKind kind,
  DraftKey k,
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
) {
  if (k.store == Store.microsoft) {
    final l = microsoft!.locales[k.locale];
    return (exists: l != null, value: l?[k.field]);
  }
  if (k.store == Store.google) {
    final l = google!.locales[k.locale];
    return (exists: l != null, value: l?[k.field]);
  }
  final l = apple!.locales[k.locale];
  final exists = switch (kind) {
    ListingStepKind.createInfoLoc ||
    ListingStepKind.patchInfoLoc =>
      l?.infoLocId != null,
    ListingStepKind.createVersionLoc ||
    ListingStepKind.patchVersionLoc =>
      l?.versionLocId != null,
    _ => l != null,
  };
  return (exists: exists, value: l?.values[k.field]);
}

WriteRequest _withoutFields(ListingStep step, Set<String> gone) {
  final r = step.request;
  Map<String, dynamic> copy(Map<String, dynamic> m) =>
      {for (final e in m.entries) e.key: e.value};
  if (step.kind == ListingStepKind.updateSubmissionListing) {
    final listings = (r.body['listings'] as Map).cast<String, dynamic>();
    return WriteRequest(r.method, r.url, {
      ...r.body,
      'listings': {
        for (final e in listings.entries)
          e.key: {
            ...(e.value as Map).cast<String, dynamic>(),
            'baseListing': copy(((e.value as Map)['baseListing'] as Map)
                .cast<String, dynamic>())
              ..removeWhere((k, _) => gone.contains(k)),
          },
      },
    });
  }
  if (step.kind == ListingStepKind.patchListing) {
    return WriteRequest(r.method, r.url,
        {...copy(r.body)}..removeWhere((k, _) => gone.contains(k)));
  }
  final data = copy((r.body['data'] as Map).cast<String, dynamic>());
  data['attributes'] = copy((data['attributes'] as Map).cast<String, dynamic>())
    ..removeWhere((k, _) => gone.contains(k));
  return WriteRequest(r.method, r.url, {...r.body, 'data': data});
}

/// Saca a `conflicts` lo que cambió en la tienda desde que se leyó y quita
/// los pasos que se quedan sin cambios. Lo que sigue en el plan es lo único
/// que se puede enviar.
ListingPlan reconcile(
  ListingPlan plan, {
  AppleListingSnapshot? apple,
  GoogleListingSnapshot? google,
  MicrosoftListingSnapshot? microsoft,
}) {
  final conflicts = [...plan.conflicts];
  final steps = <ListingStep>[];
  // Sin lectura fresca no se puede comprobar nada: lo que una tienda
  // quería cambiar pasa a conflictos y sus pasos se caen.
  final unchecked = <Store>{
    for (final st in Store.values)
      if (switch (st) {
            Store.apple => apple == null,
            Store.google => google == null,
            Store.microsoft => microsoft == null,
          } &&
          plan.steps.any((s) => s.store == st))
        st
  };
  for (final s in plan.steps) {
    if (unchecked.contains(s.store)) {
      for (final c in s.changes) {
        conflicts.add(ListingConflict(
            key: c.key, base: c.before, current: null, mine: c.after));
      }
      continue;
    }
    if (s.changes.isEmpty) {
      steps.add(s);
      continue;
    }
    final kept = <ListingChange>[];
    for (final c in s.changes) {
      final f = _fresh(s.kind, c.key, apple, google, microsoft);
      final creates = _createKinds.contains(s.kind) ||
          (s.kind == ListingStepKind.updateSubmissionListing &&
              c.before == null);
      final conflict =
          creates ? f.exists : !f.exists || (c.before ?? '') != (f.value ?? '');
      if (conflict) {
        conflicts.add(ListingConflict(
            key: c.key, base: c.before, current: f.value, mine: c.after));
      } else {
        kept.add(c);
      }
    }
    if (kept.isEmpty) continue;
    if (kept.length == s.changes.length) {
      steps.add(s);
      continue;
    }
    final gone = {
      for (final c in s.changes)
        if (!kept.contains(c)) c.key.field.apiKey
    };
    steps.add(ListingStep(
      store: s.store,
      kind: s.kind,
      request: _withoutFields(s, gone),
      changes: kept,
    ));
  }
  final googleContent = steps.any((s) =>
      s.kind == ListingStepKind.putListing ||
      s.kind == ListingStepKind.patchListing);
  if (!googleContent) {
    steps.removeWhere((s) =>
        s.kind == ListingStepKind.insertEdit ||
        s.kind == ListingStepKind.validate ||
        s.kind == ListingStepKind.commit);
  }
  if (!steps.any((s) => s.kind == ListingStepKind.updateSubmissionListing)) {
    steps.removeWhere((s) => s.kind == ListingStepKind.createSubmission);
  }
  return ListingPlan(steps: steps, skipped: plan.skipped, conflicts: conflicts);
}

// ---------------------------------------------------------------- Apply

enum ListingStepOutcome { ok, failed, conflict, skipped }

typedef ListingSender = Future<Map<String, dynamic>> Function(WriteRequest);
typedef ListingReread = Future<AppleListingSnapshot> Function();

class ListingStepResult {
  const ListingStepResult({
    required this.step,
    required this.outcome,
    this.error,
    this.reason,
    this.conflicts = const [],
  });
  final ListingStep step;
  final ListingStepOutcome outcome;
  final ApiException? error;
  final String? reason;
  final List<ListingConflict> conflicts;
}

class ListingApplyResult {
  const ListingApplyResult({
    this.perStep = const [],
    this.rereadError,
    this.googleCleanupError,
  });
  final List<ListingStepResult> perStep;
  final ApiException? rereadError;
  final ApiException? googleCleanupError;
  bool get rereadFailed => rereadError != null;
}

/// Ejecuta, en orden, los pasos de [plan] (y nada más: solo la limpieza de
/// una edición de Google que falla construye otra petición). Sustituye los
/// marcadores con lo que devuelven los pasos anteriores y no envía nunca una
/// petición que aún lleve uno. Devuelve un resultado por cada paso del plan.
///
/// Apple: tras crear la versión se relee ([appleReread]); lo que ya no
/// coincide con la tienda no se envía (conflicto) y un fallo no detiene los
/// pasos independientes. Google: un fallo antes del commit, o en él, borra la
/// edición y no deja ningún cambio aplicado.
Future<ListingApplyResult> applyListingChanges(
  ListingPlan plan, {
  required ListingSender appleSend,
  required ListingSender googleSend,
  ListingSender? microsoftSend,
  required ListingReread appleReread,
  required ListingRequests requests,
  WriteProgressFn? onProgress,
}) async {
  final results = List<ListingStepResult?>.filled(plan.steps.length, null);
  // Avance: una unidad por petición enviada; lo no enviado se cuenta al final.
  final meter = WriteProgressMeter(plan.steps.length, onProgress);
  final apple = await _applyApple(plan, results,
      countedSend(appleSend, meter, Store.apple), appleReread, requests.apple);
  final google = await _applyGoogle(
      plan, results, countedSend(googleSend, meter, Store.google));
  await _applyMicrosoft(
      plan,
      results,
      microsoftSend == null
          ? null
          : countedSend(microsoftSend, meter, Store.microsoft),
      requests.microsoft);
  meter.finish();
  return ListingApplyResult(
    perStep: [for (final r in results) r!],
    rereadError: apple,
    googleCleanupError: google,
  );
}

ApiException _asApiException(Object e) =>
    e is ApiException ? e : ApiException(0, '$e');

ListingStepResult _skip(ListingStep s, String reason) => ListingStepResult(
    step: s, outcome: ListingStepOutcome.skipped, reason: reason);

ListingStepResult _fail(ListingStep s, Object e) => ListingStepResult(
    step: s, outcome: ListingStepOutcome.failed, error: _asApiException(e));

/// Resuelve los marcadores con [values]; null si falta alguno.
WriteRequest? _resolveOrNull(WriteRequest w, Map<String, String> values) {
  try {
    final r = resolveListingPlaceholders(w, values);
    return writeRequestHasPlaceholder(r) ? null : r;
  } on StateError {
    return null;
  } on ArgumentError {
    return null;
  }
}

final _newInfoPattern = RegExp(r'\{info nueva(?:/[^{}/]+)?\}');

bool _hasNewInfoId(Object? v) => switch (v) {
      Map m => m.entries.any((e) =>
          (e.key == 'id' &&
              e.value is String &&
              _newInfoPattern.matchAsPrefix(e.value as String)?.end ==
                  (e.value as String).length) ||
          _hasNewInfoId(e.value)),
      List l => l.any(_hasNewInfoId),
      _ => false,
    };

/// True si el marcador que queda sin resolver es el de la info nueva: lo
/// dicen la URL o un campo `id`, nunca el texto de la ficha.
bool _needsNewInfo(WriteRequest r) {
  String decoded;
  try {
    decoded = Uri.decodeFull(r.url);
  } on ArgumentError {
    decoded = r.url;
  } on FormatException {
    decoded = r.url;
  }
  return _newInfoPattern.hasMatch(r.url) ||
      _newInfoPattern.hasMatch(decoded) ||
      _hasNewInfoId(r.body);
}

String? _bodyId(Map<String, dynamic> body, String relation) {
  final data = body['data'];
  if (data is! Map) return null;
  final rel = ((data['relationships'] as Map?)?[relation] as Map?)?['data'];
  final id = rel is Map ? rel['id'] : null;
  return id is String ? id : null;
}

/// True si el destino del paso (ya resuelto) sigue siendo el de la info o
/// versión editable de la lectura fresca.
bool _targetStillEditable(
    ListingStep s, WriteRequest w, AppleListingSnapshot a) {
  final locale = s.changes.isEmpty ? null : s.changes.first.key.locale;
  switch (s.kind) {
    case ListingStepKind.createInfoLoc:
      return a.infoEditable && _bodyId(w.body, 'appInfo') == a.editableInfo!.id;
    case ListingStepKind.createVersionLoc:
      return a.versionEditable &&
          _bodyId(w.body, 'appStoreVersion') == a.editableVersion!.id;
    case ListingStepKind.patchInfoLoc:
      final id = (w.body['data'] as Map?)?['id'];
      return a.infoEditable &&
          locale != null &&
          id != null &&
          id == a.locales[locale]?.infoLocId;
    case ListingStepKind.patchVersionLoc:
      final id = (w.body['data'] as Map?)?['id'];
      return a.versionEditable &&
          locale != null &&
          id != null &&
          id == a.locales[locale]?.versionLocId;
    default:
      return true;
  }
}

Future<ApiException?> _applyApple(
  ListingPlan plan,
  List<ListingStepResult?> results,
  ListingSender send,
  ListingReread reread,
  AppleListingRequests requests,
) async {
  final hasCreate =
      plan.steps.any((s) => s.kind == ListingStepKind.createVersion);
  final values = <String, String>{};
  AppleListingSnapshot? fresh;
  ApiException? rereadError;
  var createFailed = false;
  // Un idioma nuevo sin su localización de info no puede tener la de versión.
  bool infoLocNotCreated(int i, String locale) {
    for (var j = 0; j < i; j++) {
      final p = plan.steps[j];
      if (p.store == Store.apple &&
          p.kind == ListingStepKind.createInfoLoc &&
          p.changes.isNotEmpty &&
          p.changes.first.key.locale == locale &&
          results[j]?.outcome != ListingStepOutcome.ok) {
        return true;
      }
    }
    return false;
  }

  for (var i = 0; i < plan.steps.length; i++) {
    final step = plan.steps[i];
    if (step.store != Store.apple) continue;
    final stepLocale =
        step.changes.isEmpty ? null : step.changes.first.key.locale;
    if (step.kind == ListingStepKind.createVersion) {
      final req = _resolveOrNull(step.request, values);
      if (req == null) {
        results[i] = _skip(step, 'unresolvedPlaceholder');
        createFailed = true;
        continue;
      }
      try {
        final resp = await send(req);
        final id = (resp['data'] as Map?)?['id'];
        if (id is! String || id.isEmpty) {
          throw ApiException(0, 'App Store no devolvió el id de la versión.');
        }
        values[kNewVersionId] = id;
        results[i] =
            ListingStepResult(step: step, outcome: ListingStepOutcome.ok);
      } catch (e) {
        results[i] = _fail(step, e);
        createFailed = true;
        continue;
      }
      try {
        fresh = await reread();
        final v = fresh.editableVersion;
        final newId = values[kNewVersionId];
        if (v != null && v.id == newId && fresh.versionEditable) {
          for (final e in fresh.locales.entries) {
            final vl = e.value.versionLocId;
            if (vl != null) values[newVersionLocId(e.key)] = vl;
          }
        }
        // Solo la info editable: nunca la publicada.
        if (fresh.infoEditable &&
            fresh.editableInfo!.id != fresh.liveInfo?.id) {
          values[kNewInfoId] = fresh.editableInfo!.id;
          for (final e in fresh.locales.entries) {
            final il = e.value.infoLocId;
            if (il != null) values[newInfoLocId(e.key)] = il;
          }
        }
      } catch (e) {
        fresh = null;
        rereadError = _asApiException(e);
      }
      continue;
    }

    var req = step.request;
    if (writeRequestHasPlaceholder(req)) {
      if (!hasCreate) {
        results[i] = _skip(step, 'unresolvedPlaceholder');
        continue;
      }
      if (createFailed) {
        results[i] = _skip(step, 'createVersionFailed');
        continue;
      }
      if (rereadError != null) {
        results[i] = _skip(step, 'rereadFailed: ${rereadError.message}');
        continue;
      }
      final resolved = _resolveOrNull(req, values);
      if (resolved == null) {
        results[i] = _skip(step,
            _needsNewInfo(req) ? 'noEditableInfo' : 'unresolvedPlaceholder');
        continue;
      }
      req = resolved;
    }

    var toSend = ListingStep(
        store: step.store,
        kind: step.kind,
        request: req,
        changes: step.changes);
    var conflicts = const <ListingConflict>[];
    var reported = step;
    if (fresh != null) {
      if (!_targetStillEditable(step, req, fresh)) {
        results[i] = ListingStepResult(
            step: step,
            outcome: ListingStepOutcome.conflict,
            reason: 'targetChanged');
        continue;
      }
      final rec = reconcile(ListingPlan(steps: [toSend]), apple: fresh);
      conflicts = rec.conflicts;
      if (rec.steps.isEmpty) {
        results[i] = ListingStepResult(
            step: step,
            outcome: ListingStepOutcome.conflict,
            reason: 'storeChanged',
            conflicts: conflicts);
        continue;
      }
      toSend = rec.steps.single;
      // Recortado: se informa lo que de verdad sale, no el paso entero.
      if (conflicts.isNotEmpty) reported = toSend;
    }
    if (writeRequestHasPlaceholder(toSend.request)) {
      results[i] = _skip(step, 'unresolvedPlaceholder');
      continue;
    }
    // Solo si el paso se enviaría: un conflicto con la tienda se informa antes.
    if (step.kind == ListingStepKind.createVersionLoc &&
        stepLocale != null &&
        infoLocNotCreated(i, stepLocale)) {
      results[i] = _skip(step, 'localeInfoNotCreated');
      continue;
    }
    try {
      await send(toSend.request);
      results[i] = ListingStepResult(
          step: reported, outcome: ListingStepOutcome.ok, conflicts: conflicts);
    } on ApiException catch (e) {
      // App Store crea sola la localización de versión al crear la de info
      // (visto con Sudokuly, 2026-12-10): el alta da 409 «already exists».
      // Se relee y, si está vacía en lo que se cambia, se rellena con PATCH.
      final patched = step.kind == ListingStepKind.createVersionLoc &&
              e.status == 409 &&
              stepLocale != null
          ? await _patchAutoCreated(toSend, stepLocale, reread, send, requests)
          : null;
      results[i] = ListingStepResult(
          step: reported,
          outcome: patched == null ? ListingStepOutcome.failed : patched.$1,
          error: patched == null ? e : patched.$2,
          conflicts: conflicts);
    } catch (e) {
      results[i] = ListingStepResult(
          step: reported,
          outcome: ListingStepOutcome.failed,
          error: _asApiException(e),
          conflicts: conflicts);
    }
  }
  return rereadError;
}

/// Tras un 409 al crear la localización de versión de [locale]: si la
/// versión editable ya la tiene y está vacía en los campos del paso, los
/// rellena con PATCH. Null si no hay a qué recurrir (el 409 se queda).
Future<(ListingStepOutcome, ApiException?)?> _patchAutoCreated(
  ListingStep step,
  String locale,
  ListingReread reread,
  ListingSender send,
  AppleListingRequests requests,
) async {
  final AppleListingSnapshot fresh;
  try {
    fresh = await reread();
  } catch (_) {
    return null;
  }
  final versionId = _bodyId(step.request.body, 'appStoreVersion');
  final loc = fresh.locales[locale];
  final id = loc?.versionLocId;
  if (!fresh.versionEditable ||
      fresh.editableVersion?.id != versionId ||
      id == null) {
    return null;
  }
  for (final c in step.changes) {
    if ((loc!.values[c.key.field] ?? '').trim().isNotEmpty) return null;
  }
  final attrs = ((step.request.body['data'] as Map)['attributes'] as Map)
      .cast<String, dynamic>();
  final req = requests.patchVersionLoc(id, {
    for (final e in attrs.entries)
      if (e.key != 'locale' && e.value is String) e.key: e.value as String,
  });
  try {
    await send(req);
    return (ListingStepOutcome.ok, null);
  } catch (e) {
    return (ListingStepOutcome.failed, _asApiException(e));
  }
}

Future<ApiException?> _applyGoogle(
  ListingPlan plan,
  List<ListingStepResult?> results,
  ListingSender send,
) async {
  final idx = [
    for (var i = 0; i < plan.steps.length; i++)
      if (plan.steps[i].store == Store.google) i
  ];
  if (idx.isEmpty) return null;
  final values = <String, String>{};
  String? editId;
  String? editsUrl;
  var failed = false;
  var unknown = false;

  for (final i in idx) {
    final step = plan.steps[i];
    if (failed) {
      results[i] = _skip(step, 'googleEditFailed');
      continue;
    }
    final req = _resolveOrNull(step.request, values);
    if (req == null) {
      results[i] = _skip(step, 'unresolvedPlaceholder');
      failed = true;
      continue;
    }
    try {
      final resp = await send(req);
      if (step.kind == ListingStepKind.insertEdit) {
        final id = resp['id'];
        if (id is! String || id.isEmpty) {
          throw ApiException(0, 'Google no devolvió el id de la edición.');
        }
        editId = id;
        editsUrl = req.url;
        values[kGoogleEditId] = id;
      }
      results[i] =
          ListingStepResult(step: step, outcome: ListingStepOutcome.ok);
    } catch (e) {
      results[i] = _fail(step, e);
      failed = true;
      // Sin estado HTTP, o con un 5xx, no se sabe si Google aplicó el commit:
      // borrar la edición podría deshacer algo ya publicado. Un 4xx es un
      // rechazo definitivo.
      if (step.kind == ListingStepKind.commit &&
          (results[i]!.error!.status == 0 ||
              results[i]!.error!.status >= 500)) {
        unknown = true;
        results[i] = ListingStepResult(
            step: step,
            outcome: ListingStepOutcome.failed,
            error: results[i]!.error,
            reason: 'commitOutcomeUnknown');
      }
    }
  }
  if (!failed) return null;

  // Nada de Google queda aplicado: lo que salió bien en la edición se
  // descarta con ella.
  for (final i in idx) {
    final r = results[i]!;
    if (r.outcome == ListingStepOutcome.ok) {
      results[i] =
          _skip(r.step, unknown ? 'commitOutcomeUnknown' : 'editDiscarded');
    }
  }
  if (unknown || editId == null || editsUrl == null) return null;
  try {
    final del = WriteRequest(
        'DELETE', '$editsUrl/${encodeListingSegment(editId)}', const {});
    if (writeRequestHasPlaceholder(del)) {
      return ApiException(
          0, 'La edición de Google no se pudo borrar: id sin resolver.');
    }
    await send(del);
  } catch (e) {
    // Una edición sin confirmar caduca sola; el fallo no tapa el resultado.
    return _asApiException(e);
  }
  return null;
}

/// Microsoft: se crea el envío (o se lee el que está en curso y se comprueba
/// que aún se puede cambiar), se ponen en él los textos de cada idioma y se
/// sustituye entero con un PUT. El envío no se confirma: queda pendiente
/// para enviarlo a certificación desde Versiones o desde Partner Center.
Future<void> _applyMicrosoft(
  ListingPlan plan,
  List<ListingStepResult?> results,
  ListingSender? send,
  MicrosoftListingRequests requests,
) async {
  final idx = [
    for (var i = 0; i < plan.steps.length; i++)
      if (plan.steps[i].store == Store.microsoft) i
  ];
  if (idx.isEmpty) return;
  if (send == null) {
    for (final i in idx) {
      results[i] = _skip(plan.steps[i], 'noMicrosoftReading');
    }
    return;
  }
  final create =
      idx.where((i) => plan.steps[i].kind == ListingStepKind.createSubmission);
  final updates = [
    for (final i in idx)
      if (plan.steps[i].kind == ListingStepKind.updateSubmissionListing) i
  ];
  if (updates.isEmpty) {
    for (final i in idx) {
      results[i] = _skip(plan.steps[i], 'storeChanged');
    }
    return;
  }
  Map<String, dynamic> submission;
  String submissionId;
  try {
    if (create.isNotEmpty) {
      final i = create.first;
      submission = await send(plan.steps[i].request);
      final id = submission['id'];
      if (id is! String || id.isEmpty) {
        throw ApiException(0, 'Microsoft no devolvió el id del envío.');
      }
      submissionId = id;
      results[i] = ListingStepResult(
          step: plan.steps[i], outcome: ListingStepOutcome.ok);
    } else {
      final url = plan.steps[updates.first].request.url;
      submissionId = Uri.parse(url).pathSegments.last;
      submission = await send(
          requests.getSubmission(_microsoftStoreIdOf(url), submissionId));
      final status = submission['status'];
      if (status != kMicrosoftPendingCommit) {
        for (final i in updates) {
          results[i] = _skip(plan.steps[i], 'microsoftSubmissionBusy: $status');
        }
        return;
      }
    }
  } catch (e) {
    for (final i in idx) {
      results[i] ??= _fail(plan.steps[i], e);
    }
    return;
  }

  final listings = <String, dynamic>{
    ...((submission['listings'] as Map?) ?? const {}).cast<String, dynamic>()
  };
  for (final i in updates) {
    final delta =
        (plan.steps[i].request.body['listings'] as Map).cast<String, dynamic>();
    for (final e in delta.entries) {
      final current = (listings[e.key] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{'platformOverrides': <String, dynamic>{}};
      final base = <String, dynamic>{
        ...((current['baseListing'] as Map?) ?? const {})
            .cast<String, dynamic>(),
        ...((e.value as Map)['baseListing'] as Map).cast<String, dynamic>(),
      };
      // Un idioma nuevo empieza sin imágenes: las capturas se añaden aparte.
      base.putIfAbsent('images', () => <dynamic>[]);
      listings[e.key] = {...current, 'baseListing': base};
    }
  }
  // El envío vuelve entero, tal como se leyó, con solo los textos cambiados.
  final body = <String, dynamic>{
    ...submission,
    'targetPublishMode': kMicrosoftManualPublish,
    'listings': listings,
  };
  final storeId = _microsoftStoreIdOf(plan.steps[updates.first].request.url);
  try {
    await send(requests.updateSubmission(storeId, submissionId, body));
    for (final i in updates) {
      results[i] = ListingStepResult(
          step: plan.steps[i], outcome: ListingStepOutcome.ok);
    }
  } catch (e) {
    for (final i in updates) {
      results[i] = _fail(plan.steps[i], e);
    }
  }
}

/// El Store ID de una URL de envío (`.../applications/{id}/submissions/...`).
String _microsoftStoreIdOf(String url) {
  final segs = Uri.parse(url).pathSegments;
  final i = segs.indexOf('applications');
  return segs[i + 1];
}
