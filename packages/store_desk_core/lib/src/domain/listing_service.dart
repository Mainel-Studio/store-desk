import '../core/listing_text.dart';
import '../core/models.dart';
import '../data/apple/asc_client.dart';
import '../data/google/play_client.dart';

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
  required ListingDraft draft,
}) {
  final issues = validateListing(apple: apple, google: google, draft: draft);
  final skipped = <ListingSkip>[];
  final steps = <ListingStep>[
    ..._planApple(app, apple, draft, issues, skipped),
    ..._planGoogle(app, google, draft, issues, skipped),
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
      request: AscClient.createVersionRequest(
          appId, platform!, pending.versionString),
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
        request: AscClient.createInfoLocRequest(infoId!, locale, attrs(info)),
        changes: [for (final e in info) change(e, create: true)],
      ));
      creates.add(ListingStep(
        store: Store.apple,
        kind: ListingStepKind.createVersionLoc,
        request: AscClient.createVersionLocRequest(
            versionId!, locale, attrs(version)),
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
          request: AscClient.patchInfoLocRequest(id, attrs(info)),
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
          request:
              AscClient.createInfoLocRequest(newInfoId, locale, attrs(info)),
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
          request: AscClient.patchVersionLocRequest(id, attrs(version)),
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
          request: AscClient.createVersionLocRequest(
              newVersionId, locale, attrs(version)),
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
        request: PlayClient.putListingRequest(pkg, kGoogleEditId, locale,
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
        request: PlayClient.patchListingRequest(pkg, kGoogleEditId, locale,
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
        request: PlayClient.insertEditRequest(pkg)),
    ...puts,
    ...patches,
    ListingStep(
        store: Store.google,
        kind: ListingStepKind.validate,
        request: PlayClient.validateRequest(pkg, kGoogleEditId)),
    ListingStep(
        store: Store.google,
        kind: ListingStepKind.commit,
        request: PlayClient.commitRequest(pkg, kGoogleEditId)),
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
) {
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
}) {
  final conflicts = [...plan.conflicts];
  final steps = <ListingStep>[];
  // Sin lectura fresca no se puede comprobar nada: lo que una tienda
  // quería cambiar pasa a conflictos y sus pasos se caen.
  final unchecked = <Store>{
    for (final st in Store.values)
      if ((st == Store.apple ? apple == null : google == null) &&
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
      final f = _fresh(s.kind, c.key, apple, google);
      final conflict = _createKinds.contains(s.kind)
          ? f.exists
          : !f.exists || (c.before ?? '') != (f.value ?? '');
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
  return ListingPlan(steps: steps, skipped: plan.skipped, conflicts: conflicts);
}
