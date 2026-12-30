import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es')
  ];

  /// No description provided for @appearance.
  ///
  /// In es, this message translates to:
  /// **'Apariencia'**
  String get appearance;

  /// No description provided for @appearanceSaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la apariencia. Elige un tema para reintentar.'**
  String get appearanceSaveError;

  /// No description provided for @themeSystem.
  ///
  /// In es, this message translates to:
  /// **'Sistema'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In es, this message translates to:
  /// **'Claro'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In es, this message translates to:
  /// **'Oscuro'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In es, this message translates to:
  /// **'Sistema'**
  String get languageSystem;

  /// No description provided for @languageSaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el idioma. Elige uno para reintentar.'**
  String get languageSaveError;

  /// No description provided for @expandSidebar.
  ///
  /// In es, this message translates to:
  /// **'Expandir barra lateral'**
  String get expandSidebar;

  /// No description provided for @collapseSidebar.
  ///
  /// In es, this message translates to:
  /// **'Contraer barra lateral'**
  String get collapseSidebar;

  /// No description provided for @noMatchingRegions.
  ///
  /// In es, this message translates to:
  /// **'No hay territorios que coincidan con los filtros.'**
  String get noMatchingRegions;

  /// No description provided for @changedPrice.
  ///
  /// In es, this message translates to:
  /// **'Precio modificado: {value}'**
  String changedPrice(String value);

  /// No description provided for @navApps.
  ///
  /// In es, this message translates to:
  /// **'Apps'**
  String get navApps;

  /// No description provided for @navHistory.
  ///
  /// In es, this message translates to:
  /// **'Historial'**
  String get navHistory;

  /// No description provided for @navPricing.
  ///
  /// In es, this message translates to:
  /// **'Precios'**
  String get navPricing;

  /// No description provided for @navTexts.
  ///
  /// In es, this message translates to:
  /// **'Textos'**
  String get navTexts;

  /// No description provided for @allApps.
  ///
  /// In es, this message translates to:
  /// **'Todas las apps'**
  String get allApps;

  /// No description provided for @appCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 app} other{{count} apps}}'**
  String appCount(int count);

  /// No description provided for @switchApp.
  ///
  /// In es, this message translates to:
  /// **'Cambiar de app'**
  String get switchApp;

  /// No description provided for @connected.
  ///
  /// In es, this message translates to:
  /// **'Conectada'**
  String get connected;

  /// No description provided for @notConnected.
  ///
  /// In es, this message translates to:
  /// **'Sin conectar'**
  String get notConnected;

  /// No description provided for @accountFailing.
  ///
  /// In es, this message translates to:
  /// **'Con error'**
  String get accountFailing;

  /// No description provided for @storeConnectionTooltip.
  ///
  /// In es, this message translates to:
  /// **'{store}: {connected, select, true{conectada} other{sin conectar}}'**
  String storeConnectionTooltip(String store, String connected);

  /// No description provided for @openStoreAccounts.
  ///
  /// In es, this message translates to:
  /// **'Abrir cuentas de las tiendas'**
  String get openStoreAccounts;

  /// No description provided for @settingsShortcut.
  ///
  /// In es, this message translates to:
  /// **'Ajustes (⌘,)'**
  String get settingsShortcut;

  /// No description provided for @settings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settings;

  /// No description provided for @aboutVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutDescription.
  ///
  /// In es, this message translates to:
  /// **'Precios, textos, capturas y versiones de tus apps en App Store y Google Play.'**
  String get aboutDescription;

  /// No description provided for @aboutCopyright.
  ///
  /// In es, this message translates to:
  /// **'© 2026 Mainel Studio. Licencia GPL-3.0.'**
  String get aboutCopyright;

  /// No description provided for @about.
  ///
  /// In es, this message translates to:
  /// **'Acerca de'**
  String get about;

  /// No description provided for @aboutTitle.
  ///
  /// In es, this message translates to:
  /// **'Acerca de'**
  String get aboutTitle;

  /// No description provided for @aboutSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Quién hace Store Desk, su código y cómo participar.'**
  String get aboutSubtitle;

  /// No description provided for @aboutOpenInBrowser.
  ///
  /// In es, this message translates to:
  /// **'Abrir en el navegador'**
  String get aboutOpenInBrowser;

  /// No description provided for @aboutStudioBody.
  ///
  /// In es, this message translates to:
  /// **'Store Desk lo hace Mainel Studio, un estudio independiente de juegos y apps para móvil. Nació para gestionar nuestras propias apps en las tiendas.'**
  String get aboutStudioBody;

  /// No description provided for @aboutSiteTitle.
  ///
  /// In es, this message translates to:
  /// **'Web de Mainel Studio'**
  String get aboutSiteTitle;

  /// No description provided for @aboutOpenSourceTitle.
  ///
  /// In es, this message translates to:
  /// **'Código abierto'**
  String get aboutOpenSourceTitle;

  /// No description provided for @aboutOpenSourceBody.
  ///
  /// In es, this message translates to:
  /// **'Store Desk es software libre con licencia GPL-3.0: puedes leer el código, compilarlo y modificarlo.'**
  String get aboutOpenSourceBody;

  /// No description provided for @aboutRepoTitle.
  ///
  /// In es, this message translates to:
  /// **'Código fuente'**
  String get aboutRepoTitle;

  /// No description provided for @aboutLicenseTitle.
  ///
  /// In es, this message translates to:
  /// **'Licencia GPL-3.0'**
  String get aboutLicenseTitle;

  /// No description provided for @aboutLicenseSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Qué puedes hacer con el código'**
  String get aboutLicenseSubtitle;

  /// No description provided for @aboutLicenses.
  ///
  /// In es, this message translates to:
  /// **'Licencias de terceros'**
  String get aboutLicenses;

  /// No description provided for @aboutLicensesSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Paquetes y fuentes que usa Store Desk'**
  String get aboutLicensesSubtitle;

  /// No description provided for @aboutCommunityTitle.
  ///
  /// In es, this message translates to:
  /// **'Errores y comunidad'**
  String get aboutCommunityTitle;

  /// No description provided for @aboutCommunityBody.
  ///
  /// In es, this message translates to:
  /// **'Al informar de un error, indica la versión de Store Desk, el sistema y los pasos para reproducirlo. No compartas claves, JSON de cuentas de servicio ni datos reales de tus apps.'**
  String get aboutCommunityBody;

  /// No description provided for @aboutReportBug.
  ///
  /// In es, this message translates to:
  /// **'Informar de un error'**
  String get aboutReportBug;

  /// No description provided for @aboutReportBugSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Abre una issue en GitHub'**
  String get aboutReportBugSubtitle;

  /// No description provided for @aboutIssues.
  ///
  /// In es, this message translates to:
  /// **'Issues abiertas'**
  String get aboutIssues;

  /// No description provided for @aboutIssuesSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Mira si alguien ya lo ha contado'**
  String get aboutIssuesSubtitle;

  /// No description provided for @aboutDiscussions.
  ///
  /// In es, this message translates to:
  /// **'Comunidad'**
  String get aboutDiscussions;

  /// No description provided for @aboutDiscussionsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Preguntas, ideas y propuestas en GitHub Discussions'**
  String get aboutDiscussionsSubtitle;

  /// No description provided for @aboutSecurity.
  ///
  /// In es, this message translates to:
  /// **'Informar de una vulnerabilidad'**
  String get aboutSecurity;

  /// No description provided for @aboutSecuritySubtitle.
  ///
  /// In es, this message translates to:
  /// **'En privado, nunca en una issue pública'**
  String get aboutSecuritySubtitle;

  /// No description provided for @aboutContributeTitle.
  ///
  /// In es, this message translates to:
  /// **'Cómo contribuir'**
  String get aboutContributeTitle;

  /// No description provided for @aboutContributeStep1.
  ///
  /// In es, this message translates to:
  /// **'Abre una issue o una discusión para comentar el cambio antes de programarlo.'**
  String get aboutContributeStep1;

  /// No description provided for @aboutContributeStep2.
  ///
  /// In es, this message translates to:
  /// **'Haz un fork, crea una rama y envía un pull request con sus tests.'**
  String get aboutContributeStep2;

  /// No description provided for @aboutContributeStep3.
  ///
  /// In es, this message translates to:
  /// **'En tu primer pull request, firma el acuerdo de contribución (CLA) que te pide el bot.'**
  String get aboutContributeStep3;

  /// No description provided for @aboutContributeAlso.
  ///
  /// In es, this message translates to:
  /// **'También ayuda traducir textos, mejorar la ayuda o contarnos qué echas en falta.'**
  String get aboutContributeAlso;

  /// No description provided for @aboutContributeGuide.
  ///
  /// In es, this message translates to:
  /// **'Guía para contribuir'**
  String get aboutContributeGuide;

  /// No description provided for @aboutContributeGuideSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Cómo preparar el entorno y pasar los tests'**
  String get aboutContributeGuideSubtitle;

  /// No description provided for @aboutThanksTitle.
  ///
  /// In es, this message translates to:
  /// **'Gracias por usar Store Desk'**
  String get aboutThanksTitle;

  /// No description provided for @aboutThanksBody.
  ///
  /// In es, this message translates to:
  /// **'Si Store Desk te ahorra tiempo, la mejor forma de darnos las gracias es probar nuestros juegos y apps, y dejarnos una valoración en la tienda.'**
  String get aboutThanksBody;

  /// No description provided for @aboutGames.
  ///
  /// In es, this message translates to:
  /// **'Nuestros juegos'**
  String get aboutGames;

  /// No description provided for @aboutGamesSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Juegos de puzles para iOS y Android'**
  String get aboutGamesSubtitle;

  /// No description provided for @aboutApps.
  ///
  /// In es, this message translates to:
  /// **'Nuestras apps'**
  String get aboutApps;

  /// No description provided for @aboutAppsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Todas las apps de Mainel Studio'**
  String get aboutAppsSubtitle;

  /// No description provided for @kindApp.
  ///
  /// In es, this message translates to:
  /// **'App'**
  String get kindApp;

  /// No description provided for @kindIap.
  ///
  /// In es, this message translates to:
  /// **'Producto'**
  String get kindIap;

  /// No description provided for @kindSubscription.
  ///
  /// In es, this message translates to:
  /// **'Suscripción'**
  String get kindSubscription;

  /// No description provided for @cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @splitStoreTitle.
  ///
  /// In es, this message translates to:
  /// **'Separar {store}'**
  String splitStoreTitle(String store);

  /// No description provided for @splitStoreBody.
  ///
  /// In es, this message translates to:
  /// **'Quedarán dos apps: esta con {rest} y una nueva con {store}. Los precios base y los borradores de {store} se van con la nueva.'**
  String splitStoreBody(String rest, String store);

  /// No description provided for @splitStore.
  ///
  /// In es, this message translates to:
  /// **'Separar {store}…'**
  String splitStore(String store);

  /// No description provided for @split.
  ///
  /// In es, this message translates to:
  /// **'Separar'**
  String get split;

  /// No description provided for @removeAppTitle.
  ///
  /// In es, this message translates to:
  /// **'Quitar «{name}»'**
  String removeAppTitle(String name);

  /// No description provided for @removeAppBody.
  ///
  /// In es, this message translates to:
  /// **'Desaparece de Store Desk. Las tiendas no cambian y su historial se conserva. Puedes volver a añadirla al recuperar apps.'**
  String get removeAppBody;

  /// No description provided for @remove.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get remove;

  /// No description provided for @backToApps.
  ///
  /// In es, this message translates to:
  /// **'Volver a las apps'**
  String get backToApps;

  /// No description provided for @iconsDifferChoose.
  ///
  /// In es, this message translates to:
  /// **'Cada tienda tiene un icono distinto · Elegir'**
  String get iconsDifferChoose;

  /// No description provided for @appActions.
  ///
  /// In es, this message translates to:
  /// **'Acciones de la app'**
  String get appActions;

  /// No description provided for @edit.
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get edit;

  /// No description provided for @chooseIcon.
  ///
  /// In es, this message translates to:
  /// **'Elegir icono…'**
  String get chooseIcon;

  /// No description provided for @refreshIcon.
  ///
  /// In es, this message translates to:
  /// **'Actualizar icono'**
  String get refreshIcon;

  /// No description provided for @mergeWithOther.
  ///
  /// In es, this message translates to:
  /// **'Unir con una app de otra tienda…'**
  String get mergeWithOther;

  /// No description provided for @removeFromStoreDesk.
  ///
  /// In es, this message translates to:
  /// **'Quitar de Store Desk'**
  String get removeFromStoreDesk;

  /// No description provided for @differentSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes distintos'**
  String get differentSettings;

  /// No description provided for @mergeLosesSettingsBody.
  ///
  /// In es, this message translates to:
  /// **'«{other}» tiene sus propios ajustes de cálculo. Se conservan los de «{app}» y se pierden los de «{other}». Los precios base de las dos se conservan.'**
  String mergeLosesSettingsBody(String other, String app);

  /// No description provided for @merge.
  ///
  /// In es, this message translates to:
  /// **'Unir'**
  String get merge;

  /// No description provided for @mergeAppTitle.
  ///
  /// In es, this message translates to:
  /// **'Unir «{name}»'**
  String mergeAppTitle(String name);

  /// No description provided for @storeListError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer la lista de la tienda: {error}'**
  String storeListError(String error);

  /// No description provided for @noAppsToMerge.
  ///
  /// In es, this message translates to:
  /// **'No hay apps para unir.'**
  String get noAppsToMerge;

  /// No description provided for @alreadyInStoreDesk.
  ///
  /// In es, this message translates to:
  /// **'ya en Store Desk'**
  String get alreadyInStoreDesk;

  /// No description provided for @newApp.
  ///
  /// In es, this message translates to:
  /// **'Nueva app'**
  String get newApp;

  /// No description provided for @fetchApps.
  ///
  /// In es, this message translates to:
  /// **'Recuperar apps'**
  String get fetchApps;

  /// No description provided for @noAppsConnected.
  ///
  /// In es, this message translates to:
  /// **'Sin apps todavía. Pulsa «Recuperar apps» para traerlas de las tiendas.'**
  String get noAppsConnected;

  /// No description provided for @noAppsDisconnected.
  ///
  /// In es, this message translates to:
  /// **'Sin apps todavía. Conecta App Store Connect o Google Play en «Ajustes › Cuentas» y recupera tus apps.'**
  String get noAppsDisconnected;

  /// No description provided for @historyTitle.
  ///
  /// In es, this message translates to:
  /// **'Historial de cambios'**
  String get historyTitle;

  /// No description provided for @historyEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no has aplicado cambios de precio.'**
  String get historyEmpty;

  /// No description provided for @historyChanged.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 cambiado} other{{count} cambiados}}'**
  String historyChanged(int count);

  /// No description provided for @historyFailed.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 con error} other{{count} con error}}'**
  String historyFailed(int count);

  /// No description provided for @historyUnknownOutcome.
  ///
  /// In es, this message translates to:
  /// **'resultado desconocido'**
  String get historyUnknownOutcome;

  /// No description provided for @discountRemoved.
  ///
  /// In es, this message translates to:
  /// **'Descuento retirado'**
  String get discountRemoved;

  /// No description provided for @discountCreated.
  ///
  /// In es, this message translates to:
  /// **'Descuento creado'**
  String get discountCreated;

  /// No description provided for @importStoreNotConnected.
  ///
  /// In es, this message translates to:
  /// **'{store}: no conectada.'**
  String importStoreNotConnected(String store);

  /// No description provided for @importStoreFetching.
  ///
  /// In es, this message translates to:
  /// **'{store}: recuperando…'**
  String importStoreFetching(String store);

  /// No description provided for @importStoreError.
  ///
  /// In es, this message translates to:
  /// **'{store}: no se pudo recuperar la lista. {error}'**
  String importStoreError(String store, String error);

  /// No description provided for @importStoreCount.
  ///
  /// In es, this message translates to:
  /// **'{store}: {count, plural, =1{1 app} other{{count} apps}}.'**
  String importStoreCount(String store, int count);

  /// No description provided for @importGoogleHint.
  ///
  /// In es, this message translates to:
  /// **'Para listar apps, Google pide activar la Google Play Developer Reporting API en el proyecto de Google Cloud de la cuenta de servicio, y que esa cuenta tenga acceso a las apps en Play Console. Mientras, puedes añadir el paquete a mano.'**
  String get importGoogleHint;

  /// No description provided for @importNoApps.
  ///
  /// In es, this message translates to:
  /// **'No se encontraron apps.'**
  String get importNoApps;

  /// No description provided for @addPackageManually.
  ///
  /// In es, this message translates to:
  /// **'Añadir paquete a mano'**
  String get addPackageManually;

  /// No description provided for @addCount.
  ///
  /// In es, this message translates to:
  /// **'Añadir ({count})'**
  String addCount(int count);

  /// No description provided for @alreadyInStoreDeskTitle.
  ///
  /// In es, this message translates to:
  /// **'Ya en Store Desk'**
  String get alreadyInStoreDeskTitle;

  /// No description provided for @completesApp.
  ///
  /// In es, this message translates to:
  /// **'Completa «{name}»'**
  String completesApp(String name);

  /// No description provided for @sameAppBothStores.
  ///
  /// In es, this message translates to:
  /// **'Misma app en varias tiendas'**
  String get sameAppBothStores;

  /// No description provided for @separate.
  ///
  /// In es, this message translates to:
  /// **'Separadas'**
  String get separate;

  /// No description provided for @iconOfApp.
  ///
  /// In es, this message translates to:
  /// **'Icono de «{name}»'**
  String iconOfApp(String name);

  /// No description provided for @iconChoiceBody.
  ///
  /// In es, this message translates to:
  /// **'Cada tienda tiene un icono distinto. Elige cuál usa Store Desk.'**
  String get iconChoiceBody;

  /// No description provided for @useThisIcon.
  ///
  /// In es, this message translates to:
  /// **'Usar este icono'**
  String get useThisIcon;

  /// No description provided for @connectGoogleFirst.
  ///
  /// In es, this message translates to:
  /// **'Primero conecta Google Play en Ajustes › Cuentas.'**
  String get connectGoogleFirst;

  /// No description provided for @checking.
  ///
  /// In es, this message translates to:
  /// **'Comprobando…'**
  String get checking;

  /// No description provided for @accessOk.
  ///
  /// In es, this message translates to:
  /// **'Acceso correcto.'**
  String get accessOk;

  /// No description provided for @noAccess.
  ///
  /// In es, this message translates to:
  /// **'Sin acceso: {error}'**
  String noAccess(String error);

  /// No description provided for @unnamed.
  ///
  /// In es, this message translates to:
  /// **'Sin nombre'**
  String get unnamed;

  /// No description provided for @editApp.
  ///
  /// In es, this message translates to:
  /// **'Editar app'**
  String get editApp;

  /// No description provided for @name.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get name;

  /// No description provided for @connectAppleToLink.
  ///
  /// In es, this message translates to:
  /// **'Conecta App Store Connect en Ajustes › Cuentas para enlazar la app de iOS.'**
  String get connectAppleToLink;

  /// No description provided for @appleAppsError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer las apps de Apple: {error}'**
  String appleAppsError(String error);

  /// No description provided for @appInAppStoreConnect.
  ///
  /// In es, this message translates to:
  /// **'App en App Store Connect'**
  String get appInAppStoreConnect;

  /// No description provided for @notLinked.
  ///
  /// In es, this message translates to:
  /// **'Sin enlazar'**
  String get notLinked;

  /// No description provided for @androidPackage.
  ///
  /// In es, this message translates to:
  /// **'Package de Android'**
  String get androidPackage;

  /// No description provided for @androidPackageHelp.
  ///
  /// In es, this message translates to:
  /// **'Si «Recuperar apps» no puede listar las de Google, escríbelo aquí.'**
  String get androidPackageHelp;

  /// No description provided for @test.
  ///
  /// In es, this message translates to:
  /// **'Probar'**
  String get test;

  /// No description provided for @pressAgainToDelete.
  ///
  /// In es, this message translates to:
  /// **'Pulsa otra vez para borrar'**
  String get pressAgainToDelete;

  /// No description provided for @delete.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get save;

  /// No description provided for @keychainError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer el llavero: {error}'**
  String keychainError(String error);

  /// No description provided for @keysInKeychain.
  ///
  /// In es, this message translates to:
  /// **'Las claves se guardan en el llavero de macOS, nunca en archivos de la app.'**
  String get keysInKeychain;

  /// No description provided for @keysInIosKeychain.
  ///
  /// In es, this message translates to:
  /// **'Las claves se guardan en el llavero de este dispositivo, nunca en archivos de la app.'**
  String get keysInIosKeychain;

  /// No description provided for @windowsCredentialsReadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer las credenciales guardadas.'**
  String get windowsCredentialsReadError;

  /// No description provided for @windowsCredentialsStorage.
  ///
  /// In es, this message translates to:
  /// **'Windows cifra estas claves para tu cuenta de usuario.'**
  String get windowsCredentialsStorage;

  /// No description provided for @credentialFileReadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir o leer el archivo de credenciales. Si está en iCloud, descárgalo primero (Finder › Descargar ahora).'**
  String get credentialFileReadError;

  /// No description provided for @chooseP8FileError.
  ///
  /// In es, this message translates to:
  /// **'Elige un archivo .p8.'**
  String get chooseP8FileError;

  /// No description provided for @invalidGoogleCredentialFile.
  ///
  /// In es, this message translates to:
  /// **'Elige un archivo JSON válido de una cuenta de servicio de Google Play.'**
  String get invalidGoogleCredentialFile;

  /// No description provided for @p8Key.
  ///
  /// In es, this message translates to:
  /// **'Clave .p8'**
  String get p8Key;

  /// No description provided for @appleMissingFields.
  ///
  /// In es, this message translates to:
  /// **'Faltan el Issuer ID, el Key ID o el archivo .p8.'**
  String get appleMissingFields;

  /// No description provided for @testing.
  ///
  /// In es, this message translates to:
  /// **'Probando…'**
  String get testing;

  /// No description provided for @connectedAndSaved.
  ///
  /// In es, this message translates to:
  /// **'Conectado y guardado.'**
  String get connectedAndSaved;

  /// No description provided for @notWorking.
  ///
  /// In es, this message translates to:
  /// **'No funciona: {error}'**
  String notWorking(String error);

  /// No description provided for @appleKeyHelp.
  ///
  /// In es, this message translates to:
  /// **'Usuarios y acceso › Integraciones › App Store Connect API. Crea una clave de equipo con rol App Manager o Admin y descarga el .p8.'**
  String get appleKeyHelp;

  /// No description provided for @changeP8.
  ///
  /// In es, this message translates to:
  /// **'Cambiar .p8'**
  String get changeP8;

  /// No description provided for @chooseP8.
  ///
  /// In es, this message translates to:
  /// **'Elegir .p8'**
  String get chooseP8;

  /// No description provided for @testAndSave.
  ///
  /// In es, this message translates to:
  /// **'Probar y guardar'**
  String get testAndSave;

  /// No description provided for @connectedAs.
  ///
  /// In es, this message translates to:
  /// **'Conectado como {email}.'**
  String connectedAs(String email);

  /// No description provided for @googleKeyHelp.
  ///
  /// In es, this message translates to:
  /// **'Crea una cuenta de servicio en Google Cloud con la Google Play Android Developer API activada, descarga su clave JSON e invítala en Play Console (Usuarios y permisos) con permiso para gestionar productos y precios.'**
  String get googleKeyHelp;

  /// No description provided for @account.
  ///
  /// In es, this message translates to:
  /// **'Cuenta: {email}'**
  String account(String email);

  /// No description provided for @changeJson.
  ///
  /// In es, this message translates to:
  /// **'Cambiar JSON'**
  String get changeJson;

  /// No description provided for @chooseJsonAndSave.
  ///
  /// In es, this message translates to:
  /// **'Elegir JSON y guardar'**
  String get chooseJsonAndSave;

  /// No description provided for @accounts.
  ///
  /// In es, this message translates to:
  /// **'Cuentas'**
  String get accounts;

  /// No description provided for @general.
  ///
  /// In es, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @useStoreFx.
  ///
  /// In es, this message translates to:
  /// **'Usar los tipos de cambio de cada tienda'**
  String get useStoreFx;

  /// No description provided for @useStoreFxHelp.
  ///
  /// In es, this message translates to:
  /// **'Apple: equivalencias de sus puntos de precio (incluyen impuestos). Google: su conversión oficial desde US\$. Si se desactiva, se usan los de la PPP.'**
  String get useStoreFxHelp;

  /// No description provided for @preserveSubscribers.
  ///
  /// In es, this message translates to:
  /// **'Mantener el precio a los suscriptores actuales de Apple'**
  String get preserveSubscribers;

  /// No description provided for @preserveSubscribersHelp.
  ///
  /// In es, this message translates to:
  /// **'Si se desactiva, las bajadas se aplican a todos y las subidas piden consentimiento.'**
  String get preserveSubscribersHelp;

  /// No description provided for @googleRegionsVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión de regiones de Google Play'**
  String get googleRegionsVersion;

  /// No description provided for @googleRegionsVersionHelp.
  ///
  /// In es, this message translates to:
  /// **'regionsVersion.version. Cámbiala si Google pide una más reciente.'**
  String get googleRegionsVersionHelp;

  /// No description provided for @plrTitle.
  ///
  /// In es, this message translates to:
  /// **'Índice de nivel de precios por país'**
  String get plrTitle;

  /// No description provided for @plrFormat.
  ///
  /// In es, this message translates to:
  /// **'ISO;valor, con EE. UU. = 1'**
  String get plrFormat;

  /// No description provided for @fxTitle.
  ///
  /// In es, this message translates to:
  /// **'Tipos de cambio de respaldo'**
  String get fxTitle;

  /// No description provided for @fxFormat.
  ///
  /// In es, this message translates to:
  /// **'MONEDA;unidades por 1 US\$'**
  String get fxFormat;

  /// No description provided for @backupCopied.
  ///
  /// In es, this message translates to:
  /// **'Copia de seguridad copiada al portapapeles.'**
  String get backupCopied;

  /// No description provided for @copyBackup.
  ///
  /// In es, this message translates to:
  /// **'Copiar copia de seguridad'**
  String get copyBackup;

  /// No description provided for @missingGoogleServiceAccount.
  ///
  /// In es, this message translates to:
  /// **'Falta la cuenta de servicio de Google Play.'**
  String get missingGoogleServiceAccount;

  /// No description provided for @cannotRemoveDiscount.
  ///
  /// In es, this message translates to:
  /// **'No se puede retirar el descuento'**
  String get cannotRemoveDiscount;

  /// No description provided for @close.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get close;

  /// No description provided for @removeDiscountAppleWhat.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Vuelve al precio normal 1 territorio.} other{Vuelven al precio normal {count} territorios.}}'**
  String removeDiscountAppleWhat(int count);

  /// No description provided for @removeDiscountGoogleWhat.
  ///
  /// In es, this message translates to:
  /// **'Se desactiva la oferta {offer}.'**
  String removeDiscountGoogleWhat(String offer);

  /// No description provided for @removeDiscountTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Retirar el descuento en {store}?'**
  String removeDiscountTitle(String store);

  /// No description provided for @productOfApp.
  ///
  /// In es, this message translates to:
  /// **'Producto: {product} ({id}) de {app}.'**
  String productOfApp(String product, String id, String app);

  /// No description provided for @discountPercentLine.
  ///
  /// In es, this message translates to:
  /// **'Descuento: {percent} %.'**
  String discountPercentLine(String percent);

  /// No description provided for @periodLine.
  ///
  /// In es, this message translates to:
  /// **'Periodo: {period} ({zone}).'**
  String periodLine(String period, String zone);

  /// No description provided for @withdraw.
  ///
  /// In es, this message translates to:
  /// **'Retirar'**
  String get withdraw;

  /// No description provided for @removingDiscount.
  ///
  /// In es, this message translates to:
  /// **'Retirando el descuento…'**
  String get removingDiscount;

  /// No description provided for @removeOutcome.
  ///
  /// In es, this message translates to:
  /// **'Resultado de retirar'**
  String get removeOutcome;

  /// No description provided for @forgetRecordTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Olvidar este registro?'**
  String get forgetRecordTitle;

  /// No description provided for @forgetRecordBody.
  ///
  /// In es, this message translates to:
  /// **'Store Desk guardó este descuento ({period}), pero ya no está en App Store Connect.'**
  String forgetRecordBody(String period);

  /// No description provided for @forgetRecordLocalOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo se borra el registro local; no se envía nada a la tienda.'**
  String get forgetRecordLocalOnly;

  /// No description provided for @forget.
  ///
  /// In es, this message translates to:
  /// **'Olvidar'**
  String get forget;

  /// No description provided for @forgetRecordError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo olvidar el registro: {error}'**
  String forgetRecordError(String error);

  /// No description provided for @loadingDiscounts.
  ///
  /// In es, this message translates to:
  /// **'Cargando descuentos…'**
  String get loadingDiscounts;

  /// No description provided for @cannotCreateWithoutReading.
  ///
  /// In es, this message translates to:
  /// **'No se pueden crear descuentos sin leer los existentes.'**
  String get cannotCreateWithoutReading;

  /// No description provided for @hideDiscounts.
  ///
  /// In es, this message translates to:
  /// **'Ocultar descuentos'**
  String get hideDiscounts;

  /// No description provided for @showDiscounts.
  ///
  /// In es, this message translates to:
  /// **'Mostrar descuentos'**
  String get showDiscounts;

  /// No description provided for @discounts.
  ///
  /// In es, this message translates to:
  /// **'Descuentos'**
  String get discounts;

  /// No description provided for @newDiscount.
  ///
  /// In es, this message translates to:
  /// **'Nuevo descuento'**
  String get newDiscount;

  /// No description provided for @discountsLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar los descuentos de {store}: {error}'**
  String discountsLoadError(String store, String error);

  /// No description provided for @retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry;

  /// No description provided for @noDiscounts.
  ///
  /// In es, this message translates to:
  /// **'Este producto no tiene descuentos.'**
  String get noDiscounts;

  /// No description provided for @statusScheduled.
  ///
  /// In es, this message translates to:
  /// **'Programado'**
  String get statusScheduled;

  /// No description provided for @statusActive.
  ///
  /// In es, this message translates to:
  /// **'Activo'**
  String get statusActive;

  /// No description provided for @statusEnded.
  ///
  /// In es, this message translates to:
  /// **'Terminado'**
  String get statusEnded;

  /// No description provided for @statusDraft.
  ///
  /// In es, this message translates to:
  /// **'Borrador'**
  String get statusDraft;

  /// No description provided for @createdInConsole.
  ///
  /// In es, this message translates to:
  /// **'creado en la consola'**
  String get createdInConsole;

  /// No description provided for @periodUntil.
  ///
  /// In es, this message translates to:
  /// **'hasta {date}'**
  String periodUntil(String date);

  /// No description provided for @periodFrom.
  ///
  /// In es, this message translates to:
  /// **'desde {date}'**
  String periodFrom(String date);

  /// No description provided for @appleIapNotApproved.
  ///
  /// In es, this message translates to:
  /// **'El IAP de Apple no está aprobado: los cambios de precio con fecha lo exigen.'**
  String get appleIapNotApproved;

  /// No description provided for @discountAlreadyRunning.
  ///
  /// In es, this message translates to:
  /// **'Ya hay un descuento programado o activo: retíralo o espera a que termine.'**
  String get discountAlreadyRunning;

  /// No description provided for @draftPercentOutOfRange.
  ///
  /// In es, this message translates to:
  /// **'El porcentaje debe estar entre 1 y 99.'**
  String get draftPercentOutOfRange;

  /// No description provided for @draftEndBeforeStart.
  ///
  /// In es, this message translates to:
  /// **'El último día no puede ser anterior al primero.'**
  String get draftEndBeforeStart;

  /// No description provided for @draftStartInPast.
  ///
  /// In es, this message translates to:
  /// **'El primer día no puede ser anterior a hoy ({zone}).'**
  String draftStartInPast(String zone);

  /// No description provided for @draftTooLong.
  ///
  /// In es, this message translates to:
  /// **'El descuento no puede durar más de un año.'**
  String get draftTooLong;

  /// No description provided for @draftStartTooFar.
  ///
  /// In es, this message translates to:
  /// **'El primer día no puede pasar de finales del año que viene.'**
  String get draftStartTooFar;

  /// No description provided for @draftAlreadyHasDiscount.
  ///
  /// In es, this message translates to:
  /// **'El producto ya tiene un descuento programado o activo.'**
  String get draftAlreadyHasDiscount;

  /// No description provided for @draftStartTooSoon.
  ///
  /// In es, this message translates to:
  /// **'En App Store el descuento empieza como pronto mañana (hora del Pacífico).'**
  String get draftStartTooSoon;

  /// No description provided for @googleOffersCheckFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron comprobar las ofertas de Google Play. No se envió el descuento. {error}'**
  String googleOffersCheckFailed(String error);

  /// No description provided for @googleOffersChanged.
  ///
  /// In es, this message translates to:
  /// **'Las ofertas de Google Play cambiaron. Recarga el producto y revisa el descuento.'**
  String get googleOffersChanged;

  /// No description provided for @historySaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el historial: {error}'**
  String historySaveError(String error);

  /// No description provided for @outcomeDone.
  ///
  /// In es, this message translates to:
  /// **'{store}: hecho ({sent} de {total} peticiones)'**
  String outcomeDone(String store, int sent, int total);

  /// No description provided for @outcomeError.
  ///
  /// In es, this message translates to:
  /// **'{store}: error ({sent} de {total} peticiones enviadas)'**
  String outcomeError(String store, int sent, int total);

  /// No description provided for @localRecordWarning.
  ///
  /// In es, this message translates to:
  /// **'Aviso sobre el registro local'**
  String get localRecordWarning;

  /// No description provided for @historyWarning.
  ///
  /// In es, this message translates to:
  /// **'Aviso sobre el historial'**
  String get historyWarning;

  /// No description provided for @missingAppleKey.
  ///
  /// In es, this message translates to:
  /// **'Falta la clave de App Store Connect.'**
  String get missingAppleKey;

  /// No description provided for @storeReadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer {store}: {error}'**
  String storeReadError(String store, String error);

  /// No description provided for @missingRegionsVersion.
  ///
  /// In es, this message translates to:
  /// **'Falta la versión de regiones de Google Play: recarga los precios.'**
  String get missingRegionsVersion;

  /// No description provided for @revalidateInvalid.
  ///
  /// In es, this message translates to:
  /// **'Con la hora de ahora el descuento ya no es válido: revisa los avisos. No se ha enviado nada.'**
  String get revalidateInvalid;

  /// No description provided for @revalidateChanged.
  ///
  /// In es, this message translates to:
  /// **'Con la hora de ahora el plan ha cambiado: revisa la tabla o Simular y vuelve a pulsar Aplicar. No se ha enviado nada.'**
  String get revalidateChanged;

  /// No description provided for @discountFirstDay.
  ///
  /// In es, this message translates to:
  /// **'Primer día del descuento'**
  String get discountFirstDay;

  /// No description provided for @lastDayIncluded.
  ///
  /// In es, this message translates to:
  /// **'Último día (incluido)'**
  String get lastDayIncluded;

  /// No description provided for @requestCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 petición} other{{count} peticiones}}'**
  String requestCount(int count);

  /// No description provided for @storeCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 tienda} other{{count} tiendas}}'**
  String storeCount(int count);

  /// No description provided for @discountSimulationTitle.
  ///
  /// In es, this message translates to:
  /// **'Simulación: {requests} en {stores}'**
  String discountSimulationTitle(String requests, String stores);

  /// No description provided for @simulationNothingSent.
  ///
  /// In es, this message translates to:
  /// **'Nada se ha enviado. Esto es exactamente lo que enviaría «Aplicar».'**
  String get simulationNothingSent;

  /// No description provided for @requestsCopied.
  ///
  /// In es, this message translates to:
  /// **'Peticiones copiadas'**
  String get requestsCopied;

  /// No description provided for @copy.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get copy;

  /// No description provided for @discountDaysLine.
  ///
  /// In es, this message translates to:
  /// **'Del {start} al {end}, ambos incluidos, en {zone}.'**
  String discountDaysLine(String start, String end, String zone);

  /// No description provided for @storeCountries.
  ///
  /// In es, this message translates to:
  /// **'{store}: {count, plural, =1{1 país} other{{count} países}}.'**
  String storeCountries(String store, int count);

  /// No description provided for @storeCountriesWithOption.
  ///
  /// In es, this message translates to:
  /// **'{store}: {count, plural, =1{1 país} other{{count} países}} (opción de compra {option}).'**
  String storeCountriesWithOption(String store, int count, String option);

  /// No description provided for @flaggedRowsLine.
  ///
  /// In es, this message translates to:
  /// **'Filas con aviso ⚠: {count} (descuento real fuera de ±5 puntos o precio mínimo de la tienda).'**
  String flaggedRowsLine(int count);

  /// No description provided for @storesWrittenSeparately.
  ///
  /// In es, this message translates to:
  /// **'Las tiendas se escriben por separado: si una falla, la otra no se deshace.'**
  String get storesWrittenSeparately;

  /// No description provided for @applyDiscountTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Aplicar el descuento en {count, plural, =1{1 tienda} other{{count} tiendas}}?'**
  String applyDiscountTitle(int count);

  /// No description provided for @apply.
  ///
  /// In es, this message translates to:
  /// **'Aplicar'**
  String get apply;

  /// No description provided for @applyingDiscount.
  ///
  /// In es, this message translates to:
  /// **'Aplicando el descuento…'**
  String get applyingDiscount;

  /// No description provided for @discountOutcome.
  ///
  /// In es, this message translates to:
  /// **'Resultado del descuento'**
  String get discountOutcome;

  /// No description provided for @newDiscountTitle.
  ///
  /// In es, this message translates to:
  /// **'Nuevo descuento · {product}'**
  String newDiscountTitle(String product);

  /// No description provided for @discountPercentLabel.
  ///
  /// In es, this message translates to:
  /// **'Descuento (%)'**
  String get discountPercentLabel;

  /// No description provided for @firstDay.
  ///
  /// In es, this message translates to:
  /// **'Primer día'**
  String get firstDay;

  /// No description provided for @timeZoneHelp.
  ///
  /// In es, this message translates to:
  /// **'Los días se interpretan en esta zona horaria, igual para las dos tiendas.'**
  String get timeZoneHelp;

  /// No description provided for @timeZone.
  ///
  /// In es, this message translates to:
  /// **'Zona: {zone}'**
  String timeZone(String zone);

  /// No description provided for @stores.
  ///
  /// In es, this message translates to:
  /// **'Tiendas'**
  String get stores;

  /// No description provided for @readingOtherStore.
  ///
  /// In es, this message translates to:
  /// **'Leyendo la otra tienda…'**
  String get readingOtherStore;

  /// No description provided for @chooseAtLeastOneStore.
  ///
  /// In es, this message translates to:
  /// **'Elige al menos una tienda.'**
  String get chooseAtLeastOneStore;

  /// No description provided for @previewSummary.
  ///
  /// In es, this message translates to:
  /// **'{rows, plural, =1{1 fila} other{{rows} filas}} · {flagged} con aviso ⚠ (fuera de ±5 puntos o en el precio mínimo)'**
  String previewSummary(int rows, int flagged);

  /// No description provided for @googlePurchaseOption.
  ///
  /// In es, this message translates to:
  /// **'Google Play · opción de compra {option}'**
  String googlePurchaseOption(String option);

  /// No description provided for @simulate.
  ///
  /// In es, this message translates to:
  /// **'Simular'**
  String get simulate;

  /// No description provided for @applyInStores.
  ///
  /// In es, this message translates to:
  /// **'Aplicar en {count, plural, =1{1 tienda} other{{count} tiendas}}'**
  String applyInStores(int count);

  /// No description provided for @purchaseOption.
  ///
  /// In es, this message translates to:
  /// **'Opción de compra'**
  String get purchaseOption;

  /// No description provided for @country.
  ///
  /// In es, this message translates to:
  /// **'País'**
  String get country;

  /// No description provided for @regularPrice.
  ///
  /// In es, this message translates to:
  /// **'Normal'**
  String get regularPrice;

  /// No description provided for @discountedPrice.
  ///
  /// In es, this message translates to:
  /// **'Con descuento'**
  String get discountedPrice;

  /// No description provided for @realPercent.
  ///
  /// In es, this message translates to:
  /// **'Real'**
  String get realPercent;

  /// No description provided for @store.
  ///
  /// In es, this message translates to:
  /// **'Tienda'**
  String get store;

  /// No description provided for @storeMinimumPrice.
  ///
  /// In es, this message translates to:
  /// **'precio mínimo de la tienda'**
  String get storeMinimumPrice;

  /// No description provided for @outsideFivePoints.
  ///
  /// In es, this message translates to:
  /// **'fuera de ±5 puntos'**
  String get outsideFivePoints;

  /// No description provided for @chooseProduct.
  ///
  /// In es, this message translates to:
  /// **'Elige un producto a la izquierda para ver y ajustar sus precios.'**
  String get chooseProduct;

  /// No description provided for @reloadProducts.
  ///
  /// In es, this message translates to:
  /// **'Recargar productos'**
  String get reloadProducts;

  /// No description provided for @groupApp.
  ///
  /// In es, this message translates to:
  /// **'App'**
  String get groupApp;

  /// No description provided for @groupProducts.
  ///
  /// In es, this message translates to:
  /// **'Productos'**
  String get groupProducts;

  /// No description provided for @groupSubscriptions.
  ///
  /// In es, this message translates to:
  /// **'Suscripciones'**
  String get groupSubscriptions;

  /// No description provided for @appFree.
  ///
  /// In es, this message translates to:
  /// **'Gratis'**
  String get appFree;

  /// No description provided for @appNoPrice.
  ///
  /// In es, this message translates to:
  /// **'Sin precio'**
  String get appNoPrice;

  /// No description provided for @googleAppPriceNote.
  ///
  /// In es, this message translates to:
  /// **'El precio de la app se gestiona en Play Console.'**
  String get googleAppPriceNote;

  /// No description provided for @noProducts.
  ///
  /// In es, this message translates to:
  /// **'No hay productos. Revisa que la app tenga enlazada su ficha de Apple o su package de Android.'**
  String get noProducts;

  /// No description provided for @loadingAppPrices.
  ///
  /// In es, this message translates to:
  /// **'Cargando precios de la app: {done} de {total} territorios'**
  String loadingAppPrices(int done, int total);

  /// No description provided for @appPricesPerCountry.
  ///
  /// In es, this message translates to:
  /// **'App Store da los precios de la app país a país.'**
  String get appPricesPerCountry;

  /// No description provided for @pricesLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron cargar los precios:\n{error}'**
  String pricesLoadError(String error);

  /// No description provided for @reloadPrices.
  ///
  /// In es, this message translates to:
  /// **'Recargar precios'**
  String get reloadPrices;

  /// No description provided for @basePrice.
  ///
  /// In es, this message translates to:
  /// **'Precio base'**
  String get basePrice;

  /// No description provided for @basePriceUsd.
  ///
  /// In es, this message translates to:
  /// **'Precio base (US\$)'**
  String get basePriceUsd;

  /// No description provided for @pppAdjustment.
  ///
  /// In es, this message translates to:
  /// **'Ajuste por poder adquisitivo'**
  String get pppAdjustment;

  /// No description provided for @minFactor.
  ///
  /// In es, this message translates to:
  /// **'Factor mín.'**
  String get minFactor;

  /// No description provided for @maxFactor.
  ///
  /// In es, this message translates to:
  /// **'Factor máx.'**
  String get maxFactor;

  /// No description provided for @endingAuto.
  ///
  /// In es, this message translates to:
  /// **'Terminación automática'**
  String get endingAuto;

  /// No description provided for @endingAlways99.
  ///
  /// In es, this message translates to:
  /// **'Siempre ,99'**
  String get endingAlways99;

  /// No description provided for @endingRound.
  ///
  /// In es, this message translates to:
  /// **'Redondos'**
  String get endingRound;

  /// No description provided for @googleExtendedLimit.
  ///
  /// In es, this message translates to:
  /// **'Límite de 10.000 US\$'**
  String get googleExtendedLimit;

  /// No description provided for @regionalPrices.
  ///
  /// In es, this message translates to:
  /// **'Precios regionales'**
  String get regionalPrices;

  /// No description provided for @searchCountryOrCurrency.
  ///
  /// In es, this message translates to:
  /// **'Buscar país o moneda'**
  String get searchCountryOrCurrency;

  /// No description provided for @exportCsv.
  ///
  /// In es, this message translates to:
  /// **'Exportar CSV'**
  String get exportCsv;

  /// No description provided for @selectAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get selectAll;

  /// No description provided for @selectNone.
  ///
  /// In es, this message translates to:
  /// **'Ninguno'**
  String get selectNone;

  /// No description provided for @simulateChanges.
  ///
  /// In es, this message translates to:
  /// **'Simular {count, plural, =1{1 cambio} other{{count} cambios}}'**
  String simulateChanges(int count);

  /// No description provided for @applyChanges.
  ///
  /// In es, this message translates to:
  /// **'Aplicar {count, plural, =1{1 cambio} other{{count} cambios}}'**
  String applyChanges(int count);

  /// No description provided for @noteAppleSchedule.
  ///
  /// In es, this message translates to:
  /// **'Apple: se envía el calendario completo. Los precios manuales no seleccionados se conservan; los automáticos siguen calculándose desde el territorio base. Los precios propuestos son puntos de precio reales de Apple.'**
  String get noteAppleSchedule;

  /// No description provided for @noteApplePreserve.
  ///
  /// In es, this message translates to:
  /// **'Apple: los suscriptores actuales conservan su precio (cambiable en Ajustes).'**
  String get noteApplePreserve;

  /// No description provided for @noteAppleAll.
  ///
  /// In es, this message translates to:
  /// **'Apple: el cambio también afectará a los suscriptores actuales. Las subidas requieren su consentimiento.'**
  String get noteAppleAll;

  /// No description provided for @noteGoogleSubscription.
  ///
  /// In es, this message translates to:
  /// **'Google: el nuevo precio se aplica a nuevos suscriptores. Los actuales siguen con su precio hasta que migres la cohorte desde Play Console.'**
  String get noteGoogleSubscription;

  /// No description provided for @noteGoogleRegions.
  ///
  /// In es, this message translates to:
  /// **'Google: solo se cambian las regiones que el producto ya tiene configuradas.'**
  String get noteGoogleRegions;

  /// No description provided for @csvSaved.
  ///
  /// In es, this message translates to:
  /// **'CSV guardado: {path}'**
  String csvSaved(String path);

  /// No description provided for @csvSaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el CSV: {error}'**
  String csvSaveError(String error);

  /// No description provided for @noRequestsToSend.
  ///
  /// In es, this message translates to:
  /// **'No hay ninguna petición que enviar.'**
  String get noRequestsToSend;

  /// No description provided for @simulationWouldFail.
  ///
  /// In es, this message translates to:
  /// **'Simulación: no se podría aplicar'**
  String get simulationWouldFail;

  /// No description provided for @priceSimulationTitle.
  ///
  /// In es, this message translates to:
  /// **'Simulación: {requests} a {store}'**
  String priceSimulationTitle(String requests, String store);

  /// No description provided for @applyWouldFail.
  ///
  /// In es, this message translates to:
  /// **'Aplicar fallaría con este error. No se ha enviado nada.'**
  String get applyWouldFail;

  /// No description provided for @fallbackFxList.
  ///
  /// In es, this message translates to:
  /// **'Tipo de cambio de respaldo: {regions}.'**
  String fallbackFxList(String regions);

  /// No description provided for @applyChangesTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Aplicar {count, plural, =1{1 cambio} other{{count} cambios}} en {store}?'**
  String applyChangesTitle(int count, String store);

  /// No description provided for @keptDatedPrices.
  ///
  /// In es, this message translates to:
  /// **'Se conservan los precios con fecha (descuentos o cambios programados) de {count, plural, =1{1 territorio} other{{count} territorios}}: {list}'**
  String keptDatedPrices(int count, String list);

  /// No description provided for @applyingChanges.
  ///
  /// In es, this message translates to:
  /// **'Aplicando cambios'**
  String get applyingChanges;

  /// No description provided for @reloadingPrices.
  ///
  /// In es, this message translates to:
  /// **'Recargando precios…'**
  String get reloadingPrices;

  /// No description provided for @andMore.
  ///
  /// In es, this message translates to:
  /// **' y {count} más'**
  String andMore(int count);

  /// No description provided for @fallbackFxBanner.
  ///
  /// In es, this message translates to:
  /// **'Tipo de cambio de respaldo en {count, plural, =1{1 país} other{{count} países}} ({names}): la tienda no dio el suyo. Se usa el de la PPP o el de fábrica. Revisa esos precios antes de aplicar.'**
  String fallbackFxBanner(int count, String names);

  /// No description provided for @colPpp.
  ///
  /// In es, this message translates to:
  /// **'PPP'**
  String get colPpp;

  /// No description provided for @colFactor.
  ///
  /// In es, this message translates to:
  /// **'Factor'**
  String get colFactor;

  /// No description provided for @colCurrent.
  ///
  /// In es, this message translates to:
  /// **'Actual'**
  String get colCurrent;

  /// No description provided for @colProposed.
  ///
  /// In es, this message translates to:
  /// **'Propuesto'**
  String get colProposed;

  /// No description provided for @colVsBase.
  ///
  /// In es, this message translates to:
  /// **'vs base'**
  String get colVsBase;

  /// No description provided for @noExchangeRate.
  ///
  /// In es, this message translates to:
  /// **'Sin tipo de cambio'**
  String get noExchangeRate;

  /// No description provided for @minimumShort.
  ///
  /// In es, this message translates to:
  /// **'(mín.)'**
  String get minimumShort;

  /// No description provided for @coreHttpError.
  ///
  /// In es, this message translates to:
  /// **'Error HTTP {status}'**
  String coreHttpError(int status);

  /// No description provided for @coreAppleNoBaseTerritory.
  ///
  /// In es, this message translates to:
  /// **'Apple no devolvió el territorio base del producto.'**
  String get coreAppleNoBaseTerritory;

  /// No description provided for @coreAppleScheduleCheckFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo comprobar el calendario de Apple. No se envió el cambio. {error}'**
  String coreAppleScheduleCheckFailed(String error);

  /// No description provided for @coreAppleScheduleChanged.
  ///
  /// In es, this message translates to:
  /// **'El calendario de Apple cambió. Recarga el producto y revisa los precios.'**
  String get coreAppleScheduleChanged;

  /// No description provided for @coreBaseTerritoryMissingPrice.
  ///
  /// In es, this message translates to:
  /// **'Falta el precio del territorio base ({territory}).'**
  String coreBaseTerritoryMissingPrice(String territory);

  /// No description provided for @coreGoogleRepeatedAppsPage.
  ///
  /// In es, this message translates to:
  /// **'Google Play repitió una página al listar apps.'**
  String get coreGoogleRepeatedAppsPage;

  /// No description provided for @coreGoogleLegacyApiFailed.
  ///
  /// In es, this message translates to:
  /// **'{error} · API antiguo inappproducts: {legacyError}'**
  String coreGoogleLegacyApiFailed(String error, String legacyError);

  /// No description provided for @coreGoogleOffersUnexpected.
  ///
  /// In es, this message translates to:
  /// **'Respuesta inesperada de Google Play al leer ofertas: {field}'**
  String coreGoogleOffersUnexpected(String field);

  /// No description provided for @coreGoogleOffersMissingField.
  ///
  /// In es, this message translates to:
  /// **'Respuesta inesperada de Google Play al leer ofertas: falta {field}'**
  String coreGoogleOffersMissingField(String field);

  /// No description provided for @coreGoogleOffersRepeatedToken.
  ///
  /// In es, this message translates to:
  /// **'Respuesta inesperada de Google Play al leer ofertas: nextPageToken repetido'**
  String get coreGoogleOffersRepeatedToken;

  /// No description provided for @coreNotServiceAccount.
  ///
  /// In es, this message translates to:
  /// **'El JSON no es de una cuenta de servicio (falta client_email o private_key).'**
  String get coreNotServiceAccount;

  /// No description provided for @coreAdMobRelink.
  ///
  /// In es, this message translates to:
  /// **'AdMob ya no acepta el enlace. Vuelve a enlazar AdMob.'**
  String get coreAdMobRelink;

  /// No description provided for @coreKeychainSaveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar en el llavero: {error}'**
  String coreKeychainSaveFailed(String error);

  /// No description provided for @coreMissingCredentials.
  ///
  /// In es, this message translates to:
  /// **'Faltan credenciales para {store}.'**
  String coreMissingCredentials(String store);

  /// No description provided for @coreStoreUnavailable.
  ///
  /// In es, this message translates to:
  /// **'No se pudo consultar {store}.'**
  String coreStoreUnavailable(String store);

  /// No description provided for @coreStoreUnavailableHttp.
  ///
  /// In es, this message translates to:
  /// **'No se pudo consultar {store} (HTTP {status}).'**
  String coreStoreUnavailableHttp(String store, int status);

  /// No description provided for @corePlanKeptDated.
  ///
  /// In es, this message translates to:
  /// **'Se conservan los precios con fecha de {count, plural, =1{1 territorio} other{{count} territorios}}: {list}'**
  String corePlanKeptDated(int count, String list);

  /// No description provided for @corePlanNotSent.
  ///
  /// In es, this message translates to:
  /// **'No se enviarán:'**
  String get corePlanNotSent;

  /// No description provided for @coreNoApplePricePoint.
  ///
  /// In es, this message translates to:
  /// **'Sin punto de precio de Apple'**
  String get coreNoApplePricePoint;

  /// No description provided for @coreDatedPrice.
  ///
  /// In es, this message translates to:
  /// **'Tiene un cambio de precio con fecha (temporal o programado)'**
  String get coreDatedPrice;

  /// No description provided for @coreNoGoogleRegion.
  ///
  /// In es, this message translates to:
  /// **'La región no está configurada en este producto'**
  String get coreNoGoogleRegion;

  /// No description provided for @coreDuplicateScheduleStart.
  ///
  /// In es, this message translates to:
  /// **'El calendario tendría dos precios de {territory} con el mismo inicio ({start}).'**
  String coreDuplicateScheduleStart(String territory, String start);

  /// No description provided for @coreAlreadyInEffect.
  ///
  /// In es, this message translates to:
  /// **'ya vigente'**
  String get coreAlreadyInEffect;

  /// No description provided for @coreAppIsFree.
  ///
  /// In es, this message translates to:
  /// **'La app es gratuita: su precio no se edita desde Store Desk.'**
  String get coreAppIsFree;

  /// No description provided for @coreAppHasNoPrice.
  ///
  /// In es, this message translates to:
  /// **'La app no tiene precio en App Store: no se edita desde Store Desk.'**
  String get coreAppHasNoPrice;

  /// No description provided for @coreBaseTerritoryNoPrice.
  ///
  /// In es, this message translates to:
  /// **'El territorio base ({territory}) no tiene precio. Selecciónalo también.'**
  String coreBaseTerritoryNoPrice(String territory);

  /// No description provided for @coreMissingAndroidPackage.
  ///
  /// In es, this message translates to:
  /// **'Falta el package de Android.'**
  String get coreMissingAndroidPackage;

  /// No description provided for @coreMissingAscKey.
  ///
  /// In es, this message translates to:
  /// **'Falta la clave de App Store Connect.'**
  String get coreMissingAscKey;

  /// No description provided for @coreMissingPlayAccount.
  ///
  /// In es, this message translates to:
  /// **'Falta la cuenta de servicio de Google Play.'**
  String get coreMissingPlayAccount;

  /// No description provided for @coreProgressSending.
  ///
  /// In es, this message translates to:
  /// **'Enviando {count, plural, =1{1 petición} other{{count} peticiones}} a {store}…'**
  String coreProgressSending(int count, String store);

  /// No description provided for @coreProgressSentOne.
  ///
  /// In es, this message translates to:
  /// **'✓ {country}'**
  String coreProgressSentOne(String country);

  /// No description provided for @coreProgressSentMany.
  ///
  /// In es, this message translates to:
  /// **'✓ {count} precios'**
  String coreProgressSentMany(int count);

  /// No description provided for @coreProgressFailedOne.
  ///
  /// In es, this message translates to:
  /// **'✗ {country}: {error}'**
  String coreProgressFailedOne(String country, String error);

  /// No description provided for @coreProgressFailedMany.
  ///
  /// In es, this message translates to:
  /// **'✗ {count} precios: {error}'**
  String coreProgressFailedMany(int count, String error);

  /// No description provided for @coreProgressDone.
  ///
  /// In es, this message translates to:
  /// **'Hecho: {ok} precios cambiados.'**
  String coreProgressDone(int ok);

  /// No description provided for @coreProgressDoneWithFailures.
  ///
  /// In es, this message translates to:
  /// **'Hecho: {ok} precios cambiados, {failed} sin cambiar.'**
  String coreProgressDoneWithFailures(int ok, int failed);

  /// No description provided for @coreProgressError.
  ///
  /// In es, this message translates to:
  /// **'Error: {error}'**
  String coreProgressError(String error);

  /// No description provided for @coreDiscountConsoleCreated.
  ///
  /// In es, this message translates to:
  /// **'Creado fuera de Store Desk: retíralo desde App Store Connect.'**
  String get coreDiscountConsoleCreated;

  /// No description provided for @coreDiscountScheduledChange.
  ///
  /// In es, this message translates to:
  /// **'Cambio de precio programado fuera de Store Desk: Apple no admite un descuento mientras exista.'**
  String get coreDiscountScheduledChange;

  /// No description provided for @coreDiscountStale.
  ///
  /// In es, this message translates to:
  /// **'Ya no está en App Store Connect: se creó con Store Desk y se cambió o retiró fuera.'**
  String get coreDiscountStale;

  /// No description provided for @coreDiscountEnded.
  ///
  /// In es, this message translates to:
  /// **'Este descuento ya ha terminado.'**
  String get coreDiscountEnded;

  /// No description provided for @corePricePeriodEnded.
  ///
  /// In es, this message translates to:
  /// **'Periodo de precio terminado. Apple no indica si fue un descuento.'**
  String get corePricePeriodEnded;

  /// No description provided for @coreOfferEnded.
  ///
  /// In es, this message translates to:
  /// **'Esta oferta ya ha terminado.'**
  String get coreOfferEnded;

  /// No description provided for @coreDiscountAppUnsupported.
  ///
  /// In es, this message translates to:
  /// **'El precio de la app no admite descuentos en esta versión.'**
  String get coreDiscountAppUnsupported;

  /// No description provided for @coreDiscountSubscriptionUnsupported.
  ///
  /// In es, this message translates to:
  /// **'Las suscripciones no admiten descuentos en esta versión.'**
  String get coreDiscountSubscriptionUnsupported;

  /// No description provided for @coreDiscountLegacyUnsupported.
  ///
  /// In es, this message translates to:
  /// **'Producto de la API antigua de Google: sin soporte de descuentos.'**
  String get coreDiscountLegacyUnsupported;

  /// No description provided for @coreDiscountNoCountries.
  ///
  /// In es, this message translates to:
  /// **'No hay países a los que aplicar el descuento.'**
  String get coreDiscountNoCountries;

  /// No description provided for @coreMissingGooglePackage.
  ///
  /// In es, this message translates to:
  /// **'Falta el paquete de Google Play.'**
  String get coreMissingGooglePackage;

  /// No description provided for @coreNoGooglePurchaseOption.
  ///
  /// In es, this message translates to:
  /// **'El producto no tiene opción de compra de Google.'**
  String get coreNoGooglePurchaseOption;

  /// No description provided for @coreMissingGoogleOffer.
  ///
  /// In es, this message translates to:
  /// **'Falta la oferta de Google.'**
  String get coreMissingGoogleOffer;

  /// No description provided for @coreDiscountBaseNoPrice.
  ///
  /// In es, this message translates to:
  /// **'El territorio base ({territory}) no tendría precio en el calendario.'**
  String coreDiscountBaseNoPrice(String territory);

  /// No description provided for @coreDiscountBadDates.
  ///
  /// In es, this message translates to:
  /// **'Las fechas deben ser AAAA-MM-DD.'**
  String get coreDiscountBadDates;

  /// No description provided for @coreDiscountEndBeforeStart.
  ///
  /// In es, this message translates to:
  /// **'El descuento debe acabar después de empezar.'**
  String get coreDiscountEndBeforeStart;

  /// No description provided for @coreDiscountAlreadyDated.
  ///
  /// In es, this message translates to:
  /// **'El producto ya tiene un precio con fecha; retíralo antes de crear otro descuento.'**
  String get coreDiscountAlreadyDated;

  /// No description provided for @coreDiscountNoApplePoint.
  ///
  /// In es, this message translates to:
  /// **'{territory}: sin punto de precio de Apple.'**
  String coreDiscountNoApplePoint(String territory);

  /// No description provided for @coreDiscountBaseNoNormal.
  ///
  /// In es, this message translates to:
  /// **'El territorio base ({territory}) no tiene precio normal: al acabar el descuento se quedaría sin precio.'**
  String coreDiscountBaseNoNormal(String territory);

  /// No description provided for @coreDiscountGone.
  ///
  /// In es, this message translates to:
  /// **'Este descuento ya no está en App Store Connect tal como lo creó Store Desk.'**
  String get coreDiscountGone;

  /// No description provided for @coreDiscountChangedOutside.
  ///
  /// In es, this message translates to:
  /// **'No se puede retirar: estos territorios cambiaron fuera de Store Desk: {list}. Retíralo desde App Store Connect.'**
  String coreDiscountChangedOutside(String list);

  /// No description provided for @coreOfferCreatedNotActivated.
  ///
  /// In es, this message translates to:
  /// **'La oferta se creó pero no se activó: {error}'**
  String coreOfferCreatedNotActivated(String error);

  /// No description provided for @coreAppleUnknownOutcome.
  ///
  /// In es, this message translates to:
  /// **'{error} No se sabe si App Store Connect aplicó el cambio: revisa los precios del producto.'**
  String coreAppleUnknownOutcome(String error);

  /// No description provided for @coreOfferMaybeDeactivated.
  ///
  /// In es, this message translates to:
  /// **'{error} Puede que la oferta se haya desactivado igualmente: revisa las ofertas del producto.'**
  String coreOfferMaybeDeactivated(String error);

  /// No description provided for @coreOfferMaybeCreated.
  ///
  /// In es, this message translates to:
  /// **'{error} Puede que la oferta se haya creado igualmente: revisa las ofertas del producto.'**
  String coreOfferMaybeCreated(String error);

  /// No description provided for @coreOfferCreatedMaybeActivated.
  ///
  /// In es, this message translates to:
  /// **'La oferta se creó; no se sabe si se activó: {error} Revisa las ofertas del producto.'**
  String coreOfferCreatedMaybeActivated(String error);

  /// No description provided for @coreMissingStoreKey.
  ///
  /// In es, this message translates to:
  /// **'Falta la clave de {store}.'**
  String coreMissingStoreKey(String store);

  /// No description provided for @coreDiscountRecordSaveFailed.
  ///
  /// In es, this message translates to:
  /// **'El descuento se aplicó en {store} pero no se pudo guardar el registro local: {error}. Store Desk no podrá retirarlo; retíralo desde App Store Connect.'**
  String coreDiscountRecordSaveFailed(String store, String error);

  /// No description provided for @coreDiscountRecordDeleteFailed.
  ///
  /// In es, this message translates to:
  /// **'Se retiró en {store} pero no se pudo borrar el registro local: {error}.'**
  String coreDiscountRecordDeleteFailed(String store, String error);

  /// No description provided for @pacificTimeZone.
  ///
  /// In es, this message translates to:
  /// **'hora del Pacífico (EE. UU.)'**
  String get pacificTimeZone;

  /// No description provided for @rateTables.
  ///
  /// In es, this message translates to:
  /// **'PPP'**
  String get rateTables;

  /// No description provided for @rateTablesHelp.
  ///
  /// In es, this message translates to:
  /// **'Índices de paridad de poder de compra (PPP) y tipos de cambio. Cada app usa la PPP predeterminada, salvo que elija otra en Precios.'**
  String get rateTablesHelp;

  /// No description provided for @builtInTableName.
  ///
  /// In es, this message translates to:
  /// **'Por defecto'**
  String get builtInTableName;

  /// No description provided for @builtInTableHelp.
  ///
  /// In es, this message translates to:
  /// **'Valores de fábrica. Solo lectura: duplícala para cambiarla.'**
  String get builtInTableHelp;

  /// No description provided for @defaultTableBadge.
  ///
  /// In es, this message translates to:
  /// **'Predeterminada'**
  String get defaultTableBadge;

  /// No description provided for @tableVersionInfo.
  ///
  /// In es, this message translates to:
  /// **'v{version} · {date}'**
  String tableVersionInfo(int version, String date);

  /// No description provided for @newRateTable.
  ///
  /// In es, this message translates to:
  /// **'Nueva PPP'**
  String get newRateTable;

  /// No description provided for @newRateTableName.
  ///
  /// In es, this message translates to:
  /// **'PPP nueva'**
  String get newRateTableName;

  /// No description provided for @copyOfTable.
  ///
  /// In es, this message translates to:
  /// **'{name} (copia)'**
  String copyOfTable(String name);

  /// No description provided for @duplicateTable.
  ///
  /// In es, this message translates to:
  /// **'Duplicar'**
  String get duplicateTable;

  /// No description provided for @useAsDefault.
  ///
  /// In es, this message translates to:
  /// **'Usar por defecto'**
  String get useAsDefault;

  /// No description provided for @tableSource.
  ///
  /// In es, this message translates to:
  /// **'Origen'**
  String get tableSource;

  /// No description provided for @tableVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión'**
  String get tableVersion;

  /// No description provided for @saveNewVersion.
  ///
  /// In es, this message translates to:
  /// **'Guardar como versión nueva'**
  String get saveNewVersion;

  /// No description provided for @importCsv.
  ///
  /// In es, this message translates to:
  /// **'Importar CSV…'**
  String get importCsv;

  /// No description provided for @csvImported.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 valor importado} other{{count} valores importados}} · {ignored, plural, =0{ninguna línea ignorada} =1{1 línea ignorada} other{{ignored} líneas ignoradas}}.'**
  String csvImported(int count, int ignored);

  /// No description provided for @versionSaved.
  ///
  /// In es, this message translates to:
  /// **'Guardada la versión {version}.'**
  String versionSaved(int version);

  /// No description provided for @noChangesToSave.
  ///
  /// In es, this message translates to:
  /// **'Sin cambios: no se crea versión nueva.'**
  String get noChangesToSave;

  /// No description provided for @olderVersionNote.
  ///
  /// In es, this message translates to:
  /// **'Es una versión anterior. Guardarla crea una versión nueva con estos valores.'**
  String get olderVersionNote;

  /// No description provided for @deleteTableTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar «{name}»?'**
  String deleteTableTitle(String name);

  /// No description provided for @deleteTableBody.
  ///
  /// In es, this message translates to:
  /// **'Se borran todas sus versiones. El historial conserva el nombre.'**
  String get deleteTableBody;

  /// No description provided for @deleteTableApps.
  ///
  /// In es, this message translates to:
  /// **'Estas apps pasarán a la PPP predeterminada: {apps}.'**
  String deleteTableApps(String apps);

  /// No description provided for @tableSaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la PPP.'**
  String get tableSaveError;

  /// No description provided for @rateTableField.
  ///
  /// In es, this message translates to:
  /// **'PPP'**
  String get rateTableField;

  /// No description provided for @tableFromSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes ({name})'**
  String tableFromSettings(String name);

  /// No description provided for @historyTable.
  ///
  /// In es, this message translates to:
  /// **'PPP: {name} · v{version}'**
  String historyTable(String name, int version);

  /// No description provided for @historyTableFactory.
  ///
  /// In es, this message translates to:
  /// **'PPP: {name}'**
  String historyTableFactory(String name);

  /// No description provided for @tableDetailsSaved.
  ///
  /// In es, this message translates to:
  /// **'Guardados el nombre y el origen; los valores no cambian.'**
  String get tableDetailsSaved;

  /// No description provided for @farValuesTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Guardar valores muy distintos de los de fábrica?'**
  String get farValuesTitle;

  /// No description provided for @farValuesBody.
  ///
  /// In es, this message translates to:
  /// **'Estos índices son más del doble o menos de la mitad del de fábrica, o estos tipos de cambio más del triple o menos de un tercio. Puede ser un error al teclear o una relación invertida.'**
  String get farValuesBody;

  /// No description provided for @farValueLine.
  ///
  /// In es, this message translates to:
  /// **'{code}: {value} (fábrica {factory})'**
  String farValueLine(String code, String value, String factory);

  /// No description provided for @farValuesMore.
  ///
  /// In es, this message translates to:
  /// **'y {count} más'**
  String farValuesMore(int count);

  /// No description provided for @saveAnyway.
  ///
  /// In es, this message translates to:
  /// **'Guardar igualmente'**
  String get saveAnyway;

  /// No description provided for @localDataUnreadable.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer el archivo de datos locales ({detail}). Store Desk empieza vacío; el archivo tal como estaba está copiado en {backup}.'**
  String localDataUnreadable(String detail, String backup);

  /// No description provided for @localDataSkipped.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Se saltó 1 entrada dañada} other{Se saltaron {count} entradas dañadas}} de los datos locales ({entries}). El resto se cargó; el archivo tal como estaba está copiado en {backup}.'**
  String localDataSkipped(int count, String entries, String backup);

  /// No description provided for @localDataLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer los datos locales: {error}. No se guardará nada hasta que se pueda leer el archivo.'**
  String localDataLoadError(String error);

  /// No description provided for @listingReload.
  ///
  /// In es, this message translates to:
  /// **'Recargar'**
  String get listingReload;

  /// No description provided for @listingDraftMark.
  ///
  /// In es, this message translates to:
  /// **'Borrador'**
  String get listingDraftMark;

  /// No description provided for @listingDiscardField.
  ///
  /// In es, this message translates to:
  /// **'Descartar este cambio'**
  String get listingDiscardField;

  /// No description provided for @listingDiscardLocale.
  ///
  /// In es, this message translates to:
  /// **'Descartar idioma'**
  String get listingDiscardLocale;

  /// No description provided for @listingDiscardAction.
  ///
  /// In es, this message translates to:
  /// **'Descartar'**
  String get listingDiscardAction;

  /// No description provided for @listingDiscardLocaleTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar los cambios de {locale}?'**
  String listingDiscardLocaleTitle(String locale);

  /// No description provided for @listingDiscardLocaleBody.
  ///
  /// In es, this message translates to:
  /// **'Los cambios de este idioma en {store} volverán al texto de la tienda.'**
  String listingDiscardLocaleBody(String store);

  /// No description provided for @listingDiscardAppTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar todo el borrador de {app}?'**
  String listingDiscardAppTitle(String app);

  /// No description provided for @listingDiscardAppBody.
  ///
  /// In es, this message translates to:
  /// **'Todos los cambios sin aplicar de las dos tiendas volverán al texto de la tienda.'**
  String get listingDiscardAppBody;

  /// No description provided for @listingNotConnected.
  ///
  /// In es, this message translates to:
  /// **'Cuenta sin conectar'**
  String get listingNotConnected;

  /// No description provided for @listingNotLinked.
  ///
  /// In es, this message translates to:
  /// **'La app no está vinculada a esta tienda'**
  String get listingNotLinked;

  /// No description provided for @listingStoreError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer la ficha de {store}: {error}'**
  String listingStoreError(String store, String error);

  /// No description provided for @listingCacheError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la última lectura de Google Play: {error}. Los textos mostrados son válidos.'**
  String listingCacheError(String error);

  /// No description provided for @listingGoogleReadAt.
  ///
  /// In es, this message translates to:
  /// **'Leído el {date}'**
  String listingGoogleReadAt(String date);

  /// No description provided for @listingGoogleNote.
  ///
  /// In es, this message translates to:
  /// **'Leer Google Play abre y cierra una edición; puede interrumpir otra edición abierta con la misma cuenta.'**
  String get listingGoogleNote;

  /// No description provided for @listingNoLocales.
  ///
  /// In es, this message translates to:
  /// **'La tienda no devuelve ningún idioma.'**
  String get listingNoLocales;

  /// No description provided for @listingReadOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo lectura'**
  String get listingReadOnly;

  /// No description provided for @listingReadOnlyInfo.
  ///
  /// In es, this message translates to:
  /// **'Nombre y subtítulo en solo lectura: la app no tiene información de la app editable. Se desbloquean al preparar una versión nueva.'**
  String get listingReadOnlyInfo;

  /// No description provided for @listingReadOnlyVersion.
  ///
  /// In es, this message translates to:
  /// **'Descripción, palabras clave y novedades en solo lectura: no hay una versión editable. Se desbloquean al preparar una versión nueva.'**
  String get listingReadOnlyVersion;

  /// No description provided for @listingVersionShown.
  ///
  /// In es, this message translates to:
  /// **'Versión {version} · {state} · {editability}'**
  String listingVersionShown(String version, String state, String editability);

  /// No description provided for @listingEditable.
  ///
  /// In es, this message translates to:
  /// **'Editable'**
  String get listingEditable;

  /// No description provided for @listingPlatform.
  ///
  /// In es, this message translates to:
  /// **'Plataforma'**
  String get listingPlatform;

  /// No description provided for @listingOverLimit.
  ///
  /// In es, this message translates to:
  /// **'Supera el límite ({detail})'**
  String listingOverLimit(String detail);

  /// No description provided for @listingMissingRequired.
  ///
  /// In es, this message translates to:
  /// **'Falta un campo obligatorio: {field}'**
  String listingMissingRequired(String field);

  /// No description provided for @listingDuplicateKeyword.
  ///
  /// In es, this message translates to:
  /// **'Palabra repetida: {word}'**
  String listingDuplicateKeyword(String word);

  /// No description provided for @listingKeywordInTitle.
  ///
  /// In es, this message translates to:
  /// **'La palabra «{word}» ya está en el nombre o el subtítulo'**
  String listingKeywordInTitle(String word);

  /// No description provided for @listingSpaceAfterComma.
  ///
  /// In es, this message translates to:
  /// **'Hay un espacio junto a una coma: la tienda lo cuenta como carácter'**
  String get listingSpaceAfterComma;

  /// No description provided for @listingSaveError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el borrador: {error}'**
  String listingSaveError(String error);

  /// No description provided for @listingFieldAppleName.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get listingFieldAppleName;

  /// No description provided for @listingFieldAppleSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Subtítulo'**
  String get listingFieldAppleSubtitle;

  /// No description provided for @listingFieldAppleDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get listingFieldAppleDescription;

  /// No description provided for @listingFieldAppleKeywords.
  ///
  /// In es, this message translates to:
  /// **'Palabras clave'**
  String get listingFieldAppleKeywords;

  /// No description provided for @listingFieldApplePromotionalText.
  ///
  /// In es, this message translates to:
  /// **'Texto promocional'**
  String get listingFieldApplePromotionalText;

  /// No description provided for @listingWhatsNewInVersions.
  ///
  /// In es, this message translates to:
  /// **'Se escriben en Versiones, al preparar la versión.'**
  String get listingWhatsNewInVersions;

  /// No description provided for @listingWhatsNewEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar en Versiones'**
  String get listingWhatsNewEdit;

  /// No description provided for @listingWhatsNewEmpty.
  ///
  /// In es, this message translates to:
  /// **'Sin novedades escritas.'**
  String get listingWhatsNewEmpty;

  /// No description provided for @versionsEditWhatsNew.
  ///
  /// In es, this message translates to:
  /// **'Editar novedades'**
  String get versionsEditWhatsNew;

  /// No description provided for @fieldResizeHint.
  ///
  /// In es, this message translates to:
  /// **'Arrastra para cambiar la altura. Doble clic para volver a la automática.'**
  String get fieldResizeHint;

  /// No description provided for @listingFieldAppleWhatsNew.
  ///
  /// In es, this message translates to:
  /// **'Novedades'**
  String get listingFieldAppleWhatsNew;

  /// No description provided for @listingFieldGoogleTitle.
  ///
  /// In es, this message translates to:
  /// **'Título'**
  String get listingFieldGoogleTitle;

  /// No description provided for @listingFieldGoogleShortDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción corta'**
  String get listingFieldGoogleShortDescription;

  /// No description provided for @listingFieldGoogleFullDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción completa'**
  String get listingFieldGoogleFullDescription;

  /// No description provided for @listingNoChangesHint.
  ///
  /// In es, this message translates to:
  /// **'Sin cambios: no hay nada que simular ni aplicar.'**
  String get listingNoChangesHint;

  /// No description provided for @listingAddLocale.
  ///
  /// In es, this message translates to:
  /// **'Añadir idioma…'**
  String get listingAddLocale;

  /// No description provided for @listingPrepareVersion.
  ///
  /// In es, this message translates to:
  /// **'Preparar versión'**
  String get listingPrepareVersion;

  /// No description provided for @listingEditPendingVersion.
  ///
  /// In es, this message translates to:
  /// **'Editar versión'**
  String get listingEditPendingVersion;

  /// No description provided for @listingRemovePendingVersion.
  ///
  /// In es, this message translates to:
  /// **'Quitar versión'**
  String get listingRemovePendingVersion;

  /// No description provided for @listingNewLocaleMark.
  ///
  /// In es, this message translates to:
  /// **'Idioma nuevo'**
  String get listingNewLocaleMark;

  /// No description provided for @listingStoreMenu.
  ///
  /// In es, this message translates to:
  /// **'Tienda'**
  String get listingStoreMenu;

  /// No description provided for @listingStoreHasDraft.
  ///
  /// In es, this message translates to:
  /// **'Con borrador'**
  String get listingStoreHasDraft;

  /// No description provided for @listingStoreHasIssues.
  ///
  /// In es, this message translates to:
  /// **'Con avisos'**
  String get listingStoreHasIssues;

  /// No description provided for @listingStoreReadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer'**
  String get listingStoreReadFailed;

  /// No description provided for @listingLocaleIssues.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 aviso} other{{count} avisos}}'**
  String listingLocaleIssues(int count);

  /// No description provided for @listingVersionPending.
  ///
  /// In es, this message translates to:
  /// **'Versión {version} · se creará al aplicar · Editable'**
  String listingVersionPending(String version);

  /// No description provided for @listingAddLocaleTitle.
  ///
  /// In es, this message translates to:
  /// **'Añadir idioma en {store}'**
  String listingAddLocaleTitle(String store);

  /// No description provided for @listingAddLocaleLabel.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get listingAddLocaleLabel;

  /// No description provided for @listingAddLocaleCopy.
  ///
  /// In es, this message translates to:
  /// **'Copiar los textos de'**
  String get listingAddLocaleCopy;

  /// No description provided for @listingAddLocaleCopyNone.
  ///
  /// In es, this message translates to:
  /// **'No copiar (vacío)'**
  String get listingAddLocaleCopyNone;

  /// No description provided for @listingAddLocaleNone.
  ///
  /// In es, this message translates to:
  /// **'No quedan idiomas que añadir.'**
  String get listingAddLocaleNone;

  /// No description provided for @listingAddLocaleAction.
  ///
  /// In es, this message translates to:
  /// **'Añadir'**
  String get listingAddLocaleAction;

  /// No description provided for @listingPrepareTitle.
  ///
  /// In es, this message translates to:
  /// **'Preparar versión de App Store'**
  String get listingPrepareTitle;

  /// No description provided for @listingPrepareBody.
  ///
  /// In es, this message translates to:
  /// **'Se crea al aplicar, junto con los cambios del borrador. Store Desk solo crea la versión: elegir el build y enviar a revisión sigue en App Store Connect.'**
  String get listingPrepareBody;

  /// No description provided for @listingPrepareField.
  ///
  /// In es, this message translates to:
  /// **'Número de versión'**
  String get listingPrepareField;

  /// No description provided for @listingPrepareAction.
  ///
  /// In es, this message translates to:
  /// **'Preparar'**
  String get listingPrepareAction;

  /// No description provided for @listingSimulateTitle.
  ///
  /// In es, this message translates to:
  /// **'Simulación de textos'**
  String get listingSimulateTitle;

  /// No description provided for @listingNothingToApplyTitle.
  ///
  /// In es, this message translates to:
  /// **'Nada que aplicar'**
  String get listingNothingToApplyTitle;

  /// No description provided for @listingNothingToSend.
  ///
  /// In es, this message translates to:
  /// **'No hay cambios que enviar.'**
  String get listingNothingToSend;

  /// No description provided for @listingPlanSend.
  ///
  /// In es, this message translates to:
  /// **'Se enviará'**
  String get listingPlanSend;

  /// No description provided for @listingPlanSkipped.
  ///
  /// In es, this message translates to:
  /// **'No se incluyen'**
  String get listingPlanSkipped;

  /// No description provided for @listingPlanConflicts.
  ///
  /// In es, this message translates to:
  /// **'Conflictos: la tienda cambió después de que empezaras a editar'**
  String get listingPlanConflicts;

  /// No description provided for @listingConflictBase.
  ///
  /// In es, this message translates to:
  /// **'Base: {value}'**
  String listingConflictBase(String value);

  /// No description provided for @listingConflictCurrent.
  ///
  /// In es, this message translates to:
  /// **'Tienda ahora: {value}'**
  String listingConflictCurrent(String value);

  /// No description provided for @listingConflictMine.
  ///
  /// In es, this message translates to:
  /// **'Mío: {value}'**
  String listingConflictMine(String value);

  /// No description provided for @listingNoValue.
  ///
  /// In es, this message translates to:
  /// **'—'**
  String get listingNoValue;

  /// No description provided for @listingStepCreateVersion.
  ///
  /// In es, this message translates to:
  /// **'Crear versión {version} ({platform})'**
  String listingStepCreateVersion(String version, String platform);

  /// No description provided for @listingStepCreateInfoLoc.
  ///
  /// In es, this message translates to:
  /// **'Alta de idioma en la información de la app'**
  String get listingStepCreateInfoLoc;

  /// No description provided for @listingStepCreateVersionLoc.
  ///
  /// In es, this message translates to:
  /// **'Alta de idioma en la versión'**
  String get listingStepCreateVersionLoc;

  /// No description provided for @listingStepPatchInfoLoc.
  ///
  /// In es, this message translates to:
  /// **'Cambios en la información de la app'**
  String get listingStepPatchInfoLoc;

  /// No description provided for @listingStepPatchVersionLoc.
  ///
  /// In es, this message translates to:
  /// **'Cambios en la versión'**
  String get listingStepPatchVersionLoc;

  /// No description provided for @listingStepInsertEdit.
  ///
  /// In es, this message translates to:
  /// **'Abrir una edición de Google Play'**
  String get listingStepInsertEdit;

  /// No description provided for @listingStepPutListing.
  ///
  /// In es, this message translates to:
  /// **'Alta de idioma en la ficha'**
  String get listingStepPutListing;

  /// No description provided for @listingStepPatchListing.
  ///
  /// In es, this message translates to:
  /// **'Cambios en la ficha'**
  String get listingStepPatchListing;

  /// No description provided for @listingStepValidate.
  ///
  /// In es, this message translates to:
  /// **'Validar la edición'**
  String get listingStepValidate;

  /// No description provided for @listingStepCommit.
  ///
  /// In es, this message translates to:
  /// **'Confirmar la edición (ERROR_IF_IN_REVIEW)'**
  String get listingStepCommit;

  /// No description provided for @listingConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'Aplicar los cambios de {app}'**
  String listingConfirmTitle(String app);

  /// No description provided for @listingConfirmStores.
  ///
  /// In es, this message translates to:
  /// **'Tiendas: {value}'**
  String listingConfirmStores(String value);

  /// No description provided for @listingConfirmLocales.
  ///
  /// In es, this message translates to:
  /// **'Idiomas: {value}'**
  String listingConfirmLocales(String value);

  /// No description provided for @listingConfirmFields.
  ///
  /// In es, this message translates to:
  /// **'Campos: {value}'**
  String listingConfirmFields(String value);

  /// No description provided for @listingConfirmAddVersion.
  ///
  /// In es, this message translates to:
  /// **'Se crea la versión {version} ({platform})'**
  String listingConfirmAddVersion(String version, String platform);

  /// No description provided for @listingConfirmAddLocale.
  ///
  /// In es, this message translates to:
  /// **'Se da de alta el idioma {locale} en {store}'**
  String listingConfirmAddLocale(String locale, String store);

  /// No description provided for @listingConfirmGoogleWarning.
  ///
  /// In es, this message translates to:
  /// **'Google Play: al aplicar, los cambios se envían a revisión. Si tienes activada la publicación gestionada (Play Console › Resumen de publicación), no se publican hasta que pulses «Publicar»; si no, se publican cuando Google los aprueba. Si hay un envío en revisión, Google lo rechaza y no cambia nada. Leer y aplicar abren una edición y pueden invalidar otra edición abierta con la misma cuenta de servicio (por ejemplo, una subida desde CI).'**
  String get listingConfirmGoogleWarning;

  /// No description provided for @listingConfirmOnlyVersion.
  ///
  /// In es, this message translates to:
  /// **'Solo se creará la versión: ningún texto de App Store se enviará (chocan con la tienda o no se pueden enviar). Esos textos siguen como borrador.'**
  String get listingConfirmOnlyVersion;

  /// No description provided for @listingConfirmNote.
  ///
  /// In es, this message translates to:
  /// **'La tienda se vuelve a leer justo antes de enviar: si algo cambió, ese cambio no se envía.'**
  String get listingConfirmNote;

  /// No description provided for @listingReading.
  ///
  /// In es, this message translates to:
  /// **'Leyendo las tiendas…'**
  String get listingReading;

  /// No description provided for @listingApplying.
  ///
  /// In es, this message translates to:
  /// **'Aplicando los cambios…'**
  String get listingApplying;

  /// No description provided for @listingStoreChangedAgain.
  ///
  /// In es, this message translates to:
  /// **'La tienda cambió otra vez después de la confirmación y la lista ya no es la que viste. No se ha enviado nada: vuelve a simular.'**
  String get listingStoreChangedAgain;

  /// No description provided for @listingResultTitle.
  ///
  /// In es, this message translates to:
  /// **'Resultado de Aplicar'**
  String get listingResultTitle;

  /// No description provided for @listingStatusApplied.
  ///
  /// In es, this message translates to:
  /// **'Aplicado'**
  String get listingStatusApplied;

  /// No description provided for @listingStatusFailed.
  ///
  /// In es, this message translates to:
  /// **'Fallo: {error}'**
  String listingStatusFailed(String error);

  /// No description provided for @listingStatusConflict.
  ///
  /// In es, this message translates to:
  /// **'Conflicto: la tienda cambió este texto'**
  String get listingStatusConflict;

  /// No description provided for @listingStatusSkipped.
  ///
  /// In es, this message translates to:
  /// **'No enviado: {reason}'**
  String listingStatusSkipped(String reason);

  /// No description provided for @listingResultVersionRow.
  ///
  /// In es, this message translates to:
  /// **'{store} · Versión {version}: {status}'**
  String listingResultVersionRow(String store, String version, String status);

  /// No description provided for @listingResultRereadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo releer App Store tras crear la versión: {error}. Lo que dependía de esa lectura no se envió.'**
  String listingResultRereadError(String error);

  /// No description provided for @listingResultCleanupError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo borrar la edición de Google Play: {error}. Una edición sin confirmar caduca sola.'**
  String listingResultCleanupError(String error);

  /// No description provided for @listingResultCommitUnknown.
  ///
  /// In es, this message translates to:
  /// **'Google Play no confirmó el envío: no se sabe si los textos cambiaron. No se ha borrado la edición. Compruébalo en Play Console antes de repetir.'**
  String get listingResultCommitUnknown;

  /// No description provided for @listingResultDraftNote.
  ///
  /// In es, this message translates to:
  /// **'Lo aplicado ya no es borrador; lo demás sigue como borrador.'**
  String get listingResultDraftNote;

  /// No description provided for @listingHistoryName.
  ///
  /// In es, this message translates to:
  /// **'{app} · Textos'**
  String listingHistoryName(String app);

  /// No description provided for @listingHistoryUnknown.
  ///
  /// In es, this message translates to:
  /// **'Resultado desconocido'**
  String get listingHistoryUnknown;

  /// No description provided for @listingHistoryVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}'**
  String listingHistoryVersion(String version);

  /// No description provided for @listingReasonNoAppleApp.
  ///
  /// In es, this message translates to:
  /// **'La app no está vinculada a App Store.'**
  String get listingReasonNoAppleApp;

  /// No description provided for @listingReasonNoAppleReading.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer App Store.'**
  String get listingReasonNoAppleReading;

  /// No description provided for @listingReasonNoGoogleApp.
  ///
  /// In es, this message translates to:
  /// **'La app no está vinculada a Google Play.'**
  String get listingReasonNoGoogleApp;

  /// No description provided for @listingReasonNoGoogleReading.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer Google Play.'**
  String get listingReasonNoGoogleReading;

  /// No description provided for @listingReasonUnknownLocale.
  ///
  /// In es, this message translates to:
  /// **'El idioma no existe en la tienda.'**
  String get listingReasonUnknownLocale;

  /// No description provided for @listingReasonNoLocalizationId.
  ///
  /// In es, this message translates to:
  /// **'La tienda no devolvió el identificador de este idioma.'**
  String get listingReasonNoLocalizationId;

  /// No description provided for @listingReasonPlatformMismatch.
  ///
  /// In es, this message translates to:
  /// **'Es de otra plataforma ({platform}).'**
  String listingReasonPlatformMismatch(String platform);

  /// No description provided for @listingReasonLockedInfo.
  ///
  /// In es, this message translates to:
  /// **'En solo lectura: no hay información de la app editable.'**
  String get listingReasonLockedInfo;

  /// No description provided for @listingReasonLockedVersion.
  ///
  /// In es, this message translates to:
  /// **'En solo lectura: no hay una versión editable.'**
  String get listingReasonLockedVersion;

  /// No description provided for @listingReasonLocked.
  ///
  /// In es, this message translates to:
  /// **'En solo lectura.'**
  String get listingReasonLocked;

  /// No description provided for @listingReasonNewLocaleIncomplete.
  ///
  /// In es, this message translates to:
  /// **'Idioma nuevo incompleto: falta {fields}.'**
  String listingReasonNewLocaleIncomplete(String fields);

  /// No description provided for @listingReasonNewLocaleNoTarget.
  ///
  /// In es, this message translates to:
  /// **'El idioma nuevo en App Store necesita una versión editable o una versión preparada.'**
  String get listingReasonNewLocaleNoTarget;

  /// No description provided for @listingReasonUnresolvedPlaceholder.
  ///
  /// In es, this message translates to:
  /// **'Depende de un dato que solo existe tras un paso anterior, y ese dato no está.'**
  String get listingReasonUnresolvedPlaceholder;

  /// No description provided for @listingReasonCreateVersionFailed.
  ///
  /// In es, this message translates to:
  /// **'La versión no se pudo crear.'**
  String get listingReasonCreateVersionFailed;

  /// No description provided for @listingReasonRereadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo releer App Store tras crear la versión: {error}'**
  String listingReasonRereadFailed(String error);

  /// No description provided for @listingReasonNoEditableInfo.
  ///
  /// In es, this message translates to:
  /// **'App Store no devolvió una información de app editable para la versión nueva.'**
  String get listingReasonNoEditableInfo;

  /// No description provided for @listingReasonTargetChanged.
  ///
  /// In es, this message translates to:
  /// **'El destino en la tienda cambió: ya no es el editable.'**
  String get listingReasonTargetChanged;

  /// No description provided for @listingReasonStoreChanged.
  ///
  /// In es, this message translates to:
  /// **'La tienda cambió este texto desde la última lectura.'**
  String get listingReasonStoreChanged;

  /// No description provided for @listingReasonLocaleInfoNotCreated.
  ///
  /// In es, this message translates to:
  /// **'El idioma no se creó en la información de la app, así que no se crea en la versión.'**
  String get listingReasonLocaleInfoNotCreated;

  /// No description provided for @listingReasonGoogleEditFailed.
  ///
  /// In es, this message translates to:
  /// **'Otro paso de Google Play falló: la edición se descarta y no se aplica nada.'**
  String get listingReasonGoogleEditFailed;

  /// No description provided for @listingReasonEditDiscarded.
  ///
  /// In es, this message translates to:
  /// **'Google Play rechazó el conjunto: la edición se descartó y nada se aplicó.'**
  String get listingReasonEditDiscarded;

  /// No description provided for @listingReasonCommitOutcomeUnknown.
  ///
  /// In es, this message translates to:
  /// **'resultado desconocido: Google Play no confirmó el envío.'**
  String get listingReasonCommitOutcomeUnknown;

  /// No description provided for @navOverview.
  ///
  /// In es, this message translates to:
  /// **'Resumen'**
  String get navOverview;

  /// No description provided for @overviewRefresh.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get overviewRefresh;

  /// No description provided for @overviewRefreshing.
  ///
  /// In es, this message translates to:
  /// **'Actualizando…'**
  String get overviewRefreshing;

  /// No description provided for @overviewLoading.
  ///
  /// In es, this message translates to:
  /// **'Cargando el resumen…'**
  String get overviewLoading;

  /// No description provided for @overviewDownloads.
  ///
  /// In es, this message translates to:
  /// **'Descargas (30 días)'**
  String get overviewDownloads;

  /// No description provided for @overviewRevenue.
  ///
  /// In es, this message translates to:
  /// **'Ingresos (30 días)'**
  String get overviewRevenue;

  /// No description provided for @overviewRating.
  ///
  /// In es, this message translates to:
  /// **'Puntuación'**
  String get overviewRating;

  /// No description provided for @overviewPublished.
  ///
  /// In es, this message translates to:
  /// **'Publicada'**
  String get overviewPublished;

  /// No description provided for @overviewNotPublished.
  ///
  /// In es, this message translates to:
  /// **'No publicada'**
  String get overviewNotPublished;

  /// No description provided for @overviewNotLinked.
  ///
  /// In es, this message translates to:
  /// **'No enlazada'**
  String get overviewNotLinked;

  /// No description provided for @overviewStatusUnknown.
  ///
  /// In es, this message translates to:
  /// **'Estado desconocido'**
  String get overviewStatusUnknown;

  /// No description provided for @overviewNoRatings.
  ///
  /// In es, this message translates to:
  /// **'Sin valoraciones'**
  String get overviewNoRatings;

  /// No description provided for @overviewMissingVendor.
  ///
  /// In es, this message translates to:
  /// **'Falta el número de vendedor'**
  String get overviewMissingVendor;

  /// No description provided for @overviewMissingBucket.
  ///
  /// In es, this message translates to:
  /// **'Falta el ID del bucket de informes'**
  String get overviewMissingBucket;

  /// No description provided for @overviewNoPermission.
  ///
  /// In es, this message translates to:
  /// **'Sin permiso para los informes'**
  String get overviewNoPermission;

  /// No description provided for @overviewOpenAccounts.
  ///
  /// In es, this message translates to:
  /// **'Ajustes › Cuentas'**
  String get overviewOpenAccounts;

  /// No description provided for @overviewOld.
  ///
  /// In es, this message translates to:
  /// **'antiguo'**
  String get overviewOld;

  /// No description provided for @overviewDataUntil.
  ///
  /// In es, this message translates to:
  /// **'Datos hasta el {date}'**
  String overviewDataUntil(String date);

  /// No description provided for @overviewNoData.
  ///
  /// In es, this message translates to:
  /// **'Sin datos en el periodo'**
  String get overviewNoData;

  /// No description provided for @overviewUpdatedAt.
  ///
  /// In es, this message translates to:
  /// **'Actualizado: {time}'**
  String overviewUpdatedAt(String time);

  /// No description provided for @overviewUnconverted.
  ///
  /// In es, this message translates to:
  /// **'Sin convertir, falta el tipo de cambio: {amounts}'**
  String overviewUnconverted(String amounts);

  /// No description provided for @overviewRefreshFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo actualizar: {error}'**
  String overviewRefreshFailed(String error);

  /// No description provided for @reportsVendorNumber.
  ///
  /// In es, this message translates to:
  /// **'Número de vendedor'**
  String get reportsVendorNumber;

  /// No description provided for @reportsVendorHelp.
  ///
  /// In es, this message translates to:
  /// **'Para descargas e ingresos del Resumen. Está en App Store Connect › Pagos e informes financieros.'**
  String get reportsVendorHelp;

  /// No description provided for @reportsBucket.
  ///
  /// In es, this message translates to:
  /// **'Bucket de informes'**
  String get reportsBucket;

  /// No description provided for @reportsBucketHelp.
  ///
  /// In es, this message translates to:
  /// **'Para descargas, ingresos y puntuación del Resumen. En Play Console › Descargar informes, «Copiar URI de Cloud Storage» (gs://pubsite_prod_…).'**
  String get reportsBucketHelp;

  /// No description provided for @reportsCheck.
  ///
  /// In es, this message translates to:
  /// **'Guardar y comprobar'**
  String get reportsCheck;

  /// No description provided for @reportsOk.
  ///
  /// In es, this message translates to:
  /// **'Guardado. El acceso funciona.'**
  String get reportsOk;

  /// No description provided for @reportsNoRecent.
  ///
  /// In es, this message translates to:
  /// **'Guardado, pero no hay informes en los últimos 7 días: revisa el número de vendedor.'**
  String get reportsNoRecent;

  /// No description provided for @reportsNoPermission.
  ///
  /// In es, this message translates to:
  /// **'Guardado, pero la clave no tiene permiso para leer informes.'**
  String get reportsNoPermission;

  /// No description provided for @reportsSavedNoAccount.
  ///
  /// In es, this message translates to:
  /// **'Guardado. Conecta la cuenta para comprobarlo.'**
  String get reportsSavedNoAccount;

  /// No description provided for @reportsCleared.
  ///
  /// In es, this message translates to:
  /// **'Borrado.'**
  String get reportsCleared;

  /// No description provided for @reportsSaveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar: {error}'**
  String reportsSaveFailed(String error);

  /// No description provided for @reportsCheckFailed.
  ///
  /// In es, this message translates to:
  /// **'Guardado, pero la tienda respondió: {error}'**
  String reportsCheckFailed(String error);

  /// No description provided for @reportsVendorInvalid.
  ///
  /// In es, this message translates to:
  /// **'No se guarda: el número de vendedor son solo cifras.'**
  String get reportsVendorInvalid;

  /// No description provided for @reportsBucketInvalid.
  ///
  /// In es, this message translates to:
  /// **'No se guarda: el ID del bucket empieza por pubsite_prod_ y solo lleva letras, cifras y _.'**
  String get reportsBucketInvalid;

  /// Botón del Resumen de todas las apps: pide cifras nuevas de todas.
  ///
  /// In es, this message translates to:
  /// **'Actualizar todas'**
  String get overviewRefreshAll;

  /// Lectura accesible de la cabecera de una app en el Resumen de todas las apps.
  ///
  /// In es, this message translates to:
  /// **'Abrir {name}'**
  String overviewOpenApp(String name);

  /// Número de valoraciones bajo la media en la tarjeta del Resumen.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 valoración} other{{count} valoraciones}}'**
  String overviewRatingCount(int count);

  /// Lectura accesible del guion de una cifra que falta en el Resumen.
  ///
  /// In es, this message translates to:
  /// **'No disponible'**
  String get overviewUnavailable;

  /// Pie de la tarjeta de una tienda no enlazada en el Resumen.
  ///
  /// In es, this message translates to:
  /// **'Esta app no está enlazada a esta tienda.'**
  String get overviewNotLinkedHint;

  /// No description provided for @demoMode.
  ///
  /// In es, this message translates to:
  /// **'Modo demo'**
  String get demoMode;

  /// No description provided for @demoModeHelp.
  ///
  /// In es, this message translates to:
  /// **'Explora datos de ejemplo con la publicación en tiendas desactivada.'**
  String get demoModeHelp;

  /// No description provided for @demoAccountsUnavailable.
  ///
  /// In es, this message translates to:
  /// **'Modo demo: estas cuentas son simuladas y los cambios no se guardan. Desactiva el modo demo en General para gestionar tus cuentas reales.'**
  String get demoAccountsUnavailable;

  /// No description provided for @portfolioTotals.
  ///
  /// In es, this message translates to:
  /// **'Totales de todas las apps'**
  String get portfolioTotals;

  /// No description provided for @portfolioPeriod.
  ///
  /// In es, this message translates to:
  /// **'Periodo'**
  String get portfolioPeriod;

  /// No description provided for @portfolioWeek.
  ///
  /// In es, this message translates to:
  /// **'7 días'**
  String get portfolioWeek;

  /// No description provided for @portfolioMonth.
  ///
  /// In es, this message translates to:
  /// **'30 días'**
  String get portfolioMonth;

  /// No description provided for @portfolioQuarter.
  ///
  /// In es, this message translates to:
  /// **'90 días'**
  String get portfolioQuarter;

  /// No description provided for @portfolioYear.
  ///
  /// In es, this message translates to:
  /// **'1 año'**
  String get portfolioYear;

  /// No description provided for @portfolioAll.
  ///
  /// In es, this message translates to:
  /// **'Todo'**
  String get portfolioAll;

  /// No description provided for @portfolioHistory.
  ///
  /// In es, this message translates to:
  /// **'Historial disponible'**
  String get portfolioHistory;

  /// No description provided for @portfolioDownloads.
  ///
  /// In es, this message translates to:
  /// **'Descargas e instalaciones'**
  String get portfolioDownloads;

  /// No description provided for @portfolioRevenue.
  ///
  /// In es, this message translates to:
  /// **'Ingresos brutos estimados'**
  String get portfolioRevenue;

  /// No description provided for @portfolioPartial.
  ///
  /// In es, this message translates to:
  /// **'Datos parciales'**
  String get portfolioPartial;

  /// No description provided for @changeStableSemantics.
  ///
  /// In es, this message translates to:
  /// **'Estable respecto al periodo anterior'**
  String get changeStableSemantics;

  /// No description provided for @changeUpSemantics.
  ///
  /// In es, this message translates to:
  /// **'Sube {value} respecto al periodo anterior'**
  String changeUpSemantics(String value);

  /// No description provided for @changeDownSemantics.
  ///
  /// In es, this message translates to:
  /// **'Baja {value} respecto al periodo anterior'**
  String changeDownSemantics(String value);

  /// No description provided for @reportCopyClear.
  ///
  /// In es, this message translates to:
  /// **'Borrar copia local'**
  String get reportCopyClear;

  /// No description provided for @reportCopyClearTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar la copia local de informes?'**
  String get reportCopyClearTitle;

  /// No description provided for @reportCopyClearBody.
  ///
  /// In es, this message translates to:
  /// **'Store Desk volverá a descargar los informes de esta cuenta cuando los necesite. Los informes que la tienda ya no conserva (los diarios de Apple de hace más de un año) no se podrán recuperar.'**
  String get reportCopyClearBody;

  /// No description provided for @reportCopyCleared.
  ///
  /// In es, this message translates to:
  /// **'Copia local de informes borrada.'**
  String get reportCopyCleared;

  /// No description provided for @reportCopyTitle.
  ///
  /// In es, this message translates to:
  /// **'Copia local de informes'**
  String get reportCopyTitle;

  /// No description provided for @reportCopyHelp.
  ///
  /// In es, this message translates to:
  /// **'Los informes ya descargados de esta cuenta se guardan en este dispositivo y solo se piden los que faltan.'**
  String get reportCopyHelp;

  /// No description provided for @admobTitle.
  ///
  /// In es, this message translates to:
  /// **'AdMob'**
  String get admobTitle;

  /// No description provided for @admobHelp.
  ///
  /// In es, this message translates to:
  /// **'Ingresos por anuncios de tus apps. Solo lectura, con tu cuenta de Google.'**
  String get admobHelp;

  /// No description provided for @admobPublisher.
  ///
  /// In es, this message translates to:
  /// **'Cuenta de editor: {id}'**
  String admobPublisher(Object id);

  /// No description provided for @admobNever.
  ///
  /// In es, this message translates to:
  /// **'Nunca'**
  String get admobNever;

  /// No description provided for @admobLastUpdate.
  ///
  /// In es, this message translates to:
  /// **'Última actualización: {when}'**
  String admobLastUpdate(Object when);

  /// No description provided for @admobLink.
  ///
  /// In es, this message translates to:
  /// **'Enlazar AdMob'**
  String get admobLink;

  /// No description provided for @admobWaitingGoogle.
  ///
  /// In es, this message translates to:
  /// **'Esperando a Google…'**
  String get admobWaitingGoogle;

  /// No description provided for @admobImportFromMac.
  ///
  /// In es, this message translates to:
  /// **'Importar desde el Mac'**
  String get admobImportFromMac;

  /// No description provided for @admobUpdate.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get admobUpdate;

  /// No description provided for @admobExportRow.
  ///
  /// In es, this message translates to:
  /// **'Usar en el iPhone'**
  String get admobExportRow;

  /// No description provided for @admobExportHelp.
  ///
  /// In es, this message translates to:
  /// **'Guarda un fichero para «Importar desde el Mac» en el iPhone.'**
  String get admobExportHelp;

  /// No description provided for @admobExport.
  ///
  /// In es, this message translates to:
  /// **'Exportar'**
  String get admobExport;

  /// No description provided for @admobExportTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Exportar la credencial de AdMob?'**
  String get admobExportTitle;

  /// No description provided for @admobExportBody.
  ///
  /// In es, this message translates to:
  /// **'El fichero, sin cifrar, da acceso de lectura a tu cuenta de AdMob. No lo dejes en una carpeta compartida. Pásalo al iPhone (AirDrop o iCloud Drive), impórtalo en Ajustes → Cuentas → AdMob y bórralo después.'**
  String get admobExportBody;

  /// No description provided for @admobExported.
  ///
  /// In es, this message translates to:
  /// **'Guardado en {path}. Bórralo cuando lo hayas importado en el iPhone.'**
  String admobExported(String path);

  /// No description provided for @admobExportFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo exportar: {error}'**
  String admobExportFailed(String error);

  /// No description provided for @admobUnlink.
  ///
  /// In es, this message translates to:
  /// **'Desenlazar'**
  String get admobUnlink;

  /// No description provided for @admobUnlinkTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Desenlazar AdMob?'**
  String get admobUnlinkTitle;

  /// No description provided for @admobUnlinkBody.
  ///
  /// In es, this message translates to:
  /// **'Se borra la credencial de este dispositivo. Los ingresos ya guardados se conservan.'**
  String get admobUnlinkBody;

  /// No description provided for @admobNoClient.
  ///
  /// In es, this message translates to:
  /// **'Esta compilación no trae la configuración del cliente OAuth de AdMob.'**
  String get admobNoClient;

  /// No description provided for @admobRelink.
  ///
  /// In es, this message translates to:
  /// **'Vuelve a enlazar AdMob: la autorización ya no vale. Los datos guardados siguen aquí.'**
  String get admobRelink;

  /// No description provided for @admobLinkFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enlazar AdMob: {error}'**
  String admobLinkFailed(Object error);

  /// No description provided for @admobNoMacCredential.
  ///
  /// In es, this message translates to:
  /// **'No hay credencial de AdMob en el Mac.'**
  String get admobNoMacCredential;

  /// No description provided for @admobUpdateFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo actualizar AdMob: {error}'**
  String admobUpdateFailed(Object error);

  /// No description provided for @admobNoLinkedApps.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay apps de AdMob en el histórico.'**
  String get admobNoLinkedApps;

  /// No description provided for @admobAutoMatch.
  ///
  /// In es, this message translates to:
  /// **'Coincide automáticamente con {app}'**
  String admobAutoMatch(Object app);

  /// No description provided for @admobNoLink.
  ///
  /// In es, this message translates to:
  /// **'Sin asociar'**
  String get admobNoLink;

  /// No description provided for @admobIgnoreApp.
  ///
  /// In es, this message translates to:
  /// **'Ignorar esta app'**
  String get admobIgnoreApp;

  /// No description provided for @admobIgnored.
  ///
  /// In es, this message translates to:
  /// **'Ignorada'**
  String get admobIgnored;

  /// No description provided for @admobUnassignedBanner.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 app de AdMob sin asignar} other{{count} apps de AdMob sin asignar}}'**
  String admobUnassignedBanner(num count);

  /// No description provided for @admobAssign.
  ///
  /// In es, this message translates to:
  /// **'Asignar'**
  String get admobAssign;

  /// No description provided for @admobAssociateTitle.
  ///
  /// In es, this message translates to:
  /// **'Asociar apps de AdMob'**
  String get admobAssociateTitle;

  /// No description provided for @admobAssociate.
  ///
  /// In es, this message translates to:
  /// **'Asociar apps'**
  String get admobAssociate;

  /// No description provided for @admobSales.
  ///
  /// In es, this message translates to:
  /// **'Ventas'**
  String get admobSales;

  /// No description provided for @admobAds.
  ///
  /// In es, this message translates to:
  /// **'Anuncios'**
  String get admobAds;

  /// No description provided for @admobSalesAndAds.
  ///
  /// In es, this message translates to:
  /// **'Ventas + anuncios'**
  String get admobSalesAndAds;

  /// No description provided for @admobEstimated.
  ///
  /// In es, this message translates to:
  /// **'estimado'**
  String get admobEstimated;

  /// No description provided for @navVersions.
  ///
  /// In es, this message translates to:
  /// **'Versiones'**
  String get navVersions;

  /// No description provided for @navScreenshots.
  ///
  /// In es, this message translates to:
  /// **'Capturas e imágenes'**
  String get navScreenshots;

  /// No description provided for @navListing.
  ///
  /// In es, this message translates to:
  /// **'Ficha'**
  String get navListing;

  /// No description provided for @screenshotsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Capturas e imágenes promocionales de la ficha, por tienda e idioma.'**
  String get screenshotsSubtitle;

  /// No description provided for @versionsReload.
  ///
  /// In es, this message translates to:
  /// **'Actualizar'**
  String get versionsReload;

  /// No description provided for @versionsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Esta app todavía no tiene versiones en las tiendas.'**
  String get versionsEmpty;

  /// No description provided for @versionsStoreError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer las versiones de {store}: {error}'**
  String versionsStoreError(String store, String error);

  /// No description provided for @versionsCacheError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar la última lectura de Google Play: {error}. Las versiones mostradas son válidas.'**
  String versionsCacheError(String error);

  /// No description provided for @versionsPlatformAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get versionsPlatformAll;

  /// No description provided for @versionsBuild.
  ///
  /// In es, this message translates to:
  /// **'Build {build}'**
  String versionsBuild(String build);

  /// No description provided for @versionsCodes.
  ///
  /// In es, this message translates to:
  /// **'Código {codes}'**
  String versionsCodes(String codes);

  /// No description provided for @versionsRollout.
  ///
  /// In es, this message translates to:
  /// **'{percent} %'**
  String versionsRollout(int percent);

  /// No description provided for @versionsPhasedDay.
  ///
  /// In es, this message translates to:
  /// **'día {day} de 7'**
  String versionsPhasedDay(int day);

  /// No description provided for @versionsReleaseManual.
  ///
  /// In es, this message translates to:
  /// **'Publicación manual'**
  String get versionsReleaseManual;

  /// No description provided for @versionsReleaseAfterApproval.
  ///
  /// In es, this message translates to:
  /// **'Al aprobarse'**
  String get versionsReleaseAfterApproval;

  /// No description provided for @versionsReleaseScheduled.
  ///
  /// In es, this message translates to:
  /// **'Programada'**
  String get versionsReleaseScheduled;

  /// No description provided for @versionsNotesCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Notas en 1 idioma} other{Notas en {count} idiomas}}'**
  String versionsNotesCount(int count);

  /// No description provided for @versionsNoName.
  ///
  /// In es, this message translates to:
  /// **'Sin nombre'**
  String get versionsNoName;

  /// No description provided for @versionsStatusDraft.
  ///
  /// In es, this message translates to:
  /// **'En preparación'**
  String get versionsStatusDraft;

  /// No description provided for @versionsStatusInReview.
  ///
  /// In es, this message translates to:
  /// **'En revisión'**
  String get versionsStatusInReview;

  /// No description provided for @versionsStatusRejected.
  ///
  /// In es, this message translates to:
  /// **'Rechazada'**
  String get versionsStatusRejected;

  /// No description provided for @versionsStatusReadyToRelease.
  ///
  /// In es, this message translates to:
  /// **'Lista para publicar'**
  String get versionsStatusReadyToRelease;

  /// No description provided for @versionsStatusReleasing.
  ///
  /// In es, this message translates to:
  /// **'Publicando'**
  String get versionsStatusReleasing;

  /// No description provided for @versionsStatusPaused.
  ///
  /// In es, this message translates to:
  /// **'Pausada'**
  String get versionsStatusPaused;

  /// No description provided for @versionsStatusReleased.
  ///
  /// In es, this message translates to:
  /// **'Publicada'**
  String get versionsStatusReleased;

  /// No description provided for @versionsStatusReplaced.
  ///
  /// In es, this message translates to:
  /// **'Sustituida'**
  String get versionsStatusReplaced;

  /// No description provided for @versionsTrackProduction.
  ///
  /// In es, this message translates to:
  /// **'Producción'**
  String get versionsTrackProduction;

  /// No description provided for @versionsTrackBeta.
  ///
  /// In es, this message translates to:
  /// **'Pruebas abiertas'**
  String get versionsTrackBeta;

  /// No description provided for @versionsTrackAlpha.
  ///
  /// In es, this message translates to:
  /// **'Pruebas cerradas'**
  String get versionsTrackAlpha;

  /// No description provided for @versionsTrackInternal.
  ///
  /// In es, this message translates to:
  /// **'Pruebas internas'**
  String get versionsTrackInternal;

  /// No description provided for @versionsScopeVersion.
  ///
  /// In es, this message translates to:
  /// **'De la versión'**
  String get versionsScopeVersion;

  /// No description provided for @versionsScopeNone.
  ///
  /// In es, this message translates to:
  /// **'No existe'**
  String get versionsScopeNone;

  /// No description provided for @releaseTitle.
  ///
  /// In es, this message translates to:
  /// **'Preparar versión de {app}'**
  String releaseTitle(String app);

  /// No description provided for @releaseIntro.
  ///
  /// In es, this message translates to:
  /// **'Prepara la versión en las tiendas sin enviarla a revisión ni publicarla. Lo que escribes se guarda en este Mac hasta Aplicar.'**
  String get releaseIntro;

  /// No description provided for @releaseBack.
  ///
  /// In es, this message translates to:
  /// **'Volver a Versiones'**
  String get releaseBack;

  /// No description provided for @releaseVersionLabel.
  ///
  /// In es, this message translates to:
  /// **'Número de versión'**
  String get releaseVersionLabel;

  /// No description provided for @releaseAppleToggle.
  ///
  /// In es, this message translates to:
  /// **'Preparar en App Store'**
  String get releaseAppleToggle;

  /// No description provided for @releaseGoogleToggle.
  ///
  /// In es, this message translates to:
  /// **'Preparar en Google Play'**
  String get releaseGoogleToggle;

  /// No description provided for @releasePlatform.
  ///
  /// In es, this message translates to:
  /// **'Plataforma'**
  String get releasePlatform;

  /// No description provided for @releaseBuild.
  ///
  /// In es, this message translates to:
  /// **'Build'**
  String get releaseBuild;

  /// No description provided for @releaseBuildNone.
  ///
  /// In es, this message translates to:
  /// **'Sin elegir'**
  String get releaseBuildNone;

  /// No description provided for @releaseBuildEmpty.
  ///
  /// In es, this message translates to:
  /// **'No hay builds procesadas de la {version}. Súbela con Xcode o Transporter y vuelve aquí.'**
  String releaseBuildEmpty(String version);

  /// No description provided for @releaseBuildError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer las builds: {error}'**
  String releaseBuildError(String error);

  /// No description provided for @releaseType.
  ///
  /// In es, this message translates to:
  /// **'Publicación'**
  String get releaseType;

  /// No description provided for @releaseKeep.
  ///
  /// In es, this message translates to:
  /// **'Sin cambiar'**
  String get releaseKeep;

  /// No description provided for @releaseTypeManual.
  ///
  /// In es, this message translates to:
  /// **'Manual'**
  String get releaseTypeManual;

  /// No description provided for @releaseTypeAfterApproval.
  ///
  /// In es, this message translates to:
  /// **'Al aprobarse'**
  String get releaseTypeAfterApproval;

  /// No description provided for @releaseTypeScheduled.
  ///
  /// In es, this message translates to:
  /// **'Programada'**
  String get releaseTypeScheduled;

  /// No description provided for @releasePickDate.
  ///
  /// In es, this message translates to:
  /// **'Elegir fecha'**
  String get releasePickDate;

  /// No description provided for @releasePhased.
  ///
  /// In es, this message translates to:
  /// **'Despliegue en 7 días'**
  String get releasePhased;

  /// No description provided for @releasePhasedOn.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get releasePhasedOn;

  /// No description provided for @releasePhasedOff.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get releasePhasedOff;

  /// No description provided for @releaseVersionCodes.
  ///
  /// In es, this message translates to:
  /// **'Códigos de versión'**
  String get releaseVersionCodes;

  /// No description provided for @releaseVersionCodesHint.
  ///
  /// In es, this message translates to:
  /// **'Separados por comas'**
  String get releaseVersionCodesHint;

  /// No description provided for @releaseGoogleName.
  ///
  /// In es, this message translates to:
  /// **'Nombre del lanzamiento'**
  String get releaseGoogleName;

  /// No description provided for @releaseNotesTitle.
  ///
  /// In es, this message translates to:
  /// **'Novedades'**
  String get releaseNotesTitle;

  /// No description provided for @releaseCopyFromApple.
  ///
  /// In es, this message translates to:
  /// **'Copiar de App Store'**
  String get releaseCopyFromApple;

  /// No description provided for @releaseNoLocales.
  ///
  /// In es, this message translates to:
  /// **'No hay idiomas: abre Textos para leer la ficha de Google Play o de App Store.'**
  String get releaseNoLocales;

  /// No description provided for @releaseDiscard.
  ///
  /// In es, this message translates to:
  /// **'Descartar borrador'**
  String get releaseDiscard;

  /// No description provided for @releaseDiscardTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar el borrador de versión?'**
  String get releaseDiscardTitle;

  /// No description provided for @releaseDiscardBody.
  ///
  /// In es, this message translates to:
  /// **'Se borra lo que has preparado en este Mac. Las novedades de App Store siguen en Textos. No se envía nada a las tiendas.'**
  String get releaseDiscardBody;

  /// No description provided for @releaseReading.
  ///
  /// In es, this message translates to:
  /// **'Leyendo las tiendas…'**
  String get releaseReading;

  /// No description provided for @releaseApplying.
  ///
  /// In es, this message translates to:
  /// **'Preparando la versión…'**
  String get releaseApplying;

  /// No description provided for @releaseSimulateTitle.
  ///
  /// In es, this message translates to:
  /// **'Simulación'**
  String get releaseSimulateTitle;

  /// No description provided for @releaseNothing.
  ///
  /// In es, this message translates to:
  /// **'No hay nada que preparar.'**
  String get releaseNothing;

  /// No description provided for @releaseBlocked.
  ///
  /// In es, this message translates to:
  /// **'No se puede aplicar hasta corregir esto:'**
  String get releaseBlocked;

  /// No description provided for @releaseNotSent.
  ///
  /// In es, this message translates to:
  /// **'No se envía:'**
  String get releaseNotSent;

  /// No description provided for @releaseRequests.
  ///
  /// In es, this message translates to:
  /// **'Peticiones'**
  String get releaseRequests;

  /// No description provided for @releaseConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Preparar la {version} de {app}?'**
  String releaseConfirmTitle(String version, String app);

  /// No description provided for @releaseConfirmNote.
  ///
  /// In es, this message translates to:
  /// **'No se publica nada. En Google Play la versión queda en borrador en el carril elegido; el resto de cambios de la edición se envía a revisión. Con la publicación gestionada activada, nada se publica hasta que pulses «Publicar» en Play Console.'**
  String get releaseConfirmNote;

  /// No description provided for @releaseStoreChanged.
  ///
  /// In es, this message translates to:
  /// **'Las tiendas cambiaron mientras confirmabas. No se ha enviado nada: vuelve a simular.'**
  String get releaseStoreChanged;

  /// No description provided for @releaseResultTitle.
  ///
  /// In es, this message translates to:
  /// **'Resultado'**
  String get releaseResultTitle;

  /// No description provided for @releaseStepCreateVersion.
  ///
  /// In es, this message translates to:
  /// **'Crear la versión {version} ({platform})'**
  String releaseStepCreateVersion(String version, String platform);

  /// No description provided for @releaseStepWhatsNew.
  ///
  /// In es, this message translates to:
  /// **'Novedades de App Store ({locale})'**
  String releaseStepWhatsNew(String locale);

  /// No description provided for @releaseStepReleaseType.
  ///
  /// In es, this message translates to:
  /// **'Publicación: {value}'**
  String releaseStepReleaseType(String value);

  /// No description provided for @releaseStepBuild.
  ///
  /// In es, this message translates to:
  /// **'Build: {value}'**
  String releaseStepBuild(String value);

  /// No description provided for @releaseStepPhasedOn.
  ///
  /// In es, this message translates to:
  /// **'Activar el despliegue en 7 días'**
  String get releaseStepPhasedOn;

  /// No description provided for @releaseStepPhasedOff.
  ///
  /// In es, this message translates to:
  /// **'Quitar el despliegue en 7 días'**
  String get releaseStepPhasedOff;

  /// No description provided for @releaseStepGoogleEdit.
  ///
  /// In es, this message translates to:
  /// **'Abrir una edición'**
  String get releaseStepGoogleEdit;

  /// No description provided for @releaseStepGoogleDraft.
  ///
  /// In es, this message translates to:
  /// **'{track}, en borrador: {name}'**
  String releaseStepGoogleDraft(String track, String name);

  /// No description provided for @releaseStepGoogleReplaces.
  ///
  /// In es, this message translates to:
  /// **'Sustituye el borrador {name}'**
  String releaseStepGoogleReplaces(String name);

  /// No description provided for @releaseStepGoogleCommit.
  ///
  /// In es, this message translates to:
  /// **'Confirmar la edición (se envía a revisión)'**
  String get releaseStepGoogleCommit;

  /// No description provided for @releaseBlockNoVersionString.
  ///
  /// In es, this message translates to:
  /// **'Falta el número de versión.'**
  String get releaseBlockNoVersionString;

  /// No description provided for @releaseBlockOtherEditable.
  ///
  /// In es, this message translates to:
  /// **'App Store ya tiene la {version} en preparación y solo cabe una. Usa ese número o cámbialo en App Store Connect.'**
  String releaseBlockOtherEditable(String version);

  /// No description provided for @releaseBlockTextsPending.
  ///
  /// In es, this message translates to:
  /// **'En Textos hay preparada otra versión ({version}).'**
  String releaseBlockTextsPending(String version);

  /// No description provided for @releaseBlockVersionExists.
  ///
  /// In es, this message translates to:
  /// **'La {version} ya existe en App Store.'**
  String releaseBlockVersionExists(String version);

  /// No description provided for @releaseBlockScheduledNoDate.
  ///
  /// In es, this message translates to:
  /// **'Una publicación programada necesita fecha.'**
  String get releaseBlockScheduledNoDate;

  /// No description provided for @releaseBlockNoVersionCodes.
  ///
  /// In es, this message translates to:
  /// **'Elige al menos un versionCode.'**
  String get releaseBlockNoVersionCodes;

  /// No description provided for @releaseBlockBadVersionCode.
  ///
  /// In es, this message translates to:
  /// **'«{code}» no es un versionCode.'**
  String releaseBlockBadVersionCode(String code);

  /// No description provided for @releaseBlockUnknownVersionCode.
  ///
  /// In es, this message translates to:
  /// **'El versionCode {code} no está subido a Google Play.'**
  String releaseBlockUnknownVersionCode(String code);

  /// No description provided for @releaseBlockAlreadyInProduction.
  ///
  /// In es, this message translates to:
  /// **'El versionCode {code} ya está en producción.'**
  String releaseBlockAlreadyInProduction(String code);

  /// No description provided for @releaseBlockNotesTooLong.
  ///
  /// In es, this message translates to:
  /// **'Las novedades de Google en {locale} pasan de 500 caracteres.'**
  String releaseBlockNotesTooLong(String locale);

  /// No description provided for @releaseBlockReadingOutdated.
  ///
  /// In es, this message translates to:
  /// **'Vuelve a leer Google Play (Actualizar) antes de preparar.'**
  String get releaseBlockReadingOutdated;

  /// No description provided for @releaseSkipUnchanged.
  ///
  /// In es, this message translates to:
  /// **'Ya está así en la tienda.'**
  String get releaseSkipUnchanged;

  /// No description provided for @releaseSkipPhasedStarted.
  ///
  /// In es, this message translates to:
  /// **'El despliegue ya empezó; no se quita.'**
  String get releaseSkipPhasedStarted;

  /// No description provided for @releaseSkipNewVersionNotFound.
  ///
  /// In es, this message translates to:
  /// **'No se encontró la versión nueva al releer App Store.'**
  String get releaseSkipNewVersionNotFound;

  /// No description provided for @releaseSkipTrackChanged.
  ///
  /// In es, this message translates to:
  /// **'La pista de producción cambió en Google Play; no se envió nada.'**
  String get releaseSkipTrackChanged;

  /// No description provided for @releaseHistoryName.
  ///
  /// In es, this message translates to:
  /// **'Versión de {app}'**
  String releaseHistoryName(String app);

  /// No description provided for @shotsTitle.
  ///
  /// In es, this message translates to:
  /// **'Capturas de {app}'**
  String shotsTitle(String app);

  /// No description provided for @shotsIntro.
  ///
  /// In es, this message translates to:
  /// **'Elige las imágenes de cada idioma y dispositivo. Se guardan en este Mac hasta Aplicar. En App Store no se envía nada a revisión; en Google Play, al aplicar, sí.'**
  String get shotsIntro;

  /// No description provided for @shotsApplying.
  ///
  /// In es, this message translates to:
  /// **'Enviando las capturas… (App Store puede tardar un par de minutos en procesarlas)'**
  String get shotsApplying;

  /// No description provided for @shotsConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Aplicar las capturas de {app}?'**
  String shotsConfirmTitle(String app);

  /// No description provided for @shotsConfirmNote.
  ///
  /// In es, this message translates to:
  /// **'Las capturas que hay ahora en estas ranuras se sustituyen. En Google Play el cambio se envía a revisión: con la publicación gestionada activada no se publica hasta que pulses «Publicar» en Play Console; si no, se publica cuando Google lo aprueba.'**
  String get shotsConfirmNote;

  /// No description provided for @shotsHistoryName.
  ///
  /// In es, this message translates to:
  /// **'Capturas de {app}'**
  String shotsHistoryName(String app);

  /// No description provided for @shotsLibrary.
  ///
  /// In es, this message translates to:
  /// **'Biblioteca de imágenes'**
  String get shotsLibrary;

  /// No description provided for @shotsLibraryEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay imágenes. Añade PNG o JPEG: se copian a Store Desk.'**
  String get shotsLibraryEmpty;

  /// No description provided for @shotsAddImages.
  ///
  /// In es, this message translates to:
  /// **'Añadir imágenes'**
  String get shotsAddImages;

  /// No description provided for @shotsAddToSlot.
  ///
  /// In es, this message translates to:
  /// **'Añadir a la ranura que se ve'**
  String get shotsAddToSlot;

  /// No description provided for @shotsRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar de la biblioteca'**
  String get shotsRemove;

  /// No description provided for @shotsRemoveTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Quitar {name}?'**
  String shotsRemoveTitle(String name);

  /// No description provided for @shotsRemoveBody.
  ///
  /// In es, this message translates to:
  /// **'También se quita de las ranuras del borrador donde está. Lo que ya está en las tiendas no cambia.'**
  String get shotsRemoveBody;

  /// No description provided for @shotsNotImages.
  ///
  /// In es, this message translates to:
  /// **'No son PNG ni JPEG: {names}'**
  String shotsNotImages(String names);

  /// No description provided for @shotsNoStore.
  ///
  /// In es, this message translates to:
  /// **'Vincula la app a App Store o Google Play para gestionar sus capturas.'**
  String get shotsNoStore;

  /// No description provided for @shotsReadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer las capturas: {error}'**
  String shotsReadError(String error);

  /// No description provided for @shotsNoAppleVersion.
  ///
  /// In es, this message translates to:
  /// **'No hay ninguna versión en App Store.'**
  String get shotsNoAppleVersion;

  /// No description provided for @shotsAppleEditable.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}: se puede cambiar.'**
  String shotsAppleEditable(String version);

  /// No description provided for @shotsAppleNotEditable.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}: no se puede cambiar ahora. Prepara una versión nueva para cambiar sus capturas.'**
  String shotsAppleNotEditable(String version);

  /// No description provided for @shotsGoogleWholeListing.
  ///
  /// In es, this message translates to:
  /// **'En Google Play las capturas son de toda la ficha, no de una versión. Al aplicar se envían a revisión.'**
  String get shotsGoogleWholeListing;

  /// No description provided for @shotsGooglePhone.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get shotsGooglePhone;

  /// No description provided for @shotsGoogleTablet7.
  ///
  /// In es, this message translates to:
  /// **'Tablet de 7\"'**
  String get shotsGoogleTablet7;

  /// No description provided for @shotsGoogleTablet10.
  ///
  /// In es, this message translates to:
  /// **'Tablet de 10\"'**
  String get shotsGoogleTablet10;

  /// No description provided for @shotsGoogleTv.
  ///
  /// In es, this message translates to:
  /// **'TV'**
  String get shotsGoogleTv;

  /// No description provided for @shotsGoogleWear.
  ///
  /// In es, this message translates to:
  /// **'Wear OS'**
  String get shotsGoogleWear;

  /// No description provided for @shotsNoLocales.
  ///
  /// In es, this message translates to:
  /// **'No hay idiomas para elegir.'**
  String get shotsNoLocales;

  /// No description provided for @shotsLocale.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get shotsLocale;

  /// No description provided for @shotsDevice.
  ///
  /// In es, this message translates to:
  /// **'Dispositivo'**
  String get shotsDevice;

  /// No description provided for @shotsInStore.
  ///
  /// In es, this message translates to:
  /// **'En la tienda ahora ({count})'**
  String shotsInStore(int count);

  /// No description provided for @shotsNone.
  ///
  /// In es, this message translates to:
  /// **'Ninguna.'**
  String get shotsNone;

  /// No description provided for @shotsDraftNone.
  ///
  /// In es, this message translates to:
  /// **'Sin cambios: esta ranura se deja como está.'**
  String get shotsDraftNone;

  /// No description provided for @shotsDraft.
  ///
  /// In es, this message translates to:
  /// **'Borrador: {count} de {max}'**
  String shotsDraft(int count, int max);

  /// No description provided for @shotsStart.
  ///
  /// In es, this message translates to:
  /// **'Cambiar esta ranura'**
  String get shotsStart;

  /// No description provided for @shotsMore.
  ///
  /// In es, this message translates to:
  /// **'Más'**
  String get shotsMore;

  /// No description provided for @shotsCopyToAll.
  ///
  /// In es, this message translates to:
  /// **'Usar estas en todos los idiomas'**
  String get shotsCopyToAll;

  /// No description provided for @shotsCopyFrom.
  ///
  /// In es, this message translates to:
  /// **'Copiar de {locale}'**
  String shotsCopyFrom(String locale);

  /// No description provided for @shotsUseApple.
  ///
  /// In es, this message translates to:
  /// **'Usar las de App Store ({locale} · {slot})'**
  String shotsUseApple(String locale, String slot);

  /// No description provided for @shotsLeave.
  ///
  /// In es, this message translates to:
  /// **'No cambiar esta ranura'**
  String get shotsLeave;

  /// No description provided for @shotsWillRemoveAll.
  ///
  /// In es, this message translates to:
  /// **'Si aplicas así, se quitan las {count} que hay ahora.'**
  String shotsWillRemoveAll(int count);

  /// No description provided for @shotsDraftEmpty.
  ///
  /// In es, this message translates to:
  /// **'Vacía. Añade imágenes de la biblioteca.'**
  String get shotsDraftEmpty;

  /// No description provided for @shotsMoveLeft.
  ///
  /// In es, this message translates to:
  /// **'Antes'**
  String get shotsMoveLeft;

  /// No description provided for @shotsMoveRight.
  ///
  /// In es, this message translates to:
  /// **'Después'**
  String get shotsMoveRight;

  /// No description provided for @shotsTakeOut.
  ///
  /// In es, this message translates to:
  /// **'Sacar de la ranura'**
  String get shotsTakeOut;

  /// No description provided for @shotsPending.
  ///
  /// In es, this message translates to:
  /// **'Cambios pendientes'**
  String get shotsPending;

  /// No description provided for @shotsPendingNone.
  ///
  /// In es, this message translates to:
  /// **'No hay cambios pendientes.'**
  String get shotsPendingNone;

  /// No description provided for @shotsCount.
  ///
  /// In es, this message translates to:
  /// **'{count} imágenes'**
  String shotsCount(int count);

  /// No description provided for @shotsDiscard.
  ///
  /// In es, this message translates to:
  /// **'Descartar cambios'**
  String get shotsDiscard;

  /// No description provided for @shotsPlanChanges.
  ///
  /// In es, this message translates to:
  /// **'Ranuras que cambian: {count}'**
  String shotsPlanChanges(int count);

  /// No description provided for @shotsPlanCounts.
  ///
  /// In es, this message translates to:
  /// **'{before} → {after} imágenes'**
  String shotsPlanCounts(int before, int after);

  /// No description provided for @shotsPlanUpload.
  ///
  /// In es, this message translates to:
  /// **'Imágenes que se suben a App Store: {count}'**
  String shotsPlanUpload(int count);

  /// No description provided for @shotsPlanUnchanged.
  ///
  /// In es, this message translates to:
  /// **'Ranuras que ya están igual: {count}'**
  String shotsPlanUnchanged(int count);

  /// No description provided for @shotsIssueTooMany.
  ///
  /// In es, this message translates to:
  /// **'más de {max} imágenes'**
  String shotsIssueTooMany(String max);

  /// No description provided for @shotsIssueTooFew.
  ///
  /// In es, this message translates to:
  /// **'hacen falta al menos {min} capturas de teléfono'**
  String shotsIssueTooFew(String min);

  /// No description provided for @shotsIssueAppleSize.
  ///
  /// In es, this message translates to:
  /// **'medida no válida (admite {sizes})'**
  String shotsIssueAppleSize(String sizes);

  /// No description provided for @shotsIssueAssetFailed.
  ///
  /// In es, this message translates to:
  /// **'App Store rechazó la imagen ({detail})'**
  String shotsIssueAssetFailed(String detail);

  /// No description provided for @shotsIssueNoAppleApp.
  ///
  /// In es, this message translates to:
  /// **'la app no está en App Store'**
  String get shotsIssueNoAppleApp;

  /// No description provided for @shotsIssueNoAppleReading.
  ///
  /// In es, this message translates to:
  /// **'no se pudo leer App Store'**
  String get shotsIssueNoAppleReading;

  /// No description provided for @shotsIssueNoEditableVersion.
  ///
  /// In es, this message translates to:
  /// **'no hay versión que se pueda cambiar'**
  String get shotsIssueNoEditableVersion;

  /// No description provided for @shotsIssueUnknownGroup.
  ///
  /// In es, this message translates to:
  /// **'dispositivo que esta versión no admite'**
  String get shotsIssueUnknownGroup;

  /// No description provided for @shotsIssueNoLocale.
  ///
  /// In es, this message translates to:
  /// **'idioma que la versión no tiene'**
  String get shotsIssueNoLocale;

  /// No description provided for @shotsIssueNotInLibrary.
  ///
  /// In es, this message translates to:
  /// **'la imagen ya no está en la biblioteca'**
  String get shotsIssueNotInLibrary;

  /// No description provided for @shotsIssueNoGoogleApp.
  ///
  /// In es, this message translates to:
  /// **'la app no está en Google Play'**
  String get shotsIssueNoGoogleApp;

  /// No description provided for @shotsIssueNoGoogleReading.
  ///
  /// In es, this message translates to:
  /// **'no se pudo leer Google Play'**
  String get shotsIssueNoGoogleReading;

  /// No description provided for @shotsIssueFormat.
  ///
  /// In es, this message translates to:
  /// **'solo PNG o JPEG'**
  String get shotsIssueFormat;

  /// No description provided for @shotsIssueAlpha.
  ///
  /// In es, this message translates to:
  /// **'no puede tener transparencia'**
  String get shotsIssueAlpha;

  /// No description provided for @shotsIssueTooBig.
  ///
  /// In es, this message translates to:
  /// **'archivo demasiado grande'**
  String get shotsIssueTooBig;

  /// No description provided for @shotsIssueGoogleSize.
  ///
  /// In es, this message translates to:
  /// **'cada lado entre 320 y 3840 px'**
  String get shotsIssueGoogleSize;

  /// No description provided for @shotsIssueGoogleRatio.
  ///
  /// In es, this message translates to:
  /// **'el lado largo no puede pasar del doble del corto'**
  String get shotsIssueGoogleRatio;

  /// No description provided for @shotsIssueStoreChanged.
  ///
  /// In es, this message translates to:
  /// **'la tienda cambió desde la simulación'**
  String get shotsIssueStoreChanged;

  /// No description provided for @shotsIssueUploadFailed.
  ///
  /// In es, this message translates to:
  /// **'no se pudo subir una imagen'**
  String get shotsIssueUploadFailed;

  /// No description provided for @shotsIssueAssetProcessing.
  ///
  /// In es, this message translates to:
  /// **'App Store aún procesa las imágenes; vuelve a aplicar en unos minutos'**
  String get shotsIssueAssetProcessing;

  /// No description provided for @shotsIssuePartial.
  ///
  /// In es, this message translates to:
  /// **'quedó a medias: revisa la ranura y vuelve a aplicar'**
  String get shotsIssuePartial;

  /// No description provided for @shotsIssueEditDiscarded.
  ///
  /// In es, this message translates to:
  /// **'no se aplicó (otra ranura de Google falló)'**
  String get shotsIssueEditDiscarded;

  /// No description provided for @shotsIssueGoogleEditFailed.
  ///
  /// In es, this message translates to:
  /// **'no se pudo abrir la edición de Google Play'**
  String get shotsIssueGoogleEditFailed;

  /// No description provided for @shotsDuoOuter.
  ///
  /// In es, this message translates to:
  /// **'iPhone Duo · pantalla exterior'**
  String get shotsDuoOuter;

  /// No description provided for @shotsDuoInner.
  ///
  /// In es, this message translates to:
  /// **'iPhone Duo · pantalla interior'**
  String get shotsDuoInner;

  /// No description provided for @shotsDynamicIslandLarge.
  ///
  /// In es, this message translates to:
  /// **'Dynamic Island grande'**
  String get shotsDynamicIslandLarge;

  /// No description provided for @shotsDynamicIslandMedium.
  ///
  /// In es, this message translates to:
  /// **'Dynamic Island mediano'**
  String get shotsDynamicIslandMedium;

  /// No description provided for @shotsFaceIdLarge.
  ///
  /// In es, this message translates to:
  /// **'Face ID grande'**
  String get shotsFaceIdLarge;

  /// No description provided for @shotsFaceIdMedium.
  ///
  /// In es, this message translates to:
  /// **'Face ID mediano'**
  String get shotsFaceIdMedium;

  /// No description provided for @shotsRequired.
  ///
  /// In es, this message translates to:
  /// **'obligatoria'**
  String get shotsRequired;

  /// No description provided for @shotsAllDevices.
  ///
  /// In es, this message translates to:
  /// **'Todos los tamaños'**
  String get shotsAllDevices;

  /// No description provided for @shotsGoogleRules.
  ///
  /// In es, this message translates to:
  /// **'Google: cada lado entre 320 y 3840 px, el largo como mucho el doble del corto, hasta 15 MB, sin transparencia; teléfono de 2 a 8.'**
  String get shotsGoogleRules;

  /// No description provided for @mcpTitle.
  ///
  /// In es, this message translates to:
  /// **'Servidor MCP'**
  String get mcpTitle;

  /// No description provided for @mcpHelp.
  ///
  /// In es, this message translates to:
  /// **'Deja que los agentes de IA de este ordenador (Claude, Cursor…) consulten tus apps, productos, precios, textos y anuncios. Solo lectura.'**
  String get mcpHelp;

  /// No description provided for @mcpOn.
  ///
  /// In es, this message translates to:
  /// **'Encendido'**
  String get mcpOn;

  /// No description provided for @mcpOff.
  ///
  /// In es, this message translates to:
  /// **'Apagado'**
  String get mcpOff;

  /// No description provided for @mcpSwitch.
  ///
  /// In es, this message translates to:
  /// **'Atender a los agentes de IA'**
  String get mcpSwitch;

  /// No description provided for @mcpOnlyOpen.
  ///
  /// In es, this message translates to:
  /// **'Solo funciona con Store Desk abierto y solo desde este ordenador.'**
  String get mcpOnlyOpen;

  /// No description provided for @mcpDemo.
  ///
  /// In es, this message translates to:
  /// **'En la demo el servidor no atiende: no hay datos reales que servir.'**
  String get mcpDemo;

  /// No description provided for @mcpStarting.
  ///
  /// In es, this message translates to:
  /// **'Encendiendo…'**
  String get mcpStarting;

  /// No description provided for @mcpPortBusy.
  ///
  /// In es, this message translates to:
  /// **'No se pudo encender: otro programa usa el puerto {port}. Ciérralo y pulsa Reintentar.'**
  String mcpPortBusy(int port);

  /// No description provided for @mcpKeychainFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer ni guardar la clave en el llavero.'**
  String get mcpKeychainFailed;

  /// No description provided for @mcpOtherFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo encender el servidor.'**
  String get mcpOtherFailed;

  /// No description provided for @mcpSaveFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el cambio.'**
  String get mcpSaveFailed;

  /// No description provided for @mcpRetry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get mcpRetry;

  /// No description provided for @mcpAddress.
  ///
  /// In es, this message translates to:
  /// **'Dirección'**
  String get mcpAddress;

  /// No description provided for @mcpKey.
  ///
  /// In es, this message translates to:
  /// **'Clave'**
  String get mcpKey;

  /// No description provided for @mcpShowKey.
  ///
  /// In es, this message translates to:
  /// **'Mostrar'**
  String get mcpShowKey;

  /// No description provided for @mcpHideKey.
  ///
  /// In es, this message translates to:
  /// **'Ocultar'**
  String get mcpHideKey;

  /// No description provided for @mcpCopy.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get mcpCopy;

  /// No description provided for @mcpCopied.
  ///
  /// In es, this message translates to:
  /// **'Copiado.'**
  String get mcpCopied;

  /// No description provided for @mcpNewKey.
  ///
  /// In es, this message translates to:
  /// **'Nueva clave'**
  String get mcpNewKey;

  /// No description provided for @mcpNewKeyTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Generar una clave nueva?'**
  String get mcpNewKeyTitle;

  /// No description provided for @mcpNewKeyBody.
  ///
  /// In es, this message translates to:
  /// **'La clave actual dejará de valer al momento. Tendrás que poner la nueva en cada agente.'**
  String get mcpNewKeyBody;

  /// No description provided for @mcpNewKeyDone.
  ///
  /// In es, this message translates to:
  /// **'Clave nueva lista. Actualízala en tus agentes.'**
  String get mcpNewKeyDone;

  /// No description provided for @mcpConnectTitle.
  ///
  /// In es, this message translates to:
  /// **'Cómo conectar un agente'**
  String get mcpConnectTitle;

  /// No description provided for @mcpConnectHelp.
  ///
  /// In es, this message translates to:
  /// **'Copia el bloque de tu agente. Ya lleva la dirección y la clave. No lo compartas: da acceso a tus datos.'**
  String get mcpConnectHelp;

  /// No description provided for @mcpClaudeCode.
  ///
  /// In es, this message translates to:
  /// **'Claude Code (en una terminal)'**
  String get mcpClaudeCode;

  /// No description provided for @mcpUrlClients.
  ///
  /// In es, this message translates to:
  /// **'Cursor y otros clientes con dirección y cabeceras'**
  String get mcpUrlClients;

  /// No description provided for @mcpClaudeDesktop.
  ///
  /// In es, this message translates to:
  /// **'Claude Desktop (claude_desktop_config.json; necesita Node)'**
  String get mcpClaudeDesktop;

  /// No description provided for @draftImport.
  ///
  /// In es, this message translates to:
  /// **'Importar borrador…'**
  String get draftImport;

  /// No description provided for @draftImportReading.
  ///
  /// In es, this message translates to:
  /// **'Leyendo la carpeta y las fichas de las tiendas…'**
  String get draftImportReading;

  /// No description provided for @draftImportNoJson.
  ///
  /// In es, this message translates to:
  /// **'La carpeta no tiene un JSON de fichas válido.'**
  String get draftImportNoJson;

  /// No description provided for @draftImportReadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer la carpeta: {error}'**
  String draftImportReadError(String error);

  /// No description provided for @draftImportTitle.
  ///
  /// In es, this message translates to:
  /// **'Importar borrador de {app}'**
  String draftImportTitle(String app);

  /// No description provided for @draftImportSummary.
  ///
  /// In es, this message translates to:
  /// **'De {source}: {edits} campos de texto, {locales} idiomas nuevos y {slots} ranuras de capturas ({images} imágenes). Las ranuras importadas se sustituyen. No se envía nada: después revisa, simula y aplica. Aplica primero los textos para que existan los idiomas nuevos y luego las capturas.'**
  String draftImportSummary(
      String source, int edits, int locales, int slots, int images);

  /// No description provided for @draftImportNewLocales.
  ///
  /// In es, this message translates to:
  /// **'Idiomas nuevos'**
  String get draftImportNewLocales;

  /// No description provided for @draftImportSkipped.
  ///
  /// In es, this message translates to:
  /// **'Avisos'**
  String get draftImportSkipped;

  /// No description provided for @draftImportConfirm.
  ///
  /// In es, this message translates to:
  /// **'Guardar en el borrador'**
  String get draftImportConfirm;

  /// No description provided for @draftImportDone.
  ///
  /// In es, this message translates to:
  /// **'Borrador importado: {edits} campos y {slots} ranuras.'**
  String draftImportDone(int edits, int slots);

  /// No description provided for @shotsKindScreenshots.
  ///
  /// In es, this message translates to:
  /// **'Capturas'**
  String get shotsKindScreenshots;

  /// No description provided for @shotsKindHeader.
  ///
  /// In es, this message translates to:
  /// **'Cabecera'**
  String get shotsKindHeader;

  /// No description provided for @shotsKindSearch.
  ///
  /// In es, this message translates to:
  /// **'Búsqueda'**
  String get shotsKindSearch;

  /// No description provided for @shotsGoogleFeature.
  ///
  /// In es, this message translates to:
  /// **'Gráfico destacado'**
  String get shotsGoogleFeature;

  /// No description provided for @shotsGoogleIcon.
  ///
  /// In es, this message translates to:
  /// **'Icono'**
  String get shotsGoogleIcon;

  /// No description provided for @shotsGoogleTvBanner.
  ///
  /// In es, this message translates to:
  /// **'Banner de TV'**
  String get shotsGoogleTvBanner;

  /// No description provided for @shotsUseHeader.
  ///
  /// In es, this message translates to:
  /// **'Usar la cabecera ({locale})'**
  String shotsUseHeader(String locale);

  /// No description provided for @shotsCreativeNote.
  ///
  /// In es, this message translates to:
  /// **'Una imagen por dispositivo. Se coloca en la versión en preparación y sale con ella; solo se ve en iOS y iPadOS 27 o posterior.'**
  String get shotsCreativeNote;

  /// No description provided for @shotsGoogleFeatureRules.
  ///
  /// In es, this message translates to:
  /// **'Google: 1024×500 px, JPEG o PNG sin transparencia, una por idioma.'**
  String get shotsGoogleFeatureRules;

  /// No description provided for @shotsGoogleIconRules.
  ///
  /// In es, this message translates to:
  /// **'Google: 512×512 px, PNG (puede tener transparencia), hasta 1 MB, uno por idioma.'**
  String get shotsGoogleIconRules;

  /// No description provided for @shotsGoogleTvBannerRules.
  ///
  /// In es, this message translates to:
  /// **'Google: 1280×720 px, JPEG o PNG sin transparencia, uno por idioma (solo apps de Android TV).'**
  String get shotsGoogleTvBannerRules;

  /// No description provided for @shotsIssueExactSize.
  ///
  /// In es, this message translates to:
  /// **'tiene que medir {size}'**
  String shotsIssueExactSize(String size);

  /// No description provided for @shotsIssuePngOnly.
  ///
  /// In es, this message translates to:
  /// **'solo PNG'**
  String get shotsIssuePngOnly;

  /// No description provided for @writeProgressBatch.
  ///
  /// In es, this message translates to:
  /// **'Lote {batch} de {batches}'**
  String writeProgressBatch(int batch, int batches);

  /// No description provided for @writeProgressElapsed.
  ///
  /// In es, this message translates to:
  /// **'Transcurrido: {time}'**
  String writeProgressElapsed(String time);

  /// No description provided for @writeProgressRemaining.
  ///
  /// In es, this message translates to:
  /// **'Quedan unos {time}'**
  String writeProgressRemaining(String time);

  /// No description provided for @writeProgressEstimating.
  ///
  /// In es, this message translates to:
  /// **'Calculando el tiempo restante…'**
  String get writeProgressEstimating;

  /// No description provided for @writeProgressImages.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} imágenes'**
  String writeProgressImages(int done, int total);

  /// No description provided for @writeProgressCountries.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} países'**
  String writeProgressCountries(int done, int total);

  /// No description provided for @writeProgressRequests.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} envíos'**
  String writeProgressRequests(int done, int total);

  /// No description provided for @writeProgressRetryNote.
  ///
  /// In es, this message translates to:
  /// **'Se envía por lotes. Si la tienda está ocupada (503), se reintenta sola.'**
  String get writeProgressRetryNote;

  /// No description provided for @shotsGoogleStageNote.
  ///
  /// In es, this message translates to:
  /// **'Google Play sube y valida estas ranuras en una edición temporal. No lo hagas durante otro despliegue de Play. No se envía nada a revisión hasta que vuelvas a confirmar. Las ranuras de App Store seleccionadas se aplican normalmente.'**
  String get shotsGoogleStageNote;

  /// No description provided for @shotsApplyAppleNote.
  ///
  /// In es, this message translates to:
  /// **'Se sustituyen las capturas que hay ahora en estas ranuras de App Store.'**
  String get shotsApplyAppleNote;

  /// No description provided for @shotsGoogleStageAction.
  ///
  /// In es, this message translates to:
  /// **'Subir y validar'**
  String get shotsGoogleStageAction;

  /// No description provided for @shotsGoogleStageReady.
  ///
  /// In es, this message translates to:
  /// **'Todas las ranuras de Google Play seleccionadas se han subido y validado en una edición temporal. No se han enviado a revisión. La edición puede caducar o invalidarse si se hace otro cambio.'**
  String get shotsGoogleStageReady;

  /// No description provided for @shotsGoogleReviewAction.
  ///
  /// In es, this message translates to:
  /// **'Enviar a revisión en Google Play'**
  String get shotsGoogleReviewAction;

  /// No description provided for @shotsGoogleKeepDraft.
  ///
  /// In es, this message translates to:
  /// **'Conservar borrador local'**
  String get shotsGoogleKeepDraft;

  /// No description provided for @shotsGoogleKeptDraft.
  ///
  /// In es, this message translates to:
  /// **'No se ha enviado. Se conserva el borrador local.'**
  String get shotsGoogleKeptDraft;

  /// No description provided for @shotsSendingTitle.
  ///
  /// In es, this message translates to:
  /// **'Enviando las capturas'**
  String get shotsSendingTitle;

  /// No description provided for @shotsSendingNote.
  ///
  /// In es, this message translates to:
  /// **'App Store tarda un poco en procesar cada imagen antes de colocarla.'**
  String get shotsSendingNote;

  /// No description provided for @shotsAnyDevice.
  ///
  /// In es, this message translates to:
  /// **'Todos los dispositivos'**
  String get shotsAnyDevice;

  /// No description provided for @coreGoogleAutoReview.
  ///
  /// In es, this message translates to:
  /// **'Google Play envía esta app a revisión automáticamente y no deja guardar los cambios sin enviarlos. No se ha aplicado nada. Revisa Play Console › Resumen de publicación.'**
  String get coreGoogleAutoReview;

  /// No description provided for @coreGoogleDailySaveQuota.
  ///
  /// In es, this message translates to:
  /// **'Google Play ha llegado al límite diario de cambios guardados de esta app. No se ha aplicado nada. Se renueva a medianoche de California (hacia las 9:00 en España).'**
  String get coreGoogleDailySaveQuota;

  /// No description provided for @coreGoogleDailyQueryQuota.
  ///
  /// In es, this message translates to:
  /// **'Store Desk ha gastado las consultas diarias a Google Play. Se renuevan a medianoche de California (hacia las 9:00 en España).'**
  String get coreGoogleDailyQueryQuota;

  /// No description provided for @listingFieldApplePrivacyUrl.
  ///
  /// In es, this message translates to:
  /// **'URL de la política de privacidad'**
  String get listingFieldApplePrivacyUrl;

  /// No description provided for @listingFieldAppleSupportUrl.
  ///
  /// In es, this message translates to:
  /// **'URL de soporte'**
  String get listingFieldAppleSupportUrl;

  /// No description provided for @listingCopyUrls.
  ///
  /// In es, this message translates to:
  /// **'Copiar URL a otros idiomas…'**
  String get listingCopyUrls;

  /// No description provided for @listingCopyUrlsTitle.
  ///
  /// In es, this message translates to:
  /// **'Copiar las URL de privacidad y soporte'**
  String get listingCopyUrlsTitle;

  /// No description provided for @listingCopyUrlsFrom.
  ///
  /// In es, this message translates to:
  /// **'Copiar de'**
  String get listingCopyUrlsFrom;

  /// No description provided for @listingCopyUrlsMissing.
  ///
  /// In es, this message translates to:
  /// **'Solo a los idiomas que no las tienen'**
  String get listingCopyUrlsMissing;

  /// No description provided for @listingCopyUrlsAll.
  ///
  /// In es, this message translates to:
  /// **'A todos los idiomas (sustituye las que hay)'**
  String get listingCopyUrlsAll;

  /// No description provided for @listingCopyUrlsNote.
  ///
  /// In es, this message translates to:
  /// **'Quedan en el borrador: puedes personalizarlas en cada idioma antes de aplicar.'**
  String get listingCopyUrlsNote;

  /// No description provided for @listingCopyUrlsAction.
  ///
  /// In es, this message translates to:
  /// **'Copiar'**
  String get listingCopyUrlsAction;

  /// No description provided for @listingCopyUrlsNone.
  ///
  /// In es, this message translates to:
  /// **'Ningún idioma tiene todavía URL de privacidad ni de soporte. Escríbelas en uno y cópialas a los demás.'**
  String get listingCopyUrlsNone;

  /// No description provided for @listingMissingUrl.
  ///
  /// In es, this message translates to:
  /// **'Falta: App Store la pide al enviar a revisión. Usa «Copiar URL a otros idiomas» o escríbela.'**
  String get listingMissingUrl;

  /// No description provided for @listingConfirmMissingUrls.
  ///
  /// In es, this message translates to:
  /// **'Idiomas nuevos de App Store sin URL de privacidad o de soporte: {locales}'**
  String listingConfirmMissingUrls(String locales);

  /// No description provided for @scopeTagVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}'**
  String scopeTagVersion(String version);

  /// No description provided for @scopeTagListing.
  ///
  /// In es, this message translates to:
  /// **'Toda la ficha'**
  String get scopeTagListing;

  /// No description provided for @pendingBarTitle.
  ///
  /// In es, this message translates to:
  /// **'Pendiente de aplicar:'**
  String get pendingBarTitle;

  /// No description provided for @pendingDiscard.
  ///
  /// In es, this message translates to:
  /// **'Descartar'**
  String get pendingDiscard;

  /// No description provided for @shotsKindGoogle.
  ///
  /// In es, this message translates to:
  /// **'{type} (Google Play)'**
  String shotsKindGoogle(String type);

  /// No description provided for @shotsSearchLabel.
  ///
  /// In es, this message translates to:
  /// **'Buscar idioma'**
  String get shotsSearchLabel;

  /// No description provided for @shotsSearchHint.
  ///
  /// In es, this message translates to:
  /// **'es, ja, pt-BR…'**
  String get shotsSearchHint;

  /// No description provided for @shotsFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get shotsFilterAll;

  /// No description provided for @shotsFilterChanged.
  ///
  /// In es, this message translates to:
  /// **'Con cambios'**
  String get shotsFilterChanged;

  /// No description provided for @shotsFilterIncomplete.
  ///
  /// In es, this message translates to:
  /// **'Incompletos'**
  String get shotsFilterIncomplete;

  /// No description provided for @shotsFilterProblems.
  ///
  /// In es, this message translates to:
  /// **'Con problemas'**
  String get shotsFilterProblems;

  /// No description provided for @shotsMainDevicesOnly.
  ///
  /// In es, this message translates to:
  /// **'Solo dispositivos principales'**
  String get shotsMainDevicesOnly;

  /// No description provided for @shotsShown.
  ///
  /// In es, this message translates to:
  /// **'Se ven {shown} de {total} idiomas'**
  String shotsShown(int shown, int total);

  /// No description provided for @shotsNoMatch.
  ///
  /// In es, this message translates to:
  /// **'Ningún idioma coincide con la búsqueda o el filtro.'**
  String get shotsNoMatch;

  /// No description provided for @shotsLegend.
  ///
  /// In es, this message translates to:
  /// **'Leyenda:'**
  String get shotsLegend;

  /// No description provided for @shotsLegendSame.
  ///
  /// In es, this message translates to:
  /// **'igual que en la tienda'**
  String get shotsLegendSame;

  /// No description provided for @shotsLegendChanged.
  ///
  /// In es, this message translates to:
  /// **'borrador sin aplicar'**
  String get shotsLegendChanged;

  /// No description provided for @shotsLegendMissing.
  ///
  /// In es, this message translates to:
  /// **'obligatoria vacía'**
  String get shotsLegendMissing;

  /// No description provided for @shotsLegendProblem.
  ///
  /// In es, this message translates to:
  /// **'una imagen no sirve'**
  String get shotsLegendProblem;

  /// No description provided for @shotsLegendAbsent.
  ///
  /// In es, this message translates to:
  /// **'el idioma no existe en esa tienda'**
  String get shotsLegendAbsent;

  /// No description provided for @shotsCellMissing.
  ///
  /// In es, this message translates to:
  /// **'Falta'**
  String get shotsCellMissing;

  /// No description provided for @shotsCellProblem.
  ///
  /// In es, this message translates to:
  /// **'Problema'**
  String get shotsCellProblem;

  /// No description provided for @shotsOpenLocale.
  ///
  /// In es, this message translates to:
  /// **'Abrir {locale}'**
  String shotsOpenLocale(String locale);

  /// No description provided for @shotsAllLocales.
  ///
  /// In es, this message translates to:
  /// **'Todos los idiomas'**
  String get shotsAllLocales;

  /// No description provided for @shotsPendingLocales.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 idioma} other{{count} idiomas}}'**
  String shotsPendingLocales(int count);

  /// No description provided for @shotsPendingSlots.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 ranura} other{{count} ranuras}}'**
  String shotsPendingSlots(int count);

  /// No description provided for @shotsPendingImages.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 imagen} other{{count} imágenes}}'**
  String shotsPendingImages(int count);

  /// No description provided for @shotsPrevLocale.
  ///
  /// In es, this message translates to:
  /// **'Anterior'**
  String get shotsPrevLocale;

  /// No description provided for @shotsNextLocale.
  ///
  /// In es, this message translates to:
  /// **'Siguiente'**
  String get shotsNextLocale;

  /// No description provided for @shotsLocalesTitle.
  ///
  /// In es, this message translates to:
  /// **'Idiomas'**
  String get shotsLocalesTitle;

  /// No description provided for @shotsLocaleProblems.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 problema} other{{count} problemas}}'**
  String shotsLocaleProblems(int count);

  /// No description provided for @shotsLocaleMissing.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{falta 1} other{faltan {count}}}'**
  String shotsLocaleMissing(int count);

  /// No description provided for @shotsLocaleChanges.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 cambio} other{{count} cambios}}'**
  String shotsLocaleChanges(int count);

  /// No description provided for @shotsStorePending.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 pendiente} other{{count} pendientes}}'**
  String shotsStorePending(int count);

  /// No description provided for @shotsStoreUpToDate.
  ///
  /// In es, this message translates to:
  /// **'al día'**
  String get shotsStoreUpToDate;

  /// No description provided for @shotsOldSizes.
  ///
  /// In es, this message translates to:
  /// **'Tamaños antiguos'**
  String get shotsOldSizes;

  /// No description provided for @shotsOldSizesNote.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 tamaño} other{{count} tamaños}} · App Store escala las de otro tamaño'**
  String shotsOldSizesNote(int count);

  /// No description provided for @shotsBringFrom.
  ///
  /// In es, this message translates to:
  /// **'Traer de…'**
  String get shotsBringFrom;

  /// No description provided for @shotsLeaveAsStore.
  ///
  /// In es, this message translates to:
  /// **'Dejar como en la tienda'**
  String get shotsLeaveAsStore;

  /// No description provided for @shotsUseFrom.
  ///
  /// In es, this message translates to:
  /// **'Usar las de {locale}'**
  String shotsUseFrom(String locale);

  /// No description provided for @shotsEmptyGroup.
  ///
  /// In es, this message translates to:
  /// **'No hay capturas en la tienda ni en el borrador.'**
  String get shotsEmptyGroup;

  /// No description provided for @shotsAddsTo.
  ///
  /// In es, this message translates to:
  /// **'Se añaden a: {group}'**
  String shotsAddsTo(String group);

  /// No description provided for @shotsActiveGroup.
  ///
  /// In es, this message translates to:
  /// **'Aquí se añaden'**
  String get shotsActiveGroup;

  /// No description provided for @shotsNoActiveGroup.
  ///
  /// In es, this message translates to:
  /// **'Abre un grupo para añadirle imágenes.'**
  String get shotsNoActiveGroup;

  /// No description provided for @shotsLibraryFits.
  ///
  /// In es, this message translates to:
  /// **'Solo las que sirven para {group}'**
  String shotsLibraryFits(String group);

  /// No description provided for @shotsLibraryShown.
  ///
  /// In es, this message translates to:
  /// **'Se ven {shown} de {total}'**
  String shotsLibraryShown(int shown, int total);

  /// No description provided for @shotsLibraryNoFit.
  ///
  /// In es, this message translates to:
  /// **'Ninguna imagen de la biblioteca sirve para este grupo.'**
  String get shotsLibraryNoFit;

  /// No description provided for @shotsAddTo.
  ///
  /// In es, this message translates to:
  /// **'Añadir a {group}'**
  String shotsAddTo(String group);

  /// No description provided for @shotsInDraftAlready.
  ///
  /// In es, this message translates to:
  /// **'Ya en el borrador'**
  String get shotsInDraftAlready;

  /// No description provided for @shotsCopyToOthers.
  ///
  /// In es, this message translates to:
  /// **'Copiar a otros idiomas…'**
  String get shotsCopyToOthers;

  /// No description provided for @shotsCopyTitle.
  ///
  /// In es, this message translates to:
  /// **'Copiar las capturas de {locale} a otros idiomas'**
  String shotsCopyTitle(String locale);

  /// No description provided for @shotsCopyNote.
  ///
  /// In es, this message translates to:
  /// **'Solo cambia el borrador. No se envía nada hasta Aplicar.'**
  String get shotsCopyNote;

  /// No description provided for @shotsCopySource.
  ///
  /// In es, this message translates to:
  /// **'Copiar desde'**
  String get shotsCopySource;

  /// No description provided for @shotsCopyNoSource.
  ///
  /// In es, this message translates to:
  /// **'Ningún idioma tiene borrador en esta tienda para copiar.'**
  String get shotsCopyNoSource;

  /// No description provided for @shotsCopyWhat.
  ///
  /// In es, this message translates to:
  /// **'Qué se copia'**
  String get shotsCopyWhat;

  /// No description provided for @shotsCopySlotEmpty.
  ///
  /// In es, this message translates to:
  /// **'vacío, no hay nada que copiar'**
  String get shotsCopySlotEmpty;

  /// No description provided for @shotsCopyTo.
  ///
  /// In es, this message translates to:
  /// **'A qué idiomas'**
  String get shotsCopyTo;

  /// No description provided for @shotsCopyPickAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get shotsCopyPickAll;

  /// No description provided for @shotsCopyPickEmpty.
  ///
  /// In es, this message translates to:
  /// **'Solo los vacíos'**
  String get shotsCopyPickEmpty;

  /// No description provided for @shotsCopyPickNoDraft.
  ///
  /// In es, this message translates to:
  /// **'Los que no tienen borrador'**
  String get shotsCopyPickNoDraft;

  /// No description provided for @shotsCopyPickNone.
  ///
  /// In es, this message translates to:
  /// **'Ninguno'**
  String get shotsCopyPickNone;

  /// No description provided for @shotsCopyCountNote.
  ///
  /// In es, this message translates to:
  /// **'El número es cuántas imágenes tiene ahora cada idioma en {slot}, contando el borrador.'**
  String shotsCopyCountNote(String slot);

  /// No description provided for @shotsCopyNoTargets.
  ///
  /// In es, this message translates to:
  /// **'Esta tienda no tiene otros idiomas.'**
  String get shotsCopyNoTargets;

  /// No description provided for @shotsCopyIfHas.
  ///
  /// In es, this message translates to:
  /// **'Si el idioma ya tiene capturas'**
  String get shotsCopyIfHas;

  /// No description provided for @shotsCopyFill.
  ///
  /// In es, this message translates to:
  /// **'No tocarlo, rellenar solo los vacíos'**
  String get shotsCopyFill;

  /// No description provided for @shotsCopyReplace.
  ///
  /// In es, this message translates to:
  /// **'Sustituir las suyas por estas'**
  String get shotsCopyReplace;

  /// No description provided for @shotsCopySummaryLocales.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Cambiará 1 idioma} other{Cambiará {count} idiomas}}'**
  String shotsCopySummaryLocales(int count);

  /// No description provided for @shotsCopySummaryImages.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 imagen al borrador} other{{count} imágenes al borrador}}'**
  String shotsCopySummaryImages(int count);

  /// No description provided for @shotsCopySummaryReplaced.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{ninguna se sustituye} =1{se sustituye 1 ranura} other{se sustituyen {count} ranuras}}'**
  String shotsCopySummaryReplaced(int count);

  /// No description provided for @shotsCopyNothing.
  ///
  /// In es, this message translates to:
  /// **'Con esta selección no cambia nada.'**
  String get shotsCopyNothing;

  /// No description provided for @shotsCopyConfirm.
  ///
  /// In es, this message translates to:
  /// **'Copiar al borrador'**
  String get shotsCopyConfirm;

  /// No description provided for @shotsSelected.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 seleccionado} other{{count} seleccionados}}'**
  String shotsSelected(int count);

  /// No description provided for @shotsSelCopy.
  ///
  /// In es, this message translates to:
  /// **'Copiar capturas desde otro idioma…'**
  String get shotsSelCopy;

  /// No description provided for @shotsSelClear.
  ///
  /// In es, this message translates to:
  /// **'Quitar la selección'**
  String get shotsSelClear;

  /// No description provided for @shotsSelectAll.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar todos los que se ven'**
  String get shotsSelectAll;

  /// No description provided for @shotsSelectLocale.
  ///
  /// In es, this message translates to:
  /// **'Seleccionar {locale}'**
  String shotsSelectLocale(String locale);

  /// No description provided for @shotsSelLeaveTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Dejar como en la tienda?'**
  String get shotsSelLeaveTitle;

  /// No description provided for @shotsSelLeaveBody.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Se quita del borrador 1 ranura} other{Se quitan del borrador {count} ranuras}} de {locales}, en las columnas que se ven. Lo que hay en las tiendas no cambia.'**
  String shotsSelLeaveBody(int count, String locales);

  /// No description provided for @shotsSelLeaveNothing.
  ///
  /// In es, this message translates to:
  /// **'Los idiomas seleccionados no tienen borrador en las columnas que se ven.'**
  String get shotsSelLeaveNothing;

  /// No description provided for @versionsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Store Desk prepara la versión. Nunca la envía a revisión ni la publica.'**
  String get versionsSubtitle;

  /// No description provided for @versionsPrepareNew.
  ///
  /// In es, this message translates to:
  /// **'Preparar versión nueva'**
  String get versionsPrepareNew;

  /// No description provided for @versionsListTitle.
  ///
  /// In es, this message translates to:
  /// **'Versiones'**
  String get versionsListTitle;

  /// No description provided for @versionsShowOlder.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Ver la anterior} other{Ver las {count} anteriores}}'**
  String versionsShowOlder(int count);

  /// No description provided for @versionsNotInStore.
  ///
  /// In es, this message translates to:
  /// **'No tiene esta versión'**
  String get versionsNotInStore;

  /// No description provided for @versionsPrepareStore.
  ///
  /// In es, this message translates to:
  /// **'Preparar'**
  String get versionsPrepareStore;

  /// No description provided for @versionsContentTitle.
  ///
  /// In es, this message translates to:
  /// **'Contenido de la {version} por idioma'**
  String versionsContentTitle(String version);

  /// No description provided for @versionsContentTitleNone.
  ///
  /// In es, this message translates to:
  /// **'Contenido de la versión por idioma'**
  String get versionsContentTitleNone;

  /// No description provided for @versionsLegendVersion.
  ///
  /// In es, this message translates to:
  /// **'sale con esta versión'**
  String get versionsLegendVersion;

  /// No description provided for @versionsLegendListing.
  ///
  /// In es, this message translates to:
  /// **'cambia para todos en cuanto se aprueba'**
  String get versionsLegendListing;

  /// No description provided for @versionsRowWhatsNew.
  ///
  /// In es, this message translates to:
  /// **'Novedades'**
  String get versionsRowWhatsNew;

  /// No description provided for @versionsRowWhatsNewNote.
  ///
  /// In es, this message translates to:
  /// **'El texto de «Qué hay de nuevo»'**
  String get versionsRowWhatsNewNote;

  /// No description provided for @versionsRowShots.
  ///
  /// In es, this message translates to:
  /// **'Capturas'**
  String get versionsRowShots;

  /// No description provided for @versionsRowShotsNote.
  ///
  /// In es, this message translates to:
  /// **'Por idioma y dispositivo'**
  String get versionsRowShotsNote;

  /// No description provided for @versionsRowPromo.
  ///
  /// In es, this message translates to:
  /// **'Imágenes promocionales'**
  String get versionsRowPromo;

  /// No description provided for @versionsRowPromoNote.
  ///
  /// In es, this message translates to:
  /// **'Cabecera, búsqueda y gráfico destacado'**
  String get versionsRowPromoNote;

  /// No description provided for @versionsRowTexts.
  ///
  /// In es, this message translates to:
  /// **'Descripción y palabras clave'**
  String get versionsRowTexts;

  /// No description provided for @versionsRowTextsNote.
  ///
  /// In es, this message translates to:
  /// **'Se editan en Textos'**
  String get versionsRowTextsNote;

  /// No description provided for @versionsLocalesCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 idioma} other{{count} idiomas}}'**
  String versionsLocalesCount(int count);

  /// No description provided for @versionsSummaryWithText.
  ///
  /// In es, this message translates to:
  /// **'{count} de {total} con texto'**
  String versionsSummaryWithText(int count, int total);

  /// No description provided for @versionsSummaryDraftLocales.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 idioma con borrador} other{{count} idiomas con borrador}}'**
  String versionsSummaryDraftLocales(int count);

  /// No description provided for @versionsSummaryDraftFields.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 cambio pendiente} other{{count} cambios pendientes}}'**
  String versionsSummaryDraftFields(int count);

  /// No description provided for @versionsSummaryNoDraft.
  ///
  /// In es, this message translates to:
  /// **'Sin cambios pendientes'**
  String get versionsSummaryNoDraft;

  /// No description provided for @versionsSummaryComplete.
  ///
  /// In es, this message translates to:
  /// **'{count} de {total} completos'**
  String versionsSummaryComplete(int count, int total);

  /// No description provided for @versionsSummaryChanged.
  ///
  /// In es, this message translates to:
  /// **'{count} con cambios'**
  String versionsSummaryChanged(int count);

  /// No description provided for @versionsSummaryProblems.
  ///
  /// In es, this message translates to:
  /// **'{count} con problemas'**
  String versionsSummaryProblems(int count);

  /// No description provided for @versionsOpenShots.
  ///
  /// In es, this message translates to:
  /// **'Abrir capturas'**
  String get versionsOpenShots;

  /// No description provided for @versionsOpenPromo.
  ///
  /// In es, this message translates to:
  /// **'Abrir imágenes'**
  String get versionsOpenPromo;

  /// No description provided for @versionsGoTexts.
  ///
  /// In es, this message translates to:
  /// **'Ir a Textos'**
  String get versionsGoTexts;

  /// No description provided for @versionsAttentionTitle.
  ///
  /// In es, this message translates to:
  /// **'Idiomas que piden atención'**
  String get versionsAttentionTitle;

  /// No description provided for @versionsAttentionMissing.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{falta 1 obligatoria} other{faltan {count} obligatorias}}'**
  String versionsAttentionMissing(int count);

  /// No description provided for @versionsAttentionProblems.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 ranura con problemas} other{{count} ranuras con problemas}}'**
  String versionsAttentionProblems(int count);

  /// No description provided for @versionsAttentionOpen.
  ///
  /// In es, this message translates to:
  /// **'Abrir'**
  String get versionsAttentionOpen;

  /// No description provided for @listingStoreUpToDate.
  ///
  /// In es, this message translates to:
  /// **'{store} · al día'**
  String listingStoreUpToDate(String store);

  /// No description provided for @listingStorePendingCount.
  ///
  /// In es, this message translates to:
  /// **'{store} · {count, plural, =1{1 pendiente} other{{count} pendientes}}'**
  String listingStorePendingCount(String store, int count);

  /// No description provided for @listingFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get listingFilterAll;

  /// No description provided for @listingFilterChanged.
  ///
  /// In es, this message translates to:
  /// **'Con cambios'**
  String get listingFilterChanged;

  /// No description provided for @listingFilterIssues.
  ///
  /// In es, this message translates to:
  /// **'Con avisos'**
  String get listingFilterIssues;

  /// No description provided for @listingLocaleChanges.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 cambio} other{{count} cambios}}'**
  String listingLocaleChanges(int count);

  /// No description provided for @listingLocaleNoteNew.
  ///
  /// In es, this message translates to:
  /// **'nuevo'**
  String get listingLocaleNoteNew;

  /// No description provided for @listingGroupVersion.
  ///
  /// In es, this message translates to:
  /// **'De la versión {version}'**
  String listingGroupVersion(String version);

  /// No description provided for @listingGroupVersionNone.
  ///
  /// In es, this message translates to:
  /// **'De la versión'**
  String get listingGroupVersionNone;

  /// No description provided for @listingGroupListing.
  ///
  /// In es, this message translates to:
  /// **'De toda la ficha'**
  String get listingGroupListing;

  /// No description provided for @listingGroupDrafts.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 campo con borrador} other{{count} campos con borrador}}'**
  String listingGroupDrafts(int count);

  /// No description provided for @listingPendingLocales.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 idioma} other{{count} idiomas}}'**
  String listingPendingLocales(int count);

  /// No description provided for @listingPendingFields.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 campo} other{{count} campos}}'**
  String listingPendingFields(int count);

  /// No description provided for @listingPendingVersion.
  ///
  /// In es, this message translates to:
  /// **'versión {version} nueva'**
  String listingPendingVersion(String version);

  /// No description provided for @pendingDraftsTitle.
  ///
  /// In es, this message translates to:
  /// **'Pendiente de aplicar'**
  String get pendingDraftsTitle;

  /// No description provided for @pendingDraftsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 borrador guardado en este equipo} other{{count} borradores guardados en este equipo}}'**
  String pendingDraftsCount(int count);

  /// No description provided for @pendingAppTitle.
  ///
  /// In es, this message translates to:
  /// **'Pendiente en esta app'**
  String get pendingAppTitle;

  /// No description provided for @pendingKindTexts.
  ///
  /// In es, this message translates to:
  /// **'Textos'**
  String get pendingKindTexts;

  /// No description provided for @pendingKindScreenshots.
  ///
  /// In es, this message translates to:
  /// **'Capturas'**
  String get pendingKindScreenshots;

  /// No description provided for @pendingKindRelease.
  ///
  /// In es, this message translates to:
  /// **'Versión'**
  String get pendingKindRelease;

  /// No description provided for @pendingReleaseSummary.
  ///
  /// In es, this message translates to:
  /// **'Versión {version} en preparación'**
  String pendingReleaseSummary(String version);

  /// No description provided for @pendingOpen.
  ///
  /// In es, this message translates to:
  /// **'Abrir'**
  String get pendingOpen;

  /// No description provided for @pendingOpenLabel.
  ///
  /// In es, this message translates to:
  /// **'Abrir {kind} de {app}'**
  String pendingOpenLabel(String kind, String app);

  /// No description provided for @pendingNavMark.
  ///
  /// In es, this message translates to:
  /// **'Con borrador sin aplicar'**
  String get pendingNavMark;

  /// No description provided for @pendingOpenKind.
  ///
  /// In es, this message translates to:
  /// **'Abrir {kind}'**
  String pendingOpenKind(String kind);

  /// No description provided for @pricingFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get pricingFilterAll;

  /// No description provided for @pricingFilterChanges.
  ///
  /// In es, this message translates to:
  /// **'Con cambios'**
  String get pricingFilterChanges;

  /// No description provided for @pricingFilterNoRate.
  ///
  /// In es, this message translates to:
  /// **'Sin tipo de cambio'**
  String get pricingFilterNoRate;

  /// No description provided for @pricingFilterFallback.
  ///
  /// In es, this message translates to:
  /// **'Con cambio de respaldo'**
  String get pricingFilterFallback;

  /// No description provided for @pricingPendingStore.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 territorio} other{{count} territorios}} de {product}'**
  String pricingPendingStore(int count, String product);

  /// No description provided for @pricingPendingSummary.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 territorio} other{{count} territorios}} de {product} en {store}'**
  String pricingPendingSummary(int count, String product, String store);

  /// No description provided for @pricingPendingNone.
  ///
  /// In es, this message translates to:
  /// **'Sin cambios: ningún territorio cambia de precio.'**
  String get pricingPendingNone;

  /// No description provided for @pricingPendingNoneSelected.
  ///
  /// In es, this message translates to:
  /// **'Ningún territorio marcado: marca en la tabla los que quieras aplicar.'**
  String get pricingPendingNoneSelected;

  /// No description provided for @pricingProductChanges.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 cambio} other{{count} cambios}}'**
  String pricingProductChanges(int count);

  /// No description provided for @historyFilterAll.
  ///
  /// In es, this message translates to:
  /// **'Todo'**
  String get historyFilterAll;

  /// No description provided for @historyKindPrices.
  ///
  /// In es, this message translates to:
  /// **'Precios'**
  String get historyKindPrices;

  /// No description provided for @historyKindDiscounts.
  ///
  /// In es, this message translates to:
  /// **'Descuentos'**
  String get historyKindDiscounts;

  /// No description provided for @historyKindTexts.
  ///
  /// In es, this message translates to:
  /// **'Textos'**
  String get historyKindTexts;

  /// No description provided for @historyKindVersions.
  ///
  /// In es, this message translates to:
  /// **'Versiones'**
  String get historyKindVersions;

  /// No description provided for @historyKindScreenshots.
  ///
  /// In es, this message translates to:
  /// **'Capturas'**
  String get historyKindScreenshots;

  /// No description provided for @historyOnlyFailed.
  ///
  /// In es, this message translates to:
  /// **'Solo con fallos'**
  String get historyOnlyFailed;

  /// No description provided for @historySearch.
  ///
  /// In es, this message translates to:
  /// **'Buscar app o detalle'**
  String get historySearch;

  /// No description provided for @historyToday.
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get historyToday;

  /// No description provided for @historyYesterday.
  ///
  /// In es, this message translates to:
  /// **'Ayer'**
  String get historyYesterday;

  /// No description provided for @historyApplied.
  ///
  /// In es, this message translates to:
  /// **'Aplicado'**
  String get historyApplied;

  /// No description provided for @historyPartial.
  ///
  /// In es, this message translates to:
  /// **'Parcial'**
  String get historyPartial;

  /// No description provided for @historyFailedOutcome.
  ///
  /// In es, this message translates to:
  /// **'Falló'**
  String get historyFailedOutcome;

  /// No description provided for @historyNoMatches.
  ///
  /// In es, this message translates to:
  /// **'Ningún envío coincide con el filtro.'**
  String get historyNoMatches;

  /// No description provided for @appsPendingDrafts.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 borrador sin aplicar} other{{count} borradores sin aplicar}}'**
  String appsPendingDrafts(int count);

  /// No description provided for @appsUpToDate.
  ///
  /// In es, this message translates to:
  /// **'Al día'**
  String get appsUpToDate;

  /// No description provided for @appsStoreNotLinked.
  ///
  /// In es, this message translates to:
  /// **'{store}: sin vincular'**
  String appsStoreNotLinked(String store);

  /// No description provided for @accountWarning.
  ///
  /// In es, this message translates to:
  /// **'Conectada, con un aviso'**
  String get accountWarning;

  /// No description provided for @shotsSelEmpty.
  ///
  /// In es, this message translates to:
  /// **'Vaciar ranura…'**
  String get shotsSelEmpty;

  /// No description provided for @shotsSelEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Vaciar una ranura?'**
  String get shotsSelEmptyTitle;

  /// No description provided for @shotsSelEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Elige la ranura que se queda vacía en {count, plural, =1{1 idioma} other{{count} idiomas}} ({locales}). Al aplicar se quitan de la tienda las imágenes que tenga. Puedes deshacerlo con «Dejar como en la tienda».'**
  String shotsSelEmptyBody(int count, String locales);

  /// No description provided for @shotsSelEmptyNothing.
  ///
  /// In es, this message translates to:
  /// **'Esa ranura ya está vacía en la tienda en los idiomas seleccionados.'**
  String get shotsSelEmptyNothing;

  /// No description provided for @downloadFx.
  ///
  /// In es, this message translates to:
  /// **'Descargar tipos actuales'**
  String get downloadFx;

  /// No description provided for @downloadPlr.
  ///
  /// In es, this message translates to:
  /// **'Descargar del Banco Mundial'**
  String get downloadPlr;

  /// No description provided for @downloadNeedsOwnTable.
  ///
  /// In es, this message translates to:
  /// **'Para descargar tipos de cambio o índices, duplica esta PPP: la de fábrica no se edita.'**
  String get downloadNeedsOwnTable;

  /// No description provided for @rateSourcesAttribution.
  ///
  /// In es, this message translates to:
  /// **'Fuentes públicas sin clave: tipos de cambio de ExchangeRate-API (exchangerate-api.com, una vez al día) e índice de nivel de precios del Banco Mundial (PA.NUS.GDP.PLI, CC BY 4.0). Lo descargado no se guarda hasta «Guardar como versión nueva».'**
  String get rateSourcesAttribution;

  /// No description provided for @fxDownloaded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 tipo de cambio descargado} other{{count} tipos de cambio descargados}} ({date}) · {missing, plural, =0{todas las monedas al día} =1{1 moneda sin dato, se queda como estaba} other{{missing} monedas sin dato, se quedan como estaban}}. Revisa y guarda como versión nueva.'**
  String fxDownloaded(int count, String date, int missing);

  /// No description provided for @plrDownloaded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 índice descargado} other{{count} índices descargados}} (datos de {year}) · {missing, plural, =0{todos los países al día} =1{1 país sin dato, se queda como estaba} other{{missing} países sin dato, se quedan como estaban}}. Revisa y guarda como versión nueva.'**
  String plrDownloaded(int count, String year, int missing);

  /// No description provided for @rateDownloadFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo descargar: {error}'**
  String rateDownloadFailed(String error);

  /// No description provided for @coreGoogleBundleMissing.
  ///
  /// In es, this message translates to:
  /// **'No se puede leer el .aab: {path}. Vuelve a elegirlo.'**
  String coreGoogleBundleMissing(String path);

  /// No description provided for @coreGoogleBundleChanged.
  ///
  /// In es, this message translates to:
  /// **'El .aab {file} ha cambiado desde que lo elegiste. No se ha subido. Vuelve a elegirlo.'**
  String coreGoogleBundleChanged(String file);

  /// No description provided for @coreGoogleBundleUnreadable.
  ///
  /// In es, this message translates to:
  /// **'{file} no es un Android App Bundle (.aab) que Store Desk sepa leer.'**
  String coreGoogleBundleUnreadable(String file);

  /// No description provided for @releaseGoogleTrack.
  ///
  /// In es, this message translates to:
  /// **'Carril'**
  String get releaseGoogleTrack;

  /// No description provided for @releaseGoogleTrackHelp.
  ///
  /// In es, this message translates to:
  /// **'La versión queda en borrador en este carril. La lanzas tú desde Play Console.'**
  String get releaseGoogleTrackHelp;

  /// No description provided for @releaseBundleTitle.
  ///
  /// In es, this message translates to:
  /// **'App bundle (.aab)'**
  String get releaseBundleTitle;

  /// No description provided for @releaseBundleHelp.
  ///
  /// In es, this message translates to:
  /// **'Opcional. Se sube al aplicar y su versionCode se añade a la versión. Sin .aab, elige un versionCode que ya esté en Google Play.'**
  String get releaseBundleHelp;

  /// No description provided for @releaseBundlePick.
  ///
  /// In es, this message translates to:
  /// **'Elegir .aab…'**
  String get releaseBundlePick;

  /// No description provided for @releaseBundleRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar el .aab'**
  String get releaseBundleRemove;

  /// No description provided for @releaseBundleReading.
  ///
  /// In es, this message translates to:
  /// **'Leyendo el .aab…'**
  String get releaseBundleReading;

  /// No description provided for @releaseBundleInfo.
  ///
  /// In es, this message translates to:
  /// **'{file} · {package} · versionCode {code} · {size}'**
  String releaseBundleInfo(
      String file, String package, String code, String size);

  /// No description provided for @releaseStepGoogleUpload.
  ///
  /// In es, this message translates to:
  /// **'Subir {file}'**
  String releaseStepGoogleUpload(String file);

  /// No description provided for @releaseBlockAlreadyInTrack.
  ///
  /// In es, this message translates to:
  /// **'El versionCode {code} ya está en este carril.'**
  String releaseBlockAlreadyInTrack(String code);

  /// No description provided for @releaseBlockNoTrack.
  ///
  /// In es, this message translates to:
  /// **'Elige un carril de Google Play.'**
  String get releaseBlockNoTrack;

  /// No description provided for @releaseBlockBundleOtherPackage.
  ///
  /// In es, this message translates to:
  /// **'El .aab es de otra app ({package}).'**
  String releaseBlockBundleOtherPackage(String package);

  /// No description provided for @releaseBlockBundleAlreadyUploaded.
  ///
  /// In es, this message translates to:
  /// **'El versionCode {code} ya está subido a Google Play: quita el .aab y elige ese versionCode.'**
  String releaseBlockBundleAlreadyUploaded(String code);

  /// No description provided for @releaseBlockBundleCodeNotInRelease.
  ///
  /// In es, this message translates to:
  /// **'El versionCode {code} del .aab no está marcado en la versión.'**
  String releaseBlockBundleCodeNotInRelease(String code);

  /// No description provided for @releaseSkipBundleCodeChanged.
  ///
  /// In es, this message translates to:
  /// **'Google leyó otro versionCode en el .aab: no se ha cambiado nada.'**
  String get releaseSkipBundleCodeChanged;

  /// No description provided for @help.
  ///
  /// In es, this message translates to:
  /// **'Ayuda'**
  String get help;

  /// No description provided for @helpShortcut.
  ///
  /// In es, this message translates to:
  /// **'Ayuda (⌘?)'**
  String get helpShortcut;

  /// No description provided for @helpTitle.
  ///
  /// In es, this message translates to:
  /// **'Ayuda'**
  String get helpTitle;

  /// No description provided for @helpSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Cómo funciona Store Desk, paso a paso.'**
  String get helpSubtitle;

  /// No description provided for @helpSearch.
  ///
  /// In es, this message translates to:
  /// **'Buscar en la ayuda'**
  String get helpSearch;

  /// No description provided for @helpNoMatches.
  ///
  /// In es, this message translates to:
  /// **'Ningún tema coincide con la búsqueda.'**
  String get helpNoMatches;

  /// No description provided for @helpLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir la guía.'**
  String get helpLoadError;

  /// No description provided for @helpTopics.
  ///
  /// In es, this message translates to:
  /// **'Temas'**
  String get helpTopics;

  /// No description provided for @helpNext.
  ///
  /// In es, this message translates to:
  /// **'Siguiente: {topic}'**
  String helpNext(String topic);

  /// Resumen de una app sin ninguna tienda enlazada.
  ///
  /// In es, this message translates to:
  /// **'Esta app no está enlazada a ninguna tienda. Enlázala en Apps.'**
  String get overviewNoStoreLinked;

  /// Cifra del Resumen: la app está enlazada a la tienda pero la cuenta no está conectada.
  ///
  /// In es, this message translates to:
  /// **'Falta conectar la cuenta de esta tienda'**
  String get overviewNoAccount;

  /// Error: credencial de Microsoft incompleta.
  ///
  /// In es, this message translates to:
  /// **'Faltan datos de la credencial de Microsoft (ID de inquilino, ID de cliente o clave secreta).'**
  String get coreNotMicrosoftCredentials;

  /// Ayuda de la tarjeta de Microsoft Store en Cuentas.
  ///
  /// In es, this message translates to:
  /// **'En Partner Center, Configuración de la cuenta › Administración de usuarios › Aplicaciones de Microsoft Entra: añade una aplicación con el rol Manager y crea una clave. Copia aquí el ID de inquilino, el ID de cliente y la clave.'**
  String get microsoftKeyHelp;

  /// Campo de la credencial de Microsoft (Entra ID tenant).
  ///
  /// In es, this message translates to:
  /// **'ID de inquilino'**
  String get microsoftTenantId;

  /// Campo de la credencial de Microsoft (Entra ID client).
  ///
  /// In es, this message translates to:
  /// **'ID de cliente'**
  String get microsoftClientId;

  /// Campo de la credencial de Microsoft (Entra ID client secret).
  ///
  /// In es, this message translates to:
  /// **'Clave secreta'**
  String get microsoftClientSecret;

  /// Bajo el campo de la clave secreta de Microsoft cuando ya hay una guardada.
  ///
  /// In es, this message translates to:
  /// **'Guardada. Déjala vacía para conservarla.'**
  String get microsoftSecretKept;

  /// Aviso al guardar la credencial de Microsoft incompleta.
  ///
  /// In es, this message translates to:
  /// **'Escribe el ID de inquilino, el ID de cliente y la clave secreta.'**
  String get microsoftMissingFields;

  /// Editor de app: sin cuenta de Microsoft.
  ///
  /// In es, this message translates to:
  /// **'Conecta Microsoft Store en Ajustes › Cuentas para enlazar la app.'**
  String get connectMicrosoftToLink;

  /// Editor de app: campo para elegir la app de Microsoft Store.
  ///
  /// In es, this message translates to:
  /// **'App en Partner Center'**
  String get appInPartnerCenter;

  /// Editor de app: error al listar las apps de Microsoft.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron leer las apps de Partner Center: {error}'**
  String microsoftAppsError(String error);

  /// No description provided for @listingFieldMicrosoftDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get listingFieldMicrosoftDescription;

  /// No description provided for @listingFieldMicrosoftShortDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción corta'**
  String get listingFieldMicrosoftShortDescription;

  /// No description provided for @listingFieldMicrosoftFeatures.
  ///
  /// In es, this message translates to:
  /// **'Características (una por línea)'**
  String get listingFieldMicrosoftFeatures;

  /// No description provided for @listingFieldMicrosoftKeywords.
  ///
  /// In es, this message translates to:
  /// **'Palabras clave (una por línea)'**
  String get listingFieldMicrosoftKeywords;

  /// No description provided for @listingFieldMicrosoftReleaseNotes.
  ///
  /// In es, this message translates to:
  /// **'Novedades de esta versión'**
  String get listingFieldMicrosoftReleaseNotes;

  /// No description provided for @listingStepCreateSubmission.
  ///
  /// In es, this message translates to:
  /// **'Crear un envío en Partner Center (copia del último publicado)'**
  String get listingStepCreateSubmission;

  /// No description provided for @listingStepUpdateSubmissionListing.
  ///
  /// In es, this message translates to:
  /// **'Cambiar los textos del envío (sin enviarlo a certificación)'**
  String get listingStepUpdateSubmissionListing;

  /// No description provided for @listingReasonNoMicrosoftApp.
  ///
  /// In es, this message translates to:
  /// **'La app no está vinculada a Microsoft Store.'**
  String get listingReasonNoMicrosoftApp;

  /// No description provided for @listingReasonNoMicrosoftReading.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer Microsoft Store.'**
  String get listingReasonNoMicrosoftReading;

  /// No description provided for @listingReasonMicrosoftNotPublished.
  ///
  /// In es, this message translates to:
  /// **'La app aún no tiene ningún envío en Microsoft Store: el primero se hace desde Partner Center.'**
  String get listingReasonMicrosoftNotPublished;

  /// No description provided for @listingReasonMicrosoftBusy.
  ///
  /// In es, this message translates to:
  /// **'Hay un envío de Microsoft Store en curso ({status}): no se puede cambiar hasta que acabe.'**
  String listingReasonMicrosoftBusy(String status);

  /// No description provided for @listingTooManyLines.
  ///
  /// In es, this message translates to:
  /// **'Demasiadas líneas ({detail})'**
  String listingTooManyLines(String detail);

  /// No description provided for @listingLineTooLong.
  ///
  /// In es, this message translates to:
  /// **'Línea demasiado larga: {detail}'**
  String listingLineTooLong(String detail);

  /// No description provided for @listingTooManyWords.
  ///
  /// In es, this message translates to:
  /// **'Demasiadas palabras en total ({detail})'**
  String listingTooManyWords(String detail);

  /// No description provided for @listingMicrosoftPending.
  ///
  /// In es, this message translates to:
  /// **'Los cambios van a un envío pendiente de Partner Center. No se envía a certificación: eso se hace desde Versiones o desde Partner Center.'**
  String get listingMicrosoftPending;

  /// No description provided for @listingMicrosoftNoTitle.
  ///
  /// In es, this message translates to:
  /// **'El nombre de la app es uno de sus nombres reservados y se cambia en Partner Center.'**
  String get listingMicrosoftNoTitle;

  /// No description provided for @msSubmissionTitle.
  ///
  /// In es, this message translates to:
  /// **'Envío de Microsoft Store'**
  String get msSubmissionTitle;

  /// No description provided for @msSubmissionNone.
  ///
  /// In es, this message translates to:
  /// **'No hay ningún envío en curso.'**
  String get msSubmissionNone;

  /// No description provided for @msSubmissionPending.
  ///
  /// In es, this message translates to:
  /// **'Envío en curso: {status}'**
  String msSubmissionPending(String status);

  /// No description provided for @msSubmissionPublished.
  ///
  /// In es, this message translates to:
  /// **'Último publicado'**
  String get msSubmissionPublished;

  /// No description provided for @msStatusDraft.
  ///
  /// In es, this message translates to:
  /// **'sin enviar (se puede cambiar)'**
  String get msStatusDraft;

  /// No description provided for @msStatusInReview.
  ///
  /// In es, this message translates to:
  /// **'en certificación'**
  String get msStatusInReview;

  /// No description provided for @msStatusPublishing.
  ///
  /// In es, this message translates to:
  /// **'certificado, publicándose'**
  String get msStatusPublishing;

  /// No description provided for @msStatusFailed.
  ///
  /// In es, this message translates to:
  /// **'falló ({status})'**
  String msStatusFailed(String status);

  /// No description provided for @msStatusPublished.
  ///
  /// In es, this message translates to:
  /// **'publicado'**
  String get msStatusPublished;

  /// No description provided for @msPackages.
  ///
  /// In es, this message translates to:
  /// **'Paquetes: {list}'**
  String msPackages(String list);

  /// No description provided for @msNoPackages.
  ///
  /// In es, this message translates to:
  /// **'Sin paquetes.'**
  String get msNoPackages;

  /// No description provided for @msUploadPackage.
  ///
  /// In es, this message translates to:
  /// **'Subir paquete MSIX'**
  String get msUploadPackage;

  /// No description provided for @msCommit.
  ///
  /// In es, this message translates to:
  /// **'Enviar a certificación'**
  String get msCommit;

  /// No description provided for @msCommitConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Enviar {app} a certificación de Microsoft?'**
  String msCommitConfirmTitle(String app);

  /// No description provided for @msCommitConfirmBody.
  ///
  /// In es, this message translates to:
  /// **'Microsoft certificará el envío en curso con todo lo que lleva (textos, precios y paquetes). La publicación es manual: cuando lo apruebe, no sale hasta que lo publiques en Partner Center.'**
  String get msCommitConfirmBody;

  /// No description provided for @msUploadConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Subir {file} a Microsoft Store?'**
  String msUploadConfirmTitle(String file);

  /// No description provided for @msUploadConfirmBody.
  ///
  /// In es, this message translates to:
  /// **'Se añade al envío en curso (o a uno nuevo, copia del último publicado). No se envía a certificación.'**
  String get msUploadConfirmBody;

  /// No description provided for @msUploading.
  ///
  /// In es, this message translates to:
  /// **'Subiendo el paquete…'**
  String get msUploading;

  /// No description provided for @msUploaded.
  ///
  /// In es, this message translates to:
  /// **'Paquete subido al envío. Envíalo a certificación cuando esté listo.'**
  String get msUploaded;

  /// No description provided for @msCommitted.
  ///
  /// In es, this message translates to:
  /// **'Enviado a certificación.'**
  String get msCommitted;

  /// No description provided for @msHistoryUpload.
  ///
  /// In es, this message translates to:
  /// **'Paquete subido a Microsoft Store: {file}'**
  String msHistoryUpload(String file);

  /// No description provided for @msHistoryCommit.
  ///
  /// In es, this message translates to:
  /// **'Microsoft Store: enviado a certificación (publicación manual)'**
  String get msHistoryCommit;

  /// No description provided for @msHistoryName.
  ///
  /// In es, this message translates to:
  /// **'{app} · envío de Microsoft Store'**
  String msHistoryName(String app);

  /// No description provided for @msIssues.
  ///
  /// In es, this message translates to:
  /// **'Microsoft dice: {list}'**
  String msIssues(String list);

  /// No description provided for @icloudSyncTitle.
  ///
  /// In es, this message translates to:
  /// **'Sincronizar claves con iCloud'**
  String get icloudSyncTitle;

  /// No description provided for @icloudSyncOffHelp.
  ///
  /// In es, this message translates to:
  /// **'Las claves están solo en este dispositivo.'**
  String get icloudSyncOffHelp;

  /// No description provided for @icloudSyncOnHelp.
  ///
  /// In es, this message translates to:
  /// **'Las claves están en el Llavero de iCloud y las usan tus otros dispositivos con esta opción activada.'**
  String get icloudSyncOnHelp;

  /// No description provided for @icloudSyncOnTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Sincronizar las claves con iCloud?'**
  String get icloudSyncOnTitle;

  /// No description provided for @icloudSyncOnBody.
  ///
  /// In es, this message translates to:
  /// **'Las claves de App Store Connect, Google Play, AdMob y Microsoft Store se guardarán en el Llavero de iCloud. Tus otros Mac, iPhone e iPad con el mismo Apple ID las usarán en cuanto activen también esta opción, con los mismos permisos.\n\nSi ya hay claves sincronizadas desde otro dispositivo, se usarán esas y se borrarán las de este.\n\nQuitar o cambiar una cuenta afectará a todos los dispositivos que sincronizan.\n\nSi quieres permisos distintos en el Mac y en el iPhone, crea cuentas distintas en cada tienda y deja esta opción desactivada.\n\nNecesitas el Llavero de iCloud activado (Ajustes › tu nombre › iCloud › Contraseñas y llavero). La clave del servidor MCP no se sincroniza.'**
  String get icloudSyncOnBody;

  /// No description provided for @icloudSyncOnConfirm.
  ///
  /// In es, this message translates to:
  /// **'Sincronizar'**
  String get icloudSyncOnConfirm;

  /// No description provided for @icloudSyncOffTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Dejar de sincronizar las claves?'**
  String get icloudSyncOffTitle;

  /// No description provided for @icloudSyncOffBody.
  ///
  /// In es, this message translates to:
  /// **'Las claves se guardarán solo en este dispositivo y se borrarán del Llavero de iCloud. Los otros dispositivos que las usaban dejarán de tenerlas y tendrás que enlazar allí las cuentas de nuevo.'**
  String get icloudSyncOffBody;

  /// No description provided for @icloudSyncOffConfirm.
  ///
  /// In es, this message translates to:
  /// **'Dejar de sincronizar'**
  String get icloudSyncOffConfirm;

  /// No description provided for @icloudSyncFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cambiar la sincronización. Las claves siguen como estaban.'**
  String get icloudSyncFailed;

  /// No description provided for @accountChange.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get accountChange;

  /// No description provided for @accountStats.
  ///
  /// In es, this message translates to:
  /// **'Estadísticas del Resumen'**
  String get accountStats;

  /// No description provided for @accountStatsOn.
  ///
  /// In es, this message translates to:
  /// **'Activadas'**
  String get accountStatsOn;

  /// No description provided for @accountStatsOff.
  ///
  /// In es, this message translates to:
  /// **'Sin configurar'**
  String get accountStatsOff;

  /// No description provided for @accountStatsWarning.
  ///
  /// In es, this message translates to:
  /// **'Con un aviso'**
  String get accountStatsWarning;

  /// No description provided for @removeAccountTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Quitar la cuenta de {name}?'**
  String removeAccountTitle(String name);

  /// No description provided for @removeAccountBody.
  ///
  /// In es, this message translates to:
  /// **'Se borrará su clave de este equipo, y también de tus otros dispositivos si sincronizas las claves con iCloud. Tus apps, borradores e historial se quedan. Para volver a conectarla tendrás que elegir la clave otra vez.'**
  String get removeAccountBody;

  /// No description provided for @overviewAppTotals.
  ///
  /// In es, this message translates to:
  /// **'Totales de la app'**
  String get overviewAppTotals;

  /// No description provided for @trendHideHint.
  ///
  /// In es, this message translates to:
  /// **'Ocultar el gráfico'**
  String get trendHideHint;

  /// No description provided for @trendShowHint.
  ///
  /// In es, this message translates to:
  /// **'Ver el gráfico'**
  String get trendShowHint;

  /// No description provided for @trendDownloads.
  ///
  /// In es, this message translates to:
  /// **'Descargas'**
  String get trendDownloads;

  /// No description provided for @trendRevenue.
  ///
  /// In es, this message translates to:
  /// **'Ingresos'**
  String get trendRevenue;

  /// No description provided for @trendGrouping.
  ///
  /// In es, this message translates to:
  /// **'Separar el gráfico'**
  String get trendGrouping;

  /// No description provided for @trendTotal.
  ///
  /// In es, this message translates to:
  /// **'Total'**
  String get trendTotal;

  /// No description provided for @trendByStore.
  ///
  /// In es, this message translates to:
  /// **'Por tienda'**
  String get trendByStore;

  /// No description provided for @trendByApp.
  ///
  /// In es, this message translates to:
  /// **'Por app'**
  String get trendByApp;

  /// No description provided for @trendOthers.
  ///
  /// In es, this message translates to:
  /// **'Otras'**
  String get trendOthers;

  /// No description provided for @trendThisPeriod.
  ///
  /// In es, this message translates to:
  /// **'Este periodo'**
  String get trendThisPeriod;

  /// No description provided for @trendPrevious.
  ///
  /// In es, this message translates to:
  /// **'Periodo anterior'**
  String get trendPrevious;

  /// No description provided for @trendPartialPoint.
  ///
  /// In es, this message translates to:
  /// **'faltan días'**
  String get trendPartialPoint;

  /// No description provided for @trendPartialNote.
  ///
  /// In es, this message translates to:
  /// **'Línea discontinua: a ese tramo le faltan días.'**
  String get trendPartialNote;

  /// No description provided for @trendMoreChanges.
  ///
  /// In es, this message translates to:
  /// **'y {count} más'**
  String trendMoreChanges(int count);

  /// No description provided for @trendSemantics.
  ///
  /// In es, this message translates to:
  /// **'Gráfico de {metric}, {range}. Usa las flechas para recorrerlo.'**
  String trendSemantics(String metric, String range);

  /// No description provided for @trendWeekOf.
  ///
  /// In es, this message translates to:
  /// **'{from} – {through}'**
  String trendWeekOf(String from, String through);

  /// No description provided for @changesTitle.
  ///
  /// In es, this message translates to:
  /// **'Cambios en este periodo'**
  String get changesTitle;

  /// No description provided for @changesSubtitleDownloads.
  ///
  /// In es, this message translates to:
  /// **'Descargas al día, 7 días antes y después'**
  String get changesSubtitleDownloads;

  /// No description provided for @changesSubtitleRevenue.
  ///
  /// In es, this message translates to:
  /// **'Ingresos al día, 7 días antes y después'**
  String get changesSubtitleRevenue;

  /// No description provided for @changesSubtitleAds.
  ///
  /// In es, this message translates to:
  /// **'Anuncios al día, 7 días antes y después'**
  String get changesSubtitleAds;

  /// No description provided for @changesNote.
  ///
  /// In es, this message translates to:
  /// **'La fecha es la del envío desde Store Desk y se comparan solo la app y las tiendas cambiadas. Otras cosas pueden mover la cifra a la vez.'**
  String get changesNote;

  /// No description provided for @changesEmpty.
  ///
  /// In es, this message translates to:
  /// **'No has aplicado ningún cambio desde Store Desk en este periodo.'**
  String get changesEmpty;

  /// No description provided for @changesDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha'**
  String get changesDate;

  /// No description provided for @changesChange.
  ///
  /// In es, this message translates to:
  /// **'Cambio'**
  String get changesChange;

  /// No description provided for @changesWhere.
  ///
  /// In es, this message translates to:
  /// **'Dónde'**
  String get changesWhere;

  /// No description provided for @changesBefore.
  ///
  /// In es, this message translates to:
  /// **'Antes'**
  String get changesBefore;

  /// No description provided for @changesAfter.
  ///
  /// In es, this message translates to:
  /// **'Después'**
  String get changesAfter;

  /// No description provided for @changesDifference.
  ///
  /// In es, this message translates to:
  /// **'Diferencia'**
  String get changesDifference;

  /// No description provided for @changesWaiting.
  ///
  /// In es, this message translates to:
  /// **'Faltan días para comparar'**
  String get changesWaiting;

  /// No description provided for @changesNoData.
  ///
  /// In es, this message translates to:
  /// **'Sin datos para comparar'**
  String get changesNoData;

  /// No description provided for @changesShowAll.
  ///
  /// In es, this message translates to:
  /// **'Ver los {count}'**
  String changesShowAll(int count);

  /// No description provided for @changesCountries.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 país} other{{count} países}}'**
  String changesCountries(int count);

  /// No description provided for @changesLocales.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 idioma} other{{count} idiomas}}'**
  String changesLocales(int count);

  /// No description provided for @navGames.
  ///
  /// In es, this message translates to:
  /// **'Juegos'**
  String get navGames;

  /// No description provided for @gamesAchievements.
  ///
  /// In es, this message translates to:
  /// **'Logros'**
  String get gamesAchievements;

  /// No description provided for @gamesLeaderboards.
  ///
  /// In es, this message translates to:
  /// **'Leaderboards'**
  String get gamesLeaderboards;

  /// No description provided for @gamesSets.
  ///
  /// In es, this message translates to:
  /// **'Grupos de leaderboards'**
  String get gamesSets;

  /// No description provided for @gamesIsGame.
  ///
  /// In es, this message translates to:
  /// **'Es un juego (logros y leaderboards)'**
  String get gamesIsGame;

  /// No description provided for @gamesPlayId.
  ///
  /// In es, this message translates to:
  /// **'ID de proyecto de Play Games'**
  String get gamesPlayId;

  /// No description provided for @gamesPlayIdHelp.
  ///
  /// In es, this message translates to:
  /// **'Está en Play Console › Crecer › Servicios de juegos de Play › Configuración y gestión › Configuración. Solo números. La cuenta de servicio necesita permiso para editar los juegos.'**
  String get gamesPlayIdHelp;

  /// No description provided for @gamesNew.
  ///
  /// In es, this message translates to:
  /// **'{kind, select, achievement{Nuevo logro} leaderboard{Nuevo leaderboard} set{Nuevo grupo} other{?}}'**
  String gamesNew(String kind);

  /// No description provided for @gamesReorder.
  ///
  /// In es, this message translates to:
  /// **'Reordenar en App Store'**
  String get gamesReorder;

  /// No description provided for @gamesPendingItems.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 elemento} other{{count} elementos}}'**
  String gamesPendingItems(int count);

  /// No description provided for @gamesPendingNone.
  ///
  /// In es, this message translates to:
  /// **'No hay cambios sin aplicar.'**
  String get gamesPendingNone;

  /// No description provided for @gamesDiscardTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar los cambios de Juegos?'**
  String get gamesDiscardTitle;

  /// No description provided for @gamesDiscardBody.
  ///
  /// In es, this message translates to:
  /// **'Se pierde todo lo que no se ha aplicado, también los elementos nuevos.'**
  String get gamesDiscardBody;

  /// No description provided for @gamesDiscardChanges.
  ///
  /// In es, this message translates to:
  /// **'Descartar cambios'**
  String get gamesDiscardChanges;

  /// No description provided for @gamesDiscardNew.
  ///
  /// In es, this message translates to:
  /// **'Eliminar del borrador'**
  String get gamesDiscardNew;

  /// No description provided for @gamesAppleOff.
  ///
  /// In es, this message translates to:
  /// **'Esta app no tiene Game Center configurado. Actívalo en App Store Connect y vuelve a leer.'**
  String get gamesAppleOff;

  /// No description provided for @gamesNoPlayId.
  ///
  /// In es, this message translates to:
  /// **'Falta el ID de proyecto de Play Games.'**
  String get gamesNoPlayId;

  /// No description provided for @gamesAddPlayId.
  ///
  /// In es, this message translates to:
  /// **'Añadir ID'**
  String get gamesAddPlayId;

  /// No description provided for @gamesOpenAccounts.
  ///
  /// In es, this message translates to:
  /// **'Abrir Cuentas'**
  String get gamesOpenAccounts;

  /// No description provided for @gamesEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay ninguno.'**
  String get gamesEmpty;

  /// No description provided for @gamesNoneHere.
  ///
  /// In es, this message translates to:
  /// **'Ninguno con este filtro.'**
  String get gamesNoneHere;

  /// No description provided for @gamesTotalPoints.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 logro} other{{count} logros}}, {points} de {max} puntos'**
  String gamesTotalPoints(int count, int points, int max);

  /// No description provided for @gamesPoints.
  ///
  /// In es, this message translates to:
  /// **'{points} puntos'**
  String gamesPoints(String points);

  /// No description provided for @gamesFilter.
  ///
  /// In es, this message translates to:
  /// **'{filter, select, all{Todos} review{Por revisar} changed{Con cambios} archived{Archivados} other{?}}'**
  String gamesFilter(String filter);

  /// No description provided for @gamesProblems.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 problema} other{{count} problemas}}'**
  String gamesProblems(int count);

  /// No description provided for @gamesMissingLocales.
  ///
  /// In es, this message translates to:
  /// **'{store}: falta {locales}'**
  String gamesMissingLocales(String store, String locales);

  /// No description provided for @gamesDifferent.
  ///
  /// In es, this message translates to:
  /// **'Distinto en cada tienda: {fields}'**
  String gamesDifferent(String fields);

  /// No description provided for @gamesOnlyIn.
  ///
  /// In es, this message translates to:
  /// **'Solo en {store}'**
  String gamesOnlyIn(String store);

  /// No description provided for @gamesInBoth.
  ///
  /// In es, this message translates to:
  /// **'En las dos tiendas'**
  String get gamesInBoth;

  /// No description provided for @gamesUntitled.
  ///
  /// In es, this message translates to:
  /// **'Sin nombre'**
  String get gamesUntitled;

  /// No description provided for @gamesStateNew.
  ///
  /// In es, this message translates to:
  /// **'Nuevo'**
  String get gamesStateNew;

  /// No description provided for @gamesArchived.
  ///
  /// In es, this message translates to:
  /// **'Archivado'**
  String get gamesArchived;

  /// No description provided for @gamesState.
  ///
  /// In es, this message translates to:
  /// **'{state, select, draft{Sin publicar} live{Publicado} liveChanged{Publicado, con cambios sin publicar} readyForReview{En un borrador de revisión, sin enviar} inReview{En revisión} rejected{Rechazado} other{?}}'**
  String gamesState(String state);

  /// No description provided for @gamesData.
  ///
  /// In es, this message translates to:
  /// **'Datos'**
  String get gamesData;

  /// No description provided for @gamesYes.
  ///
  /// In es, this message translates to:
  /// **'Sí'**
  String get gamesYes;

  /// No description provided for @gamesNo.
  ///
  /// In es, this message translates to:
  /// **'No'**
  String get gamesNo;

  /// No description provided for @gamesField.
  ///
  /// In es, this message translates to:
  /// **'{field, select, vendorId{ID} referenceName{Nombre interno} points{Puntos} hidden{Oculto hasta conseguirlo} repeatable{Se puede conseguir varias veces} archived{Archivado} incremental{Por pasos} steps{Número de pasos} formatter{Formato de la puntuación} submission{Puntuación que cuenta} sort{Orden de las puntuaciones} scoreMin{Puntuación mínima} scoreMax{Puntuación máxima} visible{Visible para los jugadores} recurrenceStart{Empieza (UTC)} recurrenceDuration{Dura} recurrenceRule{Se repite cada} numberFormat{Formato de la puntuación} decimals{Decimales} currency{Moneda (código ISO)} name{Nombre} description{Descripción} beforeEarned{Antes de conseguirlo} earned{Al conseguirlo} suffixSingular{Unidad en singular} suffix{Unidad en plural} formatterOverride{Formato en este idioma} other{?}}'**
  String gamesField(String field);

  /// No description provided for @gamesIssue.
  ///
  /// In es, this message translates to:
  /// **'{issue, select, required{obligatorio} badNumber{tiene que ser un número entero} pointsRange{entre 1 y {limit}} pointsStep{tiene que ser múltiplo de 5} tooLong{como mucho {limit} caracteres} badId{solo letras sin acento, números, puntos, guiones y guiones bajos} duplicateId{otro elemento ya usa este ID} duplicateName{otro elemento ya se llama así} noLocales{añade al menos un idioma} stepsRange{tienen que ser 2 o más} scoreRangeOne{pon la mínima y la máxima, o ninguna} scoreRangeOrder{tiene que ser mayor que la mínima} recurrencePartial{falta este dato} recurrenceInvalid{no es válido; dura entre 5 minutos y 30 días} recurrenceOverlap{dura más que el tiempo entre dos comienzos} lockedField{ya no se puede cambiar} imageMissing{el icono ya no está en la biblioteca} imageFormat{el icono tiene que ser PNG o JPEG} imageSize{el icono tiene que medir {limit} × {limit} píxeles} inReview{está en un envío a revisión: sus textos no se pueden cambiar ahora} storeChanged{ha cambiado en la tienda desde que lo editaste} gone{ya no está en la tienda} notEnabled{la app no tiene juegos configurados en esta tienda} tooMany{como mucho {limit}} totalPoints{entre todos, como mucho {limit} puntos} memberMissing{un leaderboard del grupo todavía no existe en la tienda} appliesWithoutReview{Ya está publicado: esto puede cambiar para los jugadores sin pasar por revisión.} scoreRangeDeletes{Apple borra las puntuaciones que queden fuera del rango.} noImage{falta el icono: Apple lo pide para enviarlo a revisión} sharedItem{Lo comparten varias apps: el cambio les afecta a todas.} newVersion{Se creará una versión nueva con todos sus idiomas.} leaderboardWithoutSet{Si usas grupos, todos los leaderboards tienen que estar en uno.} other{?}}'**
  String gamesIssue(String issue, String limit);

  /// No description provided for @gamesOption.
  ///
  /// In es, this message translates to:
  /// **'{option, select, INTEGER{Número entero} DECIMAL_POINT_1_PLACE{1 decimal} DECIMAL_POINT_2_PLACE{2 decimales} DECIMAL_POINT_3_PLACE{3 decimales} ELAPSED_TIME_MINUTE{Tiempo, hasta el minuto} ELAPSED_TIME_SECOND{Tiempo, hasta el segundo} ELAPSED_TIME_CENTISECOND{Tiempo, hasta la centésima} MONEY_EURO{Euros} MONEY_EURO_DECIMAL{Euros con céntimos} MONEY_DOLLAR{Dólares} MONEY_DOLLAR_DECIMAL{Dólares con céntimos} MONEY_POUND{Libras} MONEY_POUND_DECIMAL{Libras con céntimos} MONEY_FRANC{Francos} MONEY_FRANC_DECIMAL{Francos con céntimos} MONEY_KRONER{Coronas} MONEY_KRONER_DECIMAL{Coronas con céntimos} MONEY_YEN{Yenes} NUMERIC{Número} TIME_DURATION{Tiempo} CURRENCY{Moneda} BEST_SCORE{La mejor} MOST_RECENT_SCORE{La última} desc{De mayor a menor} asc{De menor a mayor} minutes{minutos} hours{horas} days{días} hourly{horas} daily{días} weekly{semanas} monthly{meses} other{{option}}}'**
  String gamesOption(String option);

  /// No description provided for @gamesLocked.
  ///
  /// In es, this message translates to:
  /// **'Ya no se puede cambiar'**
  String get gamesLocked;

  /// No description provided for @gamesRecurring.
  ///
  /// In es, this message translates to:
  /// **'Se repite'**
  String get gamesRecurring;

  /// No description provided for @gamesRecurringHelp.
  ///
  /// In es, this message translates to:
  /// **'Las puntuaciones empiezan de cero cada vez.'**
  String get gamesRecurringHelp;

  /// No description provided for @gamesIcon.
  ///
  /// In es, this message translates to:
  /// **'Icono'**
  String get gamesIcon;

  /// No description provided for @gamesZipIcon.
  ///
  /// In es, this message translates to:
  /// **'Icono para el ZIP de Play Console'**
  String get gamesZipIcon;

  /// No description provided for @gamesIconInStore.
  ///
  /// In es, this message translates to:
  /// **'El de la tienda'**
  String get gamesIconInStore;

  /// No description provided for @gamesIconNone.
  ///
  /// In es, this message translates to:
  /// **'PNG o JPEG de {size} × {size}'**
  String gamesIconNone(int size);

  /// No description provided for @gamesIconMissing.
  ///
  /// In es, this message translates to:
  /// **'Apple lo pide para enviarlo a revisión'**
  String get gamesIconMissing;

  /// No description provided for @gamesIconPick.
  ///
  /// In es, this message translates to:
  /// **'Elegir'**
  String get gamesIconPick;

  /// No description provided for @gamesIconUndo.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get gamesIconUndo;

  /// No description provided for @gamesIconAll.
  ///
  /// In es, this message translates to:
  /// **'Usar en todos los idiomas'**
  String get gamesIconAll;

  /// No description provided for @gamesGoogleIconNote.
  ///
  /// In es, this message translates to:
  /// **'Google no deja cambiarlo desde fuera: hazlo en Play Console.'**
  String get gamesGoogleIconNote;

  /// No description provided for @gamesRemoveLocale.
  ///
  /// In es, this message translates to:
  /// **'Quitar este idioma'**
  String get gamesRemoveLocale;

  /// No description provided for @gamesCreateIn.
  ///
  /// In es, this message translates to:
  /// **'Crear también en {store}'**
  String gamesCreateIn(String store);

  /// No description provided for @gamesPair.
  ///
  /// In es, this message translates to:
  /// **'Pareja en Google Play'**
  String get gamesPair;

  /// No description provided for @gamesPairHelp.
  ///
  /// In es, this message translates to:
  /// **'Solo sirve para verlos juntos en Store Desk.'**
  String get gamesPairHelp;

  /// No description provided for @gamesNoPair.
  ///
  /// In es, this message translates to:
  /// **'Ninguna'**
  String get gamesNoPair;

  /// No description provided for @gamesEditMembers.
  ///
  /// In es, this message translates to:
  /// **'Elegir y ordenar leaderboards'**
  String get gamesEditMembers;

  /// No description provided for @gamesOrderOf.
  ///
  /// In es, this message translates to:
  /// **'Orden: {kind}'**
  String gamesOrderOf(String kind);

  /// No description provided for @gamesMembersOf.
  ///
  /// In es, this message translates to:
  /// **'Leaderboards de «{name}»'**
  String gamesMembersOf(String name);

  /// No description provided for @gamesCreate.
  ///
  /// In es, this message translates to:
  /// **'Crear «{name}»'**
  String gamesCreate(String name);

  /// No description provided for @gamesMoveUp.
  ///
  /// In es, this message translates to:
  /// **'Subir {name}'**
  String gamesMoveUp(String name);

  /// No description provided for @gamesMoveDown.
  ///
  /// In es, this message translates to:
  /// **'Bajar {name}'**
  String gamesMoveDown(String name);

  /// No description provided for @gamesConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Aplicar los cambios de Juegos de {app}?'**
  String gamesConfirmTitle(String app);

  /// No description provided for @gamesConfirmApple.
  ///
  /// In es, this message translates to:
  /// **'App Store: los textos e iconos quedan preparados para revisión, sin enviarlos.'**
  String get gamesConfirmApple;

  /// No description provided for @gamesConfirmGoogle.
  ///
  /// In es, this message translates to:
  /// **'Google Play: los cambios quedan como borrador, sin publicar.'**
  String get gamesConfirmGoogle;

  /// No description provided for @gamesSending.
  ///
  /// In es, this message translates to:
  /// **'Enviando los cambios de Juegos'**
  String get gamesSending;

  /// No description provided for @gamesUnknown.
  ///
  /// In es, this message translates to:
  /// **'No se sabe si llegó: {error}. Revisa la tienda antes de repetir.'**
  String gamesUnknown(String error);

  /// No description provided for @gamesIconsLost.
  ///
  /// In es, this message translates to:
  /// **'No se pudo copiar el icono de {locales} a la versión nueva: vuelve a elegirlo.'**
  String gamesIconsLost(String locales);

  /// No description provided for @gamesNextApple.
  ///
  /// In es, this message translates to:
  /// **'En App Store queda añadirlo a revisión y enviarlo. Los primeros logros o leaderboards de una app van junto a una versión de la app.'**
  String get gamesNextApple;

  /// No description provided for @gamesNextGoogle.
  ///
  /// In es, this message translates to:
  /// **'En Play Console queda publicar los cambios de Servicios de juegos de Play.'**
  String get gamesNextGoogle;

  /// No description provided for @gamesDraftKept.
  ///
  /// In es, this message translates to:
  /// **'Lo que no se aplicó sigue en el borrador.'**
  String get gamesDraftKept;

  /// No description provided for @gamesHistoryName.
  ///
  /// In es, this message translates to:
  /// **'Juegos: {app}'**
  String gamesHistoryName(String app);

  /// No description provided for @gamesZip.
  ///
  /// In es, this message translates to:
  /// **'ZIP de logros para Play Console'**
  String get gamesZip;

  /// No description provided for @gamesZipIntro.
  ///
  /// In es, this message translates to:
  /// **'Lleva los logros nuevos con sus iconos, que Google no deja enviar desde Store Desk. Impórtalo en Play Console › Crecer › Servicios de juegos de Play › Configuración y gestión › Logros. No los apliques además desde aquí: se crearían dos veces.'**
  String get gamesZipIntro;

  /// No description provided for @gamesZipLocale.
  ///
  /// In es, this message translates to:
  /// **'Idioma por defecto del juego'**
  String get gamesZipLocale;

  /// No description provided for @gamesZipReady.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Ningún logro listo} =1{1 logro listo} other{{count} logros listos}}'**
  String gamesZipReady(int count);

  /// No description provided for @gamesZipNoIcon.
  ///
  /// In es, this message translates to:
  /// **'sin icono'**
  String get gamesZipNoIcon;

  /// No description provided for @gamesZipIssue.
  ///
  /// In es, this message translates to:
  /// **'{issue, select, noDefaultLocale{falta el idioma por defecto} comma{Google no admite comas ni saltos de línea en el archivo} notReady{tiene datos por corregir} iconSize{el icono tiene que medir 512 × 512} iconTooBig{el icono pesa demasiado} other{?}}'**
  String gamesZipIssue(String issue);

  /// No description provided for @gamesZipSave.
  ///
  /// In es, this message translates to:
  /// **'Guardar ZIP'**
  String get gamesZipSave;

  /// No description provided for @gamesZipSaved.
  ///
  /// In es, this message translates to:
  /// **'ZIP guardado: {path}. Cuando lo importes, elimina esos logros del borrador.'**
  String gamesZipSaved(String path);

  /// No description provided for @gamesSetsShort.
  ///
  /// In es, this message translates to:
  /// **'Grupos'**
  String get gamesSetsShort;

  /// No description provided for @gamesFilterClear.
  ///
  /// In es, this message translates to:
  /// **'Quitar el filtro'**
  String get gamesFilterClear;

  /// No description provided for @gamesRejected.
  ///
  /// In es, this message translates to:
  /// **'{store}: rechazado'**
  String gamesRejected(String store);

  /// No description provided for @gamesDataEdit.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get gamesDataEdit;

  /// No description provided for @gamesDataDone.
  ///
  /// In es, this message translates to:
  /// **'Listo'**
  String get gamesDataDone;

  /// No description provided for @gamesPairMenu.
  ///
  /// In es, this message translates to:
  /// **'Emparejar con Google Play…'**
  String get gamesPairMenu;

  /// No description provided for @gamesLocaleCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 idioma} other{{count} idiomas}}'**
  String gamesLocaleCount(int count);

  /// No description provided for @gamesLocalesFlagged.
  ///
  /// In es, this message translates to:
  /// **'{count} con avisos'**
  String gamesLocalesFlagged(int count);

  /// No description provided for @gamesSummaryShown.
  ///
  /// In es, this message translates to:
  /// **'Visible desde el principio'**
  String get gamesSummaryShown;

  /// No description provided for @gamesSummaryOnce.
  ///
  /// In es, this message translates to:
  /// **'Una sola vez'**
  String get gamesSummaryOnce;

  /// No description provided for @gamesSummaryRepeats.
  ///
  /// In es, this message translates to:
  /// **'Varias veces'**
  String get gamesSummaryRepeats;

  /// No description provided for @gamesSummarySteps.
  ///
  /// In es, this message translates to:
  /// **'{steps} pasos'**
  String gamesSummarySteps(String steps);

  /// No description provided for @gamesSetupTitle.
  ///
  /// In es, this message translates to:
  /// **'Trae los logros que ya tienes'**
  String get gamesSetupTitle;

  /// No description provided for @gamesSetupBody.
  ///
  /// In es, this message translates to:
  /// **'Store Desk los lee de cada tienda. Nada cambia allí hasta que pulses Aplicar.'**
  String get gamesSetupBody;

  /// No description provided for @gamesSetupRead.
  ///
  /// In es, this message translates to:
  /// **'{achievements, plural, =1{1 logro} other{{achievements} logros}} y {leaderboards, plural, =1{1 leaderboard} other{{leaderboards} leaderboards}} leídos'**
  String gamesSetupRead(int achievements, int leaderboards);

  /// No description provided for @gamesSetupAppleKey.
  ///
  /// In es, this message translates to:
  /// **'Con la clave de API que ya usas.'**
  String get gamesSetupAppleKey;

  /// No description provided for @gamesSetupSave.
  ///
  /// In es, this message translates to:
  /// **'Traer logros'**
  String get gamesSetupSave;

  /// No description provided for @gamesChangePlayId.
  ///
  /// In es, this message translates to:
  /// **'Cambiar ID'**
  String get gamesChangePlayId;

  /// No description provided for @gamesNoIconIn.
  ///
  /// In es, this message translates to:
  /// **'Falta el icono en {locale}'**
  String gamesNoIconIn(String locale);

  /// No description provided for @gamesFileMenu.
  ///
  /// In es, this message translates to:
  /// **'Importar logros de un archivo…'**
  String get gamesFileMenu;

  /// No description provided for @gamesFileTitle.
  ///
  /// In es, this message translates to:
  /// **'Importar logros en App Store'**
  String get gamesFileTitle;

  /// No description provided for @gamesFileIntro.
  ///
  /// In es, this message translates to:
  /// **'Crea y completa logros con un CSV que lleva una fila por logro e idioma. En los que ya existen solo entra lo que cambia, y una celda vacía no borra nada.'**
  String get gamesFileIntro;

  /// No description provided for @gamesFileIcons.
  ///
  /// In es, this message translates to:
  /// **'Elige a la vez el CSV y los iconos (PNG o JPEG de 1024 × 1024), o un ZIP con todo.'**
  String get gamesFileIcons;

  /// No description provided for @gamesFileTemplate.
  ///
  /// In es, this message translates to:
  /// **'Guardar una plantilla'**
  String get gamesFileTemplate;

  /// No description provided for @gamesFileTemplateSaved.
  ///
  /// In es, this message translates to:
  /// **'Plantilla guardada: {path}'**
  String gamesFileTemplateSaved(String path);

  /// No description provided for @gamesFilePick.
  ///
  /// In es, this message translates to:
  /// **'Elegir archivos…'**
  String get gamesFilePick;

  /// No description provided for @gamesFilePickOther.
  ///
  /// In es, this message translates to:
  /// **'Elegir otros…'**
  String get gamesFilePickOther;

  /// No description provided for @gamesFileRefused.
  ///
  /// In es, this message translates to:
  /// **'{reason, select, noCsv{Falta el CSV con los logros.} manyCsv{Hay más de un CSV: {detail}. Elige solo uno.} badZip{No se puede leer {detail}: no es un ZIP válido o ocupa demasiado.} tooBig{{detail} es demasiado grande.} notUtf8{El CSV no está en UTF-8. Al guardarlo, elige «CSV UTF-8».} empty{El CSV está vacío.} missingColumns{Faltan columnas en la primera fila: {detail}. La plantilla las trae todas.} badQuotes{Hay unas comillas sin cerrar en la línea {detail}.} other{{detail}}}'**
  String gamesFileRefused(String reason, String detail);

  /// No description provided for @gamesFileFound.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Nada que importar} =1{1 logro} other{{count} logros}} · {locales, plural, =1{1 idioma} other{{locales} idiomas}} · {icons, plural, =1{1 icono} other{{icons} iconos}}'**
  String gamesFileFound(int count, int locales, int icons);

  /// No description provided for @gamesFileLine.
  ///
  /// In es, this message translates to:
  /// **'Línea {line}: {text}'**
  String gamesFileLine(int line, String text);

  /// No description provided for @gamesFileIssue.
  ///
  /// In es, this message translates to:
  /// **'{issue, select, noAchievement{falta el ID o el nombre interno; no se importa} badLocale{App Store no tiene el idioma «{detail}»; ese logro no se importa} duplicateLocale{{detail} está repetido; ese logro no se importa} badYesNo{se esperaba «yes» o «no» ({detail}); ese logro no se importa} conflict{no coincide con la fila de arriba ({detail}); ese logro no se importa} repeated{«{detail}» es el mismo logro que otro del archivo; solo cuenta el primero} unchanged{«{detail}» ya está igual en App Store} pending{«{detail}» ya tiene estos cambios en el borrador; falta aplicarlos} locked{«{detail}» ya está publicado; sus puntos no cambian} iconNotFound{no está el icono «{detail}»; se importa sin él} other{{detail}}}'**
  String gamesFileIssue(String issue, String detail);

  /// No description provided for @gamesFileNext.
  ///
  /// In es, this message translates to:
  /// **'Se añaden al borrador. Después puedes revisarlos, simular y aplicar.'**
  String get gamesFileNext;

  /// No description provided for @gamesFileImport.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Importar 1 logro} other{Importar {count} logros}}'**
  String gamesFileImport(int count);

  /// No description provided for @gamesFileAdded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 logro importado al borrador.} other{{count} logros importados al borrador.}}'**
  String gamesFileAdded(int count);

  /// No description provided for @gamesFileNew.
  ///
  /// In es, this message translates to:
  /// **'nuevo'**
  String get gamesFileNew;

  /// No description provided for @gamesFileUpdates.
  ///
  /// In es, this message translates to:
  /// **'ya existe, se actualiza'**
  String get gamesFileUpdates;

  /// No description provided for @gamesReviewMenu.
  ///
  /// In es, this message translates to:
  /// **'Añadir a revisión en App Store…'**
  String get gamesReviewMenu;

  /// No description provided for @gamesReviewTitle.
  ///
  /// In es, this message translates to:
  /// **'Añadir a un borrador de revisión'**
  String get gamesReviewTitle;

  /// No description provided for @gamesReviewIntro.
  ///
  /// In es, this message translates to:
  /// **'Store Desk no lo envía: cuando esté todo, pulsa «Enviar a revisión» en App Store Connect. Mientras un elemento esté en el borrador, sus textos e iconos no se pueden cambiar.'**
  String get gamesReviewIntro;

  /// No description provided for @gamesReviewTarget.
  ///
  /// In es, this message translates to:
  /// **'Borrador'**
  String get gamesReviewTarget;

  /// No description provided for @gamesReviewExisting.
  ///
  /// In es, this message translates to:
  /// **'{platform}: el que ya hay{version, select, none{} other{, con la versión {version}}} · {count, plural, =0{vacío} =1{1 elemento} other{{count} elementos}}'**
  String gamesReviewExisting(String platform, String version, int count);

  /// No description provided for @gamesReviewCreate.
  ///
  /// In es, this message translates to:
  /// **'{platform}: uno nuevo'**
  String gamesReviewCreate(String platform);

  /// No description provided for @gamesReviewAnyPlatform.
  ///
  /// In es, this message translates to:
  /// **'Sin plataforma'**
  String get gamesReviewAnyPlatform;

  /// No description provided for @gamesReviewFirst.
  ///
  /// In es, this message translates to:
  /// **'Los primeros logros, leaderboards o grupos de una app tienen que ir con una versión de la app que use Game Center. Añade esa versión al mismo borrador en App Store Connect.'**
  String get gamesReviewFirst;

  /// No description provided for @gamesReviewAll.
  ///
  /// In es, this message translates to:
  /// **'Todos los que están listos ({count})'**
  String gamesReviewAll(int count);

  /// No description provided for @gamesReviewBlock.
  ///
  /// In es, this message translates to:
  /// **'{block, select, pending{Tiene cambios sin aplicar} noLocales{No tiene ningún idioma} noText{Le falta algún texto} noIcon{Le falta algún icono} other{?}}'**
  String gamesReviewBlock(String block);

  /// No description provided for @gamesReviewTooMany.
  ///
  /// In es, this message translates to:
  /// **'En este borrador caben {count} más.'**
  String gamesReviewTooMany(int count);

  /// No description provided for @gamesReviewRequests.
  ///
  /// In es, this message translates to:
  /// **'Peticiones que se harán'**
  String get gamesReviewRequests;

  /// No description provided for @gamesReviewAdd.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Añadir} =1{Añadir 1} other{Añadir {count}}}'**
  String gamesReviewAdd(int count);

  /// No description provided for @gamesReviewSending.
  ///
  /// In es, this message translates to:
  /// **'Añadiendo al borrador de revisión'**
  String get gamesReviewSending;

  /// No description provided for @gamesReviewNothing.
  ///
  /// In es, this message translates to:
  /// **'No hay nada que añadir: todo está publicado o ya está en un envío.'**
  String get gamesReviewNothing;

  /// No description provided for @gamesReviewDone.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{No se ha añadido nada.} =1{1 elemento añadido al borrador.} other{{count} elementos añadidos al borrador.}}'**
  String gamesReviewDone(int count);

  /// No description provided for @gamesReviewNext.
  ///
  /// In es, this message translates to:
  /// **'Falta enviarlo: en App Store Connect, abre el borrador y pulsa «Enviar a revisión».'**
  String get gamesReviewNext;

  /// No description provided for @gamesReviewNewDraft.
  ///
  /// In es, this message translates to:
  /// **'Crear el borrador de revisión'**
  String get gamesReviewNewDraft;

  /// No description provided for @gamesReviewAdded.
  ///
  /// In es, this message translates to:
  /// **'Añadido a revisión: {name}'**
  String gamesReviewAdded(String name);

  /// No description provided for @viewOnly.
  ///
  /// In es, this message translates to:
  /// **'Modo consulta'**
  String get viewOnly;

  /// No description provided for @viewOnlyHelp.
  ///
  /// In es, this message translates to:
  /// **'Solo en este dispositivo: ves descargas, ingresos, precios y fichas, sin poder editarlos ni enviar nada a las tiendas. Usa las mismas claves.'**
  String get viewOnlyHelp;

  /// No description provided for @viewOnlyEnableEditing.
  ///
  /// In es, this message translates to:
  /// **'Activar edición'**
  String get viewOnlyEnableEditing;

  /// No description provided for @coreViewOnly.
  ///
  /// In es, this message translates to:
  /// **'El modo consulta está activado: no se envía nada a las tiendas.'**
  String get coreViewOnly;

  /// No description provided for @gamesDataView.
  ///
  /// In es, this message translates to:
  /// **'Ver'**
  String get gamesDataView;

  /// No description provided for @estimateNote.
  ///
  /// In es, this message translates to:
  /// **'Incluye ~{value} estimadas con Firebase del {from} al {through}'**
  String estimateNote(String value, String from, String through);

  /// No description provided for @estimateNoteDay.
  ///
  /// In es, this message translates to:
  /// **'Incluye ~{value} estimadas con Firebase del {day}'**
  String estimateNoteDay(String value, String day);

  /// No description provided for @estimateShort.
  ///
  /// In es, this message translates to:
  /// **'~{value} estimadas'**
  String estimateShort(String value);

  /// No description provided for @estimateApps.
  ///
  /// In es, this message translates to:
  /// **'{apps} de {total} apps'**
  String estimateApps(int apps, int total);

  /// No description provided for @trendEstimatePoint.
  ///
  /// In es, this message translates to:
  /// **'~{value} (estimado)'**
  String trendEstimatePoint(String value);

  /// No description provided for @trendEstimateNote.
  ///
  /// In es, this message translates to:
  /// **'Línea discontinua al final: descargas estimadas con Firebase.'**
  String get trendEstimateNote;

  /// No description provided for @firebaseEstimate.
  ///
  /// In es, this message translates to:
  /// **'Estimación con Firebase'**
  String get firebaseEstimate;

  /// No description provided for @firebaseEstimateHelp.
  ///
  /// In es, this message translates to:
  /// **'Estima las descargas de los días que Google Play y App Store aún no han publicado. Añade antes esta cuenta como lector en Google Analytics.'**
  String get firebaseEstimateHelp;

  /// No description provided for @firebaseEstimateOn.
  ///
  /// In es, this message translates to:
  /// **'Activada en: {apps}'**
  String firebaseEstimateOn(String apps);

  /// No description provided for @firebaseEstimateNoApps.
  ///
  /// In es, this message translates to:
  /// **'Ninguna app coincide con las propiedades de Google Analytics que ve esta cuenta. Añádela como lector en la propiedad de cada proyecto de Firebase.'**
  String get firebaseEstimateNoApps;

  /// No description provided for @firebaseEstimateTurnOn.
  ///
  /// In es, this message translates to:
  /// **'Activar'**
  String get firebaseEstimateTurnOn;

  /// No description provided for @firebaseEstimateTurnOff.
  ///
  /// In es, this message translates to:
  /// **'Desactivar'**
  String get firebaseEstimateTurnOff;

  /// No description provided for @firebaseEstimateCheck.
  ///
  /// In es, this message translates to:
  /// **'Volver a comprobar'**
  String get firebaseEstimateCheck;

  /// No description provided for @firebaseEstimateCopyEmail.
  ///
  /// In es, this message translates to:
  /// **'Copiar email'**
  String get firebaseEstimateCopyEmail;

  /// No description provided for @firebaseEstimateEmailCopied.
  ///
  /// In es, this message translates to:
  /// **'Email copiado'**
  String get firebaseEstimateEmailCopied;

  /// No description provided for @navPages.
  ///
  /// In es, this message translates to:
  /// **'Páginas'**
  String get navPages;

  /// No description provided for @pagesTitle.
  ///
  /// In es, this message translates to:
  /// **'Páginas personalizadas'**
  String get pagesTitle;

  /// No description provided for @pagesCount.
  ///
  /// In es, this message translates to:
  /// **'{count} de {max} páginas'**
  String pagesCount(int count, int max);

  /// No description provided for @pagesNew.
  ///
  /// In es, this message translates to:
  /// **'Nueva página'**
  String get pagesNew;

  /// No description provided for @pagesEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay páginas personalizadas. Cada una enseña textos y capturas propios desde su enlace, solo en App Store para iPhone y iPad.'**
  String get pagesEmpty;

  /// No description provided for @pagesPending.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 página} other{{count} páginas}}'**
  String pagesPending(int count);

  /// No description provided for @pagesState.
  ///
  /// In es, this message translates to:
  /// **'{state, select, PREPARE_FOR_SUBMISSION{En preparación} READY_FOR_REVIEW{En un borrador de envío} WAITING_FOR_REVIEW{Esperando revisión} IN_REVIEW{En revisión} ACCEPTED{Aceptada} APPROVED{Aprobada} REPLACED_WITH_NEW_VERSION{Sustituida} REJECTED{Rechazada} live{Publicada} hidden{Aprobada, oculta} none{Sin versión} other{Estado desconocido}}'**
  String pagesState(String state);

  /// No description provided for @pagesStateWithLive.
  ///
  /// In es, this message translates to:
  /// **'{state} · la anterior sigue publicada'**
  String pagesStateWithLive(String state);

  /// No description provided for @pagesCopyLink.
  ///
  /// In es, this message translates to:
  /// **'Copiar enlace'**
  String get pagesCopyLink;

  /// No description provided for @pagesLinkCopied.
  ///
  /// In es, this message translates to:
  /// **'Enlace copiado'**
  String get pagesLinkCopied;

  /// No description provided for @pagesName.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get pagesName;

  /// No description provided for @pagesNameHelp.
  ///
  /// In es, this message translates to:
  /// **'Solo lo ves tú en App Store Connect.'**
  String get pagesNameHelp;

  /// No description provided for @pagesPromo.
  ///
  /// In es, this message translates to:
  /// **'Texto promocional'**
  String get pagesPromo;

  /// No description provided for @pagesShots.
  ///
  /// In es, this message translates to:
  /// **'Capturas'**
  String get pagesShots;

  /// No description provided for @pagesKeywords.
  ///
  /// In es, this message translates to:
  /// **'Palabras clave'**
  String get pagesKeywords;

  /// No description provided for @pagesKeywordsHelp.
  ///
  /// In es, this message translates to:
  /// **'Al buscar estas palabras, App Store puede enseñar esta página en vez de la ficha normal. Usa cada palabra en una sola página.'**
  String get pagesKeywordsHelp;

  /// No description provided for @pagesKeywordsAssign.
  ///
  /// In es, this message translates to:
  /// **'Asignar palabras…'**
  String get pagesKeywordsAssign;

  /// No description provided for @pagesKeywordsNone.
  ///
  /// In es, this message translates to:
  /// **'Ninguna asignada.'**
  String get pagesKeywordsNone;

  /// No description provided for @pagesKeywordsUnavailable.
  ///
  /// In es, this message translates to:
  /// **'App Store Connect no da ninguna palabra clave para este idioma. Salen de la versión aprobada de la app.'**
  String get pagesKeywordsUnavailable;

  /// No description provided for @pagesDeepLink.
  ///
  /// In es, this message translates to:
  /// **'Al abrir la app, ir a'**
  String get pagesDeepLink;

  /// No description provided for @pagesDeepLinkHelp.
  ///
  /// In es, this message translates to:
  /// **'Enlace profundo de tu app (iOS 18 o posterior). Es el mismo en todos los idiomas. Vacío: la app se abre con normalidad.'**
  String get pagesDeepLinkHelp;

  /// No description provided for @pagesLocked.
  ///
  /// In es, this message translates to:
  /// **'{reason, select, approved{Esta versión está aprobada. Para cambiar textos, capturas o enlace, prepara una versión nueva: la actual sigue a la vista, con la misma dirección, hasta que Apple apruebe la nueva.} other{Esta versión está en un envío a revisión. Sus textos, capturas y enlace no se pueden cambiar hasta que termine o la quites en App Store Connect.}}'**
  String pagesLocked(String reason);

  /// No description provided for @pagesNewVersion.
  ///
  /// In es, this message translates to:
  /// **'Preparar versión nueva'**
  String get pagesNewVersion;

  /// No description provided for @pagesShow.
  ///
  /// In es, this message translates to:
  /// **'Mostrar en App Store…'**
  String get pagesShow;

  /// No description provided for @pagesHide.
  ///
  /// In es, this message translates to:
  /// **'Ocultar en App Store…'**
  String get pagesHide;

  /// No description provided for @pagesReview.
  ///
  /// In es, this message translates to:
  /// **'Añadir a revisión en App Store…'**
  String get pagesReview;

  /// No description provided for @pagesNoLocales.
  ///
  /// In es, this message translates to:
  /// **'Esta página no tiene ningún idioma.'**
  String get pagesNoLocales;

  /// No description provided for @pagesDiscardTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar los cambios de Páginas?'**
  String get pagesDiscardTitle;

  /// No description provided for @pagesDiscardBody.
  ///
  /// In es, this message translates to:
  /// **'Se pierde todo lo que no se ha aplicado.'**
  String get pagesDiscardBody;

  /// No description provided for @pagesConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Aplicar los cambios de Páginas de {app}?'**
  String pagesConfirmTitle(String app);

  /// No description provided for @pagesConfirmIntro.
  ///
  /// In es, this message translates to:
  /// **'Los textos, las capturas y el enlace quedan preparados en App Store Connect, sin enviarlos a revisión.'**
  String get pagesConfirmIntro;

  /// No description provided for @pagesLiveWarning.
  ///
  /// In es, this message translates to:
  /// **'{what, select, keywords{Esta página está publicada: el cambio de palabras clave puede verse en App Store en cuanto se aplique, sin pasar por revisión.} hide{Quien abra el enlace de esta página dejará de verla. Afecta a anuncios y campañas que lo usen.} show{Esta página ya está aprobada: se verá en App Store en cuanto se aplique.} other{}}'**
  String pagesLiveWarning(String what);

  /// No description provided for @pagesSending.
  ///
  /// In es, this message translates to:
  /// **'Enviando los cambios de Páginas'**
  String get pagesSending;

  /// No description provided for @pagesResultTitle.
  ///
  /// In es, this message translates to:
  /// **'Resultado'**
  String get pagesResultTitle;

  /// No description provided for @pagesResultNext.
  ///
  /// In es, this message translates to:
  /// **'Nada se ha enviado a revisión. Cuando la página esté lista, usa «⋯ › Añadir a revisión en App Store…».'**
  String get pagesResultNext;

  /// No description provided for @pagesReviewNext.
  ///
  /// In es, this message translates to:
  /// **'Falta enviarlo: en App Store Connect, abre el borrador y pulsa «Enviar a revisión».'**
  String get pagesReviewNext;

  /// No description provided for @pagesHistoryName.
  ///
  /// In es, this message translates to:
  /// **'Páginas: {app}'**
  String pagesHistoryName(String app);

  /// No description provided for @pagesStep.
  ///
  /// In es, this message translates to:
  /// **'{step, select, name{Nombre} deepLink{Enlace al abrir la app} locale{Idioma nuevo} promo{Texto promocional} addKeywords{Asignar palabras clave} removeKeywords{Quitar palabras clave} shots{Capturas} create{Crear la página} version{Versión nueva} visible{Mostrar u ocultar} reviewDraft{Crear el borrador de revisión} review{Añadir a revisión} other{?}}'**
  String pagesStep(String step);

  /// No description provided for @pagesBlock.
  ///
  /// In es, this message translates to:
  /// **'{block, select, gone{Esta página ya no está en App Store Connect.} locked{Esta versión no se puede cambiar: prepara una versión nueva.} conflict{La tienda cambió después de que empezaras a editar. Descarta el cambio y vuelve a hacerlo.} emptyName{El nombre no puede estar vacío.} tooLong{El texto pasa de 170 caracteres.} badLink{El enlace no es válido: tiene que empezar por un esquema, como https:// o miapp://.} noLocale{La página no tiene este idioma.} noImageId{App Store no da la imagen original: añade estas capturas a mano.} other{No se puede enviar.}}'**
  String pagesBlock(String block);

  /// No description provided for @pagesShotsChange.
  ///
  /// In es, this message translates to:
  /// **'{before} ahora, {after} después'**
  String pagesShotsChange(String before, String after);

  /// No description provided for @pagesVisible.
  ///
  /// In es, this message translates to:
  /// **'{visible, select, true{Mostrar} other{Ocultar}}'**
  String pagesVisible(String visible);

  /// No description provided for @pagesCreateIntro.
  ///
  /// In es, this message translates to:
  /// **'Se crea en App Store Connect en preparación: nadie la ve hasta que Apple la apruebe.'**
  String get pagesCreateIntro;

  /// No description provided for @pagesCreateFrom.
  ///
  /// In es, this message translates to:
  /// **'Empezar con'**
  String get pagesCreateFrom;

  /// No description provided for @pagesFromBlank.
  ///
  /// In es, this message translates to:
  /// **'Una página vacía'**
  String get pagesFromBlank;

  /// No description provided for @pagesFromVersion.
  ///
  /// In es, this message translates to:
  /// **'La versión publicada de la app ({version})'**
  String pagesFromVersion(String version);

  /// No description provided for @pagesFromPage.
  ///
  /// In es, this message translates to:
  /// **'Otra página: {name}'**
  String pagesFromPage(String name);

  /// No description provided for @pagesFirstLocale.
  ///
  /// In es, this message translates to:
  /// **'Primer idioma'**
  String get pagesFirstLocale;

  /// No description provided for @pagesNoPublished.
  ///
  /// In es, this message translates to:
  /// **'Apple solo admite estas páginas en apps de iPhone o iPad ya publicadas, y esta no tiene ninguna versión publicada.'**
  String get pagesNoPublished;

  /// No description provided for @pagesFull.
  ///
  /// In es, this message translates to:
  /// **'Ya tienes {max} páginas, el máximo de Apple.'**
  String pagesFull(int max);

  /// No description provided for @pagesCreate.
  ///
  /// In es, this message translates to:
  /// **'Crear página'**
  String get pagesCreate;

  /// No description provided for @pagesCreating.
  ///
  /// In es, this message translates to:
  /// **'Creando la página…'**
  String get pagesCreating;

  /// No description provided for @pagesVersionTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Preparar una versión nueva de {name}?'**
  String pagesVersionTitle(String name);

  /// No description provided for @pagesVersionBody.
  ///
  /// In es, this message translates to:
  /// **'Parte de lo publicado. La versión actual sigue a la vista hasta que Apple apruebe la nueva.'**
  String get pagesVersionBody;

  /// No description provided for @pagesVersionCompletes.
  ///
  /// In es, this message translates to:
  /// **'Si App Store no copia los idiomas, capturas o palabras clave de la versión actual, Store Desk los añade.'**
  String get pagesVersionCompletes;

  /// No description provided for @pagesCreateCompletes.
  ///
  /// In es, this message translates to:
  /// **'Si App Store no copia todos los idiomas, textos o capturas del punto de partida, Store Desk los añade. Las palabras clave no se copian.'**
  String get pagesCreateCompletes;

  /// No description provided for @pagesHideTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Ocultar {name} en App Store?'**
  String pagesHideTitle(String name);

  /// No description provided for @pagesShowTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Mostrar {name} en App Store?'**
  String pagesShowTitle(String name);

  /// No description provided for @pagesHiddenUntilApproved.
  ///
  /// In es, this message translates to:
  /// **'La página se verá cuando Apple la apruebe.'**
  String get pagesHiddenUntilApproved;

  /// No description provided for @pagesHideAction.
  ///
  /// In es, this message translates to:
  /// **'Ocultar'**
  String get pagesHideAction;

  /// No description provided for @pagesShowAction.
  ///
  /// In es, this message translates to:
  /// **'Mostrar'**
  String get pagesShowAction;

  /// No description provided for @pagesReviewTitle.
  ///
  /// In es, this message translates to:
  /// **'Añadir {name} a un borrador de revisión'**
  String pagesReviewTitle(String name);

  /// No description provided for @pagesReviewIntro.
  ///
  /// In es, this message translates to:
  /// **'Store Desk no lo envía: cuando esté todo, pulsa «Enviar a revisión» en App Store Connect. Mientras esté en el borrador, sus textos, capturas y enlace no se pueden cambiar. Al aprobarla, Apple la publica sola.'**
  String get pagesReviewIntro;

  /// No description provided for @pagesReviewBlocked.
  ///
  /// In es, this message translates to:
  /// **'{block, select, pending{Aplica o descarta antes los cambios de esta página: en el borrador ya no se podrían enviar.} notReady{La última versión de esta página no está en preparación.} other{Esta página no tiene ningún idioma.}}'**
  String pagesReviewBlocked(String block);

  /// No description provided for @pagesReviewAdd.
  ///
  /// In es, this message translates to:
  /// **'Añadir al borrador'**
  String get pagesReviewAdd;

  /// No description provided for @pagesChanged.
  ///
  /// In es, this message translates to:
  /// **'La página cambió en App Store Connect. No se ha enviado nada: vuelve a intentarlo.'**
  String get pagesChanged;

  /// No description provided for @pagesShotsLibrary.
  ///
  /// In es, this message translates to:
  /// **'Elegir de la biblioteca…'**
  String get pagesShotsLibrary;

  /// No description provided for @pagesUnsentReason.
  ///
  /// In es, this message translates to:
  /// **'No enviado'**
  String get pagesUnsentReason;

  /// No description provided for @pagesKeywordsOk.
  ///
  /// In es, this message translates to:
  /// **'Usar estas'**
  String get pagesKeywordsOk;

  /// No description provided for @pagesFewerSizes.
  ///
  /// In es, this message translates to:
  /// **'Solo los tamaños habituales'**
  String get pagesFewerSizes;

  /// No description provided for @pagesShotsReplaced.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{La captura que hay ahora no está en la biblioteca: al aplicar se quita y queda solo lo de este borrador.} other{Alguna de las {count} capturas que hay ahora no está en la biblioteca: al aplicar se quitan todas y queda solo lo de este borrador.}}'**
  String pagesShotsReplaced(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
