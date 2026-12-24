import '../core/game_services.dart';
import '../core/models.dart';
import '../core/screenshots.dart';
import '../data/apple/asc_client.dart';
import '../data/apple/game_center_client.dart';
import '../data/google/play_games_client.dart';
import '../ports/game_writing.dart';

/// Las peticiones de Game Center.
class AscGameRequests implements AppleGameRequests {
  const AscGameRequests();

  @override
  WriteRequest createItem(GameItemKind kind, String ownerType, String ownerId,
          Map<GameField, String> data) =>
      GameCenterClient.createItemRequest(kind, ownerType, ownerId, data);

  @override
  WriteRequest patchItem(
          GameItemKind kind, String id, Map<GameField, String> data) =>
      GameCenterClient.patchItemRequest(kind, id, data);

  @override
  WriteRequest createVersion(GameItemKind kind, String itemId) =>
      GameCenterClient.createVersionRequest(kind, itemId);

  @override
  WriteRequest createLocale(GameItemKind kind, String versionId, String locale,
          Map<GameField, String> texts) =>
      GameCenterClient.createLocaleRequest(kind, versionId, locale, texts);

  @override
  WriteRequest patchLocale(
          GameItemKind kind, String localeId, Map<GameField, String> texts) =>
      GameCenterClient.patchLocaleRequest(kind, localeId, texts);

  @override
  WriteRequest reserveImage(
          GameItemKind kind, String localeId, String fileName, int fileSize) =>
      GameCenterClient.reserveImageRequest(kind, localeId, fileName, fileSize);

  @override
  List<UploadOperation> uploadOperationsOf(Map<String, dynamic> response) =>
      AscClient.uploadOperationsOf(response);

  @override
  WriteRequest commitImage(GameItemKind kind, String imageId) =>
      GameCenterClient.commitImageRequest(kind, imageId);

  @override
  WriteRequest deleteImage(GameItemKind kind, String imageId) =>
      GameCenterClient.deleteImageRequest(kind, imageId);

  @override
  WriteRequest setOrder(GameItemKind kind, String ownerType, String ownerId,
          List<String> ids) =>
      GameCenterClient.setOrderRequest(kind, ownerType, ownerId, ids);

  @override
  WriteRequest createReviewDraft(String appId, String platform) =>
      GameCenterClient.createReviewDraftRequest(appId, platform);

  @override
  WriteRequest addToReviewDraft(
          GameItemKind kind, String draftId, String versionId) =>
      GameCenterClient.addToReviewDraftRequest(kind, draftId, versionId);

  @override
  WriteRequest setMembers(String setId, List<String> leaderboardIds) =>
      GameCenterClient.setMembersRequest(setId, leaderboardIds);
}

/// Las peticiones de Play Games.
class PlayGameRequests implements GoogleGameRequests {
  const PlayGameRequests();

  @override
  WriteRequest createItem(GameItemKind kind, String projectId, GameView view) =>
      PlayGamesClient.createItemRequest(kind, projectId, view);

  @override
  WriteRequest updateItem(GameItemKind kind, GameView view) =>
      PlayGamesClient.updateItemRequest(kind, view);
}

/// Las peticiones de juegos de las tiendas que hay.
const kGameRequests = GameRequests(
  apple: AscGameRequests(),
  google: PlayGameRequests(),
);
