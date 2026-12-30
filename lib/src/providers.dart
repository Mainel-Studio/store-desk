import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:store_desk_core/store_desk_core.dart';

import 'credential_writer.dart';
import 'data/local/local_store.dart';
import 'data/local/shot_library.dart';

/// Available in the desktop workspace, including the isolated demo session.
/// Lee un proveedor: vale `ref.read` y `container.read`.
typedef Reader = T Function<T>(ProviderListenable<T> provider);

/// Riverpod 3 repite solo un proveedor que falla. Aquí no: un fallo de las
/// tiendas se enseña tal cual y cada llamada repetida gastaría cuota de la
/// API (sobre todo la de Google Play). Va en cada contenedor raíz.
Duration? noRetry(int retryCount, Object error) => null;

/// Un valor suelto que la interfaz cambia a mano: qué app está abierta, si
/// algo está en marcha, un contador que pide abrir una pantalla…
///
/// Sustituye al `StateProvider` de Riverpod 2 (en Riverpod 3 es legacy): se
/// lee con `ref.watch(p)` y se cambia con `ref.read(p.notifier).value = …`.
class ValueState<T> extends Notifier<T> {
  ValueState(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  /// El valor de ahora.
  T get value => state;

  /// Cambia el valor y avisa a quien lo mire si es distinto (`==`).
  set value(T next) => state = next;
}

final demoControlsProvider =
    Provider<({bool active, void Function(bool) change})?>((ref) => null);

final demoModeProvider =
    Provider<bool>((ref) => ref.watch(demoControlsProvider)?.active ?? false);

/// La franja «Modo demo» sobre el contenido. Las capturas para las tiendas
/// (tool/store_screenshots) la quitan y dejan el resto de la demo igual.
final demoBannerProvider = Provider<bool>((ref) => ref.watch(demoModeProvider));

final pricingReaderProvider =
    Provider.autoDispose.family<PricingReader, Store>((ref, store) {
  return PricingReader(
    asc: store == Store.apple ? ref.watch(ascClientProvider) : null,
    play: store == Store.google ? ref.watch(playClientProvider) : null,
  );
});

// ------------------------------------------------------------ Datos locales

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

class LocalDataNotifier extends AsyncNotifier<LocalData> {
  @override
  Future<LocalData> build() => ref.read(localStoreProvider).load();

  /// Guardados en fila: dos `save` a la vez comparten el archivo temporal y
  /// el segundo fallaría al renombrarlo.
  Future<void> _lastSave = Future.value();

  Future<void> mutate(LocalData Function(LocalData) change) async {
    // Si la carga falló, editar partiría de vacío y taparía el aviso.
    if (state.hasError && !state.hasValue) {
      throw StateError('No se guarda: los datos locales no se cargaron.');
    }
    final current = state.value ?? const LocalData();
    final next = change(current);
    state = AsyncData(next);
    final save = _lastSave
        .catchError((_) {})
        .then((_) => ref.read(localStoreProvider).save(next));
    _lastSave = save;
    await save;
  }

  /// Como [mutate], pero si no se puede guardar vuelve a lo de antes: lo que
  /// se ve coincide con lo que hay en disco.
  Future<void> mutateOrRevert(LocalData Function(LocalData) change) async {
    final before = state.value ?? const LocalData();
    LocalData? next;
    try {
      await mutate((d) => next = change(d));
    } catch (_) {
      if (next != null && identical(state.value, next)) {
        state = AsyncData(before);
      }
      rethrow;
    }
  }

  Future<void> upsertApp(LinkedApp app) => mutate((d) => d.upsertApp(app));

  Future<void> deleteApp(String id) => mutate((d) => d.deleteApp(id));

  /// Guarda la app y el producto elegidos para restaurarlos al abrir.
  Future<void> rememberSelection(String? appId, String? productKey) =>
      mutate((d) => d.withSelection(appId, productKey));

  /// Regla: el registro de un descuento de Apple se guarda SOLO tras enviar con
  /// éxito su plan de creación; se olvida tras una retirada correcta, o a mano
  /// por la persona cuando quedó obsoleto.
  Future<void> addAppleDiscount(AppleDiscountRecord r) =>
      mutate((d) => d.withAppleDiscount(r));

  Future<void> forgetAppleDiscount(AppleDiscountRecord r) =>
      mutate((d) => d.withoutAppleDiscount(r));

  Future<void> addHistory(HistoryEntry e) => mutate((d) => d.prependHistory(e));
}

final localDataProvider =
    AsyncNotifierProvider<LocalDataNotifier, LocalData>(LocalDataNotifier.new);

/// Modo consulta (spec modo-consulta): las pantallas no dejan editar y los
/// clientes de las tiendas no envían cambios.
final viewOnlyProvider = Provider<bool>((ref) =>
    ref.watch(localDataProvider.select((d) => d.value?.viewOnly ?? false)));

// ------------------------------------------------------------- Credenciales

class Credentials {
  final AppleCredentials? apple;
  final GoogleCredentials? google;
  final String? googleJson;
  final bool hasAppleStored;

  /// Credencial de AdMob (cuenta `admob.credentials`), o null si no está
  /// enlazada. Viaja con las demás para que los tests que sustituyen
  /// [credentialsProvider] no lleguen al llavero.
  final AdMobCredentials? admob;

  /// Credencial de Microsoft Store (cuenta `microsoft.credentials`).
  final MicrosoftCredentials? microsoft;
  const Credentials(
      {this.apple,
      this.google,
      this.googleJson,
      this.hasAppleStored = false,
      this.admob,
      this.microsoft});
}

class CredentialsNotifier extends AsyncNotifier<Credentials> {
  static const _writeCredential = CredentialWriter.write;

  static const _aIssuer = CredentialWriter.appleIssuer;
  static const _aKeyId = CredentialWriter.appleKeyId;
  static const _aPem = CredentialWriter.applePem;
  static const _gJson = CredentialWriter.googleServiceAccount;

  @override
  Future<Credentials> build() async {
    final issuer = await CredentialWriter.read(_aIssuer);
    final keyId = await CredentialWriter.read(_aKeyId);
    final pem = await CredentialWriter.read(_aPem);
    final gJson = await CredentialWriter.read(_gJson);
    final admobRaw =
        await CredentialWriter.read(CredentialWriter.admobCredentials);
    AdMobCredentials? admob;
    if (admobRaw != null) {
      try {
        admob = AdMobCredentials.parse(admobRaw);
      } on FormatException {
        admob = null;
      }
    }
    final msRaw =
        await CredentialWriter.read(CredentialWriter.microsoftCredentials);
    MicrosoftCredentials? microsoft;
    if (msRaw != null) {
      try {
        microsoft = MicrosoftCredentials.parse(msRaw);
      } on FormatException {
        microsoft = null;
      }
    }
    GoogleCredentials? g;
    if (gJson != null) {
      try {
        g = PlayClient.parseServiceAccount(gJson);
      } catch (_) {}
    }
    return Credentials(
      apple: (issuer != null && keyId != null && pem != null)
          ? AppleCredentials(issuer, keyId, pem)
          : null,
      google: g,
      googleJson: gJson,
      hasAppleStored: issuer != null || keyId != null || pem != null,
      admob: admob,
      microsoft: microsoft,
    );
  }

  /// Comprueba la credencial de Microsoft pidiendo la lista de apps y, si
  /// Partner Center la acepta, la guarda. [check] se sustituye en las
  /// pruebas.
  Future<void> saveMicrosoft(MicrosoftCredentials creds,
      {Future<void> Function(MicrosoftCredentials)? check}) async {
    if (!creds.complete) {
      throw CoreFormatException(
          const CoreText(CoreCode.notMicrosoftCredentials));
    }
    await (check ?? _checkMicrosoft)(creds);
    await _writeCredential(
        CredentialWriter.microsoftCredentials, creds.toJson());
    ref.invalidateSelf();
    await future;
  }

  static Future<void> _checkMicrosoft(MicrosoftCredentials creds) async {
    final client = MsClient(creds);
    try {
      await client.listApps();
    } finally {
      client.close();
    }
  }

  Future<void> clearMicrosoft() async {
    await CredentialWriter.delete(CredentialWriter.microsoftCredentials);
    ref.invalidateSelf();
  }

  Future<void> saveApple(String issuer, String keyId, String pem) async {
    await _writeCredential(_aIssuer, issuer);
    await _writeCredential(_aKeyId, keyId);
    await _writeCredential(_aPem, pem);
    ref.invalidateSelf();
    await future;
  }

  Future<void> saveGoogle(String json) async {
    PlayClient.parseServiceAccount(json); // valida antes de guardar
    await _writeCredential(_gJson, json);
    ref.invalidateSelf();
    await future;
  }

  Future<void> clearApple() async {
    Object? failure;
    StackTrace? failureTrace;
    try {
      for (final account in [_aIssuer, _aKeyId, _aPem]) {
        try {
          await CredentialWriter.delete(account);
        } catch (error, trace) {
          failure ??= error;
          failureTrace ??= trace;
        }
      }
    } finally {
      ref.invalidateSelf();
    }
    if (failure != null) Error.throwWithStackTrace(failure, failureTrace!);
  }

  Future<void> clearGoogle() async {
    await CredentialWriter.delete(_gJson);
    ref.invalidateSelf();
  }
}

final credentialsProvider =
    AsyncNotifierProvider<CredentialsNotifier, Credentials>(
        CredentialsNotifier.new);

final ascClientProvider = Provider<AscClient?>((ref) {
  final c = ref.watch(credentialsProvider).value?.apple;
  if (c == null) return null;
  final client = AscClient(c, viewOnly: () => ref.read(viewOnlyProvider));
  ref.onDispose(client.close);
  return client;
});

final playClientProvider = Provider<PlayClient?>((ref) {
  final c = ref.watch(credentialsProvider).value?.google;
  if (c == null) return null;
  final client = PlayClient(c, viewOnly: () => ref.read(viewOnlyProvider));
  ref.onDispose(client.close);
  return client;
});

final msClientProvider = Provider<MsClient?>((ref) {
  final c = ref.watch(credentialsProvider).value?.microsoft;
  if (c == null) return null;
  final client = MsClient(c, viewOnly: () => ref.read(viewOnlyProvider));
  ref.onDispose(client.close);
  return client;
});

// ---------------------------------------------------------------- Tiendas

final appleAppsProvider = FutureProvider<List<AppleApp>>((ref) async {
  final asc = ref.watch(ascClientProvider);
  if (asc == null) return const [];
  return asc.listApps();
});

/// Apps de la cuenta de Partner Center (Microsoft Store).
final microsoftAppsProvider = FutureProvider<List<MicrosoftApp>>((ref) async {
  final ms = ref.watch(msClientProvider);
  if (ms == null) return const [];
  return ms.listApps();
});

/// Apps de la cuenta de Google Play (servicio de informes).
final googleAppsProvider = FutureProvider<List<GoogleApp>>((ref) async {
  final play = ref.watch(playClientProvider);
  if (play == null) return const [];
  return play.listApps();
});

/// Las apps de la cuenta de [store] como apps sin registrar (id vacío),
/// listas para unir con una registrada. Una tienda nueva solo añade aquí su
/// caso; el diálogo de unir no cambia.
final storeAppsProvider =
    FutureProvider.family<List<LinkedApp>, Store>((ref, store) async {
  switch (store) {
    case Store.apple:
      return [
        for (final a in await ref.watch(appleAppsProvider.future))
          LinkedApp(
              id: '', name: a.name, appleAppId: a.id, bundleId: a.bundleId)
      ];
    case Store.google:
      return [
        for (final g in await ref.watch(googleAppsProvider.future))
          LinkedApp(
              id: '',
              name: g.displayName.isEmpty ? g.packageName : g.displayName,
              googlePackage: g.packageName)
      ];
    case Store.microsoft:
      return [
        for (final m in await ref.watch(microsoftAppsProvider.future))
          LinkedApp(id: '', name: m.name, microsoftStoreId: m.id)
      ];
  }
});

final selectedAppIdProvider =
    NotifierProvider<ValueState<String?>, String?>(() => ValueState(null));

/// Cada incremento pide al shell abrir Ajustes › Cuentas (desde el Resumen).
final openAccountsRequestProvider =
    NotifierProvider<ValueState<int>, int>(() => ValueState(0));

/// Otra pantalla pide abrir «Textos» de la app abierta (p. ej. «Ir a Textos»
/// en Versiones). Cada petición suma uno; el marco de la app lo escucha.
final openTextsRequestProvider =
    NotifierProvider<ValueState<int>, int>(() => ValueState(0));

/// Qué abrir en «Capturas e imágenes»: el tipo de imagen, o un idioma en una
/// tienda. [serial] distingue una petición de la anterior.
class ScreenshotsRequest {
  const ScreenshotsRequest(this.serial, {this.kind, this.locale, this.store});
  final int serial;
  final String? kind;
  final String? locale;
  final Store? store;
}

/// Otra pantalla pide abrir «Capturas e imágenes» de la app abierta (las
/// filas de contenido de Versiones, lo pendiente del Resumen).
final openScreenshotsRequestProvider =
    NotifierProvider<ValueState<ScreenshotsRequest>, ScreenshotsRequest>(
        () => ValueState(const ScreenshotsRequest(0)));

/// Pide abrir «Capturas e imágenes», en [kind] o en [locale] de [store].
void openScreenshots(WidgetRef ref,
    {String? kind, String? locale, Store? store}) {
  final notifier = ref.read(openScreenshotsRequestProvider.notifier);
  notifier.value = ScreenshotsRequest(notifier.value.serial + 1,
      kind: kind, locale: locale, store: store);
}

/// Otra pantalla pide abrir «Versiones» de la app abierta (p. ej. «Abrir» en
/// lo pendiente del Resumen). Cada petición suma uno, como la de Textos.
final openVersionsRequestProvider =
    NotifierProvider<ValueState<int>, int>(() => ValueState(0));

/// Cada incremento dice que se vuelve al espacio de la app (desde Ajustes o
/// Historial): el Resumen, que sigue montado, cuenta como abierto otra vez.
final workspaceVisitProvider =
    NotifierProvider<ValueState<int>, int>(() => ValueState(0));

/// App abierta. Null: se ve la lista de apps.
final selectedAppProvider = Provider<LinkedApp?>((ref) {
  final local = ref.watch(localDataProvider).value;
  // Sin elección en esta sesión, la última recordada.
  final id = ref.watch(selectedAppIdProvider) ?? local?.lastAppId;
  for (final a in local?.apps ?? const <LinkedApp>[]) {
    if (a.id == id) return a;
  }
  return null;
});

/// Ficha de una app en cada tienda, en dos lecturas que no dependen una de
/// otra: cambiar la plataforma de App Store no relee Google Play, y cada
/// lectura de Google abre y cierra una edición (plan §7, riesgo 1).
///
/// Apple lleva la plataforma en la clave: null deja que el cliente elija la de
/// la app; con varias, la pantalla pide la que se ve. Solo rellena `apple` y
/// `appleError`.
typedef ListingKey = (String appId, String? platform);

/// Cuánto se guarda una lectura de Google Play (ficha, capturas) después de
/// salir de la pantalla. Cuesta consultas de una cuota diaria.
const kStoreReadCache = Duration(minutes: 10);

/// Mantiene vivo un proveedor autoDispose [d] más, aunque nadie lo mire.
void _keepFor(Ref ref, Duration d) {
  final link = ref.keepAlive();
  final timer = Timer(d, link.close);
  ref.onDispose(timer.cancel);
}

/// La app [appId], para leerla de [store]. Si su enlace a esa tienda cambia
/// (al unirla con otra, separarla o editarla), la lectura se repite sola; un
/// cambio en otra tienda no la repite, para no gastar cuota.
Future<LinkedApp?> _appIn(Ref ref, String appId, Store store,
    {String? Function(LinkedApp app)? id}) async {
  LinkedApp? find(LocalData? d) =>
      d?.apps.where((a) => a.id == appId).firstOrNull;
  // read, no watch: guardar la caché cambia localData y recargaría en bucle.
  await ref.read(localDataProvider.future);
  ref.watch(localDataProvider.select((d) {
    final app = find(d.value);
    return app == null ? null : (id?.call(app) ?? app.idIn(store),);
  }));
  return find(ref.read(localDataProvider).value);
}

final appleListingProvider = FutureProvider.autoDispose
    .family<ListingSnapshots, ListingKey>((ref, key) async {
  final (appId, platform) = key;
  final app = await _appIn(ref, appId, Store.apple);
  if (app == null) return const ListingSnapshots();
  return loadListingSnapshots(app,
      asc: ref.watch(ascClientProvider), applePlatform: platform);
});

/// Ficha de Google Play de una app. Una lectura correcta se guarda en la caché
/// local; un fallo la deja como está. Si la caché no se guarda, se devuelve
/// igual y el error va en `cacheError`. Solo rellena los campos de Google.
final googleListingProvider = FutureProvider.autoDispose
    .family<ListingSnapshots, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.google);
  if (app == null) return const ListingSnapshots();
  final r =
      await loadListingSnapshots(app, play: ref.watch(playClientProvider));
  if (r.googleError == null) _keepFor(ref, kStoreReadCache);
  final google = r.google;
  final readAt = r.googleReadAt;
  if (google != null && readAt != null) {
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert(
          (d) => withGoogleListingCache(d, appId, google, readAt));
    } on Exception catch (e) {
      // Las lecturas valen aunque no se pueda guardar la caché (CA-1).
      return ListingSnapshots(
        google: r.google,
        googleError: r.googleError,
        googleReadAt: r.googleReadAt,
        cacheError: e,
      );
    }
  }
  return r;
});

/// Ficha de Microsoft Store de una app (del envío en curso o del último
/// publicado). Solo rellena `microsoft` y `microsoftError`.
final microsoftListingProvider = FutureProvider.autoDispose
    .family<ListingSnapshots, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.microsoft);
  if (app == null) return const ListingSnapshots();
  return loadListingSnapshots(app, microsoft: ref.watch(msClientProvider));
});

/// Versiones de App Store de una app (gestion-de-versiones, fase 1). Solo
/// rellena `apple` y `appleError`.
final appleVersionsProvider = FutureProvider.autoDispose
    .family<ReleaseSnapshots, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.apple);
  if (app == null) return const ReleaseSnapshots();
  return loadReleaseSnapshots(app, asc: ref.watch(ascClientProvider));
});

/// Lanzamientos de Google Play de una app. Una lectura correcta se guarda en
/// la caché local para la CLI y el MCP; si no se puede guardar, se devuelve
/// igual con `cacheError`. Solo rellena los campos de Google.
final googleTracksProvider = FutureProvider.autoDispose
    .family<ReleaseSnapshots, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.google);
  if (app == null) return const ReleaseSnapshots();
  final r =
      await loadReleaseSnapshots(app, play: ref.watch(playClientProvider));
  final google = r.google;
  final readAt = r.googleReadAt;
  if (google != null && readAt != null) {
    try {
      await ref.read(localDataProvider.notifier).mutateOrRevert(
          (d) => withGoogleTracksCache(d, appId, google, readAt));
    } on Exception catch (e) {
      return ReleaseSnapshots(
        google: r.google,
        googleError: r.googleError,
        googleReadAt: r.googleReadAt,
        cacheError: e,
      );
    }
  }
  return r;
});

/// Con qué envía «Textos» sus cambios. Los tests lo sustituyen: nunca llega
/// a una tienda. Cada envío va a su propia tienda (`send` rechaza otras URLs).
typedef ListingSenders = ({
  ListingSender apple,
  ListingSender google,
  ListingSender microsoft,
});

final listingSendersProvider = Provider<ListingSenders>((ref) {
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);
  final ms = ref.watch(msClientProvider);
  return (
    apple: (w) async {
      if (asc == null) throw StateError('App Store sin cuenta conectada.');
      return asc.send(w);
    },
    google: (w) async {
      if (play == null) throw StateError('Google Play sin cuenta conectada.');
      return play.send(w);
    },
    microsoft: (w) async {
      if (ms == null) {
        throw StateError('Microsoft Store sin cuenta conectada.');
      }
      return ms.send(w);
    },
  );
});

class ProductsResult {
  final List<StoreProduct> products;

  /// Problems reading each store, translated where they are shown.
  final List<QueryIssue> appleIssues;
  final List<QueryIssue> googleIssues;
  const ProductsResult(this.products,
      {this.appleIssues = const [], this.googleIssues = const []});
}

/// Productos de la app seleccionada en las dos tiendas.
final productsProvider = FutureProvider<ProductsResult>((ref) async {
  final app = ref.watch(selectedAppProvider);
  if (app == null) return const ProductsResult([]);
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);
  final reader = PricingReader(asc: asc, play: play);
  final (apple, google) = await (
    app.appleAppId == null
        ? Future.value(null)
        : reader.listProducts(app, Store.apple),
    app.googlePackage?.isNotEmpty != true
        ? Future.value(null)
        : reader.listProducts(app, Store.google),
  ).wait;
  return ProductsResult(
    [...?apple?.products, ...?google?.products],
    appleIssues: apple?.issues ?? const [],
    googleIssues: google?.issues ?? const [],
  );
});

final selectedProductKeyProvider =
    NotifierProvider<ValueState<String?>, String?>(() => ValueState(null));

/// Producto elegido; al abrir la app, el último recordado.
final currentProductKeyProvider = Provider<String?>((ref) {
  final key = ref.watch(selectedProductKeyProvider);
  if (key != null || ref.watch(selectedAppIdProvider) != null) return key;
  return ref.watch(localDataProvider).value?.lastProductKey;
});

/// Elige app y producto en esta sesión y los recuerda para la próxima.
void selectAppAndProduct(WidgetRef ref, String? appId, String? productKey) {
  ref.read(selectedAppIdProvider.notifier).value = appId;
  ref.read(selectedProductKeyProvider.notifier).value = productKey;
  // Recordar es una comodidad: si el guardado falla, la sesión sigue igual.
  unawaited(ref
      .read(localDataProvider.notifier)
      .rememberSelection(appId, productKey)
      .catchError((_) {}));
}

/// Lecturas y limpieza que usa «Preparar versión» (gestion-de-versiones,
/// fase 2). Los tests lo sustituyen: nunca llega a una tienda.
typedef ReleaseOps = ({
  Future<List<AppleStoreVersion>> Function(String appId) appleVersions,
  Future<List<AppleBuildRef>> Function(
      String appId, String version, String platform) appleBuilds,
  Future<List<GoogleTrackRelease>> Function(
      String pkg, String editId, String track) googleTrack,
  Future<void> Function(String pkg, String editId) googleDeleteEdit,
  Future<String> Function(String pkg, String editId, GoogleBundleFile file,
      {void Function(int sent, int total)? onBytes}) googleUploadBundle,
  Future<GoogleBundleFile> Function(String path) inspectBundle,
});

final releaseOpsProvider = Provider<ReleaseOps>((ref) {
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);
  AscClient needAsc() =>
      asc ?? (throw StateError('App Store sin cuenta conectada.'));
  PlayClient needPlay() =>
      play ?? (throw StateError('Google Play sin cuenta conectada.'));
  return (
    appleVersions: (appId) => needAsc().listVersions(appId),
    appleBuilds: (appId, version, platform) =>
        needAsc().listBuilds(appId, version, platform),
    googleTrack: (pkg, editId, track) =>
        needPlay().readTrackInEdit(pkg, editId, track),
    googleDeleteEdit: (pkg, editId) => needPlay().deleteEdit(pkg, editId),
    googleUploadBundle: (pkg, editId, file, {onBytes}) =>
        needPlay().uploadBundle(pkg, editId, file, onBytes: onBytes),
    inspectBundle: inspectAab,
  );
});

/// Builds válidas de una versión de App Store: (appId, número, plataforma).
final appleBuildsProvider = FutureProvider.autoDispose
    .family<List<AppleBuildRef>, (String, String, String)>((ref, k) {
  final (appId, version, platform) = k;
  return ref.watch(releaseOpsProvider).appleBuilds(appId, version, platform);
});

/// Elige un Android App Bundle (.aab). Los tests lo sustituyen.
final bundleFilePickerProvider = Provider<Future<XFile?> Function()>(
    (ref) => () => openFile(acceptedTypeGroups: const [
          XTypeGroup(label: 'Android App Bundle', extensions: ['aab']),
        ]));

/// Elige un paquete de Windows (.msix, .msixbundle…). Los tests lo
/// sustituyen.
final msixFilePickerProvider = Provider<Future<XFile?> Function()>(
    (ref) => () => openFile(acceptedTypeGroups: const [
          XTypeGroup(label: 'MSIX', extensions: [
            'msix',
            'msixbundle',
            'msixupload',
            'appx',
            'appxbundle',
            'appxupload',
          ]),
        ]));

/// Envío en curso y último publicado de Microsoft Store de una app.
final microsoftSubmissionsProvider = FutureProvider.autoDispose
    .family<MicrosoftSubmissionPair?, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.microsoft);
  final id = app?.microsoftStoreId;
  final ms = ref.watch(msClientProvider);
  if (id == null || id.isEmpty || ms == null) return null;
  return readMicrosoftSubmissions(ms, id);
});

// ------------------------------------------------- Juegos (spec juegos)

/// Lecturas y escrituras de logros y leaderboards. Los tests lo sustituyen:
/// nunca llega a una tienda.
typedef GameServiceOps = ({
  Future<GameSnapshot> Function(String appleAppId) readApple,
  Future<GameSnapshot> Function(String projectId) readGoogle,

  /// Si la ficha pública dice que usa Game Center; null, sin publicar.
  Future<bool?> Function(String appleAppId) usesGameCenter,

  /// Dónde se puede añadir algo para revisión en App Store.
  Future<GameReviewTargets> Function(String appleAppId) readReviewTargets,
  GameOps ops,
});

final gameServiceOpsProvider = Provider<GameServiceOps>((ref) {
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);
  AscClient needAsc() =>
      asc ?? (throw StateError('App Store sin cuenta conectada.'));
  PlayClient needPlay() =>
      play ?? (throw StateError('Google Play sin cuenta conectada.'));
  return (
    readApple: (id) => GameCenterClient(needAsc()).readGames(id),
    readGoogle: (id) => PlayGamesClient(needPlay()).readGames(id),
    usesGameCenter: gameCenterInLookup,
    readReviewTargets: (id) =>
        GameCenterClient(needAsc()).readReviewTargets(id),
    ops: GameOps(
      apple: (w) => needAsc().send(w),
      google: (w) => needPlay().gamesCall(w.method, w.url, w.body),
      upload: (parts, bytes) => needAsc().uploadParts(parts, bytes),
      readLocales: (kind, id) =>
          GameCenterClient(needAsc()).readGameLocales(kind, id),
      readVersion: (kind, id) =>
          GameCenterClient(needAsc()).readGameVersion(kind, id),
    ),
  );
});

/// Lo de Game Center de una app. Null: no está en App Store o no hay cuenta.
final appleGamesProvider = FutureProvider.autoDispose
    .family<GameSnapshot?, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.apple);
  final id = app?.appleAppId;
  if (id == null || id.isEmpty) return null;
  final snap = await ref.watch(gameServiceOpsProvider).readApple(id);
  _keepFor(ref, kStoreReadCache);
  return snap;
});

/// Lo de Play Games de una app. Null: falta el ID de proyecto.
final googleGamesProvider = FutureProvider.autoDispose
    .family<GameSnapshot?, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.google, id: (a) => a.playGamesId);
  final id = app?.playGamesId;
  if (id == null || id.isEmpty) return null;
  final snap = await ref.watch(gameServiceOpsProvider).readGoogle(id);
  _keepFor(ref, kStoreReadCache);
  return snap;
});

/// Si la ficha pública de App Store dice que usa Game Center. Se pregunta
/// una vez por sesión; si no se puede saber, cuenta como que no.
final gameCenterLookupProvider =
    FutureProvider.family<bool, String>((ref, appleAppId) async {
  try {
    return await ref.watch(gameServiceOpsProvider).usesGameCenter(appleAppId) ??
        false;
  } catch (e) {
    // Solo decide si se ve la sección; se puede marcar a mano en la app.
    deskLogger('app').info('Game Center: $e');
    return false;
  }
});

/// Si la app enseña «Juegos»: marcada como juego, con ID de Play Games o con
/// Game Center en su ficha pública.
final usesGamesProvider = Provider.family<bool, String>((ref, appId) {
  final app = ref.watch(localDataProvider
      .select((d) => d.value?.apps.where((a) => a.id == appId).firstOrNull));
  if (app == null) return false;
  if (app.isGame || (app.playGamesId ?? '').isNotEmpty) return true;
  final apple = app.appleAppId;
  if (apple == null || apple.isEmpty) return false;
  return ref.watch(gameCenterLookupProvider(apple)).value ?? false;
});

/// Lo pendiente del Resumen pide abrir Juegos.
final openGamesRequestProvider =
    NotifierProvider<ValueState<int>, int>(() => ValueState(0));

/// Guarda el ZIP de logros. Devuelve la ruta, o null si se cancela.
final gameZipSaverProvider =
    Provider<Future<String?> Function(String name, Uint8List bytes)>(
        (ref) => (name, bytes) async {
              final loc = await getSaveLocation(
                suggestedName: name,
                acceptedTypeGroups: [
                  if (name.split('.').last case final ext)
                    XTypeGroup(label: ext.toUpperCase(), extensions: [ext])
                ],
              );
              if (loc == null) return null;
              await File(loc.path).writeAsBytes(bytes, flush: true);
              return loc.path;
            });

/// Elige el CSV de logros con sus iconos, o un ZIP con todo.
final gameFilePickerProvider = Provider<Future<List<XFile>> Function()>(
    (ref) => () => openFiles(acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV / ZIP / PNG / JPEG', extensions: [
            'csv',
            'zip',
            'png',
            'jpg',
            'jpeg'
          ], uniformTypeIdentifiers: [
            'public.comma-separated-values-text',
            'public.zip-archive',
            'public.png',
            'public.jpeg'
          ]),
        ]));

// ---------------------- Páginas personalizadas (spec paginas-personalizadas)

/// Lecturas y envíos de páginas personalizadas; null sin cuenta de App Store.
/// Los tests lo sustituyen: nunca llega a una tienda.
final customPagesStoreProvider = Provider<ApplePagesStore?>((ref) {
  final asc = ref.watch(ascClientProvider);
  return asc == null ? null : CustomPagesClient(asc);
});

ApplePagesStore _pagesStore(Ref ref) =>
    ref.watch(customPagesStoreProvider) ??
    (throw StateError('App Store sin cuenta conectada.'));

/// Las páginas personalizadas de una app, con sus versiones.
final customPagesProvider = FutureProvider.autoDispose
    .family<List<CustomPage>, String>((ref, appId) async {
  final id = (await _appIn(ref, appId, Store.apple))?.appleAppId;
  if (id == null || id.isEmpty) return const [];
  final pages = await _pagesStore(ref).readPages(id);
  _keepFor(ref, kStoreReadCache);
  return pages;
});

/// Los idiomas de una versión de página, con capturas y palabras clave.
final pageContentProvider = FutureProvider.autoDispose
    .family<PageContent, String>((ref, versionId) async {
  final content = await _pagesStore(ref).readContent(versionId);
  _keepFor(ref, kStoreReadCache);
  return content;
});

/// Los tamaños de captura que admite una página.
final pageShotGroupsProvider =
    FutureProvider.autoDispose<List<AppleShotGroup>>((ref) async {
  final groups = await _pagesStore(ref).readPageShotGroups();
  _keepFor(ref, kStoreReadCache);
  return groups;
});

/// Las palabras clave de una app en un idioma: (id de App Store, idioma).
final appKeywordsProvider = FutureProvider.autoDispose
    .family<List<String>, (String, String)>(
        (ref, k) => _pagesStore(ref).readAppKeywords(k.$1, k.$2));

/// Lo pendiente del Resumen pide abrir Páginas.
final openPagesRequestProvider =
    NotifierProvider<ValueState<int>, int>(() => ValueState(0));

// ------------------------------------------------- Capturas (fase 5)

/// Biblioteca de imágenes de capturas. Los tests la apuntan a otra carpeta.
final shotLibraryProvider = Provider<ShotLibrary>((ref) => ShotLibrary());

/// Elige imágenes PNG o JPEG. Los tests lo sustituyen.
final shotFilePickerProvider = Provider<Future<List<XFile>> Function()>(
    (ref) => () => openFiles(acceptedTypeGroups: const [
          XTypeGroup(
              label: 'PNG / JPEG',
              extensions: ['png', 'jpg', 'jpeg'],
              uniformTypeIdentifiers: ['public.png', 'public.jpeg']),
        ]));

/// Elige la carpeta de «Importar borrador». Los tests lo sustituyen.
final importFolderPickerProvider =
    Provider<Future<String?> Function()>((ref) => () => getDirectoryPath());

/// Lecturas y escrituras de capturas. Los tests lo sustituyen: nunca llega
/// a una tienda.
typedef ScreenshotOps = ({
  Future<AppleShotsState?> Function(
      String appleAppId, String? platform) readApple,
  Future<GoogleShotsSnapshot> Function(
      String pkg, List<(String, String)> slots) readGoogle,
  AppleShotOps Function(String appleAppId) apple,
  GoogleShotOps Function(String pkg) google,
});

final screenshotOpsProvider = Provider<ScreenshotOps>((ref) {
  final asc = ref.watch(ascClientProvider);
  final play = ref.watch(playClientProvider);
  AscClient needAsc() =>
      asc ?? (throw StateError('App Store sin cuenta conectada.'));
  PlayClient needPlay() =>
      play ?? (throw StateError('Google Play sin cuenta conectada.'));
  return (
    readApple: (appId, platform) => loadAppleShotsState(
          listing: () => needAsc().readListing(appId, platform: platform),
          groups: () => needAsc().readShotGroups(),
          placements: (id) => needAsc().readPlacements(id),
        ),
    readGoogle: (pkg, slots) => needPlay().readShotSlots(pkg, slots),
    apple: (appId) => AppleShotOps(
          libraryId: () => needAsc().assetLibraryId(appId),
          send: (w) => needAsc().send(w),
          upload: (ops, bytes) => needAsc().uploadParts(ops, bytes),
          readAsset: (id) => needAsc().readLibraryImage(id),
          readPlacements: (id) => needAsc().readPlacements(id),
        ),
    google: (pkg) => GoogleShotOps(
          send: (w) => needPlay().send(w),
          list: (e, lang, type) =>
              needPlay().listShotsInEdit(pkg, e, lang, type),
          upload: (e, lang, type, bytes, mime) =>
              needPlay().uploadShot(pkg, e, lang, type, bytes, mime),
          deleteEdit: (e) => needPlay().deleteEdit(pkg, e),
        ),
  );
});

/// Capturas de App Store de una app: (appId, plataforma). null: la app no
/// tiene versión en App Store.
final appleShotsProvider = FutureProvider.autoDispose
    .family<AppleShotsState?, (String, String?)>((ref, k) async {
  final (appId, platform) = k;
  final app = await _appIn(ref, appId, Store.apple);
  final appleId = app?.appleAppId;
  if (appleId == null) return null;
  return ref.watch(screenshotOpsProvider).readApple(appleId, platform);
});

/// Capturas de la ficha de Google Play, en los idiomas de la ficha. Lee
/// solo las ranuras que hacen falta ([readGoogleListingShots]) y guarda la
/// lectura [kStoreReadCache] aunque se salga de la pantalla: cada ranura es
/// una consulta a la cuota diaria de Google. «Recargar» la vuelve a pedir.
final googleShotsProvider = FutureProvider.autoDispose
    .family<GoogleShotsSnapshot?, String>((ref, appId) async {
  final app = await _appIn(ref, appId, Store.google);
  final pkg = app?.googlePackage;
  if (pkg == null || pkg.isEmpty) return null;
  final listing = await ref.watch(googleListingProvider(appId).future);
  final err = listing.googleError;
  if (err != null) throw err;
  final langs = listing.google?.locales.keys.toList() ?? const <String>[];
  // read, no watch: editar el borrador no tiene que volver a leer Google.
  final draft =
      (await ref.read(localDataProvider.future)).screenshots[appId]?.draft;
  final ops = ref.watch(screenshotOpsProvider);
  final snap = await readGoogleListingShots(
    read: (slots) => ops.readGoogle(pkg, slots),
    languages: langs,
    defaultLanguage: listing.google?.defaultLanguage,
    draft: draft?.keys ?? const [],
  );
  _keepFor(ref, kStoreReadCache);
  return snap;
});

/// Fuente pública de tipos de cambio para Ajustes › PPP (sin clave).
final exchangeRateSourceProvider =
    Provider<ExchangeRateSource>((ref) => ExchangeRateApiClient());

/// Fuente pública de índices de nivel de precios para Ajustes › PPP.
final priceLevelSourceProvider =
    Provider<PriceLevelSource>((ref) => WorldBankClient());
