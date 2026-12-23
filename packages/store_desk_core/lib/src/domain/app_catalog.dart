import 'dart:convert';

import '../core/pricing_engine.dart';
import '../core/microsoft_reports.dart';
import '../core/models.dart';

/// Una app encontrada al recuperar de las tiendas, tal como se ofrece para
/// añadir a Store Desk.
class ImportCandidate {
  final AppleApp? apple;
  final GoogleApp? google;

  /// App de Microsoft Store (Partner Center).
  final MicrosoftApp? microsoft;

  /// App de Store Desk a la que ya pertenece alguna de sus partes.
  final LinkedApp? existing;

  /// La pareja Apple + Google se juntó por identificador igual: Manel la
  /// acepta o la deja separada.
  final bool suggested;

  const ImportCandidate(
      {this.apple,
      this.google,
      this.microsoft,
      this.existing,
      this.suggested = false});

  ImportCandidate withMicrosoft(MicrosoftApp m, {required bool suggested}) =>
      ImportCandidate(
          apple: apple,
          google: google,
          microsoft: m,
          existing: existing,
          suggested: this.suggested || suggested);

  /// Todas sus partes ya están en [existing]: no hay nada que añadir.
  bool get alreadyAdded =>
      existing != null &&
      (apple == null || existing!.appleAppId == apple!.id) &&
      (google == null || existing!.googlePackage == google!.packageName) &&
      (microsoft == null || existing!.microsoftStoreId == microsoft!.id);

  String get name {
    if (existing != null) return existing!.name;
    if (apple != null) return apple!.name;
    if (google != null) return _googleName(google!);
    return microsoft!.name;
  }
}

/// Lo que Manel eligió para un candidato.
class ImportChoice {
  final ImportCandidate candidate;
  final bool selected;

  /// Solo cuenta si el candidato es una unión sugerida.
  final bool acceptMerge;
  const ImportChoice(this.candidate,
      {required this.selected, this.acceptMerge = true});
}

String _googleName(GoogleApp g) =>
    g.displayName.isEmpty ? g.packageName : g.displayName;

/// Junta lo recuperado de cada tienda con lo ya registrado.
///
/// Una app de Apple y una de Google se proponen unidas si el bundle id es
/// igual al paquete y ninguna está ya unida a otra app distinta. Una de
/// Microsoft va con la app que ya la tiene enlazada; si no, se propone unida
/// a la que se llama igual (Partner Center no tiene bundle id ni paquete).
List<ImportCandidate> buildCandidates(
    List<LinkedApp> registered, List<AppleApp> apple, List<GoogleApp> google,
    [List<MicrosoftApp> microsoft = const []]) {
  final out = _appleGoogle(registered, apple, google);
  String norm(String s) => s.trim().toLowerCase();
  for (final m in microsoft) {
    final owner =
        registered.where((a) => a.microsoftStoreId == m.id).firstOrNull;
    int find(bool Function(ImportCandidate) test) {
      for (var i = 0; i < out.length; i++) {
        if (out[i].microsoft == null && test(out[i])) return i;
      }
      return -1;
    }

    if (owner != null) {
      final i = find((c) => c.existing?.id == owner.id);
      if (i >= 0) {
        out[i] = out[i].withMicrosoft(m, suggested: false);
      } else {
        out.add(ImportCandidate(microsoft: m, existing: owner));
      }
      continue;
    }
    // Por nombre: con una app que aún no tiene Microsoft.
    final i = find((c) =>
        norm(c.name) == norm(m.name) &&
        (c.existing == null || !c.existing!.linkedTo(Store.microsoft)));
    if (i >= 0) {
      out[i] = out[i].withMicrosoft(m, suggested: true);
      continue;
    }
    final reg = registered
        .where(
            (a) => norm(a.name) == norm(m.name) && !a.linkedTo(Store.microsoft))
        .firstOrNull;
    out.add(
        ImportCandidate(microsoft: m, existing: reg, suggested: reg != null));
  }
  out.sort((x, y) => x.name.toLowerCase().compareTo(y.name.toLowerCase()));
  return out;
}

List<ImportCandidate> _appleGoogle(
    List<LinkedApp> registered, List<AppleApp> apple, List<GoogleApp> google) {
  LinkedApp? byApple(String id) {
    for (final a in registered) {
      if (a.appleAppId == id) return a;
    }
    return null;
  }

  LinkedApp? byGoogle(String pkg) {
    for (final a in registered) {
      if (a.googlePackage == pkg) return a;
    }
    return null;
  }

  final googleByPkg = {for (final g in google) g.packageName: g};
  final usedGoogle = <String>{};
  final out = <ImportCandidate>[];

  for (final a in apple) {
    final regA = byApple(a.id);
    final g = googleByPkg[a.bundleId];
    final regG = g == null ? null : byGoogle(g.packageName);

    if (regA != null && _isGoogle(regA)) {
      // Ya unida a un Google: si llegó, va con ella.
      final own = googleByPkg[regA.googlePackage!];
      if (own != null) usedGoogle.add(own.packageName);
      out.add(ImportCandidate(apple: a, google: own, existing: regA));
      continue;
    }
    if (g != null && !usedGoogle.contains(g.packageName)) {
      // Apple suelta o registrada sin Google, y Google con el mismo id.
      if (regA != null && regG == null) {
        usedGoogle.add(g.packageName);
        out.add(ImportCandidate(
            apple: a, google: g, existing: regA, suggested: true));
        continue;
      }
      if (regA == null && (regG == null || regG.appleAppId == null)) {
        usedGoogle.add(g.packageName);
        out.add(ImportCandidate(
            apple: a, google: g, existing: regG, suggested: true));
        continue;
      }
    }
    out.add(ImportCandidate(apple: a, existing: regA));
  }

  for (final g in google) {
    if (usedGoogle.contains(g.packageName)) continue;
    out.add(ImportCandidate(google: g, existing: byGoogle(g.packageName)));
  }

  out.sort((x, y) => x.name.toLowerCase().compareTo(y.name.toLowerCase()));
  return out;
}

LinkedApp _newApple(AppleApp a, String id) =>
    LinkedApp(id: id, name: a.name, appleAppId: a.id, bundleId: a.bundleId);

LinkedApp _newMicrosoft(MicrosoftApp m, String id) =>
    LinkedApp(id: id, name: m.name, microsoftStoreId: m.id);

LinkedApp _newGoogle(GoogleApp g, String id) =>
    LinkedApp(id: id, name: _googleName(g), googlePackage: g.packageName);

/// Aplica lo elegido sobre las apps registradas. Nunca quita ni duplica:
/// lo que ya está se completa y lo nuevo se añade al final.
List<LinkedApp> applyImport(List<LinkedApp> registered,
    List<ImportChoice> choices, String Function() newId) {
  final apps = [...registered];

  void put(LinkedApp app) {
    final i = apps.indexWhere((a) => a.id == app.id);
    if (i >= 0) {
      apps[i] = app;
    } else {
      apps.add(app);
    }
  }

  bool hasApple(String id) => apps.any((a) => a.appleAppId == id);
  bool hasGoogle(String pkg) => apps.any((a) => a.googlePackage == pkg);
  bool hasMicrosoft(String id) => apps.any((a) => a.microsoftStoreId == id);

  for (final ch in choices) {
    final c = ch.candidate;
    if (!ch.selected || c.alreadyAdded) continue;
    final a = c.apple;
    final g = c.google;
    final m = c.microsoft;
    final ex = c.existing == null
        ? null
        : apps.firstWhere((x) => x.id == c.existing!.id,
            orElse: () => c.existing!);

    if (c.suggested && !ch.acceptMerge) {
      // Cada parte por su lado: la que ya estaba se queda como estaba.
      final linkedByName = m != null &&
          c.existing != null &&
          c.apple == null &&
          c.google == null;
      if (a != null && !hasApple(a.id)) put(_newApple(a, newId()));
      if (g != null && !hasGoogle(g.packageName)) put(_newGoogle(g, newId()));
      if (m != null &&
          !hasMicrosoft(m.id) &&
          (a != null || g != null || linkedByName)) {
        put(_newMicrosoft(m, newId()));
      }
      continue;
    }

    if (ex != null) {
      put(ex.copyWith(
        appleAppId: ex.appleAppId ?? a?.id,
        bundleId: ex.appleAppId == null ? a?.bundleId : ex.bundleId,
        googlePackage: ex.googlePackage ?? g?.packageName,
        microsoftStoreId: ex.microsoftStoreId ?? m?.id,
      ));
      continue;
    }

    if (a != null && hasApple(a.id)) continue;
    if (g != null && hasGoogle(g.packageName)) continue;
    if (m != null && hasMicrosoft(m.id)) continue;
    final base = a != null
        ? _newApple(a, newId())
        : g != null
            ? _newGoogle(g, newId())
            : _newMicrosoft(m!, newId());
    put(base.copyWith(
        googlePackage: base.googlePackage ?? g?.packageName,
        microsoftStoreId: m?.id));
  }
  return apps;
}

bool _isGoogle(LinkedApp a) =>
    a.googlePackage != null && a.googlePackage!.isNotEmpty;

/// Se pueden unir si las dos están en alguna tienda y no comparten ninguna:
/// sirve para cualquier combinación de tiendas (App Store, Google Play,
/// Microsoft Store…), sin importar desde cuál se empiece.
bool canMerge(LinkedApp origin, LinkedApp other) =>
    origin.id != other.id &&
    origin.linkedStores.isNotEmpty &&
    other.linkedStores.isNotEmpty &&
    !origin.linkedStores.any(other.linkedTo);

/// Las tiendas a las que [app] aún no está enlazada: con apps de ellas se
/// puede unir.
List<Store> missingStores(LinkedApp app) => [
      for (final s in Store.values)
        if (!app.linkedTo(s)) s
    ];

/// La otra app tiene ajustes de cálculo propios, que se perderían al unir.
bool mergeLosesSettings(LinkedApp origin, LinkedApp other) =>
    jsonEncode(other.settings.toJson()) !=
    jsonEncode(const PricingSettings().toJson());

/// Une [other] en [origin]: se conservan id, nombre y ajustes de [origin],
/// cada tienda viene de la app que la tiene y se juntan los precios base
/// (cada clave lleva su tienda, no chocan).
LinkedApp mergeApps(LinkedApp origin, LinkedApp other) {
  if (!canMerge(origin, other)) {
    throw ArgumentError('Solo se unen apps de tiendas distintas.');
  }
  var merged = origin.copyWith(
      isGame: origin.isGame || other.isGame,
      basePrices: {...other.basePrices, ...origin.basePrices});
  for (final s in other.linkedStores) {
    merged = merged.withStoreFrom(s, other);
  }
  return merged;
}

/// La tienda que se separa por defecto: la última enlazada (con App Store y
/// Google Play, Google Play).
Store defaultSplitStore(LinkedApp app) => app.linkedStores.last;

/// Separa [store] de una app enlazada a varias tiendas: la original se queda
/// con el resto; la nueva, con esa tienda, sus precios base y una copia de
/// los ajustes. Sin [store], la de [defaultSplitStore].
(LinkedApp, LinkedApp) splitApp(LinkedApp app, String newId, {Store? store}) {
  if (app.linkedStores.length < 2) {
    throw ArgumentError('Solo se separa una app que está en varias tiendas.');
  }
  final moved = store ?? defaultSplitStore(app);
  if (!app.linkedTo(moved)) {
    throw ArgumentError('La app no está en ${moved.name}.');
  }
  bool isMovedKey(String k) => k.startsWith('${moved.name}:');
  // Cada mitad conserva el icono elegido solo si es de su tienda.
  final rest = app
      .withoutStore(moved)
      .copyWith(clearIconStore: app.iconStore == moved, basePrices: {
    for (final e in app.basePrices.entries)
      if (!isMovedKey(e.key)) e.key: e.value
  });
  final separated = LinkedApp(
    id: newId,
    name: app.name,
    isGame: app.isGame,
    settings: app.settings,
    basePrices: {
      for (final e in app.basePrices.entries)
        if (isMovedKey(e.key)) e.key: e.value
    },
    iconStore: app.iconStore == moved ? moved : null,
  ).withStoreFrom(moved, app);
  return (rest, separated);
}

/// Lista tras unir: la unida ocupa el sitio de la de origen y la otra sale.
List<LinkedApp> replaceAfterMerge(
        List<LinkedApp> apps, LinkedApp merged, String otherId) =>
    [
      for (final a in apps)
        if (a.id == merged.id) merged else if (a.id != otherId) a
    ];

/// Lista tras separar: la nueva va justo detrás de la original.
List<LinkedApp> replaceAfterSplit(
        List<LinkedApp> apps, (LinkedApp, LinkedApp) parts) =>
    [
      for (final a in apps)
        if (a.id == parts.$1.id) ...[parts.$1, parts.$2] else a
    ];
