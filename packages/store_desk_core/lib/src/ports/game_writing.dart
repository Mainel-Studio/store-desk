import '../core/game_services.dart';
import '../core/models.dart';
import '../core/screenshots.dart';

// Puertos de la escritura de logros y leaderboards. El dominio decide qué
// cambia y en qué orden; cada tienda sabe cómo se pide. Aquí solo se
// construyen peticiones: enviarlas es cosa de quien aplica. Se puede añadir a
// un borrador de envío, pero no hay ninguna para enviarlo a revisión ni para
// publicar.

/// Las peticiones de Game Center.
abstract interface class AppleGameRequests {
  /// Crea el elemento con una primera versión vacía. [data] lleva todos los
  /// datos.
  WriteRequest createItem(GameItemKind kind, String ownerType, String ownerId,
      Map<GameField, String> data);

  /// Cambia solo los datos de [data].
  WriteRequest patchItem(
      GameItemKind kind, String id, Map<GameField, String> data);
  WriteRequest createVersion(GameItemKind kind, String itemId);
  WriteRequest createLocale(GameItemKind kind, String versionId, String locale,
      Map<GameField, String> texts);
  WriteRequest patchLocale(
      GameItemKind kind, String localeId, Map<GameField, String> texts);
  WriteRequest reserveImage(
      GameItemKind kind, String localeId, String fileName, int fileSize);
  List<UploadOperation> uploadOperationsOf(Map<String, dynamic> response);
  WriteRequest commitImage(GameItemKind kind, String imageId);
  WriteRequest deleteImage(GameItemKind kind, String imageId);

  /// Deja los elementos de [kind] en este orden. Lleva todos los ids.
  WriteRequest setOrder(
      GameItemKind kind, String ownerType, String ownerId, List<String> ids);

  /// Deja en el grupo exactamente estos leaderboards, en este orden.
  WriteRequest setMembers(String setId, List<String> leaderboardIds);

  /// Crea un borrador de envío vacío para una plataforma. No lo envía.
  WriteRequest createReviewDraft(String appId, String platform);

  /// Añade una versión a un borrador de envío.
  WriteRequest addToReviewDraft(
      GameItemKind kind, String draftId, String versionId);
}

/// Las peticiones de Play Games. Todas escriben el borrador.
abstract interface class GoogleGameRequests {
  WriteRequest createItem(GameItemKind kind, String projectId, GameView view);

  /// `update` sustituye el recurso entero: sale de lo leído más los cambios.
  WriteRequest updateItem(GameItemKind kind, GameView view);
}

/// Las peticiones de juegos de cada tienda.
class GameRequests {
  const GameRequests({required this.apple, required this.google});
  final AppleGameRequests apple;
  final GoogleGameRequests google;
}
