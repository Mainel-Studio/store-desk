import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:store_desk_core/store_desk_core.dart'
    show PricingReader, StoreProducts;

import 'core/keychain.dart';
import 'data/apple/asc_client.dart';
import 'data/google/play_client.dart';
import 'data/local/local_store.dart';
import 'domain/models.dart';

// ------------------------------------------------------------ Datos locales

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

class LocalDataNotifier extends AsyncNotifier<LocalData> {
  @override
  Future<LocalData> build() => ref.read(localStoreProvider).load();

  /// Guardados en fila: dos `save` a la vez comparten el archivo temporal y
  /// el segundo fallaría al renombrarlo.
  Future<void> _lastSave = Future.value();

  Future<void> mutate(LocalData Function(LocalData) change) async {
    final current = state.valueOrNull ?? const LocalData();
    final next = change(current);
    state = AsyncData(next);
    final save = _lastSave
        .catchError((_) {})
        .then((_) => ref.read(localStoreProvider).save(next));
    _lastSave = save;
    await save;
  }

  Future<void> upsertApp(LinkedApp app) => mutate((d) {
        final list = [...d.apps];
        final i = list.indexWhere((a) => a.id == app.id);
        if (i >= 0) {
          list[i] = app;
        } else {
          list.add(app);
        }
        return d.copyWith(apps: list);
      });

  Future<void> deleteApp(String id) =>
      mutate((d) => d.copyWith(apps: d.apps.where((a) => a.id != id).toList()));

  /// Guarda la app y el producto elegidos para restaurarlos al abrir.
  Future<void> rememberSelection(String? appId, String? productKey) =>
      mutate((d) => d.withSelection(appId, productKey));

  /// Regla: el registro de un descuento de Apple se guarda SOLO tras enviar con
  /// éxito su plan de creación; se olvida tras una retirada correcta, o a mano
  /// por la persona cuando quedó obsoleto.
  Future<void> addAppleDiscount(AppleDiscountRecord r) =>
      mutate((d) => d.copyWith(appleDiscounts: [...d.appleDiscounts, r]));

  Future<void> forgetAppleDiscount(AppleDiscountRecord r) {
    bool same(AppleDiscountRecord x) =>
        x.iapId == r.iapId &&
        x.startDate == r.startDate &&
        x.endDate == r.endDate &&
        x.createdAt == r.createdAt;
    return mutate((d) => d.copyWith(
        appleDiscounts: d.appleDiscounts.where((x) => !same(x)).toList()));
  }

  Future<void> addHistory(HistoryEntry e) =>
      mutate((d) => d.copyWith(history: [e, ...d.history].take(500).toList()));
}

final localDataProvider =
    AsyncNotifierProvider<LocalDataNotifier, LocalData>(LocalDataNotifier.new);

// ------------------------------------------------------------- Credenciales

class Credentials {
  final AppleCredentials? apple;
  final GoogleCredentials? google;
  final String? googleJson;
  const Credentials({this.apple, this.google, this.googleJson});
}

class CredentialsNotifier extends AsyncNotifier<Credentials> {
  static const _keychain = MethodChannel('store_desk/keychain');

  static Future<void> _writeCredential(String account, String value) =>
      _keychain
          .invokeMethod<void>('write', {'account': account, 'value': value});

  static const _aIssuer = 'apple.issuer';
  static const _aKeyId = 'apple.keyId';
  static const _aPem = 'apple.p8';
  static const _gJson = 'google.serviceAccount';

  @override
  Future<Credentials> build() async {
    final issuer = await Keychain.read(_aIssuer);
    final keyId = await Keychain.read(_aKeyId);
    final pem = await Keychain.read(_aPem);
    final gJson = await Keychain.read(_gJson);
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
    );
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
    await Keychain.delete(_aIssuer);
    await Keychain.delete(_aKeyId);
    await Keychain.delete(_aPem);
    ref.invalidateSelf();
  }

  Future<void> clearGoogle() async {
    await Keychain.delete(_gJson);
    ref.invalidateSelf();
  }
}

final credentialsProvider =
    AsyncNotifierProvider<CredentialsNotifier, Credentials>(
        CredentialsNotifier.new);

final ascClientProvider = Provider<AscClient?>((ref) {
  final c = ref.watch(credentialsProvider).valueOrNull?.apple;
  if (c == null) return null;
  final client = AscClient(c);
  ref.onDispose(client.close);
  return client;
});

final playClientProvider = Provider<PlayClient?>((ref) {
  final c = ref.watch(credentialsProvider).valueOrNull?.google;
  if (c == null) return null;
  final client = PlayClient(c);
  ref.onDispose(client.close);
  return client;
});

// ---------------------------------------------------------------- Tiendas

final appleAppsProvider = FutureProvider<List<AppleApp>>((ref) async {
  final asc = ref.watch(ascClientProvider);
  if (asc == null) return const [];
  return asc.listApps();
});

/// Apps de la cuenta de Google Play (servicio de informes).
final googleAppsProvider = FutureProvider<List<GoogleApp>>((ref) async {
  final play = ref.watch(playClientProvider);
  if (play == null) return const [];
  return play.listApps();
});

final selectedAppIdProvider = StateProvider<String?>((ref) => null);

/// App abierta. Null: se ve la lista de apps.
final selectedAppProvider = Provider<LinkedApp?>((ref) {
  final local = ref.watch(localDataProvider).valueOrNull;
  // Sin elección en esta sesión, la última recordada.
  final id = ref.watch(selectedAppIdProvider) ?? local?.lastAppId;
  for (final a in local?.apps ?? const <LinkedApp>[]) {
    if (a.id == id) return a;
  }
  return null;
});

class ProductsResult {
  final List<StoreProduct> products;
  final String? appleError;
  final String? googleError;
  const ProductsResult(this.products, {this.appleError, this.googleError});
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
  String? issueText(StoreProducts? result) {
    final issues = result?.issues;
    return issues == null || issues.isEmpty
        ? null
        : issues.map((issue) => issue.message).join('\n');
  }

  return ProductsResult(
    [...?apple?.products, ...?google?.products],
    appleError: issueText(apple),
    googleError: issueText(google),
  );
});

final selectedProductKeyProvider = StateProvider<String?>((ref) => null);

/// Producto elegido; al abrir la app, el último recordado.
final currentProductKeyProvider = Provider<String?>((ref) {
  final key = ref.watch(selectedProductKeyProvider);
  if (key != null || ref.watch(selectedAppIdProvider) != null) return key;
  return ref.watch(localDataProvider).valueOrNull?.lastProductKey;
});

/// Elige app y producto en esta sesión y los recuerda para la próxima.
void selectAppAndProduct(WidgetRef ref, String? appId, String? productKey) {
  ref.read(selectedAppIdProvider.notifier).state = appId;
  ref.read(selectedProductKeyProvider.notifier).state = productKey;
  // Recordar es una comodidad: si el guardado falla, la sesión sigue igual.
  unawaited(ref
      .read(localDataProvider.notifier)
      .rememberSelection(appId, productKey)
      .catchError((_) {}));
}
