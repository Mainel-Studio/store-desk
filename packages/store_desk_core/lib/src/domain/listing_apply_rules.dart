import '../core/listing_text.dart';
import '../core/models.dart';
import 'listing_service.dart';

/// True si [next] solo envía lo que [confirmed] ya enseñó (CA-5: nunca algo
/// de fuera de la lista). Un paso nuevo está cubierto si algún paso confirmado
/// tiene el mismo tipo, método y URL, sus cambios son un subconjunto de los
/// confirmados y su cuerpo es el confirmado salvo atributos que faltan
/// (`reconcile` los quita): ids, relaciones, tipos y el valor de cada atributo
/// que queda tienen que ser idénticos. Un plan menor se cubre; uno con algo
/// distinto, no.
bool planCovers(ListingPlan confirmed, ListingPlan next) {
  for (final s in next.steps) {
    final ok = confirmed.steps.any((c) {
      if (c.store != s.store ||
          c.kind != s.kind ||
          c.request.method != s.request.method ||
          c.request.url != s.request.url) {
        return false;
      }
      if (s.changes.isEmpty) {
        // Sin cambios (crear versión, validar, commit): idéntico.
        return c.changes.isEmpty && _deepEq(c.request.body, s.request.body);
      }
      if (!s.changes.every(c.changes.contains)) return false;
      return _bodyCovers(c.request.body, s.request.body);
    });
    if (!ok) return false;
  }
  return true;
}

bool _deepEq(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((k) => b.containsKey(k) && _deepEq(a[k], b[k]));
  }
  if (a is List && b is List) {
    return a.length == b.length &&
        [for (var i = 0; i < a.length; i++) _deepEq(a[i], b[i])]
            .every((x) => x);
  }
  return a == b;
}

/// Atributos que `reconcile` no recorta: sin ellos la petición no es la misma.
const _fixedAttrs = {'locale', 'language'};

/// [fresh] es [confirmed] con atributos de menos.
bool _attrsCover(Map confirmed, Map fresh) =>
    fresh.keys.every(
        (k) => confirmed.containsKey(k) && _deepEq(confirmed[k], fresh[k])) &&
    _fixedAttrs.every((k) => confirmed.containsKey(k) == fresh.containsKey(k));

bool _bodyCovers(Map confirmed, Map fresh) {
  final cl = confirmed['listings'];
  final fl = fresh['listings'];
  if (cl is Map || fl is Map) {
    // Microsoft: `listings.{idioma}.baseListing` puede perder campos.
    if (cl is! Map || fl is! Map) return false;
    if (cl.length != 1 || fl.length != 1) return _deepEq(cl, fl);
    final lang = cl.keys.single;
    if (!fl.containsKey(lang)) return false;
    final cb = (cl[lang] as Map)['baseListing'];
    final fb = (fl[lang] as Map)['baseListing'];
    return cb is Map && fb is Map && _attrsCover(cb, fb);
  }
  final cd = confirmed['data'];
  final fd = fresh['data'];
  if (cd is Map || fd is Map) {
    // JSON:API (App Store): `data.attributes` puede perder campos.
    if (cd is! Map || fd is! Map) return false;
    final others = (Map.of(confirmed)..remove('data'));
    final freshOthers = (Map.of(fresh)..remove('data'));
    if (!_deepEq(others, freshOthers)) return false;
    final rest = Map.of(cd)..remove('attributes');
    final freshRest = Map.of(fd)..remove('attributes');
    if (!_deepEq(rest, freshRest)) return false;
    final ca = cd['attributes'];
    final fa = fd['attributes'];
    if (ca is Map && fa is Map) return _attrsCover(ca, fa);
    return _deepEq(ca, fa);
  }
  // Plano (Google): los textos van en la raíz junto al idioma.
  return _attrsCover(confirmed, fresh);
}

/// El borrador sin lo que ya se aplicó. Lo que falló, chocó o no se envió
/// sigue como borrador.
ListingDraft draftAfterApply(ListingDraft d, ListingApplyResult r) {
  var next = d;
  final created = <(Store, String)>{};
  for (final res in r.perStep) {
    if (res.outcome != ListingStepOutcome.ok) continue;
    final s = res.step;
    if (s.kind == ListingStepKind.createVersion) {
      next = next.withPendingVersion(null);
    }
    for (final c in s.changes) {
      next = next.discardField(c.key);
      if (s.kind == ListingStepKind.createInfoLoc ||
          s.kind == ListingStepKind.createVersionLoc ||
          s.kind == ListingStepKind.putListing ||
          (s.kind == ListingStepKind.updateSubmissionListing &&
              c.before == null)) {
        created.add((s.store, c.key.locale));
      }
    }
  }
  // Un idioma nuevo deja de serlo cuando ya no le queda nada por aplicar.
  for (final (store, locale) in created) {
    final pending =
        next.edits.keys.any((k) => k.store == store && k.locale == locale);
    if (!pending) {
      next = next.copyWith(
          newLocales: Map.of(next.newLocales)..remove((store, locale)));
    }
  }
  return next;
}

Map<String, dynamic> _attrs(ListingStep s) {
  final d = s.request.body['data'];
  final a = d is Map ? d['attributes'] : null;
  return a is Map ? a.cast<String, dynamic>() : const {};
}

/// Mensaje de la tienda que explica por qué un paso de Google no se aplicó
/// (un fallo descarta toda la edición, así que vale para todos sus pasos).
String _storeMessage(ListingApplyResult r, Store store) {
  for (final res in r.perStep) {
    if (res.step.store == store &&
        res.outcome == ListingStepOutcome.failed &&
        res.error != null) {
      return '${res.error}';
    }
  }
  return '';
}

/// Una entrada de historial `texts` por tienda con cambios aplicados o fallidos
/// (nada si no hubo ninguno). Cada cambio guarda antes y después completos.
/// `ok` es true/false; si el commit de Google no se sabe cómo acabó, `ok` es
/// null y `outcome` es `unknown` (ni aplicado ni fallido). Las entradas viejas
/// sin `outcome` se leen como siempre.
List<HistoryEntry> listingHistoryEntries(
  LinkedApp app,
  ListingApplyResult r,
  DateTime now, {
  required String productName,
  required String Function(String) describeAppleSkip,
}) {
  final out = <HistoryEntry>[];
  for (final store in Store.values) {
    final details = <Map<String, dynamic>>[];
    for (final res in r.perStep) {
      if (res.step.store != store) continue;
      if (res.outcome == ListingStepOutcome.conflict) continue;
      final ok = res.outcome == ListingStepOutcome.ok;
      final unknown =
          store == Store.google && !ok && res.reason == 'commitOutcomeUnknown';
      // App Store: cada paso con su propio resultado. Google: un fallo
      // descarta toda la edición, así que todos comparten el de la tienda.
      final String message;
      if (ok) {
        message = '';
      } else if (res.error != null) {
        message = '${res.error}';
      } else if (store == Store.google && _storeMessage(r, store).isNotEmpty) {
        message = _storeMessage(r, store);
      } else if (store == Store.apple) {
        final reason = res.reason ?? '';
        message = reason.isEmpty ? '' : describeAppleSkip(reason);
      } else {
        message = res.reason ?? '';
      }
      Map<String, dynamic> detail(
              String locale, String field, String before, String after) =>
          {
            'store': store.name,
            'locale': locale,
            'field': field,
            'before': before,
            'after': after,
            'ok': unknown ? null : ok,
            if (unknown) 'outcome': 'unknown',
            'message': message,
          };
      if (res.step.kind == ListingStepKind.createVersion) {
        details.add(
            detail('', 'version', '', '${_attrs(res.step)['versionString']}'));
      }
      for (final c in res.step.changes) {
        details.add(
            detail(c.key.locale, c.key.field.name, c.before ?? '', c.after));
      }
    }
    if (details.isEmpty) continue;
    final changed = details.where((d) => d['ok'] == true).length;
    out.add(HistoryEntry(
      date: now,
      appId: app.id,
      productKey: 'texts',
      productName: productName,
      store: store,
      changed: changed,
      failed: details.where((d) => d['ok'] == false).length,
      details: details,
      kind: 'texts',
    ));
  }
  return out;
}
