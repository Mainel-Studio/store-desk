import 'package:flutter_test/flutter_test.dart';
import 'package:store_desk_core/store_desk_core.dart';

import '../support/games_support.dart';

// Llevar un logro de una tienda a la otra (spec juegos).

void main() {
  test('los idiomas se traducen al código de la otra tienda', () {
    expect(gameLocaleFor(Store.google, 'en-US'), 'en-US');
    expect(gameLocaleFor(Store.google, 'zh-Hans'), 'zh-CN');
    expect(gameLocaleFor(Store.apple, 'zh-TW'), 'zh-Hant');
    expect(gameLocaleFor(Store.apple, 'es-419'), 'es-MX');
    expect(gameLocaleFor(Store.google, 'xx-YY'), isNull);
  });

  test('el id sale del nombre y no repite', () {
    const app = LinkedApp(id: 'a', name: 'A', bundleId: 'com.x');
    expect(suggestGameId(app, '¡Año Épico!', const []), 'com.x.ano_epico');
    expect(suggestGameId(app, 'Win', const ['com.x.win']), 'com.x.win_2');
    expect(suggestGameId(app, '勝つ', const []), 'com.x.item');
  });

  test('de Google a App Store: queda listo salvo por el icono', () {
    final g = googleAchievement('G', 'Win', points: 25);
    final item = copyGameItem(GameView(g.key, g, null), Store.apple,
        vendorId: 'com.x.win');
    const key = GameItemKey(Store.apple, GameItemKind.achievement, 'new-1');
    final v = GameView(key, null, item);
    expect(v.title, 'Win');
    expect(v.value(GameField.points), '25');
    expect(v.text('en-US', GameField.description), 'Do Win');
    // Google no tiene la de «conseguido»: se parte de la otra.
    expect(v.text('en-US', GameField.earned), 'Do Win');
    expect(gameProblems(v, [v], GameDraft(items: {key: item})), isEmpty);
  });

  test('de App Store a Google: los puntos que Google no admite se avisan', () {
    final a = appleAchievement('a', 'Win', points: 7);
    final item =
        copyGameItem(GameView(a.key, a, null), Store.google, vendorId: '');
    const key = GameItemKey(Store.google, GameItemKind.achievement, 'new-1');
    final v = GameView(key, null, item);
    expect(v.text('en-US', GameField.name), 'Win');
    expect(item.texts.keys.map((k) => k.$2), isNot(contains(GameField.earned)));
    expect(
        gameProblems(v, [v], GameDraft(items: {key: item})).map((p) => p.issue),
        [GameIssue.pointsStep]);
  });
}
