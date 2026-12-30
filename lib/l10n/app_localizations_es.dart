// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appearance => 'Apariencia';

  @override
  String get appearanceSaveError =>
      'No se pudo guardar la apariencia. Elige un tema para reintentar.';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get language => 'Idioma';

  @override
  String get languageSystem => 'Sistema';

  @override
  String get languageSaveError =>
      'No se pudo guardar el idioma. Elige uno para reintentar.';

  @override
  String get expandSidebar => 'Expandir barra lateral';

  @override
  String get collapseSidebar => 'Contraer barra lateral';

  @override
  String get noMatchingRegions =>
      'No hay territorios que coincidan con los filtros.';

  @override
  String changedPrice(String value) {
    return 'Precio modificado: $value';
  }

  @override
  String get navApps => 'Apps';

  @override
  String get navHistory => 'Historial';

  @override
  String get navPricing => 'Precios';

  @override
  String get navTexts => 'Textos';

  @override
  String get allApps => 'Todas las apps';

  @override
  String appCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps',
      one: '1 app',
    );
    return '$_temp0';
  }

  @override
  String get switchApp => 'Cambiar de app';

  @override
  String get connected => 'Conectada';

  @override
  String get notConnected => 'Sin conectar';

  @override
  String get accountFailing => 'Con error';

  @override
  String storeConnectionTooltip(String store, String connected) {
    String _temp0 = intl.Intl.selectLogic(
      connected,
      {
        'true': 'conectada',
        'other': 'sin conectar',
      },
    );
    return '$store: $_temp0';
  }

  @override
  String get openStoreAccounts => 'Abrir cuentas de las tiendas';

  @override
  String get settingsShortcut => 'Ajustes (⌘,)';

  @override
  String get settings => 'Ajustes';

  @override
  String aboutVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get aboutDescription =>
      'Precios, textos, capturas y versiones de tus apps en App Store y Google Play.';

  @override
  String get aboutCopyright => '© 2026 Mainel Studio. Licencia GPL-3.0.';

  @override
  String get about => 'Acerca de';

  @override
  String get aboutTitle => 'Acerca de';

  @override
  String get aboutSubtitle =>
      'Quién hace Store Desk, su código y cómo participar.';

  @override
  String get aboutOpenInBrowser => 'Abrir en el navegador';

  @override
  String get aboutStudioBody =>
      'Store Desk lo hace Mainel Studio, un estudio independiente de juegos y apps para móvil. Nació para gestionar nuestras propias apps en las tiendas.';

  @override
  String get aboutSiteTitle => 'Web de Mainel Studio';

  @override
  String get aboutOpenSourceTitle => 'Código abierto';

  @override
  String get aboutOpenSourceBody =>
      'Store Desk es software libre con licencia GPL-3.0: puedes leer el código, compilarlo y modificarlo.';

  @override
  String get aboutRepoTitle => 'Código fuente';

  @override
  String get aboutLicenseTitle => 'Licencia GPL-3.0';

  @override
  String get aboutLicenseSubtitle => 'Qué puedes hacer con el código';

  @override
  String get aboutLicenses => 'Licencias de terceros';

  @override
  String get aboutLicensesSubtitle => 'Paquetes y fuentes que usa Store Desk';

  @override
  String get aboutCommunityTitle => 'Errores y comunidad';

  @override
  String get aboutCommunityBody =>
      'Al informar de un error, indica la versión de Store Desk, el sistema y los pasos para reproducirlo. No compartas claves, JSON de cuentas de servicio ni datos reales de tus apps.';

  @override
  String get aboutReportBug => 'Informar de un error';

  @override
  String get aboutReportBugSubtitle => 'Abre una issue en GitHub';

  @override
  String get aboutIssues => 'Issues abiertas';

  @override
  String get aboutIssuesSubtitle => 'Mira si alguien ya lo ha contado';

  @override
  String get aboutDiscussions => 'Comunidad';

  @override
  String get aboutDiscussionsSubtitle =>
      'Preguntas, ideas y propuestas en GitHub Discussions';

  @override
  String get aboutSecurity => 'Informar de una vulnerabilidad';

  @override
  String get aboutSecuritySubtitle => 'En privado, nunca en una issue pública';

  @override
  String get aboutContributeTitle => 'Cómo contribuir';

  @override
  String get aboutContributeStep1 =>
      'Abre una issue o una discusión para comentar el cambio antes de programarlo.';

  @override
  String get aboutContributeStep2 =>
      'Haz un fork, crea una rama y envía un pull request con sus tests.';

  @override
  String get aboutContributeStep3 =>
      'En tu primer pull request, firma el acuerdo de contribución (CLA) que te pide el bot.';

  @override
  String get aboutContributeAlso =>
      'También ayuda traducir textos, mejorar la ayuda o contarnos qué echas en falta.';

  @override
  String get aboutContributeGuide => 'Guía para contribuir';

  @override
  String get aboutContributeGuideSubtitle =>
      'Cómo preparar el entorno y pasar los tests';

  @override
  String get aboutThanksTitle => 'Gracias por usar Store Desk';

  @override
  String get aboutThanksBody =>
      'Si Store Desk te ahorra tiempo, la mejor forma de darnos las gracias es probar nuestros juegos y apps, y dejarnos una valoración en la tienda.';

  @override
  String get aboutGames => 'Nuestros juegos';

  @override
  String get aboutGamesSubtitle => 'Juegos de puzles para iOS y Android';

  @override
  String get aboutApps => 'Nuestras apps';

  @override
  String get aboutAppsSubtitle => 'Todas las apps de Mainel Studio';

  @override
  String get kindApp => 'App';

  @override
  String get kindIap => 'Producto';

  @override
  String get kindSubscription => 'Suscripción';

  @override
  String get cancel => 'Cancelar';

  @override
  String splitStoreTitle(String store) {
    return 'Separar $store';
  }

  @override
  String splitStoreBody(String rest, String store) {
    return 'Quedarán dos apps: esta con $rest y una nueva con $store. Los precios base y los borradores de $store se van con la nueva.';
  }

  @override
  String splitStore(String store) {
    return 'Separar $store…';
  }

  @override
  String get split => 'Separar';

  @override
  String removeAppTitle(String name) {
    return 'Quitar «$name»';
  }

  @override
  String get removeAppBody =>
      'Desaparece de Store Desk. Las tiendas no cambian y su historial se conserva. Puedes volver a añadirla al recuperar apps.';

  @override
  String get remove => 'Quitar';

  @override
  String get backToApps => 'Volver a las apps';

  @override
  String get iconsDifferChoose =>
      'Cada tienda tiene un icono distinto · Elegir';

  @override
  String get appActions => 'Acciones de la app';

  @override
  String get edit => 'Editar';

  @override
  String get chooseIcon => 'Elegir icono…';

  @override
  String get refreshIcon => 'Actualizar icono';

  @override
  String get mergeWithOther => 'Unir con una app de otra tienda…';

  @override
  String get removeFromStoreDesk => 'Quitar de Store Desk';

  @override
  String get differentSettings => 'Ajustes distintos';

  @override
  String mergeLosesSettingsBody(String other, String app) {
    return '«$other» tiene sus propios ajustes de cálculo. Se conservan los de «$app» y se pierden los de «$other». Los precios base de las dos se conservan.';
  }

  @override
  String get merge => 'Unir';

  @override
  String mergeAppTitle(String name) {
    return 'Unir «$name»';
  }

  @override
  String storeListError(String error) {
    return 'No se pudo leer la lista de la tienda: $error';
  }

  @override
  String get noAppsToMerge => 'No hay apps para unir.';

  @override
  String get alreadyInStoreDesk => 'ya en Store Desk';

  @override
  String get newApp => 'Nueva app';

  @override
  String get fetchApps => 'Recuperar apps';

  @override
  String get noAppsConnected =>
      'Sin apps todavía. Pulsa «Recuperar apps» para traerlas de las tiendas.';

  @override
  String get noAppsDisconnected =>
      'Sin apps todavía. Conecta App Store Connect o Google Play en «Ajustes › Cuentas» y recupera tus apps.';

  @override
  String get historyTitle => 'Historial de cambios';

  @override
  String get historyEmpty => 'Aún no has aplicado cambios de precio.';

  @override
  String historyChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambiados',
      one: '1 cambiado',
    );
    return '$_temp0';
  }

  @override
  String historyFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count con error',
      one: '1 con error',
    );
    return '$_temp0';
  }

  @override
  String get historyUnknownOutcome => 'resultado desconocido';

  @override
  String get discountRemoved => 'Descuento retirado';

  @override
  String get discountCreated => 'Descuento creado';

  @override
  String importStoreNotConnected(String store) {
    return '$store: no conectada.';
  }

  @override
  String importStoreFetching(String store) {
    return '$store: recuperando…';
  }

  @override
  String importStoreError(String store, String error) {
    return '$store: no se pudo recuperar la lista. $error';
  }

  @override
  String importStoreCount(String store, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps',
      one: '1 app',
    );
    return '$store: $_temp0.';
  }

  @override
  String get importGoogleHint =>
      'Para listar apps, Google pide activar la Google Play Developer Reporting API en el proyecto de Google Cloud de la cuenta de servicio, y que esa cuenta tenga acceso a las apps en Play Console. Mientras, puedes añadir el paquete a mano.';

  @override
  String get importNoApps => 'No se encontraron apps.';

  @override
  String get addPackageManually => 'Añadir paquete a mano';

  @override
  String addCount(int count) {
    return 'Añadir ($count)';
  }

  @override
  String get alreadyInStoreDeskTitle => 'Ya en Store Desk';

  @override
  String completesApp(String name) {
    return 'Completa «$name»';
  }

  @override
  String get sameAppBothStores => 'Misma app en varias tiendas';

  @override
  String get separate => 'Separadas';

  @override
  String iconOfApp(String name) {
    return 'Icono de «$name»';
  }

  @override
  String get iconChoiceBody =>
      'Cada tienda tiene un icono distinto. Elige cuál usa Store Desk.';

  @override
  String get useThisIcon => 'Usar este icono';

  @override
  String get connectGoogleFirst =>
      'Primero conecta Google Play en Ajustes › Cuentas.';

  @override
  String get checking => 'Comprobando…';

  @override
  String get accessOk => 'Acceso correcto.';

  @override
  String noAccess(String error) {
    return 'Sin acceso: $error';
  }

  @override
  String get unnamed => 'Sin nombre';

  @override
  String get editApp => 'Editar app';

  @override
  String get name => 'Nombre';

  @override
  String get connectAppleToLink =>
      'Conecta App Store Connect en Ajustes › Cuentas para enlazar la app de iOS.';

  @override
  String appleAppsError(String error) {
    return 'No se pudieron leer las apps de Apple: $error';
  }

  @override
  String get appInAppStoreConnect => 'App en App Store Connect';

  @override
  String get notLinked => 'Sin enlazar';

  @override
  String get androidPackage => 'Package de Android';

  @override
  String get androidPackageHelp =>
      'Si «Recuperar apps» no puede listar las de Google, escríbelo aquí.';

  @override
  String get test => 'Probar';

  @override
  String get pressAgainToDelete => 'Pulsa otra vez para borrar';

  @override
  String get delete => 'Borrar';

  @override
  String get save => 'Guardar';

  @override
  String keychainError(String error) {
    return 'No se pudo leer el llavero: $error';
  }

  @override
  String get keysInKeychain =>
      'Las claves se guardan en el llavero de macOS, nunca en archivos de la app.';

  @override
  String get keysInIosKeychain =>
      'Las claves se guardan en el llavero de este dispositivo, nunca en archivos de la app.';

  @override
  String get windowsCredentialsReadError =>
      'No se pudieron leer las credenciales guardadas.';

  @override
  String get windowsCredentialsStorage =>
      'Windows cifra estas claves para tu cuenta de usuario.';

  @override
  String get credentialFileReadError =>
      'No se pudo abrir o leer el archivo de credenciales. Si está en iCloud, descárgalo primero (Finder › Descargar ahora).';

  @override
  String get chooseP8FileError => 'Elige un archivo .p8.';

  @override
  String get invalidGoogleCredentialFile =>
      'Elige un archivo JSON válido de una cuenta de servicio de Google Play.';

  @override
  String get p8Key => 'Clave .p8';

  @override
  String get appleMissingFields =>
      'Faltan el Issuer ID, el Key ID o el archivo .p8.';

  @override
  String get testing => 'Probando…';

  @override
  String get connectedAndSaved => 'Conectado y guardado.';

  @override
  String notWorking(String error) {
    return 'No funciona: $error';
  }

  @override
  String get appleKeyHelp =>
      'Usuarios y acceso › Integraciones › App Store Connect API. Crea una clave de equipo con rol App Manager o Admin y descarga el .p8.';

  @override
  String get changeP8 => 'Cambiar .p8';

  @override
  String get chooseP8 => 'Elegir .p8';

  @override
  String get testAndSave => 'Probar y guardar';

  @override
  String connectedAs(String email) {
    return 'Conectado como $email.';
  }

  @override
  String get googleKeyHelp =>
      'Crea una cuenta de servicio en Google Cloud con la Google Play Android Developer API activada, descarga su clave JSON e invítala en Play Console (Usuarios y permisos) con permiso para gestionar productos y precios.';

  @override
  String account(String email) {
    return 'Cuenta: $email';
  }

  @override
  String get changeJson => 'Cambiar JSON';

  @override
  String get chooseJsonAndSave => 'Elegir JSON y guardar';

  @override
  String get accounts => 'Cuentas';

  @override
  String get general => 'General';

  @override
  String get useStoreFx => 'Usar los tipos de cambio de cada tienda';

  @override
  String get useStoreFxHelp =>
      'Apple: equivalencias de sus puntos de precio (incluyen impuestos). Google: su conversión oficial desde US\$. Si se desactiva, se usan los de la PPP.';

  @override
  String get preserveSubscribers =>
      'Mantener el precio a los suscriptores actuales de Apple';

  @override
  String get preserveSubscribersHelp =>
      'Si se desactiva, las bajadas se aplican a todos y las subidas piden consentimiento.';

  @override
  String get googleRegionsVersion => 'Versión de regiones de Google Play';

  @override
  String get googleRegionsVersionHelp =>
      'regionsVersion.version. Cámbiala si Google pide una más reciente.';

  @override
  String get plrTitle => 'Índice de nivel de precios por país';

  @override
  String get plrFormat => 'ISO;valor, con EE. UU. = 1';

  @override
  String get fxTitle => 'Tipos de cambio de respaldo';

  @override
  String get fxFormat => 'MONEDA;unidades por 1 US\$';

  @override
  String get backupCopied => 'Copia de seguridad copiada al portapapeles.';

  @override
  String get copyBackup => 'Copiar copia de seguridad';

  @override
  String get missingGoogleServiceAccount =>
      'Falta la cuenta de servicio de Google Play.';

  @override
  String get cannotRemoveDiscount => 'No se puede retirar el descuento';

  @override
  String get close => 'Cerrar';

  @override
  String removeDiscountAppleWhat(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vuelven al precio normal $count territorios.',
      one: 'Vuelve al precio normal 1 territorio.',
    );
    return '$_temp0';
  }

  @override
  String removeDiscountGoogleWhat(String offer) {
    return 'Se desactiva la oferta $offer.';
  }

  @override
  String removeDiscountTitle(String store) {
    return '¿Retirar el descuento en $store?';
  }

  @override
  String productOfApp(String product, String id, String app) {
    return 'Producto: $product ($id) de $app.';
  }

  @override
  String discountPercentLine(String percent) {
    return 'Descuento: $percent %.';
  }

  @override
  String periodLine(String period, String zone) {
    return 'Periodo: $period ($zone).';
  }

  @override
  String get withdraw => 'Retirar';

  @override
  String get removingDiscount => 'Retirando el descuento…';

  @override
  String get removeOutcome => 'Resultado de retirar';

  @override
  String get forgetRecordTitle => '¿Olvidar este registro?';

  @override
  String forgetRecordBody(String period) {
    return 'Store Desk guardó este descuento ($period), pero ya no está en App Store Connect.';
  }

  @override
  String get forgetRecordLocalOnly =>
      'Solo se borra el registro local; no se envía nada a la tienda.';

  @override
  String get forget => 'Olvidar';

  @override
  String forgetRecordError(String error) {
    return 'No se pudo olvidar el registro: $error';
  }

  @override
  String get loadingDiscounts => 'Cargando descuentos…';

  @override
  String get cannotCreateWithoutReading =>
      'No se pueden crear descuentos sin leer los existentes.';

  @override
  String get hideDiscounts => 'Ocultar descuentos';

  @override
  String get showDiscounts => 'Mostrar descuentos';

  @override
  String get discounts => 'Descuentos';

  @override
  String get newDiscount => 'Nuevo descuento';

  @override
  String discountsLoadError(String store, String error) {
    return 'No se pudieron cargar los descuentos de $store: $error';
  }

  @override
  String get retry => 'Reintentar';

  @override
  String get noDiscounts => 'Este producto no tiene descuentos.';

  @override
  String get statusScheduled => 'Programado';

  @override
  String get statusActive => 'Activo';

  @override
  String get statusEnded => 'Terminado';

  @override
  String get statusDraft => 'Borrador';

  @override
  String get createdInConsole => 'creado en la consola';

  @override
  String periodUntil(String date) {
    return 'hasta $date';
  }

  @override
  String periodFrom(String date) {
    return 'desde $date';
  }

  @override
  String get appleIapNotApproved =>
      'El IAP de Apple no está aprobado: los cambios de precio con fecha lo exigen.';

  @override
  String get discountAlreadyRunning =>
      'Ya hay un descuento programado o activo: retíralo o espera a que termine.';

  @override
  String get draftPercentOutOfRange => 'El porcentaje debe estar entre 1 y 99.';

  @override
  String get draftEndBeforeStart =>
      'El último día no puede ser anterior al primero.';

  @override
  String draftStartInPast(String zone) {
    return 'El primer día no puede ser anterior a hoy ($zone).';
  }

  @override
  String get draftTooLong => 'El descuento no puede durar más de un año.';

  @override
  String get draftStartTooFar =>
      'El primer día no puede pasar de finales del año que viene.';

  @override
  String get draftAlreadyHasDiscount =>
      'El producto ya tiene un descuento programado o activo.';

  @override
  String get draftStartTooSoon =>
      'En App Store el descuento empieza como pronto mañana (hora del Pacífico).';

  @override
  String googleOffersCheckFailed(String error) {
    return 'No se pudieron comprobar las ofertas de Google Play. No se envió el descuento. $error';
  }

  @override
  String get googleOffersChanged =>
      'Las ofertas de Google Play cambiaron. Recarga el producto y revisa el descuento.';

  @override
  String historySaveError(String error) {
    return 'No se pudo guardar el historial: $error';
  }

  @override
  String outcomeDone(String store, int sent, int total) {
    return '$store: hecho ($sent de $total peticiones)';
  }

  @override
  String outcomeError(String store, int sent, int total) {
    return '$store: error ($sent de $total peticiones enviadas)';
  }

  @override
  String get localRecordWarning => 'Aviso sobre el registro local';

  @override
  String get historyWarning => 'Aviso sobre el historial';

  @override
  String get missingAppleKey => 'Falta la clave de App Store Connect.';

  @override
  String storeReadError(String store, String error) {
    return 'No se pudo leer $store: $error';
  }

  @override
  String get missingRegionsVersion =>
      'Falta la versión de regiones de Google Play: recarga los precios.';

  @override
  String get revalidateInvalid =>
      'Con la hora de ahora el descuento ya no es válido: revisa los avisos. No se ha enviado nada.';

  @override
  String get revalidateChanged =>
      'Con la hora de ahora el plan ha cambiado: revisa la tabla o Simular y vuelve a pulsar Aplicar. No se ha enviado nada.';

  @override
  String get discountFirstDay => 'Primer día del descuento';

  @override
  String get lastDayIncluded => 'Último día (incluido)';

  @override
  String requestCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count peticiones',
      one: '1 petición',
    );
    return '$_temp0';
  }

  @override
  String storeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tiendas',
      one: '1 tienda',
    );
    return '$_temp0';
  }

  @override
  String discountSimulationTitle(String requests, String stores) {
    return 'Simulación: $requests en $stores';
  }

  @override
  String get simulationNothingSent =>
      'Nada se ha enviado. Esto es exactamente lo que enviaría «Aplicar».';

  @override
  String get requestsCopied => 'Peticiones copiadas';

  @override
  String get copy => 'Copiar';

  @override
  String discountDaysLine(String start, String end, String zone) {
    return 'Del $start al $end, ambos incluidos, en $zone.';
  }

  @override
  String storeCountries(String store, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count países',
      one: '1 país',
    );
    return '$store: $_temp0.';
  }

  @override
  String storeCountriesWithOption(String store, int count, String option) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count países',
      one: '1 país',
    );
    return '$store: $_temp0 (opción de compra $option).';
  }

  @override
  String flaggedRowsLine(int count) {
    return 'Filas con aviso ⚠: $count (descuento real fuera de ±5 puntos o precio mínimo de la tienda).';
  }

  @override
  String get storesWrittenSeparately =>
      'Las tiendas se escriben por separado: si una falla, la otra no se deshace.';

  @override
  String applyDiscountTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tiendas',
      one: '1 tienda',
    );
    return '¿Aplicar el descuento en $_temp0?';
  }

  @override
  String get apply => 'Aplicar';

  @override
  String get applyingDiscount => 'Aplicando el descuento…';

  @override
  String get discountOutcome => 'Resultado del descuento';

  @override
  String newDiscountTitle(String product) {
    return 'Nuevo descuento · $product';
  }

  @override
  String get discountPercentLabel => 'Descuento (%)';

  @override
  String get firstDay => 'Primer día';

  @override
  String get timeZoneHelp =>
      'Los días se interpretan en esta zona horaria, igual para las dos tiendas.';

  @override
  String timeZone(String zone) {
    return 'Zona: $zone';
  }

  @override
  String get stores => 'Tiendas';

  @override
  String get readingOtherStore => 'Leyendo la otra tienda…';

  @override
  String get chooseAtLeastOneStore => 'Elige al menos una tienda.';

  @override
  String previewSummary(int rows, int flagged) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rows filas',
      one: '1 fila',
    );
    return '$_temp0 · $flagged con aviso ⚠ (fuera de ±5 puntos o en el precio mínimo)';
  }

  @override
  String googlePurchaseOption(String option) {
    return 'Google Play · opción de compra $option';
  }

  @override
  String get simulate => 'Simular';

  @override
  String applyInStores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tiendas',
      one: '1 tienda',
    );
    return 'Aplicar en $_temp0';
  }

  @override
  String get purchaseOption => 'Opción de compra';

  @override
  String get country => 'País';

  @override
  String get regularPrice => 'Normal';

  @override
  String get discountedPrice => 'Con descuento';

  @override
  String get realPercent => 'Real';

  @override
  String get store => 'Tienda';

  @override
  String get storeMinimumPrice => 'precio mínimo de la tienda';

  @override
  String get outsideFivePoints => 'fuera de ±5 puntos';

  @override
  String get chooseProduct =>
      'Elige un producto a la izquierda para ver y ajustar sus precios.';

  @override
  String get reloadProducts => 'Recargar productos';

  @override
  String get groupApp => 'App';

  @override
  String get groupProducts => 'Productos';

  @override
  String get groupSubscriptions => 'Suscripciones';

  @override
  String get appFree => 'Gratis';

  @override
  String get appNoPrice => 'Sin precio';

  @override
  String get googleAppPriceNote =>
      'El precio de la app se gestiona en Play Console.';

  @override
  String get noProducts =>
      'No hay productos. Revisa que la app tenga enlazada su ficha de Apple o su package de Android.';

  @override
  String loadingAppPrices(int done, int total) {
    return 'Cargando precios de la app: $done de $total territorios';
  }

  @override
  String get appPricesPerCountry =>
      'App Store da los precios de la app país a país.';

  @override
  String pricesLoadError(String error) {
    return 'No se pudieron cargar los precios:\n$error';
  }

  @override
  String get reloadPrices => 'Recargar precios';

  @override
  String get basePrice => 'Precio base';

  @override
  String get basePriceUsd => 'Precio base (US\$)';

  @override
  String get pppAdjustment => 'Ajuste por poder adquisitivo';

  @override
  String get minFactor => 'Factor mín.';

  @override
  String get maxFactor => 'Factor máx.';

  @override
  String get endingAuto => 'Terminación automática';

  @override
  String get endingAlways99 => 'Siempre ,99';

  @override
  String get endingRound => 'Redondos';

  @override
  String get googleExtendedLimit => 'Límite de 10.000 US\$';

  @override
  String get regionalPrices => 'Precios regionales';

  @override
  String get searchCountryOrCurrency => 'Buscar país o moneda';

  @override
  String get exportCsv => 'Exportar CSV';

  @override
  String get selectAll => 'Todos';

  @override
  String get selectNone => 'Ninguno';

  @override
  String simulateChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return 'Simular $_temp0';
  }

  @override
  String applyChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return 'Aplicar $_temp0';
  }

  @override
  String get noteAppleSchedule =>
      'Apple: se envía el calendario completo. Los precios manuales no seleccionados se conservan; los automáticos siguen calculándose desde el territorio base. Los precios propuestos son puntos de precio reales de Apple.';

  @override
  String get noteApplePreserve =>
      'Apple: los suscriptores actuales conservan su precio (cambiable en Ajustes).';

  @override
  String get noteAppleAll =>
      'Apple: el cambio también afectará a los suscriptores actuales. Las subidas requieren su consentimiento.';

  @override
  String get noteGoogleSubscription =>
      'Google: el nuevo precio se aplica a nuevos suscriptores. Los actuales siguen con su precio hasta que migres la cohorte desde Play Console.';

  @override
  String get noteGoogleRegions =>
      'Google: solo se cambian las regiones que el producto ya tiene configuradas.';

  @override
  String csvSaved(String path) {
    return 'CSV guardado: $path';
  }

  @override
  String csvSaveError(String error) {
    return 'No se pudo guardar el CSV: $error';
  }

  @override
  String get noRequestsToSend => 'No hay ninguna petición que enviar.';

  @override
  String get simulationWouldFail => 'Simulación: no se podría aplicar';

  @override
  String priceSimulationTitle(String requests, String store) {
    return 'Simulación: $requests a $store';
  }

  @override
  String get applyWouldFail =>
      'Aplicar fallaría con este error. No se ha enviado nada.';

  @override
  String fallbackFxList(String regions) {
    return 'Tipo de cambio de respaldo: $regions.';
  }

  @override
  String applyChangesTitle(int count, String store) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return '¿Aplicar $_temp0 en $store?';
  }

  @override
  String keptDatedPrices(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count territorios',
      one: '1 territorio',
    );
    return 'Se conservan los precios con fecha (descuentos o cambios programados) de $_temp0: $list';
  }

  @override
  String get applyingChanges => 'Aplicando cambios';

  @override
  String get reloadingPrices => 'Recargando precios…';

  @override
  String andMore(int count) {
    return ' y $count más';
  }

  @override
  String fallbackFxBanner(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count países',
      one: '1 país',
    );
    return 'Tipo de cambio de respaldo en $_temp0 ($names): la tienda no dio el suyo. Se usa el de la PPP o el de fábrica. Revisa esos precios antes de aplicar.';
  }

  @override
  String get colPpp => 'PPP';

  @override
  String get colFactor => 'Factor';

  @override
  String get colCurrent => 'Actual';

  @override
  String get colProposed => 'Propuesto';

  @override
  String get colVsBase => 'vs base';

  @override
  String get noExchangeRate => 'Sin tipo de cambio';

  @override
  String get minimumShort => '(mín.)';

  @override
  String coreHttpError(int status) {
    return 'Error HTTP $status';
  }

  @override
  String get coreAppleNoBaseTerritory =>
      'Apple no devolvió el territorio base del producto.';

  @override
  String coreAppleScheduleCheckFailed(String error) {
    return 'No se pudo comprobar el calendario de Apple. No se envió el cambio. $error';
  }

  @override
  String get coreAppleScheduleChanged =>
      'El calendario de Apple cambió. Recarga el producto y revisa los precios.';

  @override
  String coreBaseTerritoryMissingPrice(String territory) {
    return 'Falta el precio del territorio base ($territory).';
  }

  @override
  String get coreGoogleRepeatedAppsPage =>
      'Google Play repitió una página al listar apps.';

  @override
  String coreGoogleLegacyApiFailed(String error, String legacyError) {
    return '$error · API antiguo inappproducts: $legacyError';
  }

  @override
  String coreGoogleOffersUnexpected(String field) {
    return 'Respuesta inesperada de Google Play al leer ofertas: $field';
  }

  @override
  String coreGoogleOffersMissingField(String field) {
    return 'Respuesta inesperada de Google Play al leer ofertas: falta $field';
  }

  @override
  String get coreGoogleOffersRepeatedToken =>
      'Respuesta inesperada de Google Play al leer ofertas: nextPageToken repetido';

  @override
  String get coreNotServiceAccount =>
      'El JSON no es de una cuenta de servicio (falta client_email o private_key).';

  @override
  String get coreAdMobRelink =>
      'AdMob ya no acepta el enlace. Vuelve a enlazar AdMob.';

  @override
  String coreKeychainSaveFailed(String error) {
    return 'No se pudo guardar en el llavero: $error';
  }

  @override
  String coreMissingCredentials(String store) {
    return 'Faltan credenciales para $store.';
  }

  @override
  String coreStoreUnavailable(String store) {
    return 'No se pudo consultar $store.';
  }

  @override
  String coreStoreUnavailableHttp(String store, int status) {
    return 'No se pudo consultar $store (HTTP $status).';
  }

  @override
  String corePlanKeptDated(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count territorios',
      one: '1 territorio',
    );
    return 'Se conservan los precios con fecha de $_temp0: $list';
  }

  @override
  String get corePlanNotSent => 'No se enviarán:';

  @override
  String get coreNoApplePricePoint => 'Sin punto de precio de Apple';

  @override
  String get coreDatedPrice =>
      'Tiene un cambio de precio con fecha (temporal o programado)';

  @override
  String get coreNoGoogleRegion =>
      'La región no está configurada en este producto';

  @override
  String coreDuplicateScheduleStart(String territory, String start) {
    return 'El calendario tendría dos precios de $territory con el mismo inicio ($start).';
  }

  @override
  String get coreAlreadyInEffect => 'ya vigente';

  @override
  String get coreAppIsFree =>
      'La app es gratuita: su precio no se edita desde Store Desk.';

  @override
  String get coreAppHasNoPrice =>
      'La app no tiene precio en App Store: no se edita desde Store Desk.';

  @override
  String coreBaseTerritoryNoPrice(String territory) {
    return 'El territorio base ($territory) no tiene precio. Selecciónalo también.';
  }

  @override
  String get coreMissingAndroidPackage => 'Falta el package de Android.';

  @override
  String get coreMissingAscKey => 'Falta la clave de App Store Connect.';

  @override
  String get coreMissingPlayAccount =>
      'Falta la cuenta de servicio de Google Play.';

  @override
  String coreProgressSending(int count, String store) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count peticiones',
      one: '1 petición',
    );
    return 'Enviando $_temp0 a $store…';
  }

  @override
  String coreProgressSentOne(String country) {
    return '✓ $country';
  }

  @override
  String coreProgressSentMany(int count) {
    return '✓ $count precios';
  }

  @override
  String coreProgressFailedOne(String country, String error) {
    return '✗ $country: $error';
  }

  @override
  String coreProgressFailedMany(int count, String error) {
    return '✗ $count precios: $error';
  }

  @override
  String coreProgressDone(int ok) {
    return 'Hecho: $ok precios cambiados.';
  }

  @override
  String coreProgressDoneWithFailures(int ok, int failed) {
    return 'Hecho: $ok precios cambiados, $failed sin cambiar.';
  }

  @override
  String coreProgressError(String error) {
    return 'Error: $error';
  }

  @override
  String get coreDiscountConsoleCreated =>
      'Creado fuera de Store Desk: retíralo desde App Store Connect.';

  @override
  String get coreDiscountScheduledChange =>
      'Cambio de precio programado fuera de Store Desk: Apple no admite un descuento mientras exista.';

  @override
  String get coreDiscountStale =>
      'Ya no está en App Store Connect: se creó con Store Desk y se cambió o retiró fuera.';

  @override
  String get coreDiscountEnded => 'Este descuento ya ha terminado.';

  @override
  String get corePricePeriodEnded =>
      'Periodo de precio terminado. Apple no indica si fue un descuento.';

  @override
  String get coreOfferEnded => 'Esta oferta ya ha terminado.';

  @override
  String get coreDiscountAppUnsupported =>
      'El precio de la app no admite descuentos en esta versión.';

  @override
  String get coreDiscountSubscriptionUnsupported =>
      'Las suscripciones no admiten descuentos en esta versión.';

  @override
  String get coreDiscountLegacyUnsupported =>
      'Producto de la API antigua de Google: sin soporte de descuentos.';

  @override
  String get coreDiscountNoCountries =>
      'No hay países a los que aplicar el descuento.';

  @override
  String get coreMissingGooglePackage => 'Falta el paquete de Google Play.';

  @override
  String get coreNoGooglePurchaseOption =>
      'El producto no tiene opción de compra de Google.';

  @override
  String get coreMissingGoogleOffer => 'Falta la oferta de Google.';

  @override
  String coreDiscountBaseNoPrice(String territory) {
    return 'El territorio base ($territory) no tendría precio en el calendario.';
  }

  @override
  String get coreDiscountBadDates => 'Las fechas deben ser AAAA-MM-DD.';

  @override
  String get coreDiscountEndBeforeStart =>
      'El descuento debe acabar después de empezar.';

  @override
  String get coreDiscountAlreadyDated =>
      'El producto ya tiene un precio con fecha; retíralo antes de crear otro descuento.';

  @override
  String coreDiscountNoApplePoint(String territory) {
    return '$territory: sin punto de precio de Apple.';
  }

  @override
  String coreDiscountBaseNoNormal(String territory) {
    return 'El territorio base ($territory) no tiene precio normal: al acabar el descuento se quedaría sin precio.';
  }

  @override
  String get coreDiscountGone =>
      'Este descuento ya no está en App Store Connect tal como lo creó Store Desk.';

  @override
  String coreDiscountChangedOutside(String list) {
    return 'No se puede retirar: estos territorios cambiaron fuera de Store Desk: $list. Retíralo desde App Store Connect.';
  }

  @override
  String coreOfferCreatedNotActivated(String error) {
    return 'La oferta se creó pero no se activó: $error';
  }

  @override
  String coreAppleUnknownOutcome(String error) {
    return '$error No se sabe si App Store Connect aplicó el cambio: revisa los precios del producto.';
  }

  @override
  String coreOfferMaybeDeactivated(String error) {
    return '$error Puede que la oferta se haya desactivado igualmente: revisa las ofertas del producto.';
  }

  @override
  String coreOfferMaybeCreated(String error) {
    return '$error Puede que la oferta se haya creado igualmente: revisa las ofertas del producto.';
  }

  @override
  String coreOfferCreatedMaybeActivated(String error) {
    return 'La oferta se creó; no se sabe si se activó: $error Revisa las ofertas del producto.';
  }

  @override
  String coreMissingStoreKey(String store) {
    return 'Falta la clave de $store.';
  }

  @override
  String coreDiscountRecordSaveFailed(String store, String error) {
    return 'El descuento se aplicó en $store pero no se pudo guardar el registro local: $error. Store Desk no podrá retirarlo; retíralo desde App Store Connect.';
  }

  @override
  String coreDiscountRecordDeleteFailed(String store, String error) {
    return 'Se retiró en $store pero no se pudo borrar el registro local: $error.';
  }

  @override
  String get pacificTimeZone => 'hora del Pacífico (EE. UU.)';

  @override
  String get rateTables => 'PPP';

  @override
  String get rateTablesHelp =>
      'Índices de paridad de poder de compra (PPP) y tipos de cambio. Cada app usa la PPP predeterminada, salvo que elija otra en Precios.';

  @override
  String get builtInTableName => 'Por defecto';

  @override
  String get builtInTableHelp =>
      'Valores de fábrica. Solo lectura: duplícala para cambiarla.';

  @override
  String get defaultTableBadge => 'Predeterminada';

  @override
  String tableVersionInfo(int version, String date) {
    return 'v$version · $date';
  }

  @override
  String get newRateTable => 'Nueva PPP';

  @override
  String get newRateTableName => 'PPP nueva';

  @override
  String copyOfTable(String name) {
    return '$name (copia)';
  }

  @override
  String get duplicateTable => 'Duplicar';

  @override
  String get useAsDefault => 'Usar por defecto';

  @override
  String get tableSource => 'Origen';

  @override
  String get tableVersion => 'Versión';

  @override
  String get saveNewVersion => 'Guardar como versión nueva';

  @override
  String get importCsv => 'Importar CSV…';

  @override
  String csvImported(int count, int ignored) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count valores importados',
      one: '1 valor importado',
    );
    String _temp1 = intl.Intl.pluralLogic(
      ignored,
      locale: localeName,
      other: '$ignored líneas ignoradas',
      one: '1 línea ignorada',
      zero: 'ninguna línea ignorada',
    );
    return '$_temp0 · $_temp1.';
  }

  @override
  String versionSaved(int version) {
    return 'Guardada la versión $version.';
  }

  @override
  String get noChangesToSave => 'Sin cambios: no se crea versión nueva.';

  @override
  String get olderVersionNote =>
      'Es una versión anterior. Guardarla crea una versión nueva con estos valores.';

  @override
  String deleteTableTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String get deleteTableBody =>
      'Se borran todas sus versiones. El historial conserva el nombre.';

  @override
  String deleteTableApps(String apps) {
    return 'Estas apps pasarán a la PPP predeterminada: $apps.';
  }

  @override
  String get tableSaveError => 'No se pudo guardar la PPP.';

  @override
  String get rateTableField => 'PPP';

  @override
  String tableFromSettings(String name) {
    return 'Ajustes ($name)';
  }

  @override
  String historyTable(String name, int version) {
    return 'PPP: $name · v$version';
  }

  @override
  String historyTableFactory(String name) {
    return 'PPP: $name';
  }

  @override
  String get tableDetailsSaved =>
      'Guardados el nombre y el origen; los valores no cambian.';

  @override
  String get farValuesTitle =>
      '¿Guardar valores muy distintos de los de fábrica?';

  @override
  String get farValuesBody =>
      'Estos índices son más del doble o menos de la mitad del de fábrica, o estos tipos de cambio más del triple o menos de un tercio. Puede ser un error al teclear o una relación invertida.';

  @override
  String farValueLine(String code, String value, String factory) {
    return '$code: $value (fábrica $factory)';
  }

  @override
  String farValuesMore(int count) {
    return 'y $count más';
  }

  @override
  String get saveAnyway => 'Guardar igualmente';

  @override
  String localDataUnreadable(String detail, String backup) {
    return 'No se pudo leer el archivo de datos locales ($detail). Store Desk empieza vacío; el archivo tal como estaba está copiado en $backup.';
  }

  @override
  String localDataSkipped(int count, String entries, String backup) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se saltaron $count entradas dañadas',
      one: 'Se saltó 1 entrada dañada',
    );
    return '$_temp0 de los datos locales ($entries). El resto se cargó; el archivo tal como estaba está copiado en $backup.';
  }

  @override
  String localDataLoadError(String error) {
    return 'No se pudieron leer los datos locales: $error. No se guardará nada hasta que se pueda leer el archivo.';
  }

  @override
  String get listingReload => 'Recargar';

  @override
  String get listingDraftMark => 'Borrador';

  @override
  String get listingDiscardField => 'Descartar este cambio';

  @override
  String get listingDiscardLocale => 'Descartar idioma';

  @override
  String get listingDiscardAction => 'Descartar';

  @override
  String listingDiscardLocaleTitle(String locale) {
    return '¿Descartar los cambios de $locale?';
  }

  @override
  String listingDiscardLocaleBody(String store) {
    return 'Los cambios de este idioma en $store volverán al texto de la tienda.';
  }

  @override
  String listingDiscardAppTitle(String app) {
    return '¿Descartar todo el borrador de $app?';
  }

  @override
  String get listingDiscardAppBody =>
      'Todos los cambios sin aplicar de las dos tiendas volverán al texto de la tienda.';

  @override
  String get listingNotConnected => 'Cuenta sin conectar';

  @override
  String get listingNotLinked => 'La app no está vinculada a esta tienda';

  @override
  String listingStoreError(String store, String error) {
    return 'No se pudo leer la ficha de $store: $error';
  }

  @override
  String listingCacheError(String error) {
    return 'No se pudo guardar la última lectura de Google Play: $error. Los textos mostrados son válidos.';
  }

  @override
  String listingGoogleReadAt(String date) {
    return 'Leído el $date';
  }

  @override
  String get listingGoogleNote =>
      'Leer Google Play abre y cierra una edición; puede interrumpir otra edición abierta con la misma cuenta.';

  @override
  String get listingNoLocales => 'La tienda no devuelve ningún idioma.';

  @override
  String get listingReadOnly => 'Solo lectura';

  @override
  String get listingReadOnlyInfo =>
      'Nombre y subtítulo en solo lectura: la app no tiene información de la app editable. Se desbloquean al preparar una versión nueva.';

  @override
  String get listingReadOnlyVersion =>
      'Descripción, palabras clave y novedades en solo lectura: no hay una versión editable. Se desbloquean al preparar una versión nueva.';

  @override
  String listingVersionShown(String version, String state, String editability) {
    return 'Versión $version · $state · $editability';
  }

  @override
  String get listingEditable => 'Editable';

  @override
  String get listingPlatform => 'Plataforma';

  @override
  String listingOverLimit(String detail) {
    return 'Supera el límite ($detail)';
  }

  @override
  String listingMissingRequired(String field) {
    return 'Falta un campo obligatorio: $field';
  }

  @override
  String listingDuplicateKeyword(String word) {
    return 'Palabra repetida: $word';
  }

  @override
  String listingKeywordInTitle(String word) {
    return 'La palabra «$word» ya está en el nombre o el subtítulo';
  }

  @override
  String get listingSpaceAfterComma =>
      'Hay un espacio junto a una coma: la tienda lo cuenta como carácter';

  @override
  String listingSaveError(String error) {
    return 'No se pudo guardar el borrador: $error';
  }

  @override
  String get listingFieldAppleName => 'Nombre';

  @override
  String get listingFieldAppleSubtitle => 'Subtítulo';

  @override
  String get listingFieldAppleDescription => 'Descripción';

  @override
  String get listingFieldAppleKeywords => 'Palabras clave';

  @override
  String get listingFieldApplePromotionalText => 'Texto promocional';

  @override
  String get listingWhatsNewInVersions =>
      'Se escriben en Versiones, al preparar la versión.';

  @override
  String get listingWhatsNewEdit => 'Editar en Versiones';

  @override
  String get listingWhatsNewEmpty => 'Sin novedades escritas.';

  @override
  String get versionsEditWhatsNew => 'Editar novedades';

  @override
  String get fieldResizeHint =>
      'Arrastra para cambiar la altura. Doble clic para volver a la automática.';

  @override
  String get listingFieldAppleWhatsNew => 'Novedades';

  @override
  String get listingFieldGoogleTitle => 'Título';

  @override
  String get listingFieldGoogleShortDescription => 'Descripción corta';

  @override
  String get listingFieldGoogleFullDescription => 'Descripción completa';

  @override
  String get listingNoChangesHint =>
      'Sin cambios: no hay nada que simular ni aplicar.';

  @override
  String get listingAddLocale => 'Añadir idioma…';

  @override
  String get listingPrepareVersion => 'Preparar versión';

  @override
  String get listingEditPendingVersion => 'Editar versión';

  @override
  String get listingRemovePendingVersion => 'Quitar versión';

  @override
  String get listingNewLocaleMark => 'Idioma nuevo';

  @override
  String get listingStoreMenu => 'Tienda';

  @override
  String get listingStoreHasDraft => 'Con borrador';

  @override
  String get listingStoreHasIssues => 'Con avisos';

  @override
  String get listingStoreReadFailed => 'No se pudo leer';

  @override
  String listingLocaleIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avisos',
      one: '1 aviso',
    );
    return '$_temp0';
  }

  @override
  String listingVersionPending(String version) {
    return 'Versión $version · se creará al aplicar · Editable';
  }

  @override
  String listingAddLocaleTitle(String store) {
    return 'Añadir idioma en $store';
  }

  @override
  String get listingAddLocaleLabel => 'Idioma';

  @override
  String get listingAddLocaleCopy => 'Copiar los textos de';

  @override
  String get listingAddLocaleCopyNone => 'No copiar (vacío)';

  @override
  String get listingAddLocaleNone => 'No quedan idiomas que añadir.';

  @override
  String get listingAddLocaleAction => 'Añadir';

  @override
  String get listingPrepareTitle => 'Preparar versión de App Store';

  @override
  String get listingPrepareBody =>
      'Se crea al aplicar, junto con los cambios del borrador. Store Desk solo crea la versión: elegir el build y enviar a revisión sigue en App Store Connect.';

  @override
  String get listingPrepareField => 'Número de versión';

  @override
  String get listingPrepareAction => 'Preparar';

  @override
  String get listingSimulateTitle => 'Simulación de textos';

  @override
  String get listingNothingToApplyTitle => 'Nada que aplicar';

  @override
  String get listingNothingToSend => 'No hay cambios que enviar.';

  @override
  String get listingPlanSend => 'Se enviará';

  @override
  String get listingPlanSkipped => 'No se incluyen';

  @override
  String get listingPlanConflicts =>
      'Conflictos: la tienda cambió después de que empezaras a editar';

  @override
  String listingConflictBase(String value) {
    return 'Base: $value';
  }

  @override
  String listingConflictCurrent(String value) {
    return 'Tienda ahora: $value';
  }

  @override
  String listingConflictMine(String value) {
    return 'Mío: $value';
  }

  @override
  String get listingNoValue => '—';

  @override
  String listingStepCreateVersion(String version, String platform) {
    return 'Crear versión $version ($platform)';
  }

  @override
  String get listingStepCreateInfoLoc =>
      'Alta de idioma en la información de la app';

  @override
  String get listingStepCreateVersionLoc => 'Alta de idioma en la versión';

  @override
  String get listingStepPatchInfoLoc => 'Cambios en la información de la app';

  @override
  String get listingStepPatchVersionLoc => 'Cambios en la versión';

  @override
  String get listingStepInsertEdit => 'Abrir una edición de Google Play';

  @override
  String get listingStepPutListing => 'Alta de idioma en la ficha';

  @override
  String get listingStepPatchListing => 'Cambios en la ficha';

  @override
  String get listingStepValidate => 'Validar la edición';

  @override
  String get listingStepCommit => 'Confirmar la edición (ERROR_IF_IN_REVIEW)';

  @override
  String listingConfirmTitle(String app) {
    return 'Aplicar los cambios de $app';
  }

  @override
  String listingConfirmStores(String value) {
    return 'Tiendas: $value';
  }

  @override
  String listingConfirmLocales(String value) {
    return 'Idiomas: $value';
  }

  @override
  String listingConfirmFields(String value) {
    return 'Campos: $value';
  }

  @override
  String listingConfirmAddVersion(String version, String platform) {
    return 'Se crea la versión $version ($platform)';
  }

  @override
  String listingConfirmAddLocale(String locale, String store) {
    return 'Se da de alta el idioma $locale en $store';
  }

  @override
  String get listingConfirmGoogleWarning =>
      'Google Play: al aplicar, los cambios se envían a revisión. Si tienes activada la publicación gestionada (Play Console › Resumen de publicación), no se publican hasta que pulses «Publicar»; si no, se publican cuando Google los aprueba. Si hay un envío en revisión, Google lo rechaza y no cambia nada. Leer y aplicar abren una edición y pueden invalidar otra edición abierta con la misma cuenta de servicio (por ejemplo, una subida desde CI).';

  @override
  String get listingConfirmOnlyVersion =>
      'Solo se creará la versión: ningún texto de App Store se enviará (chocan con la tienda o no se pueden enviar). Esos textos siguen como borrador.';

  @override
  String get listingConfirmNote =>
      'La tienda se vuelve a leer justo antes de enviar: si algo cambió, ese cambio no se envía.';

  @override
  String get listingReading => 'Leyendo las tiendas…';

  @override
  String get listingApplying => 'Aplicando los cambios…';

  @override
  String get listingStoreChangedAgain =>
      'La tienda cambió otra vez después de la confirmación y la lista ya no es la que viste. No se ha enviado nada: vuelve a simular.';

  @override
  String get listingResultTitle => 'Resultado de Aplicar';

  @override
  String get listingStatusApplied => 'Aplicado';

  @override
  String listingStatusFailed(String error) {
    return 'Fallo: $error';
  }

  @override
  String get listingStatusConflict => 'Conflicto: la tienda cambió este texto';

  @override
  String listingStatusSkipped(String reason) {
    return 'No enviado: $reason';
  }

  @override
  String listingResultVersionRow(String store, String version, String status) {
    return '$store · Versión $version: $status';
  }

  @override
  String listingResultRereadError(String error) {
    return 'No se pudo releer App Store tras crear la versión: $error. Lo que dependía de esa lectura no se envió.';
  }

  @override
  String listingResultCleanupError(String error) {
    return 'No se pudo borrar la edición de Google Play: $error. Una edición sin confirmar caduca sola.';
  }

  @override
  String get listingResultCommitUnknown =>
      'Google Play no confirmó el envío: no se sabe si los textos cambiaron. No se ha borrado la edición. Compruébalo en Play Console antes de repetir.';

  @override
  String get listingResultDraftNote =>
      'Lo aplicado ya no es borrador; lo demás sigue como borrador.';

  @override
  String listingHistoryName(String app) {
    return '$app · Textos';
  }

  @override
  String get listingHistoryUnknown => 'Resultado desconocido';

  @override
  String listingHistoryVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get listingReasonNoAppleApp => 'La app no está vinculada a App Store.';

  @override
  String get listingReasonNoAppleReading => 'No se pudo leer App Store.';

  @override
  String get listingReasonNoGoogleApp =>
      'La app no está vinculada a Google Play.';

  @override
  String get listingReasonNoGoogleReading => 'No se pudo leer Google Play.';

  @override
  String get listingReasonUnknownLocale => 'El idioma no existe en la tienda.';

  @override
  String get listingReasonNoLocalizationId =>
      'La tienda no devolvió el identificador de este idioma.';

  @override
  String listingReasonPlatformMismatch(String platform) {
    return 'Es de otra plataforma ($platform).';
  }

  @override
  String get listingReasonLockedInfo =>
      'En solo lectura: no hay información de la app editable.';

  @override
  String get listingReasonLockedVersion =>
      'En solo lectura: no hay una versión editable.';

  @override
  String get listingReasonLocked => 'En solo lectura.';

  @override
  String listingReasonNewLocaleIncomplete(String fields) {
    return 'Idioma nuevo incompleto: falta $fields.';
  }

  @override
  String get listingReasonNewLocaleNoTarget =>
      'El idioma nuevo en App Store necesita una versión editable o una versión preparada.';

  @override
  String get listingReasonUnresolvedPlaceholder =>
      'Depende de un dato que solo existe tras un paso anterior, y ese dato no está.';

  @override
  String get listingReasonCreateVersionFailed => 'La versión no se pudo crear.';

  @override
  String listingReasonRereadFailed(String error) {
    return 'No se pudo releer App Store tras crear la versión: $error';
  }

  @override
  String get listingReasonNoEditableInfo =>
      'App Store no devolvió una información de app editable para la versión nueva.';

  @override
  String get listingReasonTargetChanged =>
      'El destino en la tienda cambió: ya no es el editable.';

  @override
  String get listingReasonStoreChanged =>
      'La tienda cambió este texto desde la última lectura.';

  @override
  String get listingReasonLocaleInfoNotCreated =>
      'El idioma no se creó en la información de la app, así que no se crea en la versión.';

  @override
  String get listingReasonGoogleEditFailed =>
      'Otro paso de Google Play falló: la edición se descarta y no se aplica nada.';

  @override
  String get listingReasonEditDiscarded =>
      'Google Play rechazó el conjunto: la edición se descartó y nada se aplicó.';

  @override
  String get listingReasonCommitOutcomeUnknown =>
      'resultado desconocido: Google Play no confirmó el envío.';

  @override
  String get navOverview => 'Resumen';

  @override
  String get overviewRefresh => 'Actualizar';

  @override
  String get overviewRefreshing => 'Actualizando…';

  @override
  String get overviewLoading => 'Cargando el resumen…';

  @override
  String get overviewDownloads => 'Descargas (30 días)';

  @override
  String get overviewRevenue => 'Ingresos (30 días)';

  @override
  String get overviewRating => 'Puntuación';

  @override
  String get overviewPublished => 'Publicada';

  @override
  String get overviewNotPublished => 'No publicada';

  @override
  String get overviewNotLinked => 'No enlazada';

  @override
  String get overviewStatusUnknown => 'Estado desconocido';

  @override
  String get overviewNoRatings => 'Sin valoraciones';

  @override
  String get overviewMissingVendor => 'Falta el número de vendedor';

  @override
  String get overviewMissingBucket => 'Falta el ID del bucket de informes';

  @override
  String get overviewNoPermission => 'Sin permiso para los informes';

  @override
  String get overviewOpenAccounts => 'Ajustes › Cuentas';

  @override
  String get overviewOld => 'antiguo';

  @override
  String overviewDataUntil(String date) {
    return 'Datos hasta el $date';
  }

  @override
  String get overviewNoData => 'Sin datos en el periodo';

  @override
  String overviewUpdatedAt(String time) {
    return 'Actualizado: $time';
  }

  @override
  String overviewUnconverted(String amounts) {
    return 'Sin convertir, falta el tipo de cambio: $amounts';
  }

  @override
  String overviewRefreshFailed(String error) {
    return 'No se pudo actualizar: $error';
  }

  @override
  String get reportsVendorNumber => 'Número de vendedor';

  @override
  String get reportsVendorHelp =>
      'Para descargas e ingresos del Resumen. Está en App Store Connect › Pagos e informes financieros.';

  @override
  String get reportsBucket => 'Bucket de informes';

  @override
  String get reportsBucketHelp =>
      'Para descargas, ingresos y puntuación del Resumen. En Play Console › Descargar informes, «Copiar URI de Cloud Storage» (gs://pubsite_prod_…).';

  @override
  String get reportsCheck => 'Guardar y comprobar';

  @override
  String get reportsOk => 'Guardado. El acceso funciona.';

  @override
  String get reportsNoRecent =>
      'Guardado, pero no hay informes en los últimos 7 días: revisa el número de vendedor.';

  @override
  String get reportsNoPermission =>
      'Guardado, pero la clave no tiene permiso para leer informes.';

  @override
  String get reportsSavedNoAccount =>
      'Guardado. Conecta la cuenta para comprobarlo.';

  @override
  String get reportsCleared => 'Borrado.';

  @override
  String reportsSaveFailed(String error) {
    return 'No se pudo guardar: $error';
  }

  @override
  String reportsCheckFailed(String error) {
    return 'Guardado, pero la tienda respondió: $error';
  }

  @override
  String get reportsVendorInvalid =>
      'No se guarda: el número de vendedor son solo cifras.';

  @override
  String get reportsBucketInvalid =>
      'No se guarda: el ID del bucket empieza por pubsite_prod_ y solo lleva letras, cifras y _.';

  @override
  String get overviewRefreshAll => 'Actualizar todas';

  @override
  String overviewOpenApp(String name) {
    return 'Abrir $name';
  }

  @override
  String overviewRatingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString valoraciones',
      one: '1 valoración',
    );
    return '$_temp0';
  }

  @override
  String get overviewUnavailable => 'No disponible';

  @override
  String get overviewNotLinkedHint =>
      'Esta app no está enlazada a esta tienda.';

  @override
  String get demoMode => 'Modo demo';

  @override
  String get demoModeHelp =>
      'Explora datos de ejemplo con la publicación en tiendas desactivada.';

  @override
  String get demoAccountsUnavailable =>
      'Modo demo: estas cuentas son simuladas y los cambios no se guardan. Desactiva el modo demo en General para gestionar tus cuentas reales.';

  @override
  String get portfolioTotals => 'Totales de todas las apps';

  @override
  String get portfolioPeriod => 'Periodo';

  @override
  String get portfolioWeek => '7 días';

  @override
  String get portfolioMonth => '30 días';

  @override
  String get portfolioQuarter => '90 días';

  @override
  String get portfolioYear => '1 año';

  @override
  String get portfolioAll => 'Todo';

  @override
  String get portfolioHistory => 'Historial disponible';

  @override
  String get portfolioDownloads => 'Descargas e instalaciones';

  @override
  String get portfolioRevenue => 'Ingresos brutos estimados';

  @override
  String get portfolioPartial => 'Datos parciales';

  @override
  String get changeStableSemantics => 'Estable respecto al periodo anterior';

  @override
  String changeUpSemantics(String value) {
    return 'Sube $value respecto al periodo anterior';
  }

  @override
  String changeDownSemantics(String value) {
    return 'Baja $value respecto al periodo anterior';
  }

  @override
  String get reportCopyClear => 'Borrar copia local';

  @override
  String get reportCopyClearTitle => '¿Borrar la copia local de informes?';

  @override
  String get reportCopyClearBody =>
      'Store Desk volverá a descargar los informes de esta cuenta cuando los necesite. Los informes que la tienda ya no conserva (los diarios de Apple de hace más de un año) no se podrán recuperar.';

  @override
  String get reportCopyCleared => 'Copia local de informes borrada.';

  @override
  String get reportCopyTitle => 'Copia local de informes';

  @override
  String get reportCopyHelp =>
      'Los informes ya descargados de esta cuenta se guardan en este dispositivo y solo se piden los que faltan.';

  @override
  String get admobTitle => 'AdMob';

  @override
  String get admobHelp =>
      'Ingresos por anuncios de tus apps. Solo lectura, con tu cuenta de Google.';

  @override
  String admobPublisher(Object id) {
    return 'Cuenta de editor: $id';
  }

  @override
  String get admobNever => 'Nunca';

  @override
  String admobLastUpdate(Object when) {
    return 'Última actualización: $when';
  }

  @override
  String get admobLink => 'Enlazar AdMob';

  @override
  String get admobWaitingGoogle => 'Esperando a Google…';

  @override
  String get admobImportFromMac => 'Importar desde el Mac';

  @override
  String get admobUpdate => 'Actualizar';

  @override
  String get admobExportRow => 'Usar en el iPhone';

  @override
  String get admobExportHelp =>
      'Guarda un fichero para «Importar desde el Mac» en el iPhone.';

  @override
  String get admobExport => 'Exportar';

  @override
  String get admobExportTitle => '¿Exportar la credencial de AdMob?';

  @override
  String get admobExportBody =>
      'El fichero, sin cifrar, da acceso de lectura a tu cuenta de AdMob. No lo dejes en una carpeta compartida. Pásalo al iPhone (AirDrop o iCloud Drive), impórtalo en Ajustes → Cuentas → AdMob y bórralo después.';

  @override
  String admobExported(String path) {
    return 'Guardado en $path. Bórralo cuando lo hayas importado en el iPhone.';
  }

  @override
  String admobExportFailed(String error) {
    return 'No se pudo exportar: $error';
  }

  @override
  String get admobUnlink => 'Desenlazar';

  @override
  String get admobUnlinkTitle => '¿Desenlazar AdMob?';

  @override
  String get admobUnlinkBody =>
      'Se borra la credencial de este dispositivo. Los ingresos ya guardados se conservan.';

  @override
  String get admobNoClient =>
      'Esta compilación no trae la configuración del cliente OAuth de AdMob.';

  @override
  String get admobRelink =>
      'Vuelve a enlazar AdMob: la autorización ya no vale. Los datos guardados siguen aquí.';

  @override
  String admobLinkFailed(Object error) {
    return 'No se pudo enlazar AdMob: $error';
  }

  @override
  String get admobNoMacCredential => 'No hay credencial de AdMob en el Mac.';

  @override
  String admobUpdateFailed(Object error) {
    return 'No se pudo actualizar AdMob: $error';
  }

  @override
  String get admobNoLinkedApps => 'Aún no hay apps de AdMob en el histórico.';

  @override
  String admobAutoMatch(Object app) {
    return 'Coincide automáticamente con $app';
  }

  @override
  String get admobNoLink => 'Sin asociar';

  @override
  String get admobIgnoreApp => 'Ignorar esta app';

  @override
  String get admobIgnored => 'Ignorada';

  @override
  String admobUnassignedBanner(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps de AdMob sin asignar',
      one: '1 app de AdMob sin asignar',
    );
    return '$_temp0';
  }

  @override
  String get admobAssign => 'Asignar';

  @override
  String get admobAssociateTitle => 'Asociar apps de AdMob';

  @override
  String get admobAssociate => 'Asociar apps';

  @override
  String get admobSales => 'Ventas';

  @override
  String get admobAds => 'Anuncios';

  @override
  String get admobSalesAndAds => 'Ventas + anuncios';

  @override
  String get admobEstimated => 'estimado';

  @override
  String get navVersions => 'Versiones';

  @override
  String get navScreenshots => 'Capturas e imágenes';

  @override
  String get navListing => 'Ficha';

  @override
  String get screenshotsSubtitle =>
      'Capturas e imágenes promocionales de la ficha, por tienda e idioma.';

  @override
  String get versionsReload => 'Actualizar';

  @override
  String get versionsEmpty =>
      'Esta app todavía no tiene versiones en las tiendas.';

  @override
  String versionsStoreError(String store, String error) {
    return 'No se pudieron leer las versiones de $store: $error';
  }

  @override
  String versionsCacheError(String error) {
    return 'No se pudo guardar la última lectura de Google Play: $error. Las versiones mostradas son válidas.';
  }

  @override
  String get versionsPlatformAll => 'Todas';

  @override
  String versionsBuild(String build) {
    return 'Build $build';
  }

  @override
  String versionsCodes(String codes) {
    return 'Código $codes';
  }

  @override
  String versionsRollout(int percent) {
    return '$percent %';
  }

  @override
  String versionsPhasedDay(int day) {
    return 'día $day de 7';
  }

  @override
  String get versionsReleaseManual => 'Publicación manual';

  @override
  String get versionsReleaseAfterApproval => 'Al aprobarse';

  @override
  String get versionsReleaseScheduled => 'Programada';

  @override
  String versionsNotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notas en $count idiomas',
      one: 'Notas en 1 idioma',
    );
    return '$_temp0';
  }

  @override
  String get versionsNoName => 'Sin nombre';

  @override
  String get versionsStatusDraft => 'En preparación';

  @override
  String get versionsStatusInReview => 'En revisión';

  @override
  String get versionsStatusRejected => 'Rechazada';

  @override
  String get versionsStatusReadyToRelease => 'Lista para publicar';

  @override
  String get versionsStatusReleasing => 'Publicando';

  @override
  String get versionsStatusPaused => 'Pausada';

  @override
  String get versionsStatusReleased => 'Publicada';

  @override
  String get versionsStatusReplaced => 'Sustituida';

  @override
  String get versionsTrackProduction => 'Producción';

  @override
  String get versionsTrackBeta => 'Pruebas abiertas';

  @override
  String get versionsTrackAlpha => 'Pruebas cerradas';

  @override
  String get versionsTrackInternal => 'Pruebas internas';

  @override
  String get versionsScopeVersion => 'De la versión';

  @override
  String get versionsScopeNone => 'No existe';

  @override
  String releaseTitle(String app) {
    return 'Preparar versión de $app';
  }

  @override
  String get releaseIntro =>
      'Prepara la versión en las tiendas sin enviarla a revisión ni publicarla. Lo que escribes se guarda en este Mac hasta Aplicar.';

  @override
  String get releaseBack => 'Volver a Versiones';

  @override
  String get releaseVersionLabel => 'Número de versión';

  @override
  String get releaseAppleToggle => 'Preparar en App Store';

  @override
  String get releaseGoogleToggle => 'Preparar en Google Play';

  @override
  String get releasePlatform => 'Plataforma';

  @override
  String get releaseBuild => 'Build';

  @override
  String get releaseBuildNone => 'Sin elegir';

  @override
  String releaseBuildEmpty(String version) {
    return 'No hay builds procesadas de la $version. Súbela con Xcode o Transporter y vuelve aquí.';
  }

  @override
  String releaseBuildError(String error) {
    return 'No se pudieron leer las builds: $error';
  }

  @override
  String get releaseType => 'Publicación';

  @override
  String get releaseKeep => 'Sin cambiar';

  @override
  String get releaseTypeManual => 'Manual';

  @override
  String get releaseTypeAfterApproval => 'Al aprobarse';

  @override
  String get releaseTypeScheduled => 'Programada';

  @override
  String get releasePickDate => 'Elegir fecha';

  @override
  String get releasePhased => 'Despliegue en 7 días';

  @override
  String get releasePhasedOn => 'Activar';

  @override
  String get releasePhasedOff => 'Quitar';

  @override
  String get releaseVersionCodes => 'Códigos de versión';

  @override
  String get releaseVersionCodesHint => 'Separados por comas';

  @override
  String get releaseGoogleName => 'Nombre del lanzamiento';

  @override
  String get releaseNotesTitle => 'Novedades';

  @override
  String get releaseCopyFromApple => 'Copiar de App Store';

  @override
  String get releaseNoLocales =>
      'No hay idiomas: abre Textos para leer la ficha de Google Play o de App Store.';

  @override
  String get releaseDiscard => 'Descartar borrador';

  @override
  String get releaseDiscardTitle => '¿Descartar el borrador de versión?';

  @override
  String get releaseDiscardBody =>
      'Se borra lo que has preparado en este Mac. Las novedades de App Store siguen en Textos. No se envía nada a las tiendas.';

  @override
  String get releaseReading => 'Leyendo las tiendas…';

  @override
  String get releaseApplying => 'Preparando la versión…';

  @override
  String get releaseSimulateTitle => 'Simulación';

  @override
  String get releaseNothing => 'No hay nada que preparar.';

  @override
  String get releaseBlocked => 'No se puede aplicar hasta corregir esto:';

  @override
  String get releaseNotSent => 'No se envía:';

  @override
  String get releaseRequests => 'Peticiones';

  @override
  String releaseConfirmTitle(String version, String app) {
    return '¿Preparar la $version de $app?';
  }

  @override
  String get releaseConfirmNote =>
      'No se publica nada. En Google Play la versión queda en borrador en el carril elegido; el resto de cambios de la edición se envía a revisión. Con la publicación gestionada activada, nada se publica hasta que pulses «Publicar» en Play Console.';

  @override
  String get releaseStoreChanged =>
      'Las tiendas cambiaron mientras confirmabas. No se ha enviado nada: vuelve a simular.';

  @override
  String get releaseResultTitle => 'Resultado';

  @override
  String releaseStepCreateVersion(String version, String platform) {
    return 'Crear la versión $version ($platform)';
  }

  @override
  String releaseStepWhatsNew(String locale) {
    return 'Novedades de App Store ($locale)';
  }

  @override
  String releaseStepReleaseType(String value) {
    return 'Publicación: $value';
  }

  @override
  String releaseStepBuild(String value) {
    return 'Build: $value';
  }

  @override
  String get releaseStepPhasedOn => 'Activar el despliegue en 7 días';

  @override
  String get releaseStepPhasedOff => 'Quitar el despliegue en 7 días';

  @override
  String get releaseStepGoogleEdit => 'Abrir una edición';

  @override
  String releaseStepGoogleDraft(String track, String name) {
    return '$track, en borrador: $name';
  }

  @override
  String releaseStepGoogleReplaces(String name) {
    return 'Sustituye el borrador $name';
  }

  @override
  String get releaseStepGoogleCommit =>
      'Confirmar la edición (se envía a revisión)';

  @override
  String get releaseBlockNoVersionString => 'Falta el número de versión.';

  @override
  String releaseBlockOtherEditable(String version) {
    return 'App Store ya tiene la $version en preparación y solo cabe una. Usa ese número o cámbialo en App Store Connect.';
  }

  @override
  String releaseBlockTextsPending(String version) {
    return 'En Textos hay preparada otra versión ($version).';
  }

  @override
  String releaseBlockVersionExists(String version) {
    return 'La $version ya existe en App Store.';
  }

  @override
  String get releaseBlockScheduledNoDate =>
      'Una publicación programada necesita fecha.';

  @override
  String get releaseBlockNoVersionCodes => 'Elige al menos un versionCode.';

  @override
  String releaseBlockBadVersionCode(String code) {
    return '«$code» no es un versionCode.';
  }

  @override
  String releaseBlockUnknownVersionCode(String code) {
    return 'El versionCode $code no está subido a Google Play.';
  }

  @override
  String releaseBlockAlreadyInProduction(String code) {
    return 'El versionCode $code ya está en producción.';
  }

  @override
  String releaseBlockNotesTooLong(String locale) {
    return 'Las novedades de Google en $locale pasan de 500 caracteres.';
  }

  @override
  String get releaseBlockReadingOutdated =>
      'Vuelve a leer Google Play (Actualizar) antes de preparar.';

  @override
  String get releaseSkipUnchanged => 'Ya está así en la tienda.';

  @override
  String get releaseSkipPhasedStarted =>
      'El despliegue ya empezó; no se quita.';

  @override
  String get releaseSkipNewVersionNotFound =>
      'No se encontró la versión nueva al releer App Store.';

  @override
  String get releaseSkipTrackChanged =>
      'La pista de producción cambió en Google Play; no se envió nada.';

  @override
  String releaseHistoryName(String app) {
    return 'Versión de $app';
  }

  @override
  String shotsTitle(String app) {
    return 'Capturas de $app';
  }

  @override
  String get shotsIntro =>
      'Elige las imágenes de cada idioma y dispositivo. Se guardan en este Mac hasta Aplicar. En App Store no se envía nada a revisión; en Google Play, al aplicar, sí.';

  @override
  String get shotsApplying =>
      'Enviando las capturas… (App Store puede tardar un par de minutos en procesarlas)';

  @override
  String shotsConfirmTitle(String app) {
    return '¿Aplicar las capturas de $app?';
  }

  @override
  String get shotsConfirmNote =>
      'Las capturas que hay ahora en estas ranuras se sustituyen. En Google Play el cambio se envía a revisión: con la publicación gestionada activada no se publica hasta que pulses «Publicar» en Play Console; si no, se publica cuando Google lo aprueba.';

  @override
  String shotsHistoryName(String app) {
    return 'Capturas de $app';
  }

  @override
  String get shotsLibrary => 'Biblioteca de imágenes';

  @override
  String get shotsLibraryEmpty =>
      'Aún no hay imágenes. Añade PNG o JPEG: se copian a Store Desk.';

  @override
  String get shotsAddImages => 'Añadir imágenes';

  @override
  String get shotsAddToSlot => 'Añadir a la ranura que se ve';

  @override
  String get shotsRemove => 'Quitar de la biblioteca';

  @override
  String shotsRemoveTitle(String name) {
    return '¿Quitar $name?';
  }

  @override
  String get shotsRemoveBody =>
      'También se quita de las ranuras del borrador donde está. Lo que ya está en las tiendas no cambia.';

  @override
  String shotsNotImages(String names) {
    return 'No son PNG ni JPEG: $names';
  }

  @override
  String get shotsNoStore =>
      'Vincula la app a App Store o Google Play para gestionar sus capturas.';

  @override
  String shotsReadError(String error) {
    return 'No se pudieron leer las capturas: $error';
  }

  @override
  String get shotsNoAppleVersion => 'No hay ninguna versión en App Store.';

  @override
  String shotsAppleEditable(String version) {
    return 'Versión $version: se puede cambiar.';
  }

  @override
  String shotsAppleNotEditable(String version) {
    return 'Versión $version: no se puede cambiar ahora. Prepara una versión nueva para cambiar sus capturas.';
  }

  @override
  String get shotsGoogleWholeListing =>
      'En Google Play las capturas son de toda la ficha, no de una versión. Al aplicar se envían a revisión.';

  @override
  String get shotsGooglePhone => 'Teléfono';

  @override
  String get shotsGoogleTablet7 => 'Tablet de 7\"';

  @override
  String get shotsGoogleTablet10 => 'Tablet de 10\"';

  @override
  String get shotsGoogleTv => 'TV';

  @override
  String get shotsGoogleWear => 'Wear OS';

  @override
  String get shotsNoLocales => 'No hay idiomas para elegir.';

  @override
  String get shotsLocale => 'Idioma';

  @override
  String get shotsDevice => 'Dispositivo';

  @override
  String shotsInStore(int count) {
    return 'En la tienda ahora ($count)';
  }

  @override
  String get shotsNone => 'Ninguna.';

  @override
  String get shotsDraftNone => 'Sin cambios: esta ranura se deja como está.';

  @override
  String shotsDraft(int count, int max) {
    return 'Borrador: $count de $max';
  }

  @override
  String get shotsStart => 'Cambiar esta ranura';

  @override
  String get shotsMore => 'Más';

  @override
  String get shotsCopyToAll => 'Usar estas en todos los idiomas';

  @override
  String shotsCopyFrom(String locale) {
    return 'Copiar de $locale';
  }

  @override
  String shotsUseApple(String locale, String slot) {
    return 'Usar las de App Store ($locale · $slot)';
  }

  @override
  String get shotsLeave => 'No cambiar esta ranura';

  @override
  String shotsWillRemoveAll(int count) {
    return 'Si aplicas así, se quitan las $count que hay ahora.';
  }

  @override
  String get shotsDraftEmpty => 'Vacía. Añade imágenes de la biblioteca.';

  @override
  String get shotsMoveLeft => 'Antes';

  @override
  String get shotsMoveRight => 'Después';

  @override
  String get shotsTakeOut => 'Sacar de la ranura';

  @override
  String get shotsPending => 'Cambios pendientes';

  @override
  String get shotsPendingNone => 'No hay cambios pendientes.';

  @override
  String shotsCount(int count) {
    return '$count imágenes';
  }

  @override
  String get shotsDiscard => 'Descartar cambios';

  @override
  String shotsPlanChanges(int count) {
    return 'Ranuras que cambian: $count';
  }

  @override
  String shotsPlanCounts(int before, int after) {
    return '$before → $after imágenes';
  }

  @override
  String shotsPlanUpload(int count) {
    return 'Imágenes que se suben a App Store: $count';
  }

  @override
  String shotsPlanUnchanged(int count) {
    return 'Ranuras que ya están igual: $count';
  }

  @override
  String shotsIssueTooMany(String max) {
    return 'más de $max imágenes';
  }

  @override
  String shotsIssueTooFew(String min) {
    return 'hacen falta al menos $min capturas de teléfono';
  }

  @override
  String shotsIssueAppleSize(String sizes) {
    return 'medida no válida (admite $sizes)';
  }

  @override
  String shotsIssueAssetFailed(String detail) {
    return 'App Store rechazó la imagen ($detail)';
  }

  @override
  String get shotsIssueNoAppleApp => 'la app no está en App Store';

  @override
  String get shotsIssueNoAppleReading => 'no se pudo leer App Store';

  @override
  String get shotsIssueNoEditableVersion =>
      'no hay versión que se pueda cambiar';

  @override
  String get shotsIssueUnknownGroup => 'dispositivo que esta versión no admite';

  @override
  String get shotsIssueNoLocale => 'idioma que la versión no tiene';

  @override
  String get shotsIssueNotInLibrary => 'la imagen ya no está en la biblioteca';

  @override
  String get shotsIssueNoGoogleApp => 'la app no está en Google Play';

  @override
  String get shotsIssueNoGoogleReading => 'no se pudo leer Google Play';

  @override
  String get shotsIssueFormat => 'solo PNG o JPEG';

  @override
  String get shotsIssueAlpha => 'no puede tener transparencia';

  @override
  String get shotsIssueTooBig => 'archivo demasiado grande';

  @override
  String get shotsIssueGoogleSize => 'cada lado entre 320 y 3840 px';

  @override
  String get shotsIssueGoogleRatio =>
      'el lado largo no puede pasar del doble del corto';

  @override
  String get shotsIssueStoreChanged => 'la tienda cambió desde la simulación';

  @override
  String get shotsIssueUploadFailed => 'no se pudo subir una imagen';

  @override
  String get shotsIssueAssetProcessing =>
      'App Store aún procesa las imágenes; vuelve a aplicar en unos minutos';

  @override
  String get shotsIssuePartial =>
      'quedó a medias: revisa la ranura y vuelve a aplicar';

  @override
  String get shotsIssueEditDiscarded =>
      'no se aplicó (otra ranura de Google falló)';

  @override
  String get shotsIssueGoogleEditFailed =>
      'no se pudo abrir la edición de Google Play';

  @override
  String get shotsDuoOuter => 'iPhone Duo · pantalla exterior';

  @override
  String get shotsDuoInner => 'iPhone Duo · pantalla interior';

  @override
  String get shotsDynamicIslandLarge => 'Dynamic Island grande';

  @override
  String get shotsDynamicIslandMedium => 'Dynamic Island mediano';

  @override
  String get shotsFaceIdLarge => 'Face ID grande';

  @override
  String get shotsFaceIdMedium => 'Face ID mediano';

  @override
  String get shotsRequired => 'obligatoria';

  @override
  String get shotsAllDevices => 'Todos los tamaños';

  @override
  String get shotsGoogleRules =>
      'Google: cada lado entre 320 y 3840 px, el largo como mucho el doble del corto, hasta 15 MB, sin transparencia; teléfono de 2 a 8.';

  @override
  String get mcpTitle => 'Servidor MCP';

  @override
  String get mcpHelp =>
      'Deja que los agentes de IA de este ordenador (Claude, Cursor…) consulten tus apps, productos, precios, textos y anuncios. Solo lectura.';

  @override
  String get mcpOn => 'Encendido';

  @override
  String get mcpOff => 'Apagado';

  @override
  String get mcpSwitch => 'Atender a los agentes de IA';

  @override
  String get mcpOnlyOpen =>
      'Solo funciona con Store Desk abierto y solo desde este ordenador.';

  @override
  String get mcpDemo =>
      'En la demo el servidor no atiende: no hay datos reales que servir.';

  @override
  String get mcpStarting => 'Encendiendo…';

  @override
  String mcpPortBusy(int port) {
    return 'No se pudo encender: otro programa usa el puerto $port. Ciérralo y pulsa Reintentar.';
  }

  @override
  String get mcpKeychainFailed =>
      'No se pudo leer ni guardar la clave en el llavero.';

  @override
  String get mcpOtherFailed => 'No se pudo encender el servidor.';

  @override
  String get mcpSaveFailed => 'No se pudo guardar el cambio.';

  @override
  String get mcpRetry => 'Reintentar';

  @override
  String get mcpAddress => 'Dirección';

  @override
  String get mcpKey => 'Clave';

  @override
  String get mcpShowKey => 'Mostrar';

  @override
  String get mcpHideKey => 'Ocultar';

  @override
  String get mcpCopy => 'Copiar';

  @override
  String get mcpCopied => 'Copiado.';

  @override
  String get mcpNewKey => 'Nueva clave';

  @override
  String get mcpNewKeyTitle => '¿Generar una clave nueva?';

  @override
  String get mcpNewKeyBody =>
      'La clave actual dejará de valer al momento. Tendrás que poner la nueva en cada agente.';

  @override
  String get mcpNewKeyDone => 'Clave nueva lista. Actualízala en tus agentes.';

  @override
  String get mcpConnectTitle => 'Cómo conectar un agente';

  @override
  String get mcpConnectHelp =>
      'Copia el bloque de tu agente. Ya lleva la dirección y la clave. No lo compartas: da acceso a tus datos.';

  @override
  String get mcpClaudeCode => 'Claude Code (en una terminal)';

  @override
  String get mcpUrlClients =>
      'Cursor y otros clientes con dirección y cabeceras';

  @override
  String get mcpClaudeDesktop =>
      'Claude Desktop (claude_desktop_config.json; necesita Node)';

  @override
  String get draftImport => 'Importar borrador…';

  @override
  String get draftImportReading =>
      'Leyendo la carpeta y las fichas de las tiendas…';

  @override
  String get draftImportNoJson =>
      'La carpeta no tiene un JSON de fichas válido.';

  @override
  String draftImportReadError(String error) {
    return 'No se pudo leer la carpeta: $error';
  }

  @override
  String draftImportTitle(String app) {
    return 'Importar borrador de $app';
  }

  @override
  String draftImportSummary(
      String source, int edits, int locales, int slots, int images) {
    return 'De $source: $edits campos de texto, $locales idiomas nuevos y $slots ranuras de capturas ($images imágenes). Las ranuras importadas se sustituyen. No se envía nada: después revisa, simula y aplica. Aplica primero los textos para que existan los idiomas nuevos y luego las capturas.';
  }

  @override
  String get draftImportNewLocales => 'Idiomas nuevos';

  @override
  String get draftImportSkipped => 'Avisos';

  @override
  String get draftImportConfirm => 'Guardar en el borrador';

  @override
  String draftImportDone(int edits, int slots) {
    return 'Borrador importado: $edits campos y $slots ranuras.';
  }

  @override
  String get shotsKindScreenshots => 'Capturas';

  @override
  String get shotsKindHeader => 'Cabecera';

  @override
  String get shotsKindSearch => 'Búsqueda';

  @override
  String get shotsGoogleFeature => 'Gráfico destacado';

  @override
  String get shotsGoogleIcon => 'Icono';

  @override
  String get shotsGoogleTvBanner => 'Banner de TV';

  @override
  String shotsUseHeader(String locale) {
    return 'Usar la cabecera ($locale)';
  }

  @override
  String get shotsCreativeNote =>
      'Una imagen por dispositivo. Se coloca en la versión en preparación y sale con ella; solo se ve en iOS y iPadOS 27 o posterior.';

  @override
  String get shotsGoogleFeatureRules =>
      'Google: 1024×500 px, JPEG o PNG sin transparencia, una por idioma.';

  @override
  String get shotsGoogleIconRules =>
      'Google: 512×512 px, PNG (puede tener transparencia), hasta 1 MB, uno por idioma.';

  @override
  String get shotsGoogleTvBannerRules =>
      'Google: 1280×720 px, JPEG o PNG sin transparencia, uno por idioma (solo apps de Android TV).';

  @override
  String shotsIssueExactSize(String size) {
    return 'tiene que medir $size';
  }

  @override
  String get shotsIssuePngOnly => 'solo PNG';

  @override
  String writeProgressBatch(int batch, int batches) {
    return 'Lote $batch de $batches';
  }

  @override
  String writeProgressElapsed(String time) {
    return 'Transcurrido: $time';
  }

  @override
  String writeProgressRemaining(String time) {
    return 'Quedan unos $time';
  }

  @override
  String get writeProgressEstimating => 'Calculando el tiempo restante…';

  @override
  String writeProgressImages(int done, int total) {
    return '$done de $total imágenes';
  }

  @override
  String writeProgressCountries(int done, int total) {
    return '$done de $total países';
  }

  @override
  String writeProgressRequests(int done, int total) {
    return '$done de $total envíos';
  }

  @override
  String get writeProgressRetryNote =>
      'Se envía por lotes. Si la tienda está ocupada (503), se reintenta sola.';

  @override
  String get shotsGoogleStageNote =>
      'Google Play sube y valida estas ranuras en una edición temporal. No lo hagas durante otro despliegue de Play. No se envía nada a revisión hasta que vuelvas a confirmar. Las ranuras de App Store seleccionadas se aplican normalmente.';

  @override
  String get shotsApplyAppleNote =>
      'Se sustituyen las capturas que hay ahora en estas ranuras de App Store.';

  @override
  String get shotsGoogleStageAction => 'Subir y validar';

  @override
  String get shotsGoogleStageReady =>
      'Todas las ranuras de Google Play seleccionadas se han subido y validado en una edición temporal. No se han enviado a revisión. La edición puede caducar o invalidarse si se hace otro cambio.';

  @override
  String get shotsGoogleReviewAction => 'Enviar a revisión en Google Play';

  @override
  String get shotsGoogleKeepDraft => 'Conservar borrador local';

  @override
  String get shotsGoogleKeptDraft =>
      'No se ha enviado. Se conserva el borrador local.';

  @override
  String get shotsSendingTitle => 'Enviando las capturas';

  @override
  String get shotsSendingNote =>
      'App Store tarda un poco en procesar cada imagen antes de colocarla.';

  @override
  String get shotsAnyDevice => 'Todos los dispositivos';

  @override
  String get coreGoogleAutoReview =>
      'Google Play envía esta app a revisión automáticamente y no deja guardar los cambios sin enviarlos. No se ha aplicado nada. Revisa Play Console › Resumen de publicación.';

  @override
  String get coreGoogleDailySaveQuota =>
      'Google Play ha llegado al límite diario de cambios guardados de esta app. No se ha aplicado nada. Se renueva a medianoche de California (hacia las 9:00 en España).';

  @override
  String get coreGoogleDailyQueryQuota =>
      'Store Desk ha gastado las consultas diarias a Google Play. Se renuevan a medianoche de California (hacia las 9:00 en España).';

  @override
  String get listingFieldApplePrivacyUrl => 'URL de la política de privacidad';

  @override
  String get listingFieldAppleSupportUrl => 'URL de soporte';

  @override
  String get listingCopyUrls => 'Copiar URL a otros idiomas…';

  @override
  String get listingCopyUrlsTitle => 'Copiar las URL de privacidad y soporte';

  @override
  String get listingCopyUrlsFrom => 'Copiar de';

  @override
  String get listingCopyUrlsMissing => 'Solo a los idiomas que no las tienen';

  @override
  String get listingCopyUrlsAll =>
      'A todos los idiomas (sustituye las que hay)';

  @override
  String get listingCopyUrlsNote =>
      'Quedan en el borrador: puedes personalizarlas en cada idioma antes de aplicar.';

  @override
  String get listingCopyUrlsAction => 'Copiar';

  @override
  String get listingCopyUrlsNone =>
      'Ningún idioma tiene todavía URL de privacidad ni de soporte. Escríbelas en uno y cópialas a los demás.';

  @override
  String get listingMissingUrl =>
      'Falta: App Store la pide al enviar a revisión. Usa «Copiar URL a otros idiomas» o escríbela.';

  @override
  String listingConfirmMissingUrls(String locales) {
    return 'Idiomas nuevos de App Store sin URL de privacidad o de soporte: $locales';
  }

  @override
  String scopeTagVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get scopeTagListing => 'Toda la ficha';

  @override
  String get pendingBarTitle => 'Pendiente de aplicar:';

  @override
  String get pendingDiscard => 'Descartar';

  @override
  String shotsKindGoogle(String type) {
    return '$type (Google Play)';
  }

  @override
  String get shotsSearchLabel => 'Buscar idioma';

  @override
  String get shotsSearchHint => 'es, ja, pt-BR…';

  @override
  String get shotsFilterAll => 'Todos';

  @override
  String get shotsFilterChanged => 'Con cambios';

  @override
  String get shotsFilterIncomplete => 'Incompletos';

  @override
  String get shotsFilterProblems => 'Con problemas';

  @override
  String get shotsMainDevicesOnly => 'Solo dispositivos principales';

  @override
  String shotsShown(int shown, int total) {
    return 'Se ven $shown de $total idiomas';
  }

  @override
  String get shotsNoMatch =>
      'Ningún idioma coincide con la búsqueda o el filtro.';

  @override
  String get shotsLegend => 'Leyenda:';

  @override
  String get shotsLegendSame => 'igual que en la tienda';

  @override
  String get shotsLegendChanged => 'borrador sin aplicar';

  @override
  String get shotsLegendMissing => 'obligatoria vacía';

  @override
  String get shotsLegendProblem => 'una imagen no sirve';

  @override
  String get shotsLegendAbsent => 'el idioma no existe en esa tienda';

  @override
  String get shotsCellMissing => 'Falta';

  @override
  String get shotsCellProblem => 'Problema';

  @override
  String shotsOpenLocale(String locale) {
    return 'Abrir $locale';
  }

  @override
  String get shotsAllLocales => 'Todos los idiomas';

  @override
  String shotsPendingLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas',
      one: '1 idioma',
    );
    return '$_temp0';
  }

  @override
  String shotsPendingSlots(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ranuras',
      one: '1 ranura',
    );
    return '$_temp0';
  }

  @override
  String shotsPendingImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes',
      one: '1 imagen',
    );
    return '$_temp0';
  }

  @override
  String get shotsPrevLocale => 'Anterior';

  @override
  String get shotsNextLocale => 'Siguiente';

  @override
  String get shotsLocalesTitle => 'Idiomas';

  @override
  String shotsLocaleProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problemas',
      one: '1 problema',
    );
    return '$_temp0';
  }

  @override
  String shotsLocaleMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'faltan $count',
      one: 'falta 1',
    );
    return '$_temp0';
  }

  @override
  String shotsLocaleChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return '$_temp0';
  }

  @override
  String shotsStorePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pendientes',
      one: '1 pendiente',
    );
    return '$_temp0';
  }

  @override
  String get shotsStoreUpToDate => 'al día';

  @override
  String get shotsOldSizes => 'Tamaños antiguos';

  @override
  String shotsOldSizesNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tamaños',
      one: '1 tamaño',
    );
    return '$_temp0 · App Store escala las de otro tamaño';
  }

  @override
  String get shotsBringFrom => 'Traer de…';

  @override
  String get shotsLeaveAsStore => 'Dejar como en la tienda';

  @override
  String shotsUseFrom(String locale) {
    return 'Usar las de $locale';
  }

  @override
  String get shotsEmptyGroup =>
      'No hay capturas en la tienda ni en el borrador.';

  @override
  String shotsAddsTo(String group) {
    return 'Se añaden a: $group';
  }

  @override
  String get shotsActiveGroup => 'Aquí se añaden';

  @override
  String get shotsNoActiveGroup => 'Abre un grupo para añadirle imágenes.';

  @override
  String shotsLibraryFits(String group) {
    return 'Solo las que sirven para $group';
  }

  @override
  String shotsLibraryShown(int shown, int total) {
    return 'Se ven $shown de $total';
  }

  @override
  String get shotsLibraryNoFit =>
      'Ninguna imagen de la biblioteca sirve para este grupo.';

  @override
  String shotsAddTo(String group) {
    return 'Añadir a $group';
  }

  @override
  String get shotsInDraftAlready => 'Ya en el borrador';

  @override
  String get shotsCopyToOthers => 'Copiar a otros idiomas…';

  @override
  String shotsCopyTitle(String locale) {
    return 'Copiar las capturas de $locale a otros idiomas';
  }

  @override
  String get shotsCopyNote =>
      'Solo cambia el borrador. No se envía nada hasta Aplicar.';

  @override
  String get shotsCopySource => 'Copiar desde';

  @override
  String get shotsCopyNoSource =>
      'Ningún idioma tiene borrador en esta tienda para copiar.';

  @override
  String get shotsCopyWhat => 'Qué se copia';

  @override
  String get shotsCopySlotEmpty => 'vacío, no hay nada que copiar';

  @override
  String get shotsCopyTo => 'A qué idiomas';

  @override
  String get shotsCopyPickAll => 'Todos';

  @override
  String get shotsCopyPickEmpty => 'Solo los vacíos';

  @override
  String get shotsCopyPickNoDraft => 'Los que no tienen borrador';

  @override
  String get shotsCopyPickNone => 'Ninguno';

  @override
  String shotsCopyCountNote(String slot) {
    return 'El número es cuántas imágenes tiene ahora cada idioma en $slot, contando el borrador.';
  }

  @override
  String get shotsCopyNoTargets => 'Esta tienda no tiene otros idiomas.';

  @override
  String get shotsCopyIfHas => 'Si el idioma ya tiene capturas';

  @override
  String get shotsCopyFill => 'No tocarlo, rellenar solo los vacíos';

  @override
  String get shotsCopyReplace => 'Sustituir las suyas por estas';

  @override
  String shotsCopySummaryLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cambiará $count idiomas',
      one: 'Cambiará 1 idioma',
    );
    return '$_temp0';
  }

  @override
  String shotsCopySummaryImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes al borrador',
      one: '1 imagen al borrador',
    );
    return '$_temp0';
  }

  @override
  String shotsCopySummaryReplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'se sustituyen $count ranuras',
      one: 'se sustituye 1 ranura',
      zero: 'ninguna se sustituye',
    );
    return '$_temp0';
  }

  @override
  String get shotsCopyNothing => 'Con esta selección no cambia nada.';

  @override
  String get shotsCopyConfirm => 'Copiar al borrador';

  @override
  String shotsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionados',
      one: '1 seleccionado',
    );
    return '$_temp0';
  }

  @override
  String get shotsSelCopy => 'Copiar capturas desde otro idioma…';

  @override
  String get shotsSelClear => 'Quitar la selección';

  @override
  String get shotsSelectAll => 'Seleccionar todos los que se ven';

  @override
  String shotsSelectLocale(String locale) {
    return 'Seleccionar $locale';
  }

  @override
  String get shotsSelLeaveTitle => '¿Dejar como en la tienda?';

  @override
  String shotsSelLeaveBody(int count, String locales) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se quitan del borrador $count ranuras',
      one: 'Se quita del borrador 1 ranura',
    );
    return '$_temp0 de $locales, en las columnas que se ven. Lo que hay en las tiendas no cambia.';
  }

  @override
  String get shotsSelLeaveNothing =>
      'Los idiomas seleccionados no tienen borrador en las columnas que se ven.';

  @override
  String get versionsSubtitle =>
      'Store Desk prepara la versión. Nunca la envía a revisión ni la publica.';

  @override
  String get versionsPrepareNew => 'Preparar versión nueva';

  @override
  String get versionsListTitle => 'Versiones';

  @override
  String versionsShowOlder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ver las $count anteriores',
      one: 'Ver la anterior',
    );
    return '$_temp0';
  }

  @override
  String get versionsNotInStore => 'No tiene esta versión';

  @override
  String get versionsPrepareStore => 'Preparar';

  @override
  String versionsContentTitle(String version) {
    return 'Contenido de la $version por idioma';
  }

  @override
  String get versionsContentTitleNone => 'Contenido de la versión por idioma';

  @override
  String get versionsLegendVersion => 'sale con esta versión';

  @override
  String get versionsLegendListing => 'cambia para todos en cuanto se aprueba';

  @override
  String get versionsRowWhatsNew => 'Novedades';

  @override
  String get versionsRowWhatsNewNote => 'El texto de «Qué hay de nuevo»';

  @override
  String get versionsRowShots => 'Capturas';

  @override
  String get versionsRowShotsNote => 'Por idioma y dispositivo';

  @override
  String get versionsRowPromo => 'Imágenes promocionales';

  @override
  String get versionsRowPromoNote => 'Cabecera, búsqueda y gráfico destacado';

  @override
  String get versionsRowTexts => 'Descripción y palabras clave';

  @override
  String get versionsRowTextsNote => 'Se editan en Textos';

  @override
  String versionsLocalesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas',
      one: '1 idioma',
    );
    return '$_temp0';
  }

  @override
  String versionsSummaryWithText(int count, int total) {
    return '$count de $total con texto';
  }

  @override
  String versionsSummaryDraftLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas con borrador',
      one: '1 idioma con borrador',
    );
    return '$_temp0';
  }

  @override
  String versionsSummaryDraftFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios pendientes',
      one: '1 cambio pendiente',
    );
    return '$_temp0';
  }

  @override
  String get versionsSummaryNoDraft => 'Sin cambios pendientes';

  @override
  String versionsSummaryComplete(int count, int total) {
    return '$count de $total completos';
  }

  @override
  String versionsSummaryChanged(int count) {
    return '$count con cambios';
  }

  @override
  String versionsSummaryProblems(int count) {
    return '$count con problemas';
  }

  @override
  String get versionsOpenShots => 'Abrir capturas';

  @override
  String get versionsOpenPromo => 'Abrir imágenes';

  @override
  String get versionsGoTexts => 'Ir a Textos';

  @override
  String get versionsAttentionTitle => 'Idiomas que piden atención';

  @override
  String versionsAttentionMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'faltan $count obligatorias',
      one: 'falta 1 obligatoria',
    );
    return '$_temp0';
  }

  @override
  String versionsAttentionProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ranuras con problemas',
      one: '1 ranura con problemas',
    );
    return '$_temp0';
  }

  @override
  String get versionsAttentionOpen => 'Abrir';

  @override
  String listingStoreUpToDate(String store) {
    return '$store · al día';
  }

  @override
  String listingStorePendingCount(String store, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pendientes',
      one: '1 pendiente',
    );
    return '$store · $_temp0';
  }

  @override
  String get listingFilterAll => 'Todos';

  @override
  String get listingFilterChanged => 'Con cambios';

  @override
  String get listingFilterIssues => 'Con avisos';

  @override
  String listingLocaleChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return '$_temp0';
  }

  @override
  String get listingLocaleNoteNew => 'nuevo';

  @override
  String listingGroupVersion(String version) {
    return 'De la versión $version';
  }

  @override
  String get listingGroupVersionNone => 'De la versión';

  @override
  String get listingGroupListing => 'De toda la ficha';

  @override
  String listingGroupDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count campos con borrador',
      one: '1 campo con borrador',
    );
    return '$_temp0';
  }

  @override
  String listingPendingLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas',
      one: '1 idioma',
    );
    return '$_temp0';
  }

  @override
  String listingPendingFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count campos',
      one: '1 campo',
    );
    return '$_temp0';
  }

  @override
  String listingPendingVersion(String version) {
    return 'versión $version nueva';
  }

  @override
  String get pendingDraftsTitle => 'Pendiente de aplicar';

  @override
  String pendingDraftsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count borradores guardados en este equipo',
      one: '1 borrador guardado en este equipo',
    );
    return '$_temp0';
  }

  @override
  String get pendingAppTitle => 'Pendiente en esta app';

  @override
  String get pendingKindTexts => 'Textos';

  @override
  String get pendingKindScreenshots => 'Capturas';

  @override
  String get pendingKindRelease => 'Versión';

  @override
  String pendingReleaseSummary(String version) {
    return 'Versión $version en preparación';
  }

  @override
  String get pendingOpen => 'Abrir';

  @override
  String pendingOpenLabel(String kind, String app) {
    return 'Abrir $kind de $app';
  }

  @override
  String get pendingNavMark => 'Con borrador sin aplicar';

  @override
  String pendingOpenKind(String kind) {
    return 'Abrir $kind';
  }

  @override
  String get pricingFilterAll => 'Todos';

  @override
  String get pricingFilterChanges => 'Con cambios';

  @override
  String get pricingFilterNoRate => 'Sin tipo de cambio';

  @override
  String get pricingFilterFallback => 'Con cambio de respaldo';

  @override
  String pricingPendingStore(int count, String product) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count territorios',
      one: '1 territorio',
    );
    return '$_temp0 de $product';
  }

  @override
  String pricingPendingSummary(int count, String product, String store) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count territorios',
      one: '1 territorio',
    );
    return '$_temp0 de $product en $store';
  }

  @override
  String get pricingPendingNone =>
      'Sin cambios: ningún territorio cambia de precio.';

  @override
  String get pricingPendingNoneSelected =>
      'Ningún territorio marcado: marca en la tabla los que quieras aplicar.';

  @override
  String pricingProductChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return '$_temp0';
  }

  @override
  String get historyFilterAll => 'Todo';

  @override
  String get historyKindPrices => 'Precios';

  @override
  String get historyKindDiscounts => 'Descuentos';

  @override
  String get historyKindTexts => 'Textos';

  @override
  String get historyKindVersions => 'Versiones';

  @override
  String get historyKindScreenshots => 'Capturas';

  @override
  String get historyOnlyFailed => 'Solo con fallos';

  @override
  String get historySearch => 'Buscar app o detalle';

  @override
  String get historyToday => 'Hoy';

  @override
  String get historyYesterday => 'Ayer';

  @override
  String get historyApplied => 'Aplicado';

  @override
  String get historyPartial => 'Parcial';

  @override
  String get historyFailedOutcome => 'Falló';

  @override
  String get historyNoMatches => 'Ningún envío coincide con el filtro.';

  @override
  String appsPendingDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count borradores sin aplicar',
      one: '1 borrador sin aplicar',
    );
    return '$_temp0';
  }

  @override
  String get appsUpToDate => 'Al día';

  @override
  String appsStoreNotLinked(String store) {
    return '$store: sin vincular';
  }

  @override
  String get accountWarning => 'Conectada, con un aviso';

  @override
  String get shotsSelEmpty => 'Vaciar ranura…';

  @override
  String get shotsSelEmptyTitle => '¿Vaciar una ranura?';

  @override
  String shotsSelEmptyBody(int count, String locales) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas',
      one: '1 idioma',
    );
    return 'Elige la ranura que se queda vacía en $_temp0 ($locales). Al aplicar se quitan de la tienda las imágenes que tenga. Puedes deshacerlo con «Dejar como en la tienda».';
  }

  @override
  String get shotsSelEmptyNothing =>
      'Esa ranura ya está vacía en la tienda en los idiomas seleccionados.';

  @override
  String get downloadFx => 'Descargar tipos actuales';

  @override
  String get downloadPlr => 'Descargar del Banco Mundial';

  @override
  String get downloadNeedsOwnTable =>
      'Para descargar tipos de cambio o índices, duplica esta PPP: la de fábrica no se edita.';

  @override
  String get rateSourcesAttribution =>
      'Fuentes públicas sin clave: tipos de cambio de ExchangeRate-API (exchangerate-api.com, una vez al día) e índice de nivel de precios del Banco Mundial (PA.NUS.GDP.PLI, CC BY 4.0). Lo descargado no se guarda hasta «Guardar como versión nueva».';

  @override
  String fxDownloaded(int count, String date, int missing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tipos de cambio descargados',
      one: '1 tipo de cambio descargado',
    );
    String _temp1 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '$missing monedas sin dato, se quedan como estaban',
      one: '1 moneda sin dato, se queda como estaba',
      zero: 'todas las monedas al día',
    );
    return '$_temp0 ($date) · $_temp1. Revisa y guarda como versión nueva.';
  }

  @override
  String plrDownloaded(int count, String year, int missing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count índices descargados',
      one: '1 índice descargado',
    );
    String _temp1 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '$missing países sin dato, se quedan como estaban',
      one: '1 país sin dato, se queda como estaba',
      zero: 'todos los países al día',
    );
    return '$_temp0 (datos de $year) · $_temp1. Revisa y guarda como versión nueva.';
  }

  @override
  String rateDownloadFailed(String error) {
    return 'No se pudo descargar: $error';
  }

  @override
  String coreGoogleBundleMissing(String path) {
    return 'No se puede leer el .aab: $path. Vuelve a elegirlo.';
  }

  @override
  String coreGoogleBundleChanged(String file) {
    return 'El .aab $file ha cambiado desde que lo elegiste. No se ha subido. Vuelve a elegirlo.';
  }

  @override
  String coreGoogleBundleUnreadable(String file) {
    return '$file no es un Android App Bundle (.aab) que Store Desk sepa leer.';
  }

  @override
  String get releaseGoogleTrack => 'Carril';

  @override
  String get releaseGoogleTrackHelp =>
      'La versión queda en borrador en este carril. La lanzas tú desde Play Console.';

  @override
  String get releaseBundleTitle => 'App bundle (.aab)';

  @override
  String get releaseBundleHelp =>
      'Opcional. Se sube al aplicar y su versionCode se añade a la versión. Sin .aab, elige un versionCode que ya esté en Google Play.';

  @override
  String get releaseBundlePick => 'Elegir .aab…';

  @override
  String get releaseBundleRemove => 'Quitar el .aab';

  @override
  String get releaseBundleReading => 'Leyendo el .aab…';

  @override
  String releaseBundleInfo(
      String file, String package, String code, String size) {
    return '$file · $package · versionCode $code · $size';
  }

  @override
  String releaseStepGoogleUpload(String file) {
    return 'Subir $file';
  }

  @override
  String releaseBlockAlreadyInTrack(String code) {
    return 'El versionCode $code ya está en este carril.';
  }

  @override
  String get releaseBlockNoTrack => 'Elige un carril de Google Play.';

  @override
  String releaseBlockBundleOtherPackage(String package) {
    return 'El .aab es de otra app ($package).';
  }

  @override
  String releaseBlockBundleAlreadyUploaded(String code) {
    return 'El versionCode $code ya está subido a Google Play: quita el .aab y elige ese versionCode.';
  }

  @override
  String releaseBlockBundleCodeNotInRelease(String code) {
    return 'El versionCode $code del .aab no está marcado en la versión.';
  }

  @override
  String get releaseSkipBundleCodeChanged =>
      'Google leyó otro versionCode en el .aab: no se ha cambiado nada.';

  @override
  String get help => 'Ayuda';

  @override
  String get helpShortcut => 'Ayuda (⌘?)';

  @override
  String get helpTitle => 'Ayuda';

  @override
  String get helpSubtitle => 'Cómo funciona Store Desk, paso a paso.';

  @override
  String get helpSearch => 'Buscar en la ayuda';

  @override
  String get helpNoMatches => 'Ningún tema coincide con la búsqueda.';

  @override
  String get helpLoadError => 'No se pudo abrir la guía.';

  @override
  String get helpTopics => 'Temas';

  @override
  String helpNext(String topic) {
    return 'Siguiente: $topic';
  }

  @override
  String get overviewNoStoreLinked =>
      'Esta app no está enlazada a ninguna tienda. Enlázala en Apps.';

  @override
  String get overviewNoAccount => 'Falta conectar la cuenta de esta tienda';

  @override
  String get coreNotMicrosoftCredentials =>
      'Faltan datos de la credencial de Microsoft (ID de inquilino, ID de cliente o clave secreta).';

  @override
  String get microsoftKeyHelp =>
      'En Partner Center, Configuración de la cuenta › Administración de usuarios › Aplicaciones de Microsoft Entra: añade una aplicación con el rol Manager y crea una clave. Copia aquí el ID de inquilino, el ID de cliente y la clave.';

  @override
  String get microsoftTenantId => 'ID de inquilino';

  @override
  String get microsoftClientId => 'ID de cliente';

  @override
  String get microsoftClientSecret => 'Clave secreta';

  @override
  String get microsoftSecretKept => 'Guardada. Déjala vacía para conservarla.';

  @override
  String get microsoftMissingFields =>
      'Escribe el ID de inquilino, el ID de cliente y la clave secreta.';

  @override
  String get connectMicrosoftToLink =>
      'Conecta Microsoft Store en Ajustes › Cuentas para enlazar la app.';

  @override
  String get appInPartnerCenter => 'App en Partner Center';

  @override
  String microsoftAppsError(String error) {
    return 'No se pudieron leer las apps de Partner Center: $error';
  }

  @override
  String get listingFieldMicrosoftDescription => 'Descripción';

  @override
  String get listingFieldMicrosoftShortDescription => 'Descripción corta';

  @override
  String get listingFieldMicrosoftFeatures => 'Características (una por línea)';

  @override
  String get listingFieldMicrosoftKeywords => 'Palabras clave (una por línea)';

  @override
  String get listingFieldMicrosoftReleaseNotes => 'Novedades de esta versión';

  @override
  String get listingStepCreateSubmission =>
      'Crear un envío en Partner Center (copia del último publicado)';

  @override
  String get listingStepUpdateSubmissionListing =>
      'Cambiar los textos del envío (sin enviarlo a certificación)';

  @override
  String get listingReasonNoMicrosoftApp =>
      'La app no está vinculada a Microsoft Store.';

  @override
  String get listingReasonNoMicrosoftReading =>
      'No se pudo leer Microsoft Store.';

  @override
  String get listingReasonMicrosoftNotPublished =>
      'La app aún no tiene ningún envío en Microsoft Store: el primero se hace desde Partner Center.';

  @override
  String listingReasonMicrosoftBusy(String status) {
    return 'Hay un envío de Microsoft Store en curso ($status): no se puede cambiar hasta que acabe.';
  }

  @override
  String listingTooManyLines(String detail) {
    return 'Demasiadas líneas ($detail)';
  }

  @override
  String listingLineTooLong(String detail) {
    return 'Línea demasiado larga: $detail';
  }

  @override
  String listingTooManyWords(String detail) {
    return 'Demasiadas palabras en total ($detail)';
  }

  @override
  String get listingMicrosoftPending =>
      'Los cambios van a un envío pendiente de Partner Center. No se envía a certificación: eso se hace desde Versiones o desde Partner Center.';

  @override
  String get listingMicrosoftNoTitle =>
      'El nombre de la app es uno de sus nombres reservados y se cambia en Partner Center.';

  @override
  String get msSubmissionTitle => 'Envío de Microsoft Store';

  @override
  String get msSubmissionNone => 'No hay ningún envío en curso.';

  @override
  String msSubmissionPending(String status) {
    return 'Envío en curso: $status';
  }

  @override
  String get msSubmissionPublished => 'Último publicado';

  @override
  String get msStatusDraft => 'sin enviar (se puede cambiar)';

  @override
  String get msStatusInReview => 'en certificación';

  @override
  String get msStatusPublishing => 'certificado, publicándose';

  @override
  String msStatusFailed(String status) {
    return 'falló ($status)';
  }

  @override
  String get msStatusPublished => 'publicado';

  @override
  String msPackages(String list) {
    return 'Paquetes: $list';
  }

  @override
  String get msNoPackages => 'Sin paquetes.';

  @override
  String get msUploadPackage => 'Subir paquete MSIX';

  @override
  String get msCommit => 'Enviar a certificación';

  @override
  String msCommitConfirmTitle(String app) {
    return '¿Enviar $app a certificación de Microsoft?';
  }

  @override
  String get msCommitConfirmBody =>
      'Microsoft certificará el envío en curso con todo lo que lleva (textos, precios y paquetes). La publicación es manual: cuando lo apruebe, no sale hasta que lo publiques en Partner Center.';

  @override
  String msUploadConfirmTitle(String file) {
    return '¿Subir $file a Microsoft Store?';
  }

  @override
  String get msUploadConfirmBody =>
      'Se añade al envío en curso (o a uno nuevo, copia del último publicado). No se envía a certificación.';

  @override
  String get msUploading => 'Subiendo el paquete…';

  @override
  String get msUploaded =>
      'Paquete subido al envío. Envíalo a certificación cuando esté listo.';

  @override
  String get msCommitted => 'Enviado a certificación.';

  @override
  String msHistoryUpload(String file) {
    return 'Paquete subido a Microsoft Store: $file';
  }

  @override
  String get msHistoryCommit =>
      'Microsoft Store: enviado a certificación (publicación manual)';

  @override
  String msHistoryName(String app) {
    return '$app · envío de Microsoft Store';
  }

  @override
  String msIssues(String list) {
    return 'Microsoft dice: $list';
  }

  @override
  String get icloudSyncTitle => 'Sincronizar claves con iCloud';

  @override
  String get icloudSyncOffHelp => 'Las claves están solo en este dispositivo.';

  @override
  String get icloudSyncOnHelp =>
      'Las claves están en el Llavero de iCloud y las usan tus otros dispositivos con esta opción activada.';

  @override
  String get icloudSyncOnTitle => '¿Sincronizar las claves con iCloud?';

  @override
  String get icloudSyncOnBody =>
      'Las claves de App Store Connect, Google Play, AdMob y Microsoft Store se guardarán en el Llavero de iCloud. Tus otros Mac, iPhone e iPad con el mismo Apple ID las usarán en cuanto activen también esta opción, con los mismos permisos.\n\nSi ya hay claves sincronizadas desde otro dispositivo, se usarán esas y se borrarán las de este.\n\nQuitar o cambiar una cuenta afectará a todos los dispositivos que sincronizan.\n\nSi quieres permisos distintos en el Mac y en el iPhone, crea cuentas distintas en cada tienda y deja esta opción desactivada.\n\nNecesitas el Llavero de iCloud activado (Ajustes › tu nombre › iCloud › Contraseñas y llavero). La clave del servidor MCP no se sincroniza.';

  @override
  String get icloudSyncOnConfirm => 'Sincronizar';

  @override
  String get icloudSyncOffTitle => '¿Dejar de sincronizar las claves?';

  @override
  String get icloudSyncOffBody =>
      'Las claves se guardarán solo en este dispositivo y se borrarán del Llavero de iCloud. Los otros dispositivos que las usaban dejarán de tenerlas y tendrás que enlazar allí las cuentas de nuevo.';

  @override
  String get icloudSyncOffConfirm => 'Dejar de sincronizar';

  @override
  String get icloudSyncFailed =>
      'No se pudo cambiar la sincronización. Las claves siguen como estaban.';

  @override
  String get accountChange => 'Cambiar';

  @override
  String get accountStats => 'Estadísticas del Resumen';

  @override
  String get accountStatsOn => 'Activadas';

  @override
  String get accountStatsOff => 'Sin configurar';

  @override
  String get accountStatsWarning => 'Con un aviso';

  @override
  String removeAccountTitle(String name) {
    return '¿Quitar la cuenta de $name?';
  }

  @override
  String get removeAccountBody =>
      'Se borrará su clave de este equipo, y también de tus otros dispositivos si sincronizas las claves con iCloud. Tus apps, borradores e historial se quedan. Para volver a conectarla tendrás que elegir la clave otra vez.';

  @override
  String get overviewAppTotals => 'Totales de la app';

  @override
  String get trendHideHint => 'Ocultar el gráfico';

  @override
  String get trendShowHint => 'Ver el gráfico';

  @override
  String get trendDownloads => 'Descargas';

  @override
  String get trendRevenue => 'Ingresos';

  @override
  String get trendGrouping => 'Separar el gráfico';

  @override
  String get trendTotal => 'Total';

  @override
  String get trendByStore => 'Por tienda';

  @override
  String get trendByApp => 'Por app';

  @override
  String get trendOthers => 'Otras';

  @override
  String get trendThisPeriod => 'Este periodo';

  @override
  String get trendPrevious => 'Periodo anterior';

  @override
  String get trendPartialPoint => 'faltan días';

  @override
  String get trendPartialNote =>
      'Línea discontinua: a ese tramo le faltan días.';

  @override
  String trendMoreChanges(int count) {
    return 'y $count más';
  }

  @override
  String trendSemantics(String metric, String range) {
    return 'Gráfico de $metric, $range. Usa las flechas para recorrerlo.';
  }

  @override
  String trendWeekOf(String from, String through) {
    return '$from – $through';
  }

  @override
  String get changesTitle => 'Cambios en este periodo';

  @override
  String get changesSubtitleDownloads =>
      'Descargas al día, 7 días antes y después';

  @override
  String get changesSubtitleRevenue =>
      'Ingresos al día, 7 días antes y después';

  @override
  String get changesSubtitleAds => 'Anuncios al día, 7 días antes y después';

  @override
  String get changesNote =>
      'La fecha es la del envío desde Store Desk y se comparan solo la app y las tiendas cambiadas. Otras cosas pueden mover la cifra a la vez.';

  @override
  String get changesEmpty =>
      'No has aplicado ningún cambio desde Store Desk en este periodo.';

  @override
  String get changesDate => 'Fecha';

  @override
  String get changesChange => 'Cambio';

  @override
  String get changesWhere => 'Dónde';

  @override
  String get changesBefore => 'Antes';

  @override
  String get changesAfter => 'Después';

  @override
  String get changesDifference => 'Diferencia';

  @override
  String get changesWaiting => 'Faltan días para comparar';

  @override
  String get changesNoData => 'Sin datos para comparar';

  @override
  String changesShowAll(int count) {
    return 'Ver los $count';
  }

  @override
  String changesCountries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count países',
      one: '1 país',
    );
    return '$_temp0';
  }

  @override
  String changesLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas',
      one: '1 idioma',
    );
    return '$_temp0';
  }

  @override
  String get navGames => 'Juegos';

  @override
  String get gamesAchievements => 'Logros';

  @override
  String get gamesLeaderboards => 'Leaderboards';

  @override
  String get gamesSets => 'Grupos de leaderboards';

  @override
  String get gamesIsGame => 'Es un juego (logros y leaderboards)';

  @override
  String get gamesPlayId => 'ID de proyecto de Play Games';

  @override
  String get gamesPlayIdHelp =>
      'Está en Play Console › Crecer › Servicios de juegos de Play › Configuración y gestión › Configuración. Solo números. La cuenta de servicio necesita permiso para editar los juegos.';

  @override
  String gamesNew(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'achievement': 'Nuevo logro',
        'leaderboard': 'Nuevo leaderboard',
        'set': 'Nuevo grupo',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesReorder => 'Reordenar en App Store';

  @override
  String gamesPendingItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
    );
    return '$_temp0';
  }

  @override
  String get gamesPendingNone => 'No hay cambios sin aplicar.';

  @override
  String get gamesDiscardTitle => '¿Descartar los cambios de Juegos?';

  @override
  String get gamesDiscardBody =>
      'Se pierde todo lo que no se ha aplicado, también los elementos nuevos.';

  @override
  String get gamesDiscardChanges => 'Descartar cambios';

  @override
  String get gamesDiscardNew => 'Eliminar del borrador';

  @override
  String get gamesAppleOff =>
      'Esta app no tiene Game Center configurado. Actívalo en App Store Connect y vuelve a leer.';

  @override
  String get gamesNoPlayId => 'Falta el ID de proyecto de Play Games.';

  @override
  String get gamesAddPlayId => 'Añadir ID';

  @override
  String get gamesOpenAccounts => 'Abrir Cuentas';

  @override
  String get gamesEmpty => 'Aún no hay ninguno.';

  @override
  String get gamesNoneHere => 'Ninguno con este filtro.';

  @override
  String gamesTotalPoints(int count, int points, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logros',
      one: '1 logro',
    );
    return '$_temp0, $points de $max puntos';
  }

  @override
  String gamesPoints(String points) {
    return '$points puntos';
  }

  @override
  String gamesFilter(String filter) {
    String _temp0 = intl.Intl.selectLogic(
      filter,
      {
        'all': 'Todos',
        'review': 'Por revisar',
        'changed': 'Con cambios',
        'archived': 'Archivados',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String gamesProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problemas',
      one: '1 problema',
    );
    return '$_temp0';
  }

  @override
  String gamesMissingLocales(String store, String locales) {
    return '$store: falta $locales';
  }

  @override
  String gamesDifferent(String fields) {
    return 'Distinto en cada tienda: $fields';
  }

  @override
  String gamesOnlyIn(String store) {
    return 'Solo en $store';
  }

  @override
  String get gamesInBoth => 'En las dos tiendas';

  @override
  String get gamesUntitled => 'Sin nombre';

  @override
  String get gamesStateNew => 'Nuevo';

  @override
  String get gamesArchived => 'Archivado';

  @override
  String gamesState(String state) {
    String _temp0 = intl.Intl.selectLogic(
      state,
      {
        'draft': 'Sin publicar',
        'live': 'Publicado',
        'liveChanged': 'Publicado, con cambios sin publicar',
        'readyForReview': 'En un borrador de revisión, sin enviar',
        'inReview': 'En revisión',
        'rejected': 'Rechazado',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesData => 'Datos';

  @override
  String get gamesYes => 'Sí';

  @override
  String get gamesNo => 'No';

  @override
  String gamesField(String field) {
    String _temp0 = intl.Intl.selectLogic(
      field,
      {
        'vendorId': 'ID',
        'referenceName': 'Nombre interno',
        'points': 'Puntos',
        'hidden': 'Oculto hasta conseguirlo',
        'repeatable': 'Se puede conseguir varias veces',
        'archived': 'Archivado',
        'incremental': 'Por pasos',
        'steps': 'Número de pasos',
        'formatter': 'Formato de la puntuación',
        'submission': 'Puntuación que cuenta',
        'sort': 'Orden de las puntuaciones',
        'scoreMin': 'Puntuación mínima',
        'scoreMax': 'Puntuación máxima',
        'visible': 'Visible para los jugadores',
        'recurrenceStart': 'Empieza (UTC)',
        'recurrenceDuration': 'Dura',
        'recurrenceRule': 'Se repite cada',
        'numberFormat': 'Formato de la puntuación',
        'decimals': 'Decimales',
        'currency': 'Moneda (código ISO)',
        'name': 'Nombre',
        'description': 'Descripción',
        'beforeEarned': 'Antes de conseguirlo',
        'earned': 'Al conseguirlo',
        'suffixSingular': 'Unidad en singular',
        'suffix': 'Unidad en plural',
        'formatterOverride': 'Formato en este idioma',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String gamesIssue(String issue, String limit) {
    String _temp0 = intl.Intl.selectLogic(
      issue,
      {
        'required': 'obligatorio',
        'badNumber': 'tiene que ser un número entero',
        'pointsRange': 'entre 1 y $limit',
        'pointsStep': 'tiene que ser múltiplo de 5',
        'tooLong': 'como mucho $limit caracteres',
        'badId':
            'solo letras sin acento, números, puntos, guiones y guiones bajos',
        'duplicateId': 'otro elemento ya usa este ID',
        'duplicateName': 'otro elemento ya se llama así',
        'noLocales': 'añade al menos un idioma',
        'stepsRange': 'tienen que ser 2 o más',
        'scoreRangeOne': 'pon la mínima y la máxima, o ninguna',
        'scoreRangeOrder': 'tiene que ser mayor que la mínima',
        'recurrencePartial': 'falta este dato',
        'recurrenceInvalid': 'no es válido; dura entre 5 minutos y 30 días',
        'recurrenceOverlap': 'dura más que el tiempo entre dos comienzos',
        'lockedField': 'ya no se puede cambiar',
        'imageMissing': 'el icono ya no está en la biblioteca',
        'imageFormat': 'el icono tiene que ser PNG o JPEG',
        'imageSize': 'el icono tiene que medir $limit × $limit píxeles',
        'inReview':
            'está en un envío a revisión: sus textos no se pueden cambiar ahora',
        'storeChanged': 'ha cambiado en la tienda desde que lo editaste',
        'gone': 'ya no está en la tienda',
        'notEnabled': 'la app no tiene juegos configurados en esta tienda',
        'tooMany': 'como mucho $limit',
        'totalPoints': 'entre todos, como mucho $limit puntos',
        'memberMissing':
            'un leaderboard del grupo todavía no existe en la tienda',
        'appliesWithoutReview':
            'Ya está publicado: esto puede cambiar para los jugadores sin pasar por revisión.',
        'scoreRangeDeletes':
            'Apple borra las puntuaciones que queden fuera del rango.',
        'noImage': 'falta el icono: Apple lo pide para enviarlo a revisión',
        'sharedItem': 'Lo comparten varias apps: el cambio les afecta a todas.',
        'newVersion': 'Se creará una versión nueva con todos sus idiomas.',
        'leaderboardWithoutSet':
            'Si usas grupos, todos los leaderboards tienen que estar en uno.',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String gamesOption(String option) {
    String _temp0 = intl.Intl.selectLogic(
      option,
      {
        'INTEGER': 'Número entero',
        'DECIMAL_POINT_1_PLACE': '1 decimal',
        'DECIMAL_POINT_2_PLACE': '2 decimales',
        'DECIMAL_POINT_3_PLACE': '3 decimales',
        'ELAPSED_TIME_MINUTE': 'Tiempo, hasta el minuto',
        'ELAPSED_TIME_SECOND': 'Tiempo, hasta el segundo',
        'ELAPSED_TIME_CENTISECOND': 'Tiempo, hasta la centésima',
        'MONEY_EURO': 'Euros',
        'MONEY_EURO_DECIMAL': 'Euros con céntimos',
        'MONEY_DOLLAR': 'Dólares',
        'MONEY_DOLLAR_DECIMAL': 'Dólares con céntimos',
        'MONEY_POUND': 'Libras',
        'MONEY_POUND_DECIMAL': 'Libras con céntimos',
        'MONEY_FRANC': 'Francos',
        'MONEY_FRANC_DECIMAL': 'Francos con céntimos',
        'MONEY_KRONER': 'Coronas',
        'MONEY_KRONER_DECIMAL': 'Coronas con céntimos',
        'MONEY_YEN': 'Yenes',
        'NUMERIC': 'Número',
        'TIME_DURATION': 'Tiempo',
        'CURRENCY': 'Moneda',
        'BEST_SCORE': 'La mejor',
        'MOST_RECENT_SCORE': 'La última',
        'desc': 'De mayor a menor',
        'asc': 'De menor a mayor',
        'minutes': 'minutos',
        'hours': 'horas',
        'days': 'días',
        'hourly': 'horas',
        'daily': 'días',
        'weekly': 'semanas',
        'monthly': 'meses',
        'other': '$option',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesLocked => 'Ya no se puede cambiar';

  @override
  String get gamesRecurring => 'Se repite';

  @override
  String get gamesRecurringHelp =>
      'Las puntuaciones empiezan de cero cada vez.';

  @override
  String get gamesIcon => 'Icono';

  @override
  String get gamesZipIcon => 'Icono para el ZIP de Play Console';

  @override
  String get gamesIconInStore => 'El de la tienda';

  @override
  String gamesIconNone(int size) {
    return 'PNG o JPEG de $size × $size';
  }

  @override
  String get gamesIconMissing => 'Apple lo pide para enviarlo a revisión';

  @override
  String get gamesIconPick => 'Elegir';

  @override
  String get gamesIconUndo => 'Quitar';

  @override
  String get gamesIconAll => 'Usar en todos los idiomas';

  @override
  String get gamesGoogleIconNote =>
      'Google no deja cambiarlo desde fuera: hazlo en Play Console.';

  @override
  String get gamesRemoveLocale => 'Quitar este idioma';

  @override
  String gamesCreateIn(String store) {
    return 'Crear también en $store';
  }

  @override
  String get gamesPair => 'Pareja en Google Play';

  @override
  String get gamesPairHelp => 'Solo sirve para verlos juntos en Store Desk.';

  @override
  String get gamesNoPair => 'Ninguna';

  @override
  String get gamesEditMembers => 'Elegir y ordenar leaderboards';

  @override
  String gamesOrderOf(String kind) {
    return 'Orden: $kind';
  }

  @override
  String gamesMembersOf(String name) {
    return 'Leaderboards de «$name»';
  }

  @override
  String gamesCreate(String name) {
    return 'Crear «$name»';
  }

  @override
  String gamesMoveUp(String name) {
    return 'Subir $name';
  }

  @override
  String gamesMoveDown(String name) {
    return 'Bajar $name';
  }

  @override
  String gamesConfirmTitle(String app) {
    return '¿Aplicar los cambios de Juegos de $app?';
  }

  @override
  String get gamesConfirmApple =>
      'App Store: los textos e iconos quedan preparados para revisión, sin enviarlos.';

  @override
  String get gamesConfirmGoogle =>
      'Google Play: los cambios quedan como borrador, sin publicar.';

  @override
  String get gamesSending => 'Enviando los cambios de Juegos';

  @override
  String gamesUnknown(String error) {
    return 'No se sabe si llegó: $error. Revisa la tienda antes de repetir.';
  }

  @override
  String gamesIconsLost(String locales) {
    return 'No se pudo copiar el icono de $locales a la versión nueva: vuelve a elegirlo.';
  }

  @override
  String get gamesNextApple =>
      'En App Store queda añadirlo a revisión y enviarlo. Los primeros logros o leaderboards de una app van junto a una versión de la app.';

  @override
  String get gamesNextGoogle =>
      'En Play Console queda publicar los cambios de Servicios de juegos de Play.';

  @override
  String get gamesDraftKept => 'Lo que no se aplicó sigue en el borrador.';

  @override
  String gamesHistoryName(String app) {
    return 'Juegos: $app';
  }

  @override
  String get gamesZip => 'ZIP de logros para Play Console';

  @override
  String get gamesZipIntro =>
      'Lleva los logros nuevos con sus iconos, que Google no deja enviar desde Store Desk. Impórtalo en Play Console › Crecer › Servicios de juegos de Play › Configuración y gestión › Logros. No los apliques además desde aquí: se crearían dos veces.';

  @override
  String get gamesZipLocale => 'Idioma por defecto del juego';

  @override
  String gamesZipReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logros listos',
      one: '1 logro listo',
      zero: 'Ningún logro listo',
    );
    return '$_temp0';
  }

  @override
  String get gamesZipNoIcon => 'sin icono';

  @override
  String gamesZipIssue(String issue) {
    String _temp0 = intl.Intl.selectLogic(
      issue,
      {
        'noDefaultLocale': 'falta el idioma por defecto',
        'comma': 'Google no admite comas ni saltos de línea en el archivo',
        'notReady': 'tiene datos por corregir',
        'iconSize': 'el icono tiene que medir 512 × 512',
        'iconTooBig': 'el icono pesa demasiado',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesZipSave => 'Guardar ZIP';

  @override
  String gamesZipSaved(String path) {
    return 'ZIP guardado: $path. Cuando lo importes, elimina esos logros del borrador.';
  }

  @override
  String get gamesSetsShort => 'Grupos';

  @override
  String get gamesFilterClear => 'Quitar el filtro';

  @override
  String gamesRejected(String store) {
    return '$store: rechazado';
  }

  @override
  String get gamesDataEdit => 'Cambiar';

  @override
  String get gamesDataDone => 'Listo';

  @override
  String get gamesPairMenu => 'Emparejar con Google Play…';

  @override
  String gamesLocaleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count idiomas',
      one: '1 idioma',
    );
    return '$_temp0';
  }

  @override
  String gamesLocalesFlagged(int count) {
    return '$count con avisos';
  }

  @override
  String get gamesSummaryShown => 'Visible desde el principio';

  @override
  String get gamesSummaryOnce => 'Una sola vez';

  @override
  String get gamesSummaryRepeats => 'Varias veces';

  @override
  String gamesSummarySteps(String steps) {
    return '$steps pasos';
  }

  @override
  String get gamesSetupTitle => 'Trae los logros que ya tienes';

  @override
  String get gamesSetupBody =>
      'Store Desk los lee de cada tienda. Nada cambia allí hasta que pulses Aplicar.';

  @override
  String gamesSetupRead(int achievements, int leaderboards) {
    String _temp0 = intl.Intl.pluralLogic(
      achievements,
      locale: localeName,
      other: '$achievements logros',
      one: '1 logro',
    );
    String _temp1 = intl.Intl.pluralLogic(
      leaderboards,
      locale: localeName,
      other: '$leaderboards leaderboards',
      one: '1 leaderboard',
    );
    return '$_temp0 y $_temp1 leídos';
  }

  @override
  String get gamesSetupAppleKey => 'Con la clave de API que ya usas.';

  @override
  String get gamesSetupSave => 'Traer logros';

  @override
  String get gamesChangePlayId => 'Cambiar ID';

  @override
  String gamesNoIconIn(String locale) {
    return 'Falta el icono en $locale';
  }

  @override
  String get gamesFileMenu => 'Importar logros de un archivo…';

  @override
  String get gamesFileTitle => 'Importar logros en App Store';

  @override
  String get gamesFileIntro =>
      'Crea y completa logros con un CSV que lleva una fila por logro e idioma. En los que ya existen solo entra lo que cambia, y una celda vacía no borra nada.';

  @override
  String get gamesFileIcons =>
      'Elige a la vez el CSV y los iconos (PNG o JPEG de 1024 × 1024), o un ZIP con todo.';

  @override
  String get gamesFileTemplate => 'Guardar una plantilla';

  @override
  String gamesFileTemplateSaved(String path) {
    return 'Plantilla guardada: $path';
  }

  @override
  String get gamesFilePick => 'Elegir archivos…';

  @override
  String get gamesFilePickOther => 'Elegir otros…';

  @override
  String gamesFileRefused(String reason, String detail) {
    String _temp0 = intl.Intl.selectLogic(
      reason,
      {
        'noCsv': 'Falta el CSV con los logros.',
        'manyCsv': 'Hay más de un CSV: $detail. Elige solo uno.',
        'badZip':
            'No se puede leer $detail: no es un ZIP válido o ocupa demasiado.',
        'tooBig': '$detail es demasiado grande.',
        'notUtf8': 'El CSV no está en UTF-8. Al guardarlo, elige «CSV UTF-8».',
        'empty': 'El CSV está vacío.',
        'missingColumns':
            'Faltan columnas en la primera fila: $detail. La plantilla las trae todas.',
        'badQuotes': 'Hay unas comillas sin cerrar en la línea $detail.',
        'other': '$detail',
      },
    );
    return '$_temp0';
  }

  @override
  String gamesFileFound(int count, int locales, int icons) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logros',
      one: '1 logro',
      zero: 'Nada que importar',
    );
    String _temp1 = intl.Intl.pluralLogic(
      locales,
      locale: localeName,
      other: '$locales idiomas',
      one: '1 idioma',
    );
    String _temp2 = intl.Intl.pluralLogic(
      icons,
      locale: localeName,
      other: '$icons iconos',
      one: '1 icono',
    );
    return '$_temp0 · $_temp1 · $_temp2';
  }

  @override
  String gamesFileLine(int line, String text) {
    return 'Línea $line: $text';
  }

  @override
  String gamesFileIssue(String issue, String detail) {
    String _temp0 = intl.Intl.selectLogic(
      issue,
      {
        'noAchievement': 'falta el ID o el nombre interno; no se importa',
        'badLocale':
            'App Store no tiene el idioma «$detail»; ese logro no se importa',
        'duplicateLocale': '$detail está repetido; ese logro no se importa',
        'badYesNo':
            'se esperaba «yes» o «no» ($detail); ese logro no se importa',
        'conflict':
            'no coincide con la fila de arriba ($detail); ese logro no se importa',
        'repeated':
            '«$detail» es el mismo logro que otro del archivo; solo cuenta el primero',
        'unchanged': '«$detail» ya está igual en App Store',
        'pending':
            '«$detail» ya tiene estos cambios en el borrador; falta aplicarlos',
        'locked': '«$detail» ya está publicado; sus puntos no cambian',
        'iconNotFound': 'no está el icono «$detail»; se importa sin él',
        'other': '$detail',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesFileNext =>
      'Se añaden al borrador. Después puedes revisarlos, simular y aplicar.';

  @override
  String gamesFileImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importar $count logros',
      one: 'Importar 1 logro',
    );
    return '$_temp0';
  }

  @override
  String gamesFileAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logros importados al borrador.',
      one: '1 logro importado al borrador.',
    );
    return '$_temp0';
  }

  @override
  String get gamesFileNew => 'nuevo';

  @override
  String get gamesFileUpdates => 'ya existe, se actualiza';

  @override
  String get gamesReviewMenu => 'Añadir a revisión en App Store…';

  @override
  String get gamesReviewTitle => 'Añadir a un borrador de revisión';

  @override
  String get gamesReviewIntro =>
      'Store Desk no lo envía: cuando esté todo, pulsa «Enviar a revisión» en App Store Connect. Mientras un elemento esté en el borrador, sus textos e iconos no se pueden cambiar.';

  @override
  String get gamesReviewTarget => 'Borrador';

  @override
  String gamesReviewExisting(String platform, String version, int count) {
    String _temp0 = intl.Intl.selectLogic(
      version,
      {
        'none': '',
        'other': ', con la versión $version',
      },
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
      zero: 'vacío',
    );
    return '$platform: el que ya hay$_temp0 · $_temp1';
  }

  @override
  String gamesReviewCreate(String platform) {
    return '$platform: uno nuevo';
  }

  @override
  String get gamesReviewAnyPlatform => 'Sin plataforma';

  @override
  String get gamesReviewFirst =>
      'Los primeros logros, leaderboards o grupos de una app tienen que ir con una versión de la app que use Game Center. Añade esa versión al mismo borrador en App Store Connect.';

  @override
  String gamesReviewAll(int count) {
    return 'Todos los que están listos ($count)';
  }

  @override
  String gamesReviewBlock(String block) {
    String _temp0 = intl.Intl.selectLogic(
      block,
      {
        'pending': 'Tiene cambios sin aplicar',
        'noLocales': 'No tiene ningún idioma',
        'noText': 'Le falta algún texto',
        'noIcon': 'Le falta algún icono',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String gamesReviewTooMany(int count) {
    return 'En este borrador caben $count más.';
  }

  @override
  String get gamesReviewRequests => 'Peticiones que se harán';

  @override
  String gamesReviewAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Añadir $count',
      one: 'Añadir 1',
      zero: 'Añadir',
    );
    return '$_temp0';
  }

  @override
  String get gamesReviewSending => 'Añadiendo al borrador de revisión';

  @override
  String get gamesReviewNothing =>
      'No hay nada que añadir: todo está publicado o ya está en un envío.';

  @override
  String gamesReviewDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos añadidos al borrador.',
      one: '1 elemento añadido al borrador.',
      zero: 'No se ha añadido nada.',
    );
    return '$_temp0';
  }

  @override
  String get gamesReviewNext =>
      'Falta enviarlo: en App Store Connect, abre el borrador y pulsa «Enviar a revisión».';

  @override
  String get gamesReviewNewDraft => 'Crear el borrador de revisión';

  @override
  String gamesReviewAdded(String name) {
    return 'Añadido a revisión: $name';
  }

  @override
  String get viewOnly => 'Modo consulta';

  @override
  String get viewOnlyHelp =>
      'Solo en este dispositivo: ves descargas, ingresos, precios y fichas, sin poder editarlos ni enviar nada a las tiendas. Usa las mismas claves.';

  @override
  String get viewOnlyEnableEditing => 'Activar edición';

  @override
  String get coreViewOnly =>
      'El modo consulta está activado: no se envía nada a las tiendas.';

  @override
  String get gamesDataView => 'Ver';

  @override
  String estimateNote(String value, String from, String through) {
    return 'Incluye ~$value estimadas con Firebase del $from al $through';
  }

  @override
  String estimateNoteDay(String value, String day) {
    return 'Incluye ~$value estimadas con Firebase del $day';
  }

  @override
  String estimateShort(String value) {
    return '~$value estimadas';
  }

  @override
  String estimateApps(int apps, int total) {
    return '$apps de $total apps';
  }

  @override
  String trendEstimatePoint(String value) {
    return '~$value (estimado)';
  }

  @override
  String get trendEstimateNote =>
      'Línea discontinua al final: descargas estimadas con Firebase.';

  @override
  String get firebaseEstimate => 'Estimación con Firebase';

  @override
  String get firebaseEstimateHelp =>
      'Estima las descargas de los días que Google Play y App Store aún no han publicado. Añade antes esta cuenta como lector en Google Analytics.';

  @override
  String firebaseEstimateOn(String apps) {
    return 'Activada en: $apps';
  }

  @override
  String get firebaseEstimateNoApps =>
      'Ninguna app coincide con las propiedades de Google Analytics que ve esta cuenta. Añádela como lector en la propiedad de cada proyecto de Firebase.';

  @override
  String get firebaseEstimateTurnOn => 'Activar';

  @override
  String get firebaseEstimateTurnOff => 'Desactivar';

  @override
  String get firebaseEstimateCheck => 'Volver a comprobar';

  @override
  String get firebaseEstimateCopyEmail => 'Copiar email';

  @override
  String get firebaseEstimateEmailCopied => 'Email copiado';

  @override
  String get navPages => 'Páginas';

  @override
  String get pagesTitle => 'Páginas personalizadas';

  @override
  String pagesCount(int count, int max) {
    return '$count de $max páginas';
  }

  @override
  String get pagesNew => 'Nueva página';

  @override
  String get pagesEmpty =>
      'Aún no hay páginas personalizadas. Cada una enseña textos y capturas propios desde su enlace, solo en App Store para iPhone y iPad.';

  @override
  String pagesPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return '$_temp0';
  }

  @override
  String pagesState(String state) {
    String _temp0 = intl.Intl.selectLogic(
      state,
      {
        'PREPARE_FOR_SUBMISSION': 'En preparación',
        'READY_FOR_REVIEW': 'En un borrador de envío',
        'WAITING_FOR_REVIEW': 'Esperando revisión',
        'IN_REVIEW': 'En revisión',
        'ACCEPTED': 'Aceptada',
        'APPROVED': 'Aprobada',
        'REPLACED_WITH_NEW_VERSION': 'Sustituida',
        'REJECTED': 'Rechazada',
        'live': 'Publicada',
        'hidden': 'Aprobada, oculta',
        'none': 'Sin versión',
        'other': 'Estado desconocido',
      },
    );
    return '$_temp0';
  }

  @override
  String pagesStateWithLive(String state) {
    return '$state · la anterior sigue publicada';
  }

  @override
  String get pagesCopyLink => 'Copiar enlace';

  @override
  String get pagesLinkCopied => 'Enlace copiado';

  @override
  String get pagesName => 'Nombre';

  @override
  String get pagesNameHelp => 'Solo lo ves tú en App Store Connect.';

  @override
  String get pagesPromo => 'Texto promocional';

  @override
  String get pagesShots => 'Capturas';

  @override
  String get pagesKeywords => 'Palabras clave';

  @override
  String get pagesKeywordsHelp =>
      'Al buscar estas palabras, App Store puede enseñar esta página en vez de la ficha normal. Usa cada palabra en una sola página.';

  @override
  String get pagesKeywordsAssign => 'Asignar palabras…';

  @override
  String get pagesKeywordsNone => 'Ninguna asignada.';

  @override
  String get pagesKeywordsUnavailable =>
      'App Store Connect no da ninguna palabra clave para este idioma. Salen de la versión aprobada de la app.';

  @override
  String get pagesDeepLink => 'Al abrir la app, ir a';

  @override
  String get pagesDeepLinkHelp =>
      'Enlace profundo de tu app (iOS 18 o posterior). Es el mismo en todos los idiomas. Vacío: la app se abre con normalidad.';

  @override
  String pagesLocked(String reason) {
    String _temp0 = intl.Intl.selectLogic(
      reason,
      {
        'approved':
            'Esta versión está aprobada. Para cambiar textos, capturas o enlace, prepara una versión nueva: la actual sigue a la vista, con la misma dirección, hasta que Apple apruebe la nueva.',
        'other':
            'Esta versión está en un envío a revisión. Sus textos, capturas y enlace no se pueden cambiar hasta que termine o la quites en App Store Connect.',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesNewVersion => 'Preparar versión nueva';

  @override
  String get pagesShow => 'Mostrar en App Store…';

  @override
  String get pagesHide => 'Ocultar en App Store…';

  @override
  String get pagesReview => 'Añadir a revisión en App Store…';

  @override
  String get pagesNoLocales => 'Esta página no tiene ningún idioma.';

  @override
  String get pagesDiscardTitle => '¿Descartar los cambios de Páginas?';

  @override
  String get pagesDiscardBody => 'Se pierde todo lo que no se ha aplicado.';

  @override
  String pagesConfirmTitle(String app) {
    return '¿Aplicar los cambios de Páginas de $app?';
  }

  @override
  String get pagesConfirmIntro =>
      'Los textos, las capturas y el enlace quedan preparados en App Store Connect, sin enviarlos a revisión.';

  @override
  String pagesLiveWarning(String what) {
    String _temp0 = intl.Intl.selectLogic(
      what,
      {
        'keywords':
            'Esta página está publicada: el cambio de palabras clave puede verse en App Store en cuanto se aplique, sin pasar por revisión.',
        'hide':
            'Quien abra el enlace de esta página dejará de verla. Afecta a anuncios y campañas que lo usen.',
        'show':
            'Esta página ya está aprobada: se verá en App Store en cuanto se aplique.',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesSending => 'Enviando los cambios de Páginas';

  @override
  String get pagesResultTitle => 'Resultado';

  @override
  String get pagesResultNext =>
      'Nada se ha enviado a revisión. Cuando la página esté lista, usa «⋯ › Añadir a revisión en App Store…».';

  @override
  String get pagesReviewNext =>
      'Falta enviarlo: en App Store Connect, abre el borrador y pulsa «Enviar a revisión».';

  @override
  String pagesHistoryName(String app) {
    return 'Páginas: $app';
  }

  @override
  String pagesStep(String step) {
    String _temp0 = intl.Intl.selectLogic(
      step,
      {
        'name': 'Nombre',
        'deepLink': 'Enlace al abrir la app',
        'locale': 'Idioma nuevo',
        'promo': 'Texto promocional',
        'addKeywords': 'Asignar palabras clave',
        'removeKeywords': 'Quitar palabras clave',
        'shots': 'Capturas',
        'create': 'Crear la página',
        'version': 'Versión nueva',
        'visible': 'Mostrar u ocultar',
        'reviewDraft': 'Crear el borrador de revisión',
        'review': 'Añadir a revisión',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String pagesBlock(String block) {
    String _temp0 = intl.Intl.selectLogic(
      block,
      {
        'gone': 'Esta página ya no está en App Store Connect.',
        'locked':
            'Esta versión no se puede cambiar: prepara una versión nueva.',
        'conflict':
            'La tienda cambió después de que empezaras a editar. Descarta el cambio y vuelve a hacerlo.',
        'emptyName': 'El nombre no puede estar vacío.',
        'tooLong': 'El texto pasa de 170 caracteres.',
        'badLink':
            'El enlace no es válido: tiene que empezar por un esquema, como https:// o miapp://.',
        'noLocale': 'La página no tiene este idioma.',
        'noImageId':
            'App Store no da la imagen original: añade estas capturas a mano.',
        'other': 'No se puede enviar.',
      },
    );
    return '$_temp0';
  }

  @override
  String pagesShotsChange(String before, String after) {
    return '$before ahora, $after después';
  }

  @override
  String pagesVisible(String visible) {
    String _temp0 = intl.Intl.selectLogic(
      visible,
      {
        'true': 'Mostrar',
        'other': 'Ocultar',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesCreateIntro =>
      'Se crea en App Store Connect en preparación: nadie la ve hasta que Apple la apruebe.';

  @override
  String get pagesCreateFrom => 'Empezar con';

  @override
  String get pagesFromBlank => 'Una página vacía';

  @override
  String pagesFromVersion(String version) {
    return 'La versión publicada de la app ($version)';
  }

  @override
  String pagesFromPage(String name) {
    return 'Otra página: $name';
  }

  @override
  String get pagesFirstLocale => 'Primer idioma';

  @override
  String get pagesNoPublished =>
      'Apple solo admite estas páginas en apps de iPhone o iPad ya publicadas, y esta no tiene ninguna versión publicada.';

  @override
  String pagesFull(int max) {
    return 'Ya tienes $max páginas, el máximo de Apple.';
  }

  @override
  String get pagesCreate => 'Crear página';

  @override
  String get pagesCreating => 'Creando la página…';

  @override
  String pagesVersionTitle(String name) {
    return '¿Preparar una versión nueva de $name?';
  }

  @override
  String get pagesVersionBody =>
      'Parte de lo publicado. La versión actual sigue a la vista hasta que Apple apruebe la nueva.';

  @override
  String get pagesVersionCompletes =>
      'Si App Store no copia los idiomas, capturas o palabras clave de la versión actual, Store Desk los añade.';

  @override
  String get pagesCreateCompletes =>
      'Si App Store no copia todos los idiomas, textos o capturas del punto de partida, Store Desk los añade. Las palabras clave no se copian.';

  @override
  String pagesHideTitle(String name) {
    return '¿Ocultar $name en App Store?';
  }

  @override
  String pagesShowTitle(String name) {
    return '¿Mostrar $name en App Store?';
  }

  @override
  String get pagesHiddenUntilApproved =>
      'La página se verá cuando Apple la apruebe.';

  @override
  String get pagesHideAction => 'Ocultar';

  @override
  String get pagesShowAction => 'Mostrar';

  @override
  String pagesReviewTitle(String name) {
    return 'Añadir $name a un borrador de revisión';
  }

  @override
  String get pagesReviewIntro =>
      'Store Desk no lo envía: cuando esté todo, pulsa «Enviar a revisión» en App Store Connect. Mientras esté en el borrador, sus textos, capturas y enlace no se pueden cambiar. Al aprobarla, Apple la publica sola.';

  @override
  String pagesReviewBlocked(String block) {
    String _temp0 = intl.Intl.selectLogic(
      block,
      {
        'pending':
            'Aplica o descarta antes los cambios de esta página: en el borrador ya no se podrían enviar.',
        'notReady': 'La última versión de esta página no está en preparación.',
        'other': 'Esta página no tiene ningún idioma.',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesReviewAdd => 'Añadir al borrador';

  @override
  String get pagesChanged =>
      'La página cambió en App Store Connect. No se ha enviado nada: vuelve a intentarlo.';

  @override
  String get pagesShotsLibrary => 'Elegir de la biblioteca…';

  @override
  String get pagesUnsentReason => 'No enviado';

  @override
  String get pagesKeywordsOk => 'Usar estas';

  @override
  String get pagesFewerSizes => 'Solo los tamaños habituales';

  @override
  String pagesShotsReplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Alguna de las $count capturas que hay ahora no está en la biblioteca: al aplicar se quitan todas y queda solo lo de este borrador.',
      one:
          'La captura que hay ahora no está en la biblioteca: al aplicar se quita y queda solo lo de este borrador.',
    );
    return '$_temp0';
  }
}
