// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appearance => 'Appearance';

  @override
  String get appearanceSaveError =>
      'Could not save appearance. Choose a theme to retry.';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageSaveError =>
      'Could not save the language. Choose one to retry.';

  @override
  String get expandSidebar => 'Expand sidebar';

  @override
  String get collapseSidebar => 'Collapse sidebar';

  @override
  String get noMatchingRegions => 'No regions match these filters.';

  @override
  String changedPrice(String value) {
    return 'Modified price: $value';
  }

  @override
  String get navApps => 'Apps';

  @override
  String get navHistory => 'History';

  @override
  String get navPricing => 'Pricing';

  @override
  String get navTexts => 'Texts';

  @override
  String get allApps => 'All apps';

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
  String get switchApp => 'Switch app';

  @override
  String get connected => 'Connected';

  @override
  String get notConnected => 'Not connected';

  @override
  String get accountFailing => 'Error';

  @override
  String storeConnectionTooltip(String store, String connected) {
    String _temp0 = intl.Intl.selectLogic(
      connected,
      {
        'true': 'connected',
        'other': 'not connected',
      },
    );
    return '$store: $_temp0';
  }

  @override
  String get openStoreAccounts => 'Open store accounts';

  @override
  String get settingsShortcut => 'Settings (⌘,)';

  @override
  String get settings => 'Settings';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutDescription =>
      'Prices, texts, screenshots and versions of your apps on the App Store and Google Play.';

  @override
  String get aboutCopyright => '© 2026 Mainel Studio. GPL-3.0 license.';

  @override
  String get about => 'About';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutSubtitle =>
      'Who makes Store Desk, its code and how to take part.';

  @override
  String get aboutOpenInBrowser => 'Open in browser';

  @override
  String get aboutStudioBody =>
      'Store Desk is made by Mainel Studio, an independent studio making mobile games and apps. It started as the tool for managing our own apps in the stores.';

  @override
  String get aboutSiteTitle => 'Mainel Studio website';

  @override
  String get aboutOpenSourceTitle => 'Open source';

  @override
  String get aboutOpenSourceBody =>
      'Store Desk is free software under the GPL-3.0 license: you can read the code, build it and change it.';

  @override
  String get aboutRepoTitle => 'Source code';

  @override
  String get aboutLicenseTitle => 'GPL-3.0 license';

  @override
  String get aboutLicenseSubtitle => 'What you can do with the code';

  @override
  String get aboutLicenses => 'Third-party licenses';

  @override
  String get aboutLicensesSubtitle => 'Packages and fonts Store Desk uses';

  @override
  String get aboutCommunityTitle => 'Bugs and community';

  @override
  String get aboutCommunityBody =>
      'When you report a bug, include the Store Desk version, your system and the steps to reproduce it. Don\'t share keys, service account JSON or real data from your apps.';

  @override
  String get aboutReportBug => 'Report a bug';

  @override
  String get aboutReportBugSubtitle => 'Open an issue on GitHub';

  @override
  String get aboutIssues => 'Open issues';

  @override
  String get aboutIssuesSubtitle => 'Check whether someone already reported it';

  @override
  String get aboutDiscussions => 'Community';

  @override
  String get aboutDiscussionsSubtitle =>
      'Questions, ideas and proposals on GitHub Discussions';

  @override
  String get aboutSecurity => 'Report a vulnerability';

  @override
  String get aboutSecuritySubtitle => 'Privately, never in a public issue';

  @override
  String get aboutContributeTitle => 'How to contribute';

  @override
  String get aboutContributeStep1 =>
      'Open an issue or a discussion to talk about the change before you code it.';

  @override
  String get aboutContributeStep2 =>
      'Fork the repository, create a branch and send a pull request with its tests.';

  @override
  String get aboutContributeStep3 =>
      'On your first pull request, sign the contributor agreement (CLA) the bot asks for.';

  @override
  String get aboutContributeAlso =>
      'Translating texts, improving the help or telling us what you miss also helps.';

  @override
  String get aboutContributeGuide => 'Contributing guide';

  @override
  String get aboutContributeGuideSubtitle =>
      'How to set up the project and run the tests';

  @override
  String get aboutThanksTitle => 'Thanks for using Store Desk';

  @override
  String get aboutThanksBody =>
      'If Store Desk saves you time, the best way to thank us is to try our games and apps and leave us a rating in the store.';

  @override
  String get aboutGames => 'Our games';

  @override
  String get aboutGamesSubtitle => 'Puzzle games for iOS and Android';

  @override
  String get aboutApps => 'Our apps';

  @override
  String get aboutAppsSubtitle => 'All Mainel Studio apps';

  @override
  String get kindApp => 'App';

  @override
  String get kindIap => 'Product';

  @override
  String get kindSubscription => 'Subscription';

  @override
  String get cancel => 'Cancel';

  @override
  String splitStoreTitle(String store) {
    return 'Split off $store';
  }

  @override
  String splitStoreBody(String rest, String store) {
    return 'You will end up with two apps: this one with $rest and a new one with $store. The $store base prices and drafts move to the new one.';
  }

  @override
  String splitStore(String store) {
    return 'Split off $store…';
  }

  @override
  String get split => 'Split';

  @override
  String removeAppTitle(String name) {
    return 'Remove «$name»';
  }

  @override
  String get removeAppBody =>
      'It disappears from Store Desk. The stores do not change and its history is kept. You can add it back when you fetch apps again.';

  @override
  String get remove => 'Remove';

  @override
  String get backToApps => 'Back to apps';

  @override
  String get iconsDifferChoose => 'Each store has a different icon · Choose';

  @override
  String get appActions => 'App actions';

  @override
  String get edit => 'Edit';

  @override
  String get chooseIcon => 'Choose icon…';

  @override
  String get refreshIcon => 'Refresh icon';

  @override
  String get mergeWithOther => 'Merge with an app from another store…';

  @override
  String get removeFromStoreDesk => 'Remove from Store Desk';

  @override
  String get differentSettings => 'Different settings';

  @override
  String mergeLosesSettingsBody(String other, String app) {
    return '«$other» has its own calculation settings. The ones from «$app» are kept and those from «$other» are lost. The base prices of both are kept.';
  }

  @override
  String get merge => 'Merge';

  @override
  String mergeAppTitle(String name) {
    return 'Merge «$name»';
  }

  @override
  String storeListError(String error) {
    return 'Could not read the store list: $error';
  }

  @override
  String get noAppsToMerge => 'There are no apps to merge.';

  @override
  String get alreadyInStoreDesk => 'already in Store Desk';

  @override
  String get newApp => 'New app';

  @override
  String get fetchApps => 'Fetch apps';

  @override
  String get noAppsConnected =>
      'No apps yet. Press «Fetch apps» to bring them from the stores.';

  @override
  String get noAppsDisconnected =>
      'No apps yet. Connect App Store Connect or Google Play in «Settings › Accounts» and fetch your apps.';

  @override
  String get historyTitle => 'Change history';

  @override
  String get historyEmpty => 'You have not applied any price changes yet.';

  @override
  String historyChanged(int count) {
    return '$count changed';
  }

  @override
  String historyFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count failed',
      one: '1 failed',
    );
    return '$_temp0';
  }

  @override
  String get historyUnknownOutcome => 'unknown outcome';

  @override
  String get discountRemoved => 'Discount removed';

  @override
  String get discountCreated => 'Discount created';

  @override
  String importStoreNotConnected(String store) {
    return '$store: not connected.';
  }

  @override
  String importStoreFetching(String store) {
    return '$store: fetching…';
  }

  @override
  String importStoreError(String store, String error) {
    return '$store: could not fetch the list. $error';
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
      'To list apps, Google requires the Google Play Developer Reporting API to be enabled in the service account\'s Google Cloud project, and that account must have access to the apps in Play Console. Meanwhile, you can add the package by hand.';

  @override
  String get importNoApps => 'No apps found.';

  @override
  String get addPackageManually => 'Add package by hand';

  @override
  String addCount(int count) {
    return 'Add ($count)';
  }

  @override
  String get alreadyInStoreDeskTitle => 'Already in Store Desk';

  @override
  String completesApp(String name) {
    return 'Completes «$name»';
  }

  @override
  String get sameAppBothStores => 'Same app in more than one store';

  @override
  String get separate => 'Separate';

  @override
  String iconOfApp(String name) {
    return 'Icon of «$name»';
  }

  @override
  String get iconChoiceBody =>
      'Each store has a different icon. Choose which one Store Desk uses.';

  @override
  String get useThisIcon => 'Use this icon';

  @override
  String get connectGoogleFirst =>
      'Connect Google Play first in Settings › Accounts.';

  @override
  String get checking => 'Checking…';

  @override
  String get accessOk => 'Access OK.';

  @override
  String noAccess(String error) {
    return 'No access: $error';
  }

  @override
  String get unnamed => 'Unnamed';

  @override
  String get editApp => 'Edit app';

  @override
  String get name => 'Name';

  @override
  String get connectAppleToLink =>
      'Connect App Store Connect in Settings › Accounts to link the iOS app.';

  @override
  String appleAppsError(String error) {
    return 'Could not read the Apple apps: $error';
  }

  @override
  String get appInAppStoreConnect => 'App in App Store Connect';

  @override
  String get notLinked => 'Not linked';

  @override
  String get androidPackage => 'Android package';

  @override
  String get androidPackageHelp =>
      'If «Fetch apps» cannot list the Google ones, type it here.';

  @override
  String get test => 'Test';

  @override
  String get pressAgainToDelete => 'Press again to delete';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String keychainError(String error) {
    return 'Could not read the keychain: $error';
  }

  @override
  String get keysInKeychain =>
      'Keys are stored in the macOS keychain, never in app files.';

  @override
  String get keysInIosKeychain =>
      'Keys are stored in this device\'s keychain, never in app files.';

  @override
  String get windowsCredentialsReadError =>
      'Could not read stored credentials.';

  @override
  String get windowsCredentialsStorage =>
      'Windows encrypts these keys for your user account.';

  @override
  String get credentialFileReadError =>
      'Could not open or read the credential file. If it is in iCloud, download it first (Finder › Download Now).';

  @override
  String get chooseP8FileError => 'Choose a .p8 file.';

  @override
  String get invalidGoogleCredentialFile =>
      'Choose a valid Google Play service account JSON file.';

  @override
  String get p8Key => '.p8 key';

  @override
  String get appleMissingFields =>
      'The Issuer ID, the Key ID or the .p8 file is missing.';

  @override
  String get testing => 'Testing…';

  @override
  String get connectedAndSaved => 'Connected and saved.';

  @override
  String notWorking(String error) {
    return 'Not working: $error';
  }

  @override
  String get appleKeyHelp =>
      'Users and Access › Integrations › App Store Connect API. Create a team key with the App Manager or Admin role and download the .p8.';

  @override
  String get changeP8 => 'Change .p8';

  @override
  String get chooseP8 => 'Choose .p8';

  @override
  String get testAndSave => 'Test and save';

  @override
  String connectedAs(String email) {
    return 'Connected as $email.';
  }

  @override
  String get googleKeyHelp =>
      'Create a service account in Google Cloud with the Google Play Android Developer API enabled, download its JSON key and invite it in Play Console (Users and permissions) with permission to manage products and prices.';

  @override
  String account(String email) {
    return 'Account: $email';
  }

  @override
  String get changeJson => 'Change JSON';

  @override
  String get chooseJsonAndSave => 'Choose JSON and save';

  @override
  String get accounts => 'Accounts';

  @override
  String get general => 'General';

  @override
  String get useStoreFx => 'Use each store\'s exchange rates';

  @override
  String get useStoreFxHelp =>
      'Apple: equivalents of its price points (taxes included). Google: its official conversion from US\$. When off, the PPP rates are used.';

  @override
  String get preserveSubscribers =>
      'Keep the price for current Apple subscribers';

  @override
  String get preserveSubscribersHelp =>
      'When off, decreases apply to everyone and increases ask for consent.';

  @override
  String get googleRegionsVersion => 'Google Play regions version';

  @override
  String get googleRegionsVersionHelp =>
      'regionsVersion.version. Change it if Google asks for a newer one.';

  @override
  String get plrTitle => 'Price level index by country';

  @override
  String get plrFormat => 'ISO;value, with the US = 1';

  @override
  String get fxTitle => 'Fallback exchange rates';

  @override
  String get fxFormat => 'CURRENCY;units per 1 US\$';

  @override
  String get backupCopied => 'Backup copied to the clipboard.';

  @override
  String get copyBackup => 'Copy backup';

  @override
  String get missingGoogleServiceAccount =>
      'The Google Play service account is missing.';

  @override
  String get cannotRemoveDiscount => 'The discount cannot be removed';

  @override
  String get close => 'Close';

  @override
  String removeDiscountAppleWhat(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regions return to the regular price.',
      one: '1 region returns to the regular price.',
    );
    return '$_temp0';
  }

  @override
  String removeDiscountGoogleWhat(String offer) {
    return 'Offer $offer is deactivated.';
  }

  @override
  String removeDiscountTitle(String store) {
    return 'Remove the discount on $store?';
  }

  @override
  String productOfApp(String product, String id, String app) {
    return 'Product: $product ($id) of $app.';
  }

  @override
  String discountPercentLine(String percent) {
    return 'Discount: $percent %.';
  }

  @override
  String periodLine(String period, String zone) {
    return 'Period: $period ($zone).';
  }

  @override
  String get withdraw => 'Remove';

  @override
  String get removingDiscount => 'Removing the discount…';

  @override
  String get removeOutcome => 'Removal result';

  @override
  String get forgetRecordTitle => 'Forget this record?';

  @override
  String forgetRecordBody(String period) {
    return 'Store Desk saved this discount ($period), but it is no longer in App Store Connect.';
  }

  @override
  String get forgetRecordLocalOnly =>
      'Only the local record is deleted; nothing is sent to the store.';

  @override
  String get forget => 'Forget';

  @override
  String forgetRecordError(String error) {
    return 'Could not forget the record: $error';
  }

  @override
  String get loadingDiscounts => 'Loading discounts…';

  @override
  String get cannotCreateWithoutReading =>
      'Discounts cannot be created without reading the existing ones.';

  @override
  String get hideDiscounts => 'Hide discounts';

  @override
  String get showDiscounts => 'Show discounts';

  @override
  String get discounts => 'Discounts';

  @override
  String get newDiscount => 'New discount';

  @override
  String discountsLoadError(String store, String error) {
    return 'Could not load the $store discounts: $error';
  }

  @override
  String get retry => 'Retry';

  @override
  String get noDiscounts => 'This product has no discounts.';

  @override
  String get statusScheduled => 'Scheduled';

  @override
  String get statusActive => 'Active';

  @override
  String get statusEnded => 'Ended';

  @override
  String get statusDraft => 'Draft';

  @override
  String get createdInConsole => 'created in the console';

  @override
  String periodUntil(String date) {
    return 'until $date';
  }

  @override
  String periodFrom(String date) {
    return 'from $date';
  }

  @override
  String get appleIapNotApproved =>
      'The Apple IAP is not approved: scheduled price changes require it.';

  @override
  String get discountAlreadyRunning =>
      'A discount is already scheduled or active: remove it or wait until it ends.';

  @override
  String get draftPercentOutOfRange =>
      'The percentage must be between 1 and 99.';

  @override
  String get draftEndBeforeStart =>
      'The last day cannot be before the first one.';

  @override
  String draftStartInPast(String zone) {
    return 'The first day cannot be before today ($zone).';
  }

  @override
  String get draftTooLong => 'The discount cannot last more than a year.';

  @override
  String get draftStartTooFar =>
      'The first day cannot be later than the end of next year.';

  @override
  String get draftAlreadyHasDiscount =>
      'The product already has a scheduled or active discount.';

  @override
  String get draftStartTooSoon =>
      'On the App Store the discount starts tomorrow at the earliest (Pacific time).';

  @override
  String googleOffersCheckFailed(String error) {
    return 'Could not check the Google Play offers. The discount was not sent. $error';
  }

  @override
  String get googleOffersChanged =>
      'The Google Play offers changed. Reload the product and review the discount.';

  @override
  String historySaveError(String error) {
    return 'Could not save the history: $error';
  }

  @override
  String outcomeDone(String store, int sent, int total) {
    return '$store: done ($sent of $total requests)';
  }

  @override
  String outcomeError(String store, int sent, int total) {
    return '$store: error ($sent of $total requests sent)';
  }

  @override
  String get localRecordWarning => 'Local record warning';

  @override
  String get historyWarning => 'History warning';

  @override
  String get missingAppleKey => 'The App Store Connect key is missing.';

  @override
  String storeReadError(String store, String error) {
    return 'Could not read $store: $error';
  }

  @override
  String get missingRegionsVersion =>
      'The Google Play regions version is missing: reload the prices.';

  @override
  String get revalidateInvalid =>
      'At the current time the discount is no longer valid: check the warnings. Nothing was sent.';

  @override
  String get revalidateChanged =>
      'At the current time the plan has changed: check the table or Simulate and press Apply again. Nothing was sent.';

  @override
  String get discountFirstDay => 'First day of the discount';

  @override
  String get lastDayIncluded => 'Last day (included)';

  @override
  String requestCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count requests',
      one: '1 request',
    );
    return '$_temp0';
  }

  @override
  String storeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stores',
      one: '1 store',
    );
    return '$_temp0';
  }

  @override
  String discountSimulationTitle(String requests, String stores) {
    return 'Simulation: $requests in $stores';
  }

  @override
  String get simulationNothingSent =>
      'Nothing has been sent. This is exactly what «Apply» would send.';

  @override
  String get requestsCopied => 'Requests copied';

  @override
  String get copy => 'Copy';

  @override
  String discountDaysLine(String start, String end, String zone) {
    return 'From $start to $end, both included, in $zone.';
  }

  @override
  String storeCountries(String store, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count countries',
      one: '1 country',
    );
    return '$store: $_temp0.';
  }

  @override
  String storeCountriesWithOption(String store, int count, String option) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count countries',
      one: '1 country',
    );
    return '$store: $_temp0 (purchase option $option).';
  }

  @override
  String flaggedRowsLine(int count) {
    return 'Rows with a warning ⚠: $count (real discount outside ±5 points or store minimum price).';
  }

  @override
  String get storesWrittenSeparately =>
      'The stores are written separately: if one fails, the other is not rolled back.';

  @override
  String applyDiscountTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stores',
      one: '1 store',
    );
    return 'Apply the discount in $_temp0?';
  }

  @override
  String get apply => 'Apply';

  @override
  String get applyingDiscount => 'Applying the discount…';

  @override
  String get discountOutcome => 'Discount result';

  @override
  String newDiscountTitle(String product) {
    return 'New discount · $product';
  }

  @override
  String get discountPercentLabel => 'Discount (%)';

  @override
  String get firstDay => 'First day';

  @override
  String get timeZoneHelp =>
      'Days are read in this time zone, the same for both stores.';

  @override
  String timeZone(String zone) {
    return 'Zone: $zone';
  }

  @override
  String get stores => 'Stores';

  @override
  String get readingOtherStore => 'Reading the other store…';

  @override
  String get chooseAtLeastOneStore => 'Choose at least one store.';

  @override
  String previewSummary(int rows, int flagged) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rows rows',
      one: '1 row',
    );
    return '$_temp0 · $flagged with a warning ⚠ (outside ±5 points or at the minimum price)';
  }

  @override
  String googlePurchaseOption(String option) {
    return 'Google Play · purchase option $option';
  }

  @override
  String get simulate => 'Simulate';

  @override
  String applyInStores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stores',
      one: '1 store',
    );
    return 'Apply in $_temp0';
  }

  @override
  String get purchaseOption => 'Purchase option';

  @override
  String get country => 'Country';

  @override
  String get regularPrice => 'Regular';

  @override
  String get discountedPrice => 'Discounted';

  @override
  String get realPercent => 'Actual';

  @override
  String get store => 'Store';

  @override
  String get storeMinimumPrice => 'store minimum price';

  @override
  String get outsideFivePoints => 'outside ±5 points';

  @override
  String get chooseProduct =>
      'Choose a product on the left to see and adjust its prices.';

  @override
  String get reloadProducts => 'Reload products';

  @override
  String get groupApp => 'App';

  @override
  String get groupProducts => 'Products';

  @override
  String get groupSubscriptions => 'Subscriptions';

  @override
  String get appFree => 'Free';

  @override
  String get appNoPrice => 'No price';

  @override
  String get googleAppPriceNote => 'The app price is managed in Play Console.';

  @override
  String get noProducts =>
      'No products. Check that the app has its Apple listing or its Android package linked.';

  @override
  String loadingAppPrices(int done, int total) {
    return 'Loading app prices: $done of $total regions';
  }

  @override
  String get appPricesPerCountry =>
      'The App Store gives app prices one country at a time.';

  @override
  String pricesLoadError(String error) {
    return 'Could not load the prices:\n$error';
  }

  @override
  String get reloadPrices => 'Reload prices';

  @override
  String get basePrice => 'Base price';

  @override
  String get basePriceUsd => 'Base price (US\$)';

  @override
  String get pppAdjustment => 'Purchasing power adjustment';

  @override
  String get minFactor => 'Min. factor';

  @override
  String get maxFactor => 'Max. factor';

  @override
  String get endingAuto => 'Automatic ending';

  @override
  String get endingAlways99 => 'Always .99';

  @override
  String get endingRound => 'Round';

  @override
  String get googleExtendedLimit => 'US\$10,000 limit';

  @override
  String get regionalPrices => 'Regional prices';

  @override
  String get searchCountryOrCurrency => 'Search country or currency';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get selectAll => 'All';

  @override
  String get selectNone => 'None';

  @override
  String simulateChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return 'Simulate $_temp0';
  }

  @override
  String applyChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return 'Apply $_temp0';
  }

  @override
  String get noteAppleSchedule =>
      'Apple: the full schedule is sent. Manual prices that are not selected are kept; automatic ones keep being calculated from the base region. The proposed prices are real Apple price points.';

  @override
  String get noteApplePreserve =>
      'Apple: current subscribers keep their price (can be changed in Settings).';

  @override
  String get noteAppleAll =>
      'Apple: the change will also affect current subscribers. Increases require their consent.';

  @override
  String get noteGoogleSubscription =>
      'Google: the new price applies to new subscribers. Current ones keep their price until you migrate the cohort from Play Console.';

  @override
  String get noteGoogleRegions =>
      'Google: only the regions the product already has configured are changed.';

  @override
  String csvSaved(String path) {
    return 'CSV saved: $path';
  }

  @override
  String csvSaveError(String error) {
    return 'Could not save the CSV: $error';
  }

  @override
  String get noRequestsToSend => 'There are no requests to send.';

  @override
  String get simulationWouldFail => 'Simulation: it could not be applied';

  @override
  String priceSimulationTitle(String requests, String store) {
    return 'Simulation: $requests to $store';
  }

  @override
  String get applyWouldFail =>
      'Apply would fail with this error. Nothing has been sent.';

  @override
  String fallbackFxList(String regions) {
    return 'Fallback exchange rate: $regions.';
  }

  @override
  String applyChangesTitle(int count, String store) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return 'Apply $_temp0 on $store?';
  }

  @override
  String keptDatedPrices(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regions',
      one: '1 region',
    );
    return 'Dated prices (discounts or scheduled changes) are kept in $_temp0: $list';
  }

  @override
  String get applyingChanges => 'Applying changes';

  @override
  String get reloadingPrices => 'Reloading prices…';

  @override
  String andMore(int count) {
    return ' and $count more';
  }

  @override
  String fallbackFxBanner(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count countries',
      one: '1 country',
    );
    return 'Fallback exchange rate in $_temp0 ($names): the store did not give its own. The PPP rate or the built-in one is used. Check those prices before applying.';
  }

  @override
  String get colPpp => 'PPP';

  @override
  String get colFactor => 'Factor';

  @override
  String get colCurrent => 'Current';

  @override
  String get colProposed => 'Proposed';

  @override
  String get colVsBase => 'vs base';

  @override
  String get noExchangeRate => 'No exchange rate';

  @override
  String get minimumShort => '(min.)';

  @override
  String coreHttpError(int status) {
    return 'HTTP error $status';
  }

  @override
  String get coreAppleNoBaseTerritory =>
      'Apple did not return the product\'s base region.';

  @override
  String coreAppleScheduleCheckFailed(String error) {
    return 'Could not check the Apple schedule. The change was not sent. $error';
  }

  @override
  String get coreAppleScheduleChanged =>
      'The Apple schedule changed. Reload the product and review the prices.';

  @override
  String coreBaseTerritoryMissingPrice(String territory) {
    return 'The base region ($territory) has no price.';
  }

  @override
  String get coreGoogleRepeatedAppsPage =>
      'Google Play repeated a page while listing apps.';

  @override
  String coreGoogleLegacyApiFailed(String error, String legacyError) {
    return '$error · legacy inappproducts API: $legacyError';
  }

  @override
  String coreGoogleOffersUnexpected(String field) {
    return 'Unexpected Google Play response while reading offers: $field';
  }

  @override
  String coreGoogleOffersMissingField(String field) {
    return 'Unexpected Google Play response while reading offers: $field is missing';
  }

  @override
  String get coreGoogleOffersRepeatedToken =>
      'Unexpected Google Play response while reading offers: repeated nextPageToken';

  @override
  String get coreNotServiceAccount =>
      'The JSON is not a service account (client_email or private_key is missing).';

  @override
  String get coreAdMobRelink =>
      'AdMob no longer accepts the link. Link AdMob again.';

  @override
  String coreKeychainSaveFailed(String error) {
    return 'Could not save to the keychain: $error';
  }

  @override
  String coreMissingCredentials(String store) {
    return 'Missing credentials for $store.';
  }

  @override
  String coreStoreUnavailable(String store) {
    return 'Could not query $store.';
  }

  @override
  String coreStoreUnavailableHttp(String store, int status) {
    return 'Could not query $store (HTTP $status).';
  }

  @override
  String corePlanKeptDated(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regions',
      one: '1 region',
    );
    return 'Dated prices are kept in $_temp0: $list';
  }

  @override
  String get corePlanNotSent => 'Will not be sent:';

  @override
  String get coreNoApplePricePoint => 'No Apple price point';

  @override
  String get coreDatedPrice =>
      'Has a dated price change (temporary or scheduled)';

  @override
  String get coreNoGoogleRegion => 'The region is not set up in this product';

  @override
  String coreDuplicateScheduleStart(String territory, String start) {
    return 'The schedule would have two prices for $territory with the same start ($start).';
  }

  @override
  String get coreAlreadyInEffect => 'already in effect';

  @override
  String get coreAppIsFree =>
      'The app is free: its price is not edited from Store Desk.';

  @override
  String get coreAppHasNoPrice =>
      'The app has no App Store price: it is not edited from Store Desk.';

  @override
  String coreBaseTerritoryNoPrice(String territory) {
    return 'The base region ($territory) has no price. Select it too.';
  }

  @override
  String get coreMissingAndroidPackage => 'The Android package is missing.';

  @override
  String get coreMissingAscKey => 'The App Store Connect key is missing.';

  @override
  String get coreMissingPlayAccount =>
      'The Google Play service account is missing.';

  @override
  String coreProgressSending(int count, String store) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count requests',
      one: '1 request',
    );
    return 'Sending $_temp0 to $store…';
  }

  @override
  String coreProgressSentOne(String country) {
    return '✓ $country';
  }

  @override
  String coreProgressSentMany(int count) {
    return '✓ $count prices';
  }

  @override
  String coreProgressFailedOne(String country, String error) {
    return '✗ $country: $error';
  }

  @override
  String coreProgressFailedMany(int count, String error) {
    return '✗ $count prices: $error';
  }

  @override
  String coreProgressDone(int ok) {
    String _temp0 = intl.Intl.pluralLogic(
      ok,
      locale: localeName,
      other: '$ok prices changed',
      one: '1 price changed',
    );
    return 'Done: $_temp0.';
  }

  @override
  String coreProgressDoneWithFailures(int ok, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      ok,
      locale: localeName,
      other: '$ok prices changed',
      one: '1 price changed',
    );
    return 'Done: $_temp0, $failed unchanged.';
  }

  @override
  String coreProgressError(String error) {
    return 'Error: $error';
  }

  @override
  String get coreDiscountConsoleCreated =>
      'Created outside Store Desk: remove it from App Store Connect.';

  @override
  String get coreDiscountScheduledChange =>
      'Price change scheduled outside Store Desk: Apple does not allow a discount while it exists.';

  @override
  String get coreDiscountStale =>
      'No longer in App Store Connect: it was created with Store Desk and changed or removed elsewhere.';

  @override
  String get coreDiscountEnded => 'This discount has already ended.';

  @override
  String get corePricePeriodEnded =>
      'Price period ended. Apple does not say whether it was a discount.';

  @override
  String get coreOfferEnded => 'This offer has already ended.';

  @override
  String get coreDiscountAppUnsupported =>
      'The app price does not support discounts in this version.';

  @override
  String get coreDiscountSubscriptionUnsupported =>
      'Subscriptions do not support discounts in this version.';

  @override
  String get coreDiscountLegacyUnsupported =>
      'Product from Google\'s legacy API: discounts are not supported.';

  @override
  String get coreDiscountNoCountries =>
      'There are no countries to apply the discount to.';

  @override
  String get coreMissingGooglePackage => 'The Google Play package is missing.';

  @override
  String get coreNoGooglePurchaseOption =>
      'The product has no Google purchase option.';

  @override
  String get coreMissingGoogleOffer => 'The Google offer is missing.';

  @override
  String coreDiscountBaseNoPrice(String territory) {
    return 'The base region ($territory) would have no price in the schedule.';
  }

  @override
  String get coreDiscountBadDates => 'Dates must be YYYY-MM-DD.';

  @override
  String get coreDiscountEndBeforeStart =>
      'The discount must end after it starts.';

  @override
  String get coreDiscountAlreadyDated =>
      'The product already has a dated price; remove it before creating another discount.';

  @override
  String coreDiscountNoApplePoint(String territory) {
    return '$territory: no Apple price point.';
  }

  @override
  String coreDiscountBaseNoNormal(String territory) {
    return 'The base region ($territory) has no regular price: it would have no price when the discount ends.';
  }

  @override
  String get coreDiscountGone =>
      'This discount is no longer in App Store Connect as Store Desk created it.';

  @override
  String coreDiscountChangedOutside(String list) {
    return 'Cannot remove: these regions changed outside Store Desk: $list. Remove it from App Store Connect.';
  }

  @override
  String coreOfferCreatedNotActivated(String error) {
    return 'The offer was created but not activated: $error';
  }

  @override
  String coreAppleUnknownOutcome(String error) {
    return '$error It is not known whether App Store Connect applied the change: check the product\'s prices.';
  }

  @override
  String coreOfferMaybeDeactivated(String error) {
    return '$error The offer may have been deactivated anyway: check the product\'s offers.';
  }

  @override
  String coreOfferMaybeCreated(String error) {
    return '$error The offer may have been created anyway: check the product\'s offers.';
  }

  @override
  String coreOfferCreatedMaybeActivated(String error) {
    return 'The offer was created; it is not known whether it was activated: $error Check the product\'s offers.';
  }

  @override
  String coreMissingStoreKey(String store) {
    return 'The $store key is missing.';
  }

  @override
  String coreDiscountRecordSaveFailed(String store, String error) {
    return 'The discount was applied in $store but the local record could not be saved: $error. Store Desk will not be able to remove it; remove it from App Store Connect.';
  }

  @override
  String coreDiscountRecordDeleteFailed(String store, String error) {
    return 'It was removed in $store but the local record could not be deleted: $error.';
  }

  @override
  String get pacificTimeZone => 'Pacific Time (US)';

  @override
  String get rateTables => 'PPP';

  @override
  String get rateTablesHelp =>
      'Purchasing power parity (PPP) indices and exchange rates. Each app uses the default PPP unless it picks another one in Prices.';

  @override
  String get builtInTableName => 'Built-in';

  @override
  String get builtInTableHelp =>
      'Factory values. Read-only: duplicate it to change it.';

  @override
  String get defaultTableBadge => 'Default';

  @override
  String tableVersionInfo(int version, String date) {
    return 'v$version · $date';
  }

  @override
  String get newRateTable => 'New PPP';

  @override
  String get newRateTableName => 'New PPP';

  @override
  String copyOfTable(String name) {
    return '$name (copy)';
  }

  @override
  String get duplicateTable => 'Duplicate';

  @override
  String get useAsDefault => 'Use as default';

  @override
  String get tableSource => 'Source';

  @override
  String get tableVersion => 'Version';

  @override
  String get saveNewVersion => 'Save as new version';

  @override
  String get importCsv => 'Import CSV…';

  @override
  String csvImported(int count, int ignored) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count values imported',
      one: '1 value imported',
    );
    String _temp1 = intl.Intl.pluralLogic(
      ignored,
      locale: localeName,
      other: '$ignored lines ignored',
      one: '1 line ignored',
      zero: 'no lines ignored',
    );
    return '$_temp0 · $_temp1.';
  }

  @override
  String versionSaved(int version) {
    return 'Saved version $version.';
  }

  @override
  String get noChangesToSave => 'No changes: no new version was created.';

  @override
  String get olderVersionNote =>
      'This is an older version. Saving it creates a new version with these values.';

  @override
  String deleteTableTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get deleteTableBody =>
      'All its versions are deleted. History keeps its name.';

  @override
  String deleteTableApps(String apps) {
    return 'These apps will switch to the default PPP: $apps.';
  }

  @override
  String get tableSaveError => 'The PPP could not be saved.';

  @override
  String get rateTableField => 'PPP';

  @override
  String tableFromSettings(String name) {
    return 'Settings ($name)';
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
      'Name and source saved; the values did not change.';

  @override
  String get farValuesTitle => 'Save values far from the factory ones?';

  @override
  String get farValuesBody =>
      'These indices are more than double or less than half the factory value, or these exchange rates more than triple or less than a third. It may be a typo or an inverted ratio.';

  @override
  String farValueLine(String code, String value, String factory) {
    return '$code: $value (factory $factory)';
  }

  @override
  String farValuesMore(int count) {
    return 'and $count more';
  }

  @override
  String get saveAnyway => 'Save anyway';

  @override
  String localDataUnreadable(String detail, String backup) {
    return 'The local data file could not be read ($detail). Store Desk starts empty; the file as it was is copied to $backup.';
  }

  @override
  String localDataSkipped(int count, String entries, String backup) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Skipped $count damaged entries',
      one: 'Skipped 1 damaged entry',
    );
    return '$_temp0 in the local data ($entries). The rest loaded; the file as it was is copied to $backup.';
  }

  @override
  String localDataLoadError(String error) {
    return 'The local data could not be read: $error. Nothing will be saved until the file can be read.';
  }

  @override
  String get listingReload => 'Reload';

  @override
  String get listingDraftMark => 'Draft';

  @override
  String get listingDiscardField => 'Discard this change';

  @override
  String get listingDiscardLocale => 'Discard language';

  @override
  String get listingDiscardAction => 'Discard';

  @override
  String listingDiscardLocaleTitle(String locale) {
    return 'Discard the changes for $locale?';
  }

  @override
  String listingDiscardLocaleBody(String store) {
    return 'This language\'s changes in $store go back to the store\'s text.';
  }

  @override
  String listingDiscardAppTitle(String app) {
    return 'Discard the whole draft of $app?';
  }

  @override
  String get listingDiscardAppBody =>
      'All unapplied changes in both stores go back to the store\'s text.';

  @override
  String get listingNotConnected => 'Account not connected';

  @override
  String get listingNotLinked => 'The app is not linked to this store';

  @override
  String listingStoreError(String store, String error) {
    return 'Could not read the $store listing: $error';
  }

  @override
  String listingCacheError(String error) {
    return 'Could not save the last Google Play read: $error. The texts shown are valid.';
  }

  @override
  String listingGoogleReadAt(String date) {
    return 'Read on $date';
  }

  @override
  String get listingGoogleNote =>
      'Reading Google Play opens and closes an edit; it can interrupt another open edit from the same account.';

  @override
  String get listingNoLocales => 'The store returned no languages.';

  @override
  String get listingReadOnly => 'Read-only';

  @override
  String get listingReadOnlyInfo =>
      'Name and subtitle are read-only: the app has no editable app information. They unlock when you prepare a new version.';

  @override
  String get listingReadOnlyVersion =>
      'Description, keywords and what\'s new are read-only: there is no editable version. They unlock when you prepare a new version.';

  @override
  String listingVersionShown(String version, String state, String editability) {
    return 'Version $version · $state · $editability';
  }

  @override
  String get listingEditable => 'Editable';

  @override
  String get listingPlatform => 'Platform';

  @override
  String listingOverLimit(String detail) {
    return 'Over the limit ($detail)';
  }

  @override
  String listingMissingRequired(String field) {
    return 'Required field missing: $field';
  }

  @override
  String listingDuplicateKeyword(String word) {
    return 'Repeated word: $word';
  }

  @override
  String listingKeywordInTitle(String word) {
    return 'The word «$word» is already in the name or subtitle';
  }

  @override
  String get listingSpaceAfterComma =>
      'There is a space next to a comma: the store counts it as a character';

  @override
  String listingSaveError(String error) {
    return 'Could not save the draft: $error';
  }

  @override
  String get listingFieldAppleName => 'Name';

  @override
  String get listingFieldAppleSubtitle => 'Subtitle';

  @override
  String get listingFieldAppleDescription => 'Description';

  @override
  String get listingFieldAppleKeywords => 'Keywords';

  @override
  String get listingFieldApplePromotionalText => 'Promotional text';

  @override
  String get listingWhatsNewInVersions =>
      'Written in Versions, when preparing the version.';

  @override
  String get listingWhatsNewEdit => 'Edit in Versions';

  @override
  String get listingWhatsNewEmpty => 'No release notes written.';

  @override
  String get versionsEditWhatsNew => 'Edit release notes';

  @override
  String get fieldResizeHint =>
      'Drag to change the height. Double-click to go back to automatic.';

  @override
  String get listingFieldAppleWhatsNew => 'What\'s new';

  @override
  String get listingFieldGoogleTitle => 'Title';

  @override
  String get listingFieldGoogleShortDescription => 'Short description';

  @override
  String get listingFieldGoogleFullDescription => 'Full description';

  @override
  String get listingNoChangesHint =>
      'No changes: there is nothing to simulate or apply.';

  @override
  String get listingAddLocale => 'Add language…';

  @override
  String get listingPrepareVersion => 'Prepare version';

  @override
  String get listingEditPendingVersion => 'Edit version';

  @override
  String get listingRemovePendingVersion => 'Remove version';

  @override
  String get listingNewLocaleMark => 'New language';

  @override
  String get listingStoreMenu => 'Store';

  @override
  String get listingStoreHasDraft => 'Has draft';

  @override
  String get listingStoreHasIssues => 'Has warnings';

  @override
  String get listingStoreReadFailed => 'Could not read';

  @override
  String listingLocaleIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count warnings',
      one: '1 warning',
    );
    return '$_temp0';
  }

  @override
  String listingVersionPending(String version) {
    return 'Version $version · will be created on apply · Editable';
  }

  @override
  String listingAddLocaleTitle(String store) {
    return 'Add a language to $store';
  }

  @override
  String get listingAddLocaleLabel => 'Language';

  @override
  String get listingAddLocaleCopy => 'Copy the texts from';

  @override
  String get listingAddLocaleCopyNone => 'Do not copy (empty)';

  @override
  String get listingAddLocaleNone => 'There are no languages left to add.';

  @override
  String get listingAddLocaleAction => 'Add';

  @override
  String get listingPrepareTitle => 'Prepare an App Store version';

  @override
  String get listingPrepareBody =>
      'It is created on apply, together with the draft changes. Store Desk only creates the version: choosing the build and submitting for review stays in App Store Connect.';

  @override
  String get listingPrepareField => 'Version number';

  @override
  String get listingPrepareAction => 'Prepare';

  @override
  String get listingSimulateTitle => 'Texts simulation';

  @override
  String get listingNothingToApplyTitle => 'Nothing to apply';

  @override
  String get listingNothingToSend => 'There are no changes to send.';

  @override
  String get listingPlanSend => 'Will be sent';

  @override
  String get listingPlanSkipped => 'Not included';

  @override
  String get listingPlanConflicts =>
      'Conflicts: the store changed after you started editing';

  @override
  String listingConflictBase(String value) {
    return 'Base: $value';
  }

  @override
  String listingConflictCurrent(String value) {
    return 'Store now: $value';
  }

  @override
  String listingConflictMine(String value) {
    return 'Mine: $value';
  }

  @override
  String get listingNoValue => '—';

  @override
  String listingStepCreateVersion(String version, String platform) {
    return 'Create version $version ($platform)';
  }

  @override
  String get listingStepCreateInfoLoc =>
      'Add a language to the app information';

  @override
  String get listingStepCreateVersionLoc => 'Add a language to the version';

  @override
  String get listingStepPatchInfoLoc => 'Changes to the app information';

  @override
  String get listingStepPatchVersionLoc => 'Changes to the version';

  @override
  String get listingStepInsertEdit => 'Open a Google Play edit';

  @override
  String get listingStepPutListing => 'Add a language to the listing';

  @override
  String get listingStepPatchListing => 'Changes to the listing';

  @override
  String get listingStepValidate => 'Validate the edit';

  @override
  String get listingStepCommit => 'Commit the edit (ERROR_IF_IN_REVIEW)';

  @override
  String listingConfirmTitle(String app) {
    return 'Apply the changes to $app';
  }

  @override
  String listingConfirmStores(String value) {
    return 'Stores: $value';
  }

  @override
  String listingConfirmLocales(String value) {
    return 'Languages: $value';
  }

  @override
  String listingConfirmFields(String value) {
    return 'Fields: $value';
  }

  @override
  String listingConfirmAddVersion(String version, String platform) {
    return 'Version $version ($platform) will be created';
  }

  @override
  String listingConfirmAddLocale(String locale, String store) {
    return 'Language $locale will be added to $store';
  }

  @override
  String get listingConfirmGoogleWarning =>
      'Google Play: applying sends the changes for review. With managed publishing on (Play Console › Publishing overview), nothing goes live until you press «Publish»; otherwise changes go live once Google approves them. If a submission is in review, Google rejects the commit and nothing changes. Reading and applying open an edit and can invalidate another open edit made with the same service account (for example, a CI upload).';

  @override
  String get listingConfirmOnlyVersion =>
      'Only the version will be created: no App Store text will be sent (they clash with the store or cannot be sent). Those texts stay as a draft.';

  @override
  String get listingConfirmNote =>
      'The store is read again right before sending: if something changed, that change is not sent.';

  @override
  String get listingReading => 'Reading the stores…';

  @override
  String get listingApplying => 'Applying the changes…';

  @override
  String get listingStoreChangedAgain =>
      'The store changed again after the confirmation and the list is no longer the one you saw. Nothing was sent: simulate again.';

  @override
  String get listingResultTitle => 'Apply result';

  @override
  String get listingStatusApplied => 'Applied';

  @override
  String listingStatusFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get listingStatusConflict => 'Conflict: the store changed this text';

  @override
  String listingStatusSkipped(String reason) {
    return 'Not sent: $reason';
  }

  @override
  String listingResultVersionRow(String store, String version, String status) {
    return '$store · Version $version: $status';
  }

  @override
  String listingResultRereadError(String error) {
    return 'App Store could not be read again after creating the version: $error. Whatever depended on that read was not sent.';
  }

  @override
  String listingResultCleanupError(String error) {
    return 'The Google Play edit could not be deleted: $error. An uncommitted edit expires on its own.';
  }

  @override
  String get listingResultCommitUnknown =>
      'Google Play did not confirm the commit: it is not known whether the texts changed. The edit was not deleted. Check Play Console before repeating.';

  @override
  String get listingResultDraftNote =>
      'What was applied is no longer a draft; the rest stays as a draft.';

  @override
  String listingHistoryName(String app) {
    return '$app · Texts';
  }

  @override
  String get listingHistoryUnknown => 'Unknown outcome';

  @override
  String listingHistoryVersion(String version) {
    return 'Version $version';
  }

  @override
  String get listingReasonNoAppleApp => 'The app is not linked to App Store.';

  @override
  String get listingReasonNoAppleReading => 'App Store could not be read.';

  @override
  String get listingReasonNoGoogleApp =>
      'The app is not linked to Google Play.';

  @override
  String get listingReasonNoGoogleReading => 'Google Play could not be read.';

  @override
  String get listingReasonUnknownLocale =>
      'The language does not exist in the store.';

  @override
  String get listingReasonNoLocalizationId =>
      'The store did not return this language\'s identifier.';

  @override
  String listingReasonPlatformMismatch(String platform) {
    return 'It belongs to another platform ($platform).';
  }

  @override
  String get listingReasonLockedInfo =>
      'Read only: there is no editable app information.';

  @override
  String get listingReasonLockedVersion =>
      'Read only: there is no editable version.';

  @override
  String get listingReasonLocked => 'Read only.';

  @override
  String listingReasonNewLocaleIncomplete(String fields) {
    return 'Incomplete new language: $fields missing.';
  }

  @override
  String get listingReasonNewLocaleNoTarget =>
      'A new App Store language needs an editable version or a prepared version.';

  @override
  String get listingReasonUnresolvedPlaceholder =>
      'It depends on a value that only exists after an earlier step, and that value is missing.';

  @override
  String get listingReasonCreateVersionFailed =>
      'The version could not be created.';

  @override
  String listingReasonRereadFailed(String error) {
    return 'App Store could not be read again after creating the version: $error';
  }

  @override
  String get listingReasonNoEditableInfo =>
      'App Store did not return editable app information for the new version.';

  @override
  String get listingReasonTargetChanged =>
      'The target in the store changed: it is no longer the editable one.';

  @override
  String get listingReasonStoreChanged =>
      'The store changed this text since the last read.';

  @override
  String get listingReasonLocaleInfoNotCreated =>
      'The language was not created in the app information, so it is not created in the version.';

  @override
  String get listingReasonGoogleEditFailed =>
      'Another Google Play step failed: the edit is discarded and nothing is applied.';

  @override
  String get listingReasonEditDiscarded =>
      'Google Play rejected the set: the edit was discarded and nothing was applied.';

  @override
  String get listingReasonCommitOutcomeUnknown =>
      'unknown outcome: Google Play did not confirm the commit.';

  @override
  String get navOverview => 'Overview';

  @override
  String get overviewRefresh => 'Refresh';

  @override
  String get overviewRefreshing => 'Refreshing…';

  @override
  String get overviewLoading => 'Loading the overview…';

  @override
  String get overviewDownloads => 'Downloads (30 days)';

  @override
  String get overviewRevenue => 'Revenue (30 days)';

  @override
  String get overviewRating => 'Rating';

  @override
  String get overviewPublished => 'Published';

  @override
  String get overviewNotPublished => 'Not published';

  @override
  String get overviewNotLinked => 'Not linked';

  @override
  String get overviewStatusUnknown => 'Status unknown';

  @override
  String get overviewNoRatings => 'No ratings';

  @override
  String get overviewMissingVendor => 'Vendor number missing';

  @override
  String get overviewMissingBucket => 'Reports bucket ID missing';

  @override
  String get overviewNoPermission => 'No access to reports';

  @override
  String get overviewOpenAccounts => 'Settings › Accounts';

  @override
  String get overviewOld => 'old';

  @override
  String overviewDataUntil(String date) {
    return 'Data up to $date';
  }

  @override
  String get overviewNoData => 'No data in the period';

  @override
  String overviewUpdatedAt(String time) {
    return 'Updated: $time';
  }

  @override
  String overviewUnconverted(String amounts) {
    return 'Not converted, exchange rate missing: $amounts';
  }

  @override
  String overviewRefreshFailed(String error) {
    return 'Could not refresh: $error';
  }

  @override
  String get reportsVendorNumber => 'Vendor number';

  @override
  String get reportsVendorHelp =>
      'For Overview downloads and revenue. Find it in App Store Connect › Payments and Financial Reports.';

  @override
  String get reportsBucket => 'Reports bucket';

  @override
  String get reportsBucketHelp =>
      'For Overview downloads, revenue and rating. In Play Console › Download reports, «Copy Cloud Storage URI» (gs://pubsite_prod_…).';

  @override
  String get reportsCheck => 'Save and check';

  @override
  String get reportsOk => 'Saved. Access works.';

  @override
  String get reportsNoRecent =>
      'Saved, but there are no reports in the last 7 days: check the vendor number.';

  @override
  String get reportsNoPermission =>
      'Saved, but the key has no access to reports.';

  @override
  String get reportsSavedNoAccount => 'Saved. Connect the account to check it.';

  @override
  String get reportsCleared => 'Removed.';

  @override
  String reportsSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String reportsCheckFailed(String error) {
    return 'Saved, but the store answered: $error';
  }

  @override
  String get reportsVendorInvalid =>
      'Not saved: the vendor number is digits only.';

  @override
  String get reportsBucketInvalid =>
      'Not saved: the bucket ID starts with pubsite_prod_ and has only letters, digits and _.';

  @override
  String get overviewRefreshAll => 'Refresh all';

  @override
  String overviewOpenApp(String name) {
    return 'Open $name';
  }

  @override
  String overviewRatingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ratings',
      one: '1 rating',
    );
    return '$_temp0';
  }

  @override
  String get overviewUnavailable => 'Not available';

  @override
  String get overviewNotLinkedHint => 'This app is not linked to this store.';

  @override
  String get demoMode => 'Demo mode';

  @override
  String get demoModeHelp =>
      'Explore sample data with store publishing disabled.';

  @override
  String get demoAccountsUnavailable =>
      'Demo mode: these accounts are simulated and changes are not saved. Turn off demo mode in General to manage your real accounts.';

  @override
  String get portfolioTotals => 'Totals across apps';

  @override
  String get portfolioPeriod => 'Date range';

  @override
  String get portfolioWeek => '7 days';

  @override
  String get portfolioMonth => '30 days';

  @override
  String get portfolioQuarter => '90 days';

  @override
  String get portfolioYear => '1 year';

  @override
  String get portfolioAll => 'All';

  @override
  String get portfolioHistory => 'Available history';

  @override
  String get portfolioDownloads => 'Downloads and installs';

  @override
  String get portfolioRevenue => 'Estimated gross revenue';

  @override
  String get portfolioPartial => 'Partial data';

  @override
  String get changeStableSemantics => 'Stable on the previous period';

  @override
  String changeUpSemantics(String value) {
    return 'Up $value on the previous period';
  }

  @override
  String changeDownSemantics(String value) {
    return 'Down $value on the previous period';
  }

  @override
  String get reportCopyClear => 'Delete local copy';

  @override
  String get reportCopyClearTitle => 'Delete the local copy of reports?';

  @override
  String get reportCopyClearBody =>
      'Store Desk will download this account\'s reports again when it needs them. Reports the store no longer keeps (Apple daily reports older than a year) cannot be recovered.';

  @override
  String get reportCopyCleared => 'Local copy of reports deleted.';

  @override
  String get reportCopyTitle => 'Local copy of reports';

  @override
  String get reportCopyHelp =>
      'Reports already downloaded for this account are kept on this device; only missing ones are requested.';

  @override
  String get admobTitle => 'AdMob';

  @override
  String get admobHelp =>
      'Ad earnings from your apps. Read-only, with your Google account.';

  @override
  String admobPublisher(Object id) {
    return 'Publisher account: $id';
  }

  @override
  String get admobNever => 'Never';

  @override
  String admobLastUpdate(Object when) {
    return 'Last update: $when';
  }

  @override
  String get admobLink => 'Link AdMob';

  @override
  String get admobWaitingGoogle => 'Waiting for Google…';

  @override
  String get admobImportFromMac => 'Import from Mac';

  @override
  String get admobUpdate => 'Update';

  @override
  String get admobExportRow => 'Use on iPhone';

  @override
  String get admobExportHelp =>
      'Saves a file for «Import from Mac» on the iPhone.';

  @override
  String get admobExport => 'Export';

  @override
  String get admobExportTitle => 'Export the AdMob credential?';

  @override
  String get admobExportBody =>
      'The unencrypted file gives read access to your AdMob account. Do not leave it in a shared folder. Move it to the iPhone (AirDrop or iCloud Drive), import it in Settings → Accounts → AdMob and delete it afterwards.';

  @override
  String admobExported(String path) {
    return 'Saved to $path. Delete it once you have imported it on the iPhone.';
  }

  @override
  String admobExportFailed(String error) {
    return 'Could not export: $error';
  }

  @override
  String get admobUnlink => 'Unlink';

  @override
  String get admobUnlinkTitle => 'Unlink AdMob?';

  @override
  String get admobUnlinkBody =>
      'The credential is removed from this device. Earnings already saved are kept.';

  @override
  String get admobNoClient =>
      'This build does not include the AdMob OAuth client settings.';

  @override
  String get admobRelink =>
      'Link AdMob again: the authorization no longer works. Saved data stays here.';

  @override
  String admobLinkFailed(Object error) {
    return 'Could not link AdMob: $error';
  }

  @override
  String get admobNoMacCredential => 'There is no AdMob credential on the Mac.';

  @override
  String admobUpdateFailed(Object error) {
    return 'Could not update AdMob: $error';
  }

  @override
  String get admobNoLinkedApps => 'There are no AdMob apps in the history yet.';

  @override
  String admobAutoMatch(Object app) {
    return 'Matched automatically to $app';
  }

  @override
  String get admobNoLink => 'Not linked';

  @override
  String get admobIgnoreApp => 'Ignore this app';

  @override
  String get admobIgnored => 'Ignored';

  @override
  String admobUnassignedBanner(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count AdMob apps not assigned',
      one: '1 AdMob app not assigned',
    );
    return '$_temp0';
  }

  @override
  String get admobAssign => 'Assign';

  @override
  String get admobAssociateTitle => 'Link AdMob apps';

  @override
  String get admobAssociate => 'Link apps';

  @override
  String get admobSales => 'Sales';

  @override
  String get admobAds => 'Ads';

  @override
  String get admobSalesAndAds => 'Sales + ads';

  @override
  String get admobEstimated => 'estimated';

  @override
  String get navVersions => 'Versions';

  @override
  String get navScreenshots => 'Screenshots & images';

  @override
  String get navListing => 'Listing';

  @override
  String get screenshotsSubtitle =>
      'Screenshots and promotional images of the listing, by store and language.';

  @override
  String get versionsReload => 'Refresh';

  @override
  String get versionsEmpty => 'This app has no versions in the stores yet.';

  @override
  String versionsStoreError(String store, String error) {
    return 'Could not read the $store versions: $error';
  }

  @override
  String versionsCacheError(String error) {
    return 'Could not save the last Google Play read: $error. The versions shown are valid.';
  }

  @override
  String get versionsPlatformAll => 'All';

  @override
  String versionsBuild(String build) {
    return 'Build $build';
  }

  @override
  String versionsCodes(String codes) {
    return 'Code $codes';
  }

  @override
  String versionsRollout(int percent) {
    return '$percent%';
  }

  @override
  String versionsPhasedDay(int day) {
    return 'day $day of 7';
  }

  @override
  String get versionsReleaseManual => 'Manual release';

  @override
  String get versionsReleaseAfterApproval => 'After approval';

  @override
  String get versionsReleaseScheduled => 'Scheduled';

  @override
  String versionsNotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notes in $count languages',
      one: 'Notes in 1 language',
    );
    return '$_temp0';
  }

  @override
  String get versionsNoName => 'No name';

  @override
  String get versionsStatusDraft => 'Preparing';

  @override
  String get versionsStatusInReview => 'In review';

  @override
  String get versionsStatusRejected => 'Rejected';

  @override
  String get versionsStatusReadyToRelease => 'Ready to release';

  @override
  String get versionsStatusReleasing => 'Rolling out';

  @override
  String get versionsStatusPaused => 'Paused';

  @override
  String get versionsStatusReleased => 'Released';

  @override
  String get versionsStatusReplaced => 'Replaced';

  @override
  String get versionsTrackProduction => 'Production';

  @override
  String get versionsTrackBeta => 'Open testing';

  @override
  String get versionsTrackAlpha => 'Closed testing';

  @override
  String get versionsTrackInternal => 'Internal testing';

  @override
  String get versionsScopeVersion => 'Per version';

  @override
  String get versionsScopeNone => 'Does not exist';

  @override
  String releaseTitle(String app) {
    return 'Prepare a version of $app';
  }

  @override
  String get releaseIntro =>
      'Prepares the version in the stores without submitting it for review or releasing it. What you type is saved on this Mac until Apply.';

  @override
  String get releaseBack => 'Back to Versions';

  @override
  String get releaseVersionLabel => 'Version number';

  @override
  String get releaseAppleToggle => 'Prepare on the App Store';

  @override
  String get releaseGoogleToggle => 'Prepare on Google Play';

  @override
  String get releasePlatform => 'Platform';

  @override
  String get releaseBuild => 'Build';

  @override
  String get releaseBuildNone => 'Not chosen';

  @override
  String releaseBuildEmpty(String version) {
    return 'There are no processed builds of $version. Upload it with Xcode or Transporter and come back.';
  }

  @override
  String releaseBuildError(String error) {
    return 'Could not read the builds: $error';
  }

  @override
  String get releaseType => 'Release';

  @override
  String get releaseKeep => 'Leave as is';

  @override
  String get releaseTypeManual => 'Manual';

  @override
  String get releaseTypeAfterApproval => 'When approved';

  @override
  String get releaseTypeScheduled => 'Scheduled';

  @override
  String get releasePickDate => 'Pick a date';

  @override
  String get releasePhased => '7-day phased release';

  @override
  String get releasePhasedOn => 'Turn on';

  @override
  String get releasePhasedOff => 'Turn off';

  @override
  String get releaseVersionCodes => 'Version codes';

  @override
  String get releaseVersionCodesHint => 'Comma separated';

  @override
  String get releaseGoogleName => 'Release name';

  @override
  String get releaseNotesTitle => 'What\'s new';

  @override
  String get releaseCopyFromApple => 'Copy from App Store';

  @override
  String get releaseNoLocales =>
      'No languages yet: open Texts to read the Google Play or App Store listing.';

  @override
  String get releaseDiscard => 'Discard draft';

  @override
  String get releaseDiscardTitle => 'Discard the version draft?';

  @override
  String get releaseDiscardBody =>
      'What you prepared on this Mac is deleted. The App Store what\'s new stays in Texts. Nothing is sent to the stores.';

  @override
  String get releaseReading => 'Reading the stores…';

  @override
  String get releaseApplying => 'Preparing the version…';

  @override
  String get releaseSimulateTitle => 'Simulation';

  @override
  String get releaseNothing => 'There is nothing to prepare.';

  @override
  String get releaseBlocked => 'It cannot be applied until this is fixed:';

  @override
  String get releaseNotSent => 'Not sent:';

  @override
  String get releaseRequests => 'Requests';

  @override
  String releaseConfirmTitle(String version, String app) {
    return 'Prepare $version of $app?';
  }

  @override
  String get releaseConfirmNote =>
      'Nothing is released. On Google Play the release is left as a draft on the chosen track; the other changes in the edit are sent for review. With managed publishing on, nothing goes live until you press «Publish» in Play Console.';

  @override
  String get releaseStoreChanged =>
      'The stores changed while you confirmed. Nothing was sent: simulate again.';

  @override
  String get releaseResultTitle => 'Result';

  @override
  String releaseStepCreateVersion(String version, String platform) {
    return 'Create version $version ($platform)';
  }

  @override
  String releaseStepWhatsNew(String locale) {
    return 'App Store what\'s new ($locale)';
  }

  @override
  String releaseStepReleaseType(String value) {
    return 'Release: $value';
  }

  @override
  String releaseStepBuild(String value) {
    return 'Build: $value';
  }

  @override
  String get releaseStepPhasedOn => 'Turn on the 7-day phased release';

  @override
  String get releaseStepPhasedOff => 'Turn off the 7-day phased release';

  @override
  String get releaseStepGoogleEdit => 'Open an edit';

  @override
  String releaseStepGoogleDraft(String track, String name) {
    return '$track, as a draft: $name';
  }

  @override
  String releaseStepGoogleReplaces(String name) {
    return 'Replaces the draft $name';
  }

  @override
  String get releaseStepGoogleCommit => 'Commit the edit (sent for review)';

  @override
  String get releaseBlockNoVersionString => 'The version number is missing.';

  @override
  String releaseBlockOtherEditable(String version) {
    return 'The App Store already has $version in preparation and only one fits. Use that number or change it in App Store Connect.';
  }

  @override
  String releaseBlockTextsPending(String version) {
    return 'Texts has another version prepared ($version).';
  }

  @override
  String releaseBlockVersionExists(String version) {
    return '$version already exists on the App Store.';
  }

  @override
  String get releaseBlockScheduledNoDate => 'A scheduled release needs a date.';

  @override
  String get releaseBlockNoVersionCodes => 'Choose at least one versionCode.';

  @override
  String releaseBlockBadVersionCode(String code) {
    return '“$code” is not a versionCode.';
  }

  @override
  String releaseBlockUnknownVersionCode(String code) {
    return 'versionCode $code is not uploaded to Google Play.';
  }

  @override
  String releaseBlockAlreadyInProduction(String code) {
    return 'versionCode $code is already in production.';
  }

  @override
  String releaseBlockNotesTooLong(String locale) {
    return 'The Google what\'s new in $locale is over 500 characters.';
  }

  @override
  String get releaseBlockReadingOutdated =>
      'Read Google Play again (Refresh) before preparing.';

  @override
  String get releaseSkipUnchanged => 'The store already has it.';

  @override
  String get releaseSkipPhasedStarted =>
      'The phased release already started; it is not removed.';

  @override
  String get releaseSkipNewVersionNotFound =>
      'The new version was not found when reading the App Store again.';

  @override
  String get releaseSkipTrackChanged =>
      'The production track changed on Google Play; nothing was sent.';

  @override
  String releaseHistoryName(String app) {
    return 'Version of $app';
  }

  @override
  String shotsTitle(String app) {
    return 'Screenshots of $app';
  }

  @override
  String get shotsIntro =>
      'Choose the images for each language and device. They are saved on this Mac until Apply. Nothing is sent for review on the App Store; on Google Play, applying does send them.';

  @override
  String get shotsApplying =>
      'Sending the screenshots… (the App Store can take a couple of minutes to process them)';

  @override
  String shotsConfirmTitle(String app) {
    return 'Apply the screenshots of $app?';
  }

  @override
  String get shotsConfirmNote =>
      'The screenshots now in these slots are replaced. On Google Play the change is sent for review: with managed publishing on it does not go live until you press «Publish» in Play Console; otherwise it goes live once Google approves it.';

  @override
  String shotsHistoryName(String app) {
    return 'Screenshots of $app';
  }

  @override
  String get shotsLibrary => 'Image library';

  @override
  String get shotsLibraryEmpty =>
      'No images yet. Add PNG or JPEG files: they are copied into Store Desk.';

  @override
  String get shotsAddImages => 'Add images';

  @override
  String get shotsAddToSlot => 'Add to the slot shown';

  @override
  String get shotsRemove => 'Remove from the library';

  @override
  String shotsRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get shotsRemoveBody =>
      'It is also taken out of the draft slots that use it. What is already in the stores does not change.';

  @override
  String shotsNotImages(String names) {
    return 'Not PNG or JPEG: $names';
  }

  @override
  String get shotsNoStore =>
      'Link the app to the App Store or Google Play to manage its screenshots.';

  @override
  String shotsReadError(String error) {
    return 'Could not read the screenshots: $error';
  }

  @override
  String get shotsNoAppleVersion => 'There is no version on the App Store.';

  @override
  String shotsAppleEditable(String version) {
    return 'Version $version: can be changed.';
  }

  @override
  String shotsAppleNotEditable(String version) {
    return 'Version $version: cannot be changed now. Prepare a new version to change its screenshots.';
  }

  @override
  String get shotsGoogleWholeListing =>
      'On Google Play screenshots belong to the whole listing, not to a version. Applying sends them for review.';

  @override
  String get shotsGooglePhone => 'Phone';

  @override
  String get shotsGoogleTablet7 => '7\" tablet';

  @override
  String get shotsGoogleTablet10 => '10\" tablet';

  @override
  String get shotsGoogleTv => 'TV';

  @override
  String get shotsGoogleWear => 'Wear OS';

  @override
  String get shotsNoLocales => 'There are no languages to choose.';

  @override
  String get shotsLocale => 'Language';

  @override
  String get shotsDevice => 'Device';

  @override
  String shotsInStore(int count) {
    return 'In the store now ($count)';
  }

  @override
  String get shotsNone => 'None.';

  @override
  String get shotsDraftNone => 'No changes: this slot is left as it is.';

  @override
  String shotsDraft(int count, int max) {
    return 'Draft: $count of $max';
  }

  @override
  String get shotsStart => 'Change this slot';

  @override
  String get shotsMore => 'More';

  @override
  String get shotsCopyToAll => 'Use these in every language';

  @override
  String shotsCopyFrom(String locale) {
    return 'Copy from $locale';
  }

  @override
  String shotsUseApple(String locale, String slot) {
    return 'Use the App Store ones ($locale · $slot)';
  }

  @override
  String get shotsLeave => 'Leave this slot unchanged';

  @override
  String shotsWillRemoveAll(int count) {
    return 'If you apply like this, the $count there now are removed.';
  }

  @override
  String get shotsDraftEmpty => 'Empty. Add images from the library.';

  @override
  String get shotsMoveLeft => 'Earlier';

  @override
  String get shotsMoveRight => 'Later';

  @override
  String get shotsTakeOut => 'Take out of the slot';

  @override
  String get shotsPending => 'Pending changes';

  @override
  String get shotsPendingNone => 'There are no pending changes.';

  @override
  String shotsCount(int count) {
    return '$count images';
  }

  @override
  String get shotsDiscard => 'Discard changes';

  @override
  String shotsPlanChanges(int count) {
    return 'Slots that change: $count';
  }

  @override
  String shotsPlanCounts(int before, int after) {
    return '$before → $after images';
  }

  @override
  String shotsPlanUpload(int count) {
    return 'Images uploaded to the App Store: $count';
  }

  @override
  String shotsPlanUnchanged(int count) {
    return 'Slots that are already the same: $count';
  }

  @override
  String shotsIssueTooMany(String max) {
    return 'more than $max images';
  }

  @override
  String shotsIssueTooFew(String min) {
    return 'at least $min phone screenshots are needed';
  }

  @override
  String shotsIssueAppleSize(String sizes) {
    return 'size not valid (accepts $sizes)';
  }

  @override
  String shotsIssueAssetFailed(String detail) {
    return 'The App Store rejected the image ($detail)';
  }

  @override
  String get shotsIssueNoAppleApp => 'the app is not on the App Store';

  @override
  String get shotsIssueNoAppleReading => 'the App Store could not be read';

  @override
  String get shotsIssueNoEditableVersion =>
      'there is no version that can be changed';

  @override
  String get shotsIssueUnknownGroup => 'device this version does not accept';

  @override
  String get shotsIssueNoLocale => 'language the version does not have';

  @override
  String get shotsIssueNotInLibrary => 'the image is no longer in the library';

  @override
  String get shotsIssueNoGoogleApp => 'the app is not on Google Play';

  @override
  String get shotsIssueNoGoogleReading => 'Google Play could not be read';

  @override
  String get shotsIssueFormat => 'PNG or JPEG only';

  @override
  String get shotsIssueAlpha => 'cannot have transparency';

  @override
  String get shotsIssueTooBig => 'file too large';

  @override
  String get shotsIssueGoogleSize => 'each side between 320 and 3840 px';

  @override
  String get shotsIssueGoogleRatio =>
      'the long side cannot be more than twice the short one';

  @override
  String get shotsIssueStoreChanged => 'the store changed since the simulation';

  @override
  String get shotsIssueUploadFailed => 'an image could not be uploaded';

  @override
  String get shotsIssueAssetProcessing =>
      'the App Store is still processing the images; apply again in a few minutes';

  @override
  String get shotsIssuePartial =>
      'left half done: check the slot and apply again';

  @override
  String get shotsIssueEditDiscarded =>
      'not applied (another Google slot failed)';

  @override
  String get shotsIssueGoogleEditFailed =>
      'the Google Play edit could not be opened';

  @override
  String get shotsDuoOuter => 'iPhone Duo · outer display';

  @override
  String get shotsDuoInner => 'iPhone Duo · inner display';

  @override
  String get shotsDynamicIslandLarge => 'large Dynamic Island';

  @override
  String get shotsDynamicIslandMedium => 'medium Dynamic Island';

  @override
  String get shotsFaceIdLarge => 'large Face ID';

  @override
  String get shotsFaceIdMedium => 'medium Face ID';

  @override
  String get shotsRequired => 'required';

  @override
  String get shotsAllDevices => 'All sizes';

  @override
  String get shotsGoogleRules =>
      'Google: each side 320–3840 px, the long side at most twice the short one, up to 15 MB, no transparency; phone 2 to 8.';

  @override
  String get mcpTitle => 'MCP server';

  @override
  String get mcpHelp =>
      'Let AI agents on this computer (Claude, Cursor…) read your apps, products, prices, texts and ads. Read only.';

  @override
  String get mcpOn => 'On';

  @override
  String get mcpOff => 'Off';

  @override
  String get mcpSwitch => 'Serve AI agents';

  @override
  String get mcpOnlyOpen =>
      'Works only while Store Desk is open, and only from this computer.';

  @override
  String get mcpDemo =>
      'In the demo the server does not answer: there is no real data to serve.';

  @override
  String get mcpStarting => 'Starting…';

  @override
  String mcpPortBusy(int port) {
    return 'Could not start: another program uses port $port. Close it and press Retry.';
  }

  @override
  String get mcpKeychainFailed =>
      'Could not read or save the key in the keychain.';

  @override
  String get mcpOtherFailed => 'Could not start the server.';

  @override
  String get mcpSaveFailed => 'Could not save the change.';

  @override
  String get mcpRetry => 'Retry';

  @override
  String get mcpAddress => 'Address';

  @override
  String get mcpKey => 'Key';

  @override
  String get mcpShowKey => 'Show';

  @override
  String get mcpHideKey => 'Hide';

  @override
  String get mcpCopy => 'Copy';

  @override
  String get mcpCopied => 'Copied.';

  @override
  String get mcpNewKey => 'New key';

  @override
  String get mcpNewKeyTitle => 'Generate a new key?';

  @override
  String get mcpNewKeyBody =>
      'The current key stops working at once. You will need to put the new one in each agent.';

  @override
  String get mcpNewKeyDone => 'New key ready. Update it in your agents.';

  @override
  String get mcpConnectTitle => 'How to connect an agent';

  @override
  String get mcpConnectHelp =>
      'Copy the block for your agent. It already has the address and the key. Do not share it: it gives access to your data.';

  @override
  String get mcpClaudeCode => 'Claude Code (in a terminal)';

  @override
  String get mcpUrlClients =>
      'Cursor and other clients with address and headers';

  @override
  String get mcpClaudeDesktop =>
      'Claude Desktop (claude_desktop_config.json; needs Node)';

  @override
  String get draftImport => 'Import draft…';

  @override
  String get draftImportReading => 'Reading the folder and the store listings…';

  @override
  String get draftImportNoJson => 'The folder has no valid listings JSON.';

  @override
  String draftImportReadError(String error) {
    return 'Couldn\'t read the folder: $error';
  }

  @override
  String draftImportTitle(String app) {
    return 'Import draft for $app';
  }

  @override
  String draftImportSummary(
      String source, int edits, int locales, int slots, int images) {
    return 'From $source: $edits text fields, $locales new languages and $slots screenshot slots ($images images). Imported slots are replaced. Nothing is sent: review, simulate and apply afterwards. Apply the texts first so the new languages exist, then the screenshots.';
  }

  @override
  String get draftImportNewLocales => 'New languages';

  @override
  String get draftImportSkipped => 'Warnings';

  @override
  String get draftImportConfirm => 'Save to draft';

  @override
  String draftImportDone(int edits, int slots) {
    return 'Draft imported: $edits fields and $slots slots.';
  }

  @override
  String get shotsKindScreenshots => 'Screenshots';

  @override
  String get shotsKindHeader => 'Header';

  @override
  String get shotsKindSearch => 'Search';

  @override
  String get shotsGoogleFeature => 'Feature graphic';

  @override
  String get shotsGoogleIcon => 'Icon';

  @override
  String get shotsGoogleTvBanner => 'TV banner';

  @override
  String shotsUseHeader(String locale) {
    return 'Use the header ($locale)';
  }

  @override
  String get shotsCreativeNote =>
      'One image per device. It is placed on the version being prepared and goes out with it; it only shows on iOS and iPadOS 27 or later.';

  @override
  String get shotsGoogleFeatureRules =>
      'Google: 1024×500 px, JPEG or PNG without transparency, one per language.';

  @override
  String get shotsGoogleIconRules =>
      'Google: 512×512 px, PNG (may have transparency), up to 1 MB, one per language.';

  @override
  String get shotsGoogleTvBannerRules =>
      'Google: 1280×720 px, JPEG or PNG without transparency, one per language (Android TV apps only).';

  @override
  String shotsIssueExactSize(String size) {
    return 'must be $size';
  }

  @override
  String get shotsIssuePngOnly => 'PNG only';

  @override
  String writeProgressBatch(int batch, int batches) {
    return 'Batch $batch of $batches';
  }

  @override
  String writeProgressElapsed(String time) {
    return 'Elapsed: $time';
  }

  @override
  String writeProgressRemaining(String time) {
    return 'About $time left';
  }

  @override
  String get writeProgressEstimating => 'Estimating the time left…';

  @override
  String writeProgressImages(int done, int total) {
    return '$done of $total images';
  }

  @override
  String writeProgressCountries(int done, int total) {
    return '$done of $total countries';
  }

  @override
  String writeProgressRequests(int done, int total) {
    return '$done of $total requests';
  }

  @override
  String get writeProgressRetryNote =>
      'Sent in batches. If the store is busy (503), it retries on its own.';

  @override
  String get shotsGoogleStageNote =>
      'Google Play uploads and validates these slots in a temporary edit. Do not run this during another Play deployment. Nothing is sent for review until you confirm again. Selected App Store slots are applied normally.';

  @override
  String get shotsApplyAppleNote =>
      'The screenshots currently in these App Store slots will be replaced.';

  @override
  String get shotsGoogleStageAction => 'Upload and validate';

  @override
  String get shotsGoogleStageReady =>
      'All selected Google Play slots were uploaded and validated in one temporary edit. They have not been sent for review. The edit can expire or be invalidated by another change.';

  @override
  String get shotsGoogleReviewAction => 'Send to Google Play for review';

  @override
  String get shotsGoogleKeepDraft => 'Keep local draft';

  @override
  String get shotsGoogleKeptDraft => 'Not sent. The local draft is kept.';

  @override
  String get shotsSendingTitle => 'Sending the screenshots';

  @override
  String get shotsSendingNote =>
      'The App Store takes a moment to process each image before placing it.';

  @override
  String get shotsAnyDevice => 'All devices';

  @override
  String get coreGoogleAutoReview =>
      'Google Play sends this app for review automatically and does not allow saving changes without sending them. Nothing was applied. Check the Publishing overview page of Google Play.';

  @override
  String get coreGoogleDailySaveQuota =>
      'Google Play has reached its daily limit of saved changes for this app. Nothing was applied. It resets at midnight Pacific time (around 9:00 in Spain).';

  @override
  String get coreGoogleDailyQueryQuota =>
      'Store Desk has used up its daily Google Play queries. They reset at midnight Pacific time (around 9:00 in Spain).';

  @override
  String get listingFieldApplePrivacyUrl => 'Privacy policy URL';

  @override
  String get listingFieldAppleSupportUrl => 'Support URL';

  @override
  String get listingCopyUrls => 'Copy URLs to other languages…';

  @override
  String get listingCopyUrlsTitle => 'Copy the privacy and support URLs';

  @override
  String get listingCopyUrlsFrom => 'Copy from';

  @override
  String get listingCopyUrlsMissing => 'Only to languages that lack them';

  @override
  String get listingCopyUrlsAll =>
      'To every language (replaces the current ones)';

  @override
  String get listingCopyUrlsNote =>
      'They go into the draft: you can customise them in each language before applying.';

  @override
  String get listingCopyUrlsAction => 'Copy';

  @override
  String get listingCopyUrlsNone =>
      'No language has a privacy or support URL yet. Write them in one and copy them to the others.';

  @override
  String get listingMissingUrl =>
      'Missing: the App Store asks for it at review. Use «Copy URLs to other languages» or type it.';

  @override
  String listingConfirmMissingUrls(String locales) {
    return 'New App Store languages without a privacy or support URL: $locales';
  }

  @override
  String scopeTagVersion(String version) {
    return 'Version $version';
  }

  @override
  String get scopeTagListing => 'Whole listing';

  @override
  String get pendingBarTitle => 'Not applied yet:';

  @override
  String get pendingDiscard => 'Discard';

  @override
  String shotsKindGoogle(String type) {
    return '$type (Google Play)';
  }

  @override
  String get shotsSearchLabel => 'Search language';

  @override
  String get shotsSearchHint => 'es, ja, pt-BR…';

  @override
  String get shotsFilterAll => 'All';

  @override
  String get shotsFilterChanged => 'With changes';

  @override
  String get shotsFilterIncomplete => 'Incomplete';

  @override
  String get shotsFilterProblems => 'With problems';

  @override
  String get shotsMainDevicesOnly => 'Main devices only';

  @override
  String shotsShown(int shown, int total) {
    return 'Showing $shown of $total languages';
  }

  @override
  String get shotsNoMatch => 'No language matches the search or the filter.';

  @override
  String get shotsLegend => 'Legend:';

  @override
  String get shotsLegendSame => 'same as in the store';

  @override
  String get shotsLegendChanged => 'draft not applied';

  @override
  String get shotsLegendMissing => 'required and empty';

  @override
  String get shotsLegendProblem => 'an image is not valid';

  @override
  String get shotsLegendAbsent => 'the language is not in that store';

  @override
  String get shotsCellMissing => 'Missing';

  @override
  String get shotsCellProblem => 'Problem';

  @override
  String shotsOpenLocale(String locale) {
    return 'Open $locale';
  }

  @override
  String get shotsAllLocales => 'All languages';

  @override
  String shotsPendingLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages',
      one: '1 language',
    );
    return '$_temp0';
  }

  @override
  String shotsPendingSlots(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots',
      one: '1 slot',
    );
    return '$_temp0';
  }

  @override
  String shotsPendingImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '1 image',
    );
    return '$_temp0';
  }

  @override
  String get shotsPrevLocale => 'Previous';

  @override
  String get shotsNextLocale => 'Next';

  @override
  String get shotsLocalesTitle => 'Languages';

  @override
  String shotsLocaleProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problems',
      one: '1 problem',
    );
    return '$_temp0';
  }

  @override
  String shotsLocaleMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missing',
      one: '1 missing',
    );
    return '$_temp0';
  }

  @override
  String shotsLocaleChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return '$_temp0';
  }

  @override
  String shotsStorePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pending',
      one: '1 pending',
    );
    return '$_temp0';
  }

  @override
  String get shotsStoreUpToDate => 'up to date';

  @override
  String get shotsOldSizes => 'Older sizes';

  @override
  String shotsOldSizesNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sizes',
      one: '1 size',
    );
    return '$_temp0 · App Store scales the ones from another size';
  }

  @override
  String get shotsBringFrom => 'Bring from…';

  @override
  String get shotsLeaveAsStore => 'Leave as in the store';

  @override
  String shotsUseFrom(String locale) {
    return 'Use the ones from $locale';
  }

  @override
  String get shotsEmptyGroup =>
      'There are no screenshots in the store or in the draft.';

  @override
  String shotsAddsTo(String group) {
    return 'Adding to: $group';
  }

  @override
  String get shotsActiveGroup => 'Images go here';

  @override
  String get shotsNoActiveGroup => 'Open a group to add images to it.';

  @override
  String shotsLibraryFits(String group) {
    return 'Only the ones that fit $group';
  }

  @override
  String shotsLibraryShown(int shown, int total) {
    return 'Showing $shown of $total';
  }

  @override
  String get shotsLibraryNoFit => 'No image in the library fits this group.';

  @override
  String shotsAddTo(String group) {
    return 'Add to $group';
  }

  @override
  String get shotsInDraftAlready => 'Already in the draft';

  @override
  String get shotsCopyToOthers => 'Copy to other languages…';

  @override
  String shotsCopyTitle(String locale) {
    return 'Copy the screenshots of $locale to other languages';
  }

  @override
  String get shotsCopyNote =>
      'Only the draft changes. Nothing is sent until Apply.';

  @override
  String get shotsCopySource => 'Copy from';

  @override
  String get shotsCopyNoSource =>
      'No language has a draft in this store to copy.';

  @override
  String get shotsCopyWhat => 'What is copied';

  @override
  String get shotsCopySlotEmpty => 'empty, nothing to copy';

  @override
  String get shotsCopyTo => 'To which languages';

  @override
  String get shotsCopyPickAll => 'All';

  @override
  String get shotsCopyPickEmpty => 'Only the empty ones';

  @override
  String get shotsCopyPickNoDraft => 'The ones without a draft';

  @override
  String get shotsCopyPickNone => 'None';

  @override
  String shotsCopyCountNote(String slot) {
    return 'The number is how many images each language has now in $slot, counting the draft.';
  }

  @override
  String get shotsCopyNoTargets => 'This store has no other languages.';

  @override
  String get shotsCopyIfHas => 'If the language already has screenshots';

  @override
  String get shotsCopyFill => 'Leave it, fill only the empty ones';

  @override
  String get shotsCopyReplace => 'Replace its screenshots with these';

  @override
  String shotsCopySummaryLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages will change',
      one: '1 language will change',
    );
    return '$_temp0';
  }

  @override
  String shotsCopySummaryImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images to the draft',
      one: '1 image to the draft',
    );
    return '$_temp0';
  }

  @override
  String shotsCopySummaryReplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots are replaced',
      one: '1 slot is replaced',
      zero: 'nothing is replaced',
    );
    return '$_temp0';
  }

  @override
  String get shotsCopyNothing => 'Nothing changes with this selection.';

  @override
  String get shotsCopyConfirm => 'Copy to the draft';

  @override
  String shotsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get shotsSelCopy => 'Copy screenshots from another language…';

  @override
  String get shotsSelClear => 'Clear selection';

  @override
  String get shotsSelectAll => 'Select all shown';

  @override
  String shotsSelectLocale(String locale) {
    return 'Select $locale';
  }

  @override
  String get shotsSelLeaveTitle => 'Leave as in the store?';

  @override
  String shotsSelLeaveBody(int count, String locales) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots are removed from the draft',
      one: '1 slot is removed from the draft',
    );
    return '$_temp0 for $locales, in the columns shown. What is in the stores does not change.';
  }

  @override
  String get shotsSelLeaveNothing =>
      'The selected languages have no draft in the columns shown.';

  @override
  String get versionsSubtitle =>
      'Store Desk prepares the version. It never sends it to review or publishes it.';

  @override
  String get versionsPrepareNew => 'Prepare new version';

  @override
  String get versionsListTitle => 'Versions';

  @override
  String versionsShowOlder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show the $count previous ones',
      one: 'Show the previous one',
    );
    return '$_temp0';
  }

  @override
  String get versionsNotInStore => 'Does not have this version';

  @override
  String get versionsPrepareStore => 'Prepare';

  @override
  String versionsContentTitle(String version) {
    return 'Content of $version by language';
  }

  @override
  String get versionsContentTitleNone => 'Version content by language';

  @override
  String get versionsLegendVersion => 'ships with this version';

  @override
  String get versionsLegendListing => 'changes for everyone once approved';

  @override
  String get versionsRowWhatsNew => 'What\'s new';

  @override
  String get versionsRowWhatsNewNote => 'The “What\'s new” text';

  @override
  String get versionsRowShots => 'Screenshots';

  @override
  String get versionsRowShotsNote => 'By language and device';

  @override
  String get versionsRowPromo => 'Promotional images';

  @override
  String get versionsRowPromoNote => 'Header, search and feature graphic';

  @override
  String get versionsRowTexts => 'Description and keywords';

  @override
  String get versionsRowTextsNote => 'Edited in Texts';

  @override
  String versionsLocalesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages',
      one: '1 language',
    );
    return '$_temp0';
  }

  @override
  String versionsSummaryWithText(int count, int total) {
    return '$count of $total with text';
  }

  @override
  String versionsSummaryDraftLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages with a draft',
      one: '1 language with a draft',
    );
    return '$_temp0';
  }

  @override
  String versionsSummaryDraftFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pending changes',
      one: '1 pending change',
    );
    return '$_temp0';
  }

  @override
  String get versionsSummaryNoDraft => 'No pending changes';

  @override
  String versionsSummaryComplete(int count, int total) {
    return '$count of $total complete';
  }

  @override
  String versionsSummaryChanged(int count) {
    return '$count with changes';
  }

  @override
  String versionsSummaryProblems(int count) {
    return '$count with problems';
  }

  @override
  String get versionsOpenShots => 'Open screenshots';

  @override
  String get versionsOpenPromo => 'Open images';

  @override
  String get versionsGoTexts => 'Go to Texts';

  @override
  String get versionsAttentionTitle => 'Languages that need attention';

  @override
  String versionsAttentionMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count required sets missing',
      one: '1 required set missing',
    );
    return '$_temp0';
  }

  @override
  String versionsAttentionProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots with problems',
      one: '1 slot with problems',
    );
    return '$_temp0';
  }

  @override
  String get versionsAttentionOpen => 'Open';

  @override
  String listingStoreUpToDate(String store) {
    return '$store · up to date';
  }

  @override
  String listingStorePendingCount(String store, int count) {
    return '$store · $count pending';
  }

  @override
  String get listingFilterAll => 'All';

  @override
  String get listingFilterChanged => 'With changes';

  @override
  String get listingFilterIssues => 'With warnings';

  @override
  String listingLocaleChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return '$_temp0';
  }

  @override
  String get listingLocaleNoteNew => 'new';

  @override
  String listingGroupVersion(String version) {
    return 'From version $version';
  }

  @override
  String get listingGroupVersionNone => 'From the version';

  @override
  String get listingGroupListing => 'From the whole listing';

  @override
  String listingGroupDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fields with a draft',
      one: '1 field with a draft',
    );
    return '$_temp0';
  }

  @override
  String listingPendingLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages',
      one: '1 language',
    );
    return '$_temp0';
  }

  @override
  String listingPendingFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fields',
      one: '1 field',
    );
    return '$_temp0';
  }

  @override
  String listingPendingVersion(String version) {
    return 'new version $version';
  }

  @override
  String get pendingDraftsTitle => 'Not applied yet';

  @override
  String pendingDraftsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count drafts saved on this device',
      one: '1 draft saved on this device',
    );
    return '$_temp0';
  }

  @override
  String get pendingAppTitle => 'Not applied yet in this app';

  @override
  String get pendingKindTexts => 'Texts';

  @override
  String get pendingKindScreenshots => 'Screenshots';

  @override
  String get pendingKindRelease => 'Version';

  @override
  String pendingReleaseSummary(String version) {
    return 'Version $version in preparation';
  }

  @override
  String get pendingOpen => 'Open';

  @override
  String pendingOpenLabel(String kind, String app) {
    return 'Open $kind of $app';
  }

  @override
  String get pendingNavMark => 'Has a draft not applied yet';

  @override
  String pendingOpenKind(String kind) {
    return 'Open $kind';
  }

  @override
  String get pricingFilterAll => 'All';

  @override
  String get pricingFilterChanges => 'With changes';

  @override
  String get pricingFilterNoRate => 'No exchange rate';

  @override
  String get pricingFilterFallback => 'Fallback exchange rate';

  @override
  String pricingPendingStore(int count, String product) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regions',
      one: '1 region',
    );
    return '$_temp0 of $product';
  }

  @override
  String pricingPendingSummary(int count, String product, String store) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regions',
      one: '1 region',
    );
    return '$_temp0 of $product on $store';
  }

  @override
  String get pricingPendingNone => 'No changes: no region changes price.';

  @override
  String get pricingPendingNoneSelected =>
      'No region ticked: tick in the table the ones you want to apply.';

  @override
  String pricingProductChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return '$_temp0';
  }

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyKindPrices => 'Prices';

  @override
  String get historyKindDiscounts => 'Discounts';

  @override
  String get historyKindTexts => 'Texts';

  @override
  String get historyKindVersions => 'Versions';

  @override
  String get historyKindScreenshots => 'Screenshots';

  @override
  String get historyOnlyFailed => 'Only with failures';

  @override
  String get historySearch => 'Search app or detail';

  @override
  String get historyToday => 'Today';

  @override
  String get historyYesterday => 'Yesterday';

  @override
  String get historyApplied => 'Applied';

  @override
  String get historyPartial => 'Partial';

  @override
  String get historyFailedOutcome => 'Failed';

  @override
  String get historyNoMatches => 'No change matches the filter.';

  @override
  String appsPendingDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count drafts not applied',
      one: '1 draft not applied',
    );
    return '$_temp0';
  }

  @override
  String get appsUpToDate => 'Up to date';

  @override
  String appsStoreNotLinked(String store) {
    return '$store: not linked';
  }

  @override
  String get accountWarning => 'Connected, with a warning';

  @override
  String get shotsSelEmpty => 'Empty slot…';

  @override
  String get shotsSelEmptyTitle => 'Empty a slot?';

  @override
  String shotsSelEmptyBody(int count, String locales) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages',
      one: '1 language',
    );
    return 'Choose the slot to leave empty in $_temp0 ($locales). Applying removes its images from the store. Undo it with “Leave as in the store”.';
  }

  @override
  String get shotsSelEmptyNothing =>
      'That slot is already empty in the store for the selected languages.';

  @override
  String get downloadFx => 'Download current rates';

  @override
  String get downloadPlr => 'Download from the World Bank';

  @override
  String get downloadNeedsOwnTable =>
      'To download exchange rates or indices, duplicate this PPP: the built-in one can\'t be edited.';

  @override
  String get rateSourcesAttribution =>
      'Free public sources, no key: exchange rates by ExchangeRate-API (exchangerate-api.com, once a day) and the World Bank price level index (PA.NUS.GDP.PLI, CC BY 4.0). Downloaded values aren\'t kept until «Save as new version».';

  @override
  String fxDownloaded(int count, String date, int missing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exchange rates downloaded',
      one: '1 exchange rate downloaded',
    );
    String _temp1 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '$missing currencies without data, left as they were',
      one: '1 currency without data, left as it was',
      zero: 'every currency up to date',
    );
    return '$_temp0 ($date) · $_temp1. Review and save as a new version.';
  }

  @override
  String plrDownloaded(int count, String year, int missing) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count indices downloaded',
      one: '1 index downloaded',
    );
    String _temp1 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '$missing countries without data, left as they were',
      one: '1 country without data, left as it was',
      zero: 'every country up to date',
    );
    return '$_temp0 ($year data) · $_temp1. Review and save as a new version.';
  }

  @override
  String rateDownloadFailed(String error) {
    return 'Couldn\'t download: $error';
  }

  @override
  String coreGoogleBundleMissing(String path) {
    return 'The .aab cannot be read: $path. Pick it again.';
  }

  @override
  String coreGoogleBundleChanged(String file) {
    return 'The .aab $file has changed since you picked it. It was not uploaded. Pick it again.';
  }

  @override
  String coreGoogleBundleUnreadable(String file) {
    return '$file is not an Android App Bundle (.aab) that Store Desk can read.';
  }

  @override
  String get releaseGoogleTrack => 'Track';

  @override
  String get releaseGoogleTrackHelp =>
      'The release is left as a draft on this track. You roll it out yourself from Play Console.';

  @override
  String get releaseBundleTitle => 'App bundle (.aab)';

  @override
  String get releaseBundleHelp =>
      'Optional. It is uploaded when you apply, and its versionCode is added to the release. Without an .aab, pick a versionCode already on Google Play.';

  @override
  String get releaseBundlePick => 'Choose .aab…';

  @override
  String get releaseBundleRemove => 'Remove the .aab';

  @override
  String get releaseBundleReading => 'Reading the .aab…';

  @override
  String releaseBundleInfo(
      String file, String package, String code, String size) {
    return '$file · $package · versionCode $code · $size';
  }

  @override
  String releaseStepGoogleUpload(String file) {
    return 'Upload $file';
  }

  @override
  String releaseBlockAlreadyInTrack(String code) {
    return 'versionCode $code is already on this track.';
  }

  @override
  String get releaseBlockNoTrack => 'Choose a Google Play track.';

  @override
  String releaseBlockBundleOtherPackage(String package) {
    return 'The .aab belongs to another app ($package).';
  }

  @override
  String releaseBlockBundleAlreadyUploaded(String code) {
    return 'versionCode $code is already uploaded to Google Play: remove the .aab and pick that versionCode.';
  }

  @override
  String releaseBlockBundleCodeNotInRelease(String code) {
    return 'The .aab versionCode $code is not selected in the release.';
  }

  @override
  String get releaseSkipBundleCodeChanged =>
      'Google read a different versionCode in the .aab: nothing was changed.';

  @override
  String get help => 'Help';

  @override
  String get helpShortcut => 'Help (⌘?)';

  @override
  String get helpTitle => 'Help';

  @override
  String get helpSubtitle => 'How Store Desk works, step by step.';

  @override
  String get helpSearch => 'Search help';

  @override
  String get helpNoMatches => 'No topic matches the search.';

  @override
  String get helpLoadError => 'The guide could not be opened.';

  @override
  String get helpTopics => 'Topics';

  @override
  String helpNext(String topic) {
    return 'Next: $topic';
  }

  @override
  String get overviewNoStoreLinked =>
      'This app isn\'t linked to any store. Link it in Apps.';

  @override
  String get overviewNoAccount => 'This store\'s account isn\'t connected';

  @override
  String get coreNotMicrosoftCredentials =>
      'The Microsoft credential is incomplete (tenant ID, client ID or client secret).';

  @override
  String get microsoftKeyHelp =>
      'In Partner Center, Account settings › User management › Microsoft Entra applications: add an application with the Manager role and create a key. Copy the tenant ID, client ID and key here.';

  @override
  String get microsoftTenantId => 'Tenant ID';

  @override
  String get microsoftClientId => 'Client ID';

  @override
  String get microsoftClientSecret => 'Client secret';

  @override
  String get microsoftSecretKept => 'Saved. Leave it empty to keep it.';

  @override
  String get microsoftMissingFields =>
      'Enter the tenant ID, client ID and client secret.';

  @override
  String get connectMicrosoftToLink =>
      'Connect Microsoft Store in Settings › Accounts to link the app.';

  @override
  String get appInPartnerCenter => 'App in Partner Center';

  @override
  String microsoftAppsError(String error) {
    return 'Couldn\'t read the Partner Center apps: $error';
  }

  @override
  String get listingFieldMicrosoftDescription => 'Description';

  @override
  String get listingFieldMicrosoftShortDescription => 'Short description';

  @override
  String get listingFieldMicrosoftFeatures => 'Product features (one per line)';

  @override
  String get listingFieldMicrosoftKeywords => 'Keywords (one per line)';

  @override
  String get listingFieldMicrosoftReleaseNotes => 'What\'s new in this version';

  @override
  String get listingStepCreateSubmission =>
      'Create a Partner Center submission (copy of the last published one)';

  @override
  String get listingStepUpdateSubmissionListing =>
      'Change the submission texts (without sending it to certification)';

  @override
  String get listingReasonNoMicrosoftApp =>
      'The app is not linked to Microsoft Store.';

  @override
  String get listingReasonNoMicrosoftReading =>
      'Microsoft Store could not be read.';

  @override
  String get listingReasonMicrosoftNotPublished =>
      'The app has no Microsoft Store submission yet: the first one is made in Partner Center.';

  @override
  String listingReasonMicrosoftBusy(String status) {
    return 'A Microsoft Store submission is in progress ($status): it can\'t be changed until it finishes.';
  }

  @override
  String listingTooManyLines(String detail) {
    return 'Too many lines ($detail)';
  }

  @override
  String listingLineTooLong(String detail) {
    return 'Line too long: $detail';
  }

  @override
  String listingTooManyWords(String detail) {
    return 'Too many words in total ($detail)';
  }

  @override
  String get listingMicrosoftPending =>
      'Changes go to a pending Partner Center submission. It is not sent to certification: do that from Versions or from Partner Center.';

  @override
  String get listingMicrosoftNoTitle =>
      'The app name is one of its reserved names and is changed in Partner Center.';

  @override
  String get msSubmissionTitle => 'Microsoft Store submission';

  @override
  String get msSubmissionNone => 'No submission in progress.';

  @override
  String msSubmissionPending(String status) {
    return 'Submission in progress: $status';
  }

  @override
  String get msSubmissionPublished => 'Last published';

  @override
  String get msStatusDraft => 'not sent (can be changed)';

  @override
  String get msStatusInReview => 'in certification';

  @override
  String get msStatusPublishing => 'certified, publishing';

  @override
  String msStatusFailed(String status) {
    return 'failed ($status)';
  }

  @override
  String get msStatusPublished => 'published';

  @override
  String msPackages(String list) {
    return 'Packages: $list';
  }

  @override
  String get msNoPackages => 'No packages.';

  @override
  String get msUploadPackage => 'Upload MSIX package';

  @override
  String get msCommit => 'Send to certification';

  @override
  String msCommitConfirmTitle(String app) {
    return 'Send $app to Microsoft certification?';
  }

  @override
  String get msCommitConfirmBody =>
      'Microsoft will certify the submission in progress with everything in it (texts, prices and packages). Publishing is manual: once approved, it doesn\'t go live until you publish it in Partner Center.';

  @override
  String msUploadConfirmTitle(String file) {
    return 'Upload $file to Microsoft Store?';
  }

  @override
  String get msUploadConfirmBody =>
      'It is added to the submission in progress (or a new one, copied from the last published). It is not sent to certification.';

  @override
  String get msUploading => 'Uploading the package…';

  @override
  String get msUploaded =>
      'Package uploaded to the submission. Send it to certification when ready.';

  @override
  String get msCommitted => 'Sent to certification.';

  @override
  String msHistoryUpload(String file) {
    return 'Package uploaded to Microsoft Store: $file';
  }

  @override
  String get msHistoryCommit =>
      'Microsoft Store: sent to certification (manual publishing)';

  @override
  String msHistoryName(String app) {
    return '$app · Microsoft Store submission';
  }

  @override
  String msIssues(String list) {
    return 'Microsoft says: $list';
  }

  @override
  String get icloudSyncTitle => 'Sync keys with iCloud';

  @override
  String get icloudSyncOffHelp => 'Keys are only on this device.';

  @override
  String get icloudSyncOnHelp =>
      'Keys are in iCloud Keychain and your other devices with this option on use them.';

  @override
  String get icloudSyncOnTitle => 'Sync keys with iCloud?';

  @override
  String get icloudSyncOnBody =>
      'Your App Store Connect, Google Play, AdMob and Microsoft Store keys will be saved in iCloud Keychain. Your other Macs, iPhones and iPads with the same Apple ID will use them as soon as they turn this option on too, with the same permissions.\n\nIf keys are already synced from another device, those are used and the ones on this device are deleted.\n\nRemoving or changing an account affects every device that syncs.\n\nIf you want different permissions on the Mac and the iPhone, create separate accounts in each store and leave this option off.\n\niCloud Keychain must be on (Settings › your name › iCloud › Passwords & Keychain). The MCP server key is not synced.';

  @override
  String get icloudSyncOnConfirm => 'Sync';

  @override
  String get icloudSyncOffTitle => 'Stop syncing keys?';

  @override
  String get icloudSyncOffBody =>
      'Keys will be saved only on this device and deleted from iCloud Keychain. Other devices that used them will lose them and you will need to link the accounts there again.';

  @override
  String get icloudSyncOffConfirm => 'Stop syncing';

  @override
  String get icloudSyncFailed =>
      'Could not change syncing. Your keys are as they were.';

  @override
  String get accountChange => 'Change';

  @override
  String get accountStats => 'Overview statistics';

  @override
  String get accountStatsOn => 'On';

  @override
  String get accountStatsOff => 'Not set up';

  @override
  String get accountStatsWarning => 'Needs attention';

  @override
  String removeAccountTitle(String name) {
    return 'Remove the $name account?';
  }

  @override
  String get removeAccountBody =>
      'Its key will be deleted from this computer, and also from your other devices if you sync keys with iCloud. Your apps, drafts and history stay. To connect it again you will have to choose the key again.';

  @override
  String get overviewAppTotals => 'App totals';

  @override
  String get trendHideHint => 'Hide the chart';

  @override
  String get trendShowHint => 'Show the chart';

  @override
  String get trendDownloads => 'Downloads';

  @override
  String get trendRevenue => 'Revenue';

  @override
  String get trendGrouping => 'Split the chart';

  @override
  String get trendTotal => 'Total';

  @override
  String get trendByStore => 'By store';

  @override
  String get trendByApp => 'By app';

  @override
  String get trendOthers => 'Others';

  @override
  String get trendThisPeriod => 'This period';

  @override
  String get trendPrevious => 'Previous period';

  @override
  String get trendPartialPoint => 'days missing';

  @override
  String get trendPartialNote =>
      'Dashed line: that stretch is missing some days.';

  @override
  String trendMoreChanges(int count) {
    return 'and $count more';
  }

  @override
  String trendSemantics(String metric, String range) {
    return '$metric chart, $range. Use the arrow keys to move along it.';
  }

  @override
  String trendWeekOf(String from, String through) {
    return '$from – $through';
  }

  @override
  String get changesTitle => 'Changes in this period';

  @override
  String get changesSubtitleDownloads =>
      'Downloads per day, 7 days before and after';

  @override
  String get changesSubtitleRevenue =>
      'Revenue per day, 7 days before and after';

  @override
  String get changesSubtitleAds => 'Ads per day, 7 days before and after';

  @override
  String get changesNote =>
      'The date is when Store Desk sent the change, and only the app and stores it touched are compared. Other things can move the figure at the same time.';

  @override
  String get changesEmpty =>
      'You have not applied any change from Store Desk in this period.';

  @override
  String get changesDate => 'Date';

  @override
  String get changesChange => 'Change';

  @override
  String get changesWhere => 'Where';

  @override
  String get changesBefore => 'Before';

  @override
  String get changesAfter => 'After';

  @override
  String get changesDifference => 'Difference';

  @override
  String get changesWaiting => 'Not enough days yet';

  @override
  String get changesNoData => 'No data to compare';

  @override
  String changesShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String changesCountries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count countries',
      one: '1 country',
    );
    return '$_temp0';
  }

  @override
  String changesLocales(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages',
      one: '1 language',
    );
    return '$_temp0';
  }

  @override
  String get navGames => 'Games';

  @override
  String get gamesAchievements => 'Achievements';

  @override
  String get gamesLeaderboards => 'Leaderboards';

  @override
  String get gamesSets => 'Leaderboard sets';

  @override
  String get gamesIsGame => 'This is a game (achievements and leaderboards)';

  @override
  String get gamesPlayId => 'Play Games project ID';

  @override
  String get gamesPlayIdHelp =>
      'Find it in Play Console › Grow › Play Games Services › Setup and management › Configuration. Numbers only. The service account needs permission to edit games.';

  @override
  String gamesNew(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'achievement': 'New achievement',
        'leaderboard': 'New leaderboard',
        'set': 'New set',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesReorder => 'Reorder in App Store';

  @override
  String gamesPendingItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get gamesPendingNone => 'No changes to apply.';

  @override
  String get gamesDiscardTitle => 'Discard the changes in Games?';

  @override
  String get gamesDiscardBody =>
      'Everything not applied yet is lost, including new items.';

  @override
  String get gamesDiscardChanges => 'Discard changes';

  @override
  String get gamesDiscardNew => 'Remove from draft';

  @override
  String get gamesAppleOff =>
      'Game Center is not set up for this app. Turn it on in App Store Connect and read again.';

  @override
  String get gamesNoPlayId => 'The Play Games project ID is missing.';

  @override
  String get gamesAddPlayId => 'Add ID';

  @override
  String get gamesOpenAccounts => 'Open Accounts';

  @override
  String get gamesEmpty => 'There are none yet.';

  @override
  String get gamesNoneHere => 'None with this filter.';

  @override
  String gamesTotalPoints(int count, int points, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count achievements',
      one: '1 achievement',
    );
    return '$_temp0, $points of $max points';
  }

  @override
  String gamesPoints(String points) {
    return '$points points';
  }

  @override
  String gamesFilter(String filter) {
    String _temp0 = intl.Intl.selectLogic(
      filter,
      {
        'all': 'All',
        'review': 'To review',
        'changed': 'With changes',
        'archived': 'Archived',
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
      other: '$count problems',
      one: '1 problem',
    );
    return '$_temp0';
  }

  @override
  String gamesMissingLocales(String store, String locales) {
    return '$store: missing $locales';
  }

  @override
  String gamesDifferent(String fields) {
    return 'Different in each store: $fields';
  }

  @override
  String gamesOnlyIn(String store) {
    return 'Only in $store';
  }

  @override
  String get gamesInBoth => 'In both stores';

  @override
  String get gamesUntitled => 'Untitled';

  @override
  String get gamesStateNew => 'New';

  @override
  String get gamesArchived => 'Archived';

  @override
  String gamesState(String state) {
    String _temp0 = intl.Intl.selectLogic(
      state,
      {
        'draft': 'Not published',
        'live': 'Published',
        'liveChanged': 'Published, with unpublished changes',
        'readyForReview': 'In a draft submission, not submitted',
        'inReview': 'In review',
        'rejected': 'Rejected',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesData => 'Details';

  @override
  String get gamesYes => 'Yes';

  @override
  String get gamesNo => 'No';

  @override
  String gamesField(String field) {
    String _temp0 = intl.Intl.selectLogic(
      field,
      {
        'vendorId': 'ID',
        'referenceName': 'Reference name',
        'points': 'Points',
        'hidden': 'Hidden until earned',
        'repeatable': 'Can be earned more than once',
        'archived': 'Archived',
        'incremental': 'In steps',
        'steps': 'Number of steps',
        'formatter': 'Score format',
        'submission': 'Score that counts',
        'sort': 'Score order',
        'scoreMin': 'Lowest score',
        'scoreMax': 'Highest score',
        'visible': 'Visible to players',
        'recurrenceStart': 'Starts (UTC)',
        'recurrenceDuration': 'Lasts',
        'recurrenceRule': 'Repeats every',
        'numberFormat': 'Score format',
        'decimals': 'Decimals',
        'currency': 'Currency (ISO code)',
        'name': 'Name',
        'description': 'Description',
        'beforeEarned': 'Before earning it',
        'earned': 'Once earned',
        'suffixSingular': 'Singular unit',
        'suffix': 'Plural unit',
        'formatterOverride': 'Format in this language',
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
        'required': 'required',
        'badNumber': 'must be a whole number',
        'pointsRange': 'between 1 and $limit',
        'pointsStep': 'must be a multiple of 5',
        'tooLong': '$limit characters at most',
        'badId':
            'only unaccented letters, numbers, periods, hyphens and underscores',
        'duplicateId': 'another item already uses this ID',
        'duplicateName': 'another item already has this name',
        'noLocales': 'add at least one language',
        'stepsRange': 'must be 2 or more',
        'scoreRangeOne': 'set both the lowest and the highest, or neither',
        'scoreRangeOrder': 'must be higher than the lowest score',
        'recurrencePartial': 'this is missing',
        'recurrenceInvalid':
            'not valid; it lasts between 5 minutes and 30 days',
        'recurrenceOverlap': 'lasts longer than the time between two starts',
        'lockedField': 'can no longer be changed',
        'imageMissing': 'the icon is no longer in the library',
        'imageFormat': 'the icon must be PNG or JPEG',
        'imageSize': 'the icon must be $limit × $limit pixels',
        'inReview':
            'it is in a review submission: its texts cannot be changed now',
        'storeChanged': 'it changed in the store since you edited it',
        'gone': 'it is no longer in the store',
        'notEnabled': 'the app has no games set up in this store',
        'tooMany': '$limit at most',
        'totalPoints': '$limit points at most in total',
        'memberMissing':
            'a leaderboard in the set does not exist in the store yet',
        'appliesWithoutReview':
            'Already published: this may change for players without review.',
        'scoreRangeDeletes': 'Apple deletes the scores left out of the range.',
        'noImage': 'the icon is missing: Apple requires it for review',
        'sharedItem': 'Several apps share it: the change affects all of them.',
        'newVersion': 'A new version will be created with all its languages.',
        'leaderboardWithoutSet':
            'If you use sets, every leaderboard must be in one.',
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
        'INTEGER': 'Whole number',
        'DECIMAL_POINT_1_PLACE': '1 decimal place',
        'DECIMAL_POINT_2_PLACE': '2 decimal places',
        'DECIMAL_POINT_3_PLACE': '3 decimal places',
        'ELAPSED_TIME_MINUTE': 'Time to the minute',
        'ELAPSED_TIME_SECOND': 'Time to the second',
        'ELAPSED_TIME_CENTISECOND': 'Time to the hundredth',
        'MONEY_EURO': 'Euros',
        'MONEY_EURO_DECIMAL': 'Euros with cents',
        'MONEY_DOLLAR': 'Dollars',
        'MONEY_DOLLAR_DECIMAL': 'Dollars with cents',
        'MONEY_POUND': 'Pounds',
        'MONEY_POUND_DECIMAL': 'Pounds with cents',
        'MONEY_FRANC': 'Francs',
        'MONEY_FRANC_DECIMAL': 'Francs with cents',
        'MONEY_KRONER': 'Kroner',
        'MONEY_KRONER_DECIMAL': 'Kroner with cents',
        'MONEY_YEN': 'Yen',
        'NUMERIC': 'Number',
        'TIME_DURATION': 'Time',
        'CURRENCY': 'Currency',
        'BEST_SCORE': 'The best',
        'MOST_RECENT_SCORE': 'The latest',
        'desc': 'Highest first',
        'asc': 'Lowest first',
        'minutes': 'minutes',
        'hours': 'hours',
        'days': 'days',
        'hourly': 'hours',
        'daily': 'days',
        'weekly': 'weeks',
        'monthly': 'months',
        'other': '$option',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesLocked => 'Can no longer be changed';

  @override
  String get gamesRecurring => 'Recurring';

  @override
  String get gamesRecurringHelp => 'Scores start from zero each time.';

  @override
  String get gamesIcon => 'Icon';

  @override
  String get gamesZipIcon => 'Icon for the Play Console ZIP';

  @override
  String get gamesIconInStore => 'The one in the store';

  @override
  String gamesIconNone(int size) {
    return 'PNG or JPEG, $size × $size';
  }

  @override
  String get gamesIconMissing => 'Apple needs it to review the item';

  @override
  String get gamesIconPick => 'Choose';

  @override
  String get gamesIconUndo => 'Remove';

  @override
  String get gamesIconAll => 'Use in every language';

  @override
  String get gamesGoogleIconNote =>
      'Google does not allow changing it from outside: do it in Play Console.';

  @override
  String get gamesRemoveLocale => 'Remove this language';

  @override
  String gamesCreateIn(String store) {
    return 'Also create in $store';
  }

  @override
  String get gamesPair => 'Match in Google Play';

  @override
  String get gamesPairHelp => 'Only used to show them together in Store Desk.';

  @override
  String get gamesNoPair => 'None';

  @override
  String get gamesEditMembers => 'Choose and order leaderboards';

  @override
  String gamesOrderOf(String kind) {
    return 'Order: $kind';
  }

  @override
  String gamesMembersOf(String name) {
    return 'Leaderboards in “$name”';
  }

  @override
  String gamesCreate(String name) {
    return 'Create “$name”';
  }

  @override
  String gamesMoveUp(String name) {
    return 'Move $name up';
  }

  @override
  String gamesMoveDown(String name) {
    return 'Move $name down';
  }

  @override
  String gamesConfirmTitle(String app) {
    return 'Apply the Games changes for $app?';
  }

  @override
  String get gamesConfirmApple =>
      'App Store: texts and icons are left ready for review, not submitted.';

  @override
  String get gamesConfirmGoogle =>
      'Google Play: changes are left as a draft, not published.';

  @override
  String get gamesSending => 'Sending the Games changes';

  @override
  String gamesUnknown(String error) {
    return 'Not known if it arrived: $error. Check the store before trying again.';
  }

  @override
  String gamesIconsLost(String locales) {
    return 'The icon for $locales could not be copied to the new version: choose it again.';
  }

  @override
  String get gamesNextApple =>
      'In the App Store, it still has to be added for review and submitted. The first achievements or leaderboards of an app go with an app version.';

  @override
  String get gamesNextGoogle =>
      'In Play Console, publish the changes in Play Games Services.';

  @override
  String get gamesDraftKept => 'What was not applied stays in the draft.';

  @override
  String gamesHistoryName(String app) {
    return 'Games: $app';
  }

  @override
  String get gamesZip => 'Achievements ZIP for Play Console';

  @override
  String get gamesZipIntro =>
      'It holds the new achievements with their icons, which Google does not let Store Desk send. Import it in Play Console › Grow › Play Games Services › Setup and management › Achievements. Do not also apply them here: they would be created twice.';

  @override
  String get gamesZipLocale => 'Default language of the game';

  @override
  String gamesZipReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count achievements ready',
      one: '1 achievement ready',
      zero: 'No achievements ready',
    );
    return '$_temp0';
  }

  @override
  String get gamesZipNoIcon => 'no icon';

  @override
  String gamesZipIssue(String issue) {
    String _temp0 = intl.Intl.selectLogic(
      issue,
      {
        'noDefaultLocale': 'the default language is missing',
        'comma': 'Google does not accept commas or line breaks in the file',
        'notReady': 'has details to fix',
        'iconSize': 'the icon must be 512 × 512',
        'iconTooBig': 'the icon file is too large',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesZipSave => 'Save ZIP';

  @override
  String gamesZipSaved(String path) {
    return 'ZIP saved: $path. Once imported, remove those achievements from the draft.';
  }

  @override
  String get gamesSetsShort => 'Sets';

  @override
  String get gamesFilterClear => 'Clear the filter';

  @override
  String gamesRejected(String store) {
    return '$store: rejected';
  }

  @override
  String get gamesDataEdit => 'Change';

  @override
  String get gamesDataDone => 'Done';

  @override
  String get gamesPairMenu => 'Match with Google Play…';

  @override
  String gamesLocaleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count languages',
      one: '1 language',
    );
    return '$_temp0';
  }

  @override
  String gamesLocalesFlagged(int count) {
    return '$count with warnings';
  }

  @override
  String get gamesSummaryShown => 'Visible from the start';

  @override
  String get gamesSummaryOnce => 'Once only';

  @override
  String get gamesSummaryRepeats => 'Repeatable';

  @override
  String gamesSummarySteps(String steps) {
    return '$steps steps';
  }

  @override
  String get gamesSetupTitle => 'Bring in the achievements you already have';

  @override
  String get gamesSetupBody =>
      'Store Desk reads them from each store. Nothing changes there until you press Apply.';

  @override
  String gamesSetupRead(int achievements, int leaderboards) {
    String _temp0 = intl.Intl.pluralLogic(
      achievements,
      locale: localeName,
      other: '$achievements achievements',
      one: '1 achievement',
    );
    String _temp1 = intl.Intl.pluralLogic(
      leaderboards,
      locale: localeName,
      other: '$leaderboards leaderboards',
      one: '1 leaderboard',
    );
    return '$_temp0 and $_temp1 read';
  }

  @override
  String get gamesSetupAppleKey => 'With the API key you already use.';

  @override
  String get gamesSetupSave => 'Bring in achievements';

  @override
  String get gamesChangePlayId => 'Change ID';

  @override
  String gamesNoIconIn(String locale) {
    return 'Icon missing in $locale';
  }

  @override
  String get gamesFileMenu => 'Import achievements from a file…';

  @override
  String get gamesFileTitle => 'Import achievements into App Store';

  @override
  String get gamesFileIntro =>
      'Creates and completes achievements from a CSV with one row per achievement and language. In existing ones only what changes goes in, and an empty cell deletes nothing.';

  @override
  String get gamesFileIcons =>
      'Choose the CSV and the icons together (1024 × 1024 PNG or JPEG), or a ZIP with everything.';

  @override
  String get gamesFileTemplate => 'Save a template';

  @override
  String gamesFileTemplateSaved(String path) {
    return 'Template saved: $path';
  }

  @override
  String get gamesFilePick => 'Choose files…';

  @override
  String get gamesFilePickOther => 'Choose others…';

  @override
  String gamesFileRefused(String reason, String detail) {
    String _temp0 = intl.Intl.selectLogic(
      reason,
      {
        'noCsv': 'The CSV with the achievements is missing.',
        'manyCsv': 'There is more than one CSV: $detail. Choose just one.',
        'badZip': 'Can’t read $detail: it isn’t a valid ZIP or it is too big.',
        'tooBig': '$detail is too big.',
        'notUtf8':
            'The CSV isn’t in UTF-8. When you save it, choose “CSV UTF-8”.',
        'empty': 'The CSV is empty.',
        'missingColumns':
            'Columns missing in the first row: $detail. The template has them all.',
        'badQuotes': 'A quote isn’t closed on line $detail.',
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
      other: '$count achievements',
      one: '1 achievement',
      zero: 'Nothing to import',
    );
    String _temp1 = intl.Intl.pluralLogic(
      locales,
      locale: localeName,
      other: '$locales languages',
      one: '1 language',
    );
    String _temp2 = intl.Intl.pluralLogic(
      icons,
      locale: localeName,
      other: '$icons icons',
      one: '1 icon',
    );
    return '$_temp0 · $_temp1 · $_temp2';
  }

  @override
  String gamesFileLine(int line, String text) {
    return 'Line $line: $text';
  }

  @override
  String gamesFileIssue(String issue, String detail) {
    String _temp0 = intl.Intl.selectLogic(
      issue,
      {
        'noAchievement': 'the ID or internal name is missing; not imported',
        'badLocale':
            'App Store has no language “$detail”; that achievement isn’t imported',
        'duplicateLocale':
            '$detail is repeated; that achievement isn’t imported',
        'badYesNo':
            'expected “yes” or “no” ($detail); that achievement isn’t imported',
        'conflict':
            'doesn’t match the row above ($detail); that achievement isn’t imported',
        'repeated':
            '“$detail” is the same achievement as another one in the file; only the first counts',
        'unchanged': '“$detail” is already the same in the App Store',
        'pending':
            '“$detail” already has these changes in the draft; they still have to be applied',
        'locked': '“$detail” is already published; its points don’t change',
        'iconNotFound': 'the icon “$detail” isn’t there; imported without it',
        'other': '$detail',
      },
    );
    return '$_temp0';
  }

  @override
  String get gamesFileNext =>
      'They are added to the draft. Then you can check them, simulate and apply.';

  @override
  String gamesFileImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count achievements',
      one: 'Import 1 achievement',
    );
    return '$_temp0';
  }

  @override
  String gamesFileAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count achievements imported to the draft.',
      one: '1 achievement imported to the draft.',
    );
    return '$_temp0';
  }

  @override
  String get gamesFileNew => 'new';

  @override
  String get gamesFileUpdates => 'already exists, will be updated';

  @override
  String get gamesReviewMenu => 'Add for review in the App Store…';

  @override
  String get gamesReviewTitle => 'Add to a draft submission';

  @override
  String get gamesReviewIntro =>
      'Store Desk doesn’t submit it: when everything is ready, click “Submit for Review” in App Store Connect. While an item is in the draft, its texts and icons can’t be changed.';

  @override
  String get gamesReviewTarget => 'Draft';

  @override
  String gamesReviewExisting(String platform, String version, int count) {
    String _temp0 = intl.Intl.selectLogic(
      version,
      {
        'none': '',
        'other': ', with version $version',
      },
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'empty',
    );
    return '$platform: the existing one$_temp0 · $_temp1';
  }

  @override
  String gamesReviewCreate(String platform) {
    return '$platform: a new one';
  }

  @override
  String get gamesReviewAnyPlatform => 'No platform';

  @override
  String get gamesReviewFirst =>
      'The first achievements, leaderboards or sets of an app must go with an app version that uses Game Center. Add that version to the same draft in App Store Connect.';

  @override
  String gamesReviewAll(int count) {
    return 'All that are ready ($count)';
  }

  @override
  String gamesReviewBlock(String block) {
    String _temp0 = intl.Intl.selectLogic(
      block,
      {
        'pending': 'Has changes not applied yet',
        'noLocales': 'Has no language',
        'noText': 'A text is missing',
        'noIcon': 'An icon is missing',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String gamesReviewTooMany(int count) {
    return 'This draft has room for $count more.';
  }

  @override
  String get gamesReviewRequests => 'Requests that will be made';

  @override
  String gamesReviewAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count',
      one: 'Add 1',
      zero: 'Add',
    );
    return '$_temp0';
  }

  @override
  String get gamesReviewSending => 'Adding to the draft submission';

  @override
  String get gamesReviewNothing =>
      'Nothing to add: everything is published or already in a submission.';

  @override
  String gamesReviewDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items added to the draft.',
      one: '1 item added to the draft.',
      zero: 'Nothing was added.',
    );
    return '$_temp0';
  }

  @override
  String get gamesReviewNext =>
      'It still has to be submitted: in App Store Connect, open the draft and click “Submit for Review”.';

  @override
  String get gamesReviewNewDraft => 'Create the draft submission';

  @override
  String gamesReviewAdded(String name) {
    return 'Added for review: $name';
  }

  @override
  String get viewOnly => 'View-only mode';

  @override
  String get viewOnlyHelp =>
      'On this device only: see downloads, revenue, prices and listings without editing them or sending anything to the stores. Uses the same keys.';

  @override
  String get viewOnlyEnableEditing => 'Turn on editing';

  @override
  String get coreViewOnly =>
      'View-only mode is on: nothing is sent to the stores.';

  @override
  String get gamesDataView => 'View';

  @override
  String estimateNote(String value, String from, String through) {
    return 'Includes ~$value estimated with Firebase, $from to $through';
  }

  @override
  String estimateNoteDay(String value, String day) {
    return 'Includes ~$value estimated with Firebase for $day';
  }

  @override
  String estimateShort(String value) {
    return '~$value estimated';
  }

  @override
  String estimateApps(int apps, int total) {
    return '$apps of $total apps';
  }

  @override
  String trendEstimatePoint(String value) {
    return '~$value (estimated)';
  }

  @override
  String get trendEstimateNote =>
      'Dashed line at the end: downloads estimated with Firebase.';

  @override
  String get firebaseEstimate => 'Estimate with Firebase';

  @override
  String get firebaseEstimateHelp =>
      'Estimates downloads for the days Google Play and the App Store have not published yet. First add this account as a viewer in Google Analytics.';

  @override
  String firebaseEstimateOn(String apps) {
    return 'On for: $apps';
  }

  @override
  String get firebaseEstimateNoApps =>
      'No app matches the Google Analytics properties this account can see. Add it as a viewer to the property of each Firebase project.';

  @override
  String get firebaseEstimateTurnOn => 'Turn on';

  @override
  String get firebaseEstimateTurnOff => 'Turn off';

  @override
  String get firebaseEstimateCheck => 'Check again';

  @override
  String get firebaseEstimateCopyEmail => 'Copy email';

  @override
  String get firebaseEstimateEmailCopied => 'Email copied';

  @override
  String get navPages => 'Pages';

  @override
  String get pagesTitle => 'Custom product pages';

  @override
  String pagesCount(int count, int max) {
    return '$count of $max pages';
  }

  @override
  String get pagesNew => 'New page';

  @override
  String get pagesEmpty =>
      'There are no custom product pages yet. Each one shows its own text and screenshots from its link, only on the App Store for iPhone and iPad.';

  @override
  String pagesPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String pagesState(String state) {
    String _temp0 = intl.Intl.selectLogic(
      state,
      {
        'PREPARE_FOR_SUBMISSION': 'In preparation',
        'READY_FOR_REVIEW': 'In a draft submission',
        'WAITING_FOR_REVIEW': 'Waiting for review',
        'IN_REVIEW': 'In review',
        'ACCEPTED': 'Accepted',
        'APPROVED': 'Approved',
        'REPLACED_WITH_NEW_VERSION': 'Replaced',
        'REJECTED': 'Rejected',
        'live': 'Published',
        'hidden': 'Approved, hidden',
        'none': 'No version',
        'other': 'Unknown state',
      },
    );
    return '$_temp0';
  }

  @override
  String pagesStateWithLive(String state) {
    return '$state · the previous one is still published';
  }

  @override
  String get pagesCopyLink => 'Copy link';

  @override
  String get pagesLinkCopied => 'Link copied';

  @override
  String get pagesName => 'Name';

  @override
  String get pagesNameHelp => 'Only you see it, in App Store Connect.';

  @override
  String get pagesPromo => 'Promotional text';

  @override
  String get pagesShots => 'Screenshots';

  @override
  String get pagesKeywords => 'Keywords';

  @override
  String get pagesKeywordsHelp =>
      'When people search for these words, the App Store can show this page instead of the default one. Use each word on one page only.';

  @override
  String get pagesKeywordsAssign => 'Assign keywords…';

  @override
  String get pagesKeywordsNone => 'None assigned.';

  @override
  String get pagesKeywordsUnavailable =>
      'App Store Connect lists no keywords for this language. They come from the app\'s approved version.';

  @override
  String get pagesDeepLink => 'When the app opens, go to';

  @override
  String get pagesDeepLinkHelp =>
      'A deep link into your app (iOS 18 or later). It is the same in every language. Empty: the app opens as usual.';

  @override
  String pagesLocked(String reason) {
    String _temp0 = intl.Intl.selectLogic(
      reason,
      {
        'approved':
            'This version is approved. To change text, screenshots or the link, prepare a new version: the current one stays live, at the same address, until Apple approves the new one.',
        'other':
            'This version is in a review submission. Its text, screenshots and link cannot change until it ends or you remove it in App Store Connect.',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesNewVersion => 'Prepare new version';

  @override
  String get pagesShow => 'Show on the App Store…';

  @override
  String get pagesHide => 'Hide on the App Store…';

  @override
  String get pagesReview => 'Add for review on the App Store…';

  @override
  String get pagesNoLocales => 'This page has no languages.';

  @override
  String get pagesDiscardTitle => 'Discard the changes in Pages?';

  @override
  String get pagesDiscardBody =>
      'Everything that has not been applied is lost.';

  @override
  String pagesConfirmTitle(String app) {
    return 'Apply the changes in Pages for $app?';
  }

  @override
  String get pagesConfirmIntro =>
      'Text, screenshots and the link are left ready in App Store Connect, without submitting them for review.';

  @override
  String pagesLiveWarning(String what) {
    String _temp0 = intl.Intl.selectLogic(
      what,
      {
        'keywords':
            'This page is published: the keyword change may show on the App Store as soon as it is applied, without review.',
        'hide':
            'People who open this page\'s link will stop seeing it. This affects ads and campaigns that use it.',
        'show':
            'This page is already approved: it will show on the App Store as soon as this is applied.',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesSending => 'Sending the changes in Pages';

  @override
  String get pagesResultTitle => 'Result';

  @override
  String get pagesResultNext =>
      'Nothing was submitted for review. When the page is ready, use “⋯ › Add for review on the App Store…”.';

  @override
  String get pagesReviewNext =>
      'It still has to be submitted: in App Store Connect, open the draft and choose “Submit for Review”.';

  @override
  String pagesHistoryName(String app) {
    return 'Pages: $app';
  }

  @override
  String pagesStep(String step) {
    String _temp0 = intl.Intl.selectLogic(
      step,
      {
        'name': 'Name',
        'deepLink': 'Link when the app opens',
        'locale': 'New language',
        'promo': 'Promotional text',
        'addKeywords': 'Assign keywords',
        'removeKeywords': 'Remove keywords',
        'shots': 'Screenshots',
        'create': 'Create the page',
        'version': 'New version',
        'visible': 'Show or hide',
        'reviewDraft': 'Create the review draft',
        'review': 'Add for review',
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
        'gone': 'This page is no longer in App Store Connect.',
        'locked': 'This version cannot change: prepare a new version.',
        'conflict':
            'The store changed after you started editing. Discard the change and make it again.',
        'emptyName': 'The name cannot be empty.',
        'tooLong': 'The text is over 170 characters.',
        'badLink':
            'The link is not valid: it must start with a scheme, such as https:// or myapp://.',
        'noLocale': 'The page does not have this language.',
        'noImageId':
            'The App Store does not give the original image: add these screenshots by hand.',
        'other': 'It cannot be sent.',
      },
    );
    return '$_temp0';
  }

  @override
  String pagesShotsChange(String before, String after) {
    return '$before now, $after after';
  }

  @override
  String pagesVisible(String visible) {
    String _temp0 = intl.Intl.selectLogic(
      visible,
      {
        'true': 'Show',
        'other': 'Hide',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesCreateIntro =>
      'It is created in App Store Connect in preparation: nobody sees it until Apple approves it.';

  @override
  String get pagesCreateFrom => 'Start from';

  @override
  String get pagesFromBlank => 'A blank page';

  @override
  String pagesFromVersion(String version) {
    return 'The app\'s published version ($version)';
  }

  @override
  String pagesFromPage(String name) {
    return 'Another page: $name';
  }

  @override
  String get pagesFirstLocale => 'First language';

  @override
  String get pagesNoPublished =>
      'Apple only allows these pages for iPhone or iPad apps that are already published, and this one has no published version.';

  @override
  String pagesFull(int max) {
    return 'You already have $max pages, Apple\'s limit.';
  }

  @override
  String get pagesCreate => 'Create page';

  @override
  String get pagesCreating => 'Creating the page…';

  @override
  String pagesVersionTitle(String name) {
    return 'Prepare a new version of $name?';
  }

  @override
  String get pagesVersionBody =>
      'It starts from what is published. The current version stays live until Apple approves the new one.';

  @override
  String get pagesVersionCompletes =>
      'If the App Store does not copy the current version\'s languages, screenshots or keywords, Store Desk adds them.';

  @override
  String get pagesCreateCompletes =>
      'If the App Store does not copy every language, text or screenshot from the starting point, Store Desk adds them. Keywords are not copied.';

  @override
  String pagesHideTitle(String name) {
    return 'Hide $name on the App Store?';
  }

  @override
  String pagesShowTitle(String name) {
    return 'Show $name on the App Store?';
  }

  @override
  String get pagesHiddenUntilApproved =>
      'The page will show once Apple approves it.';

  @override
  String get pagesHideAction => 'Hide';

  @override
  String get pagesShowAction => 'Show';

  @override
  String pagesReviewTitle(String name) {
    return 'Add $name to a review draft';
  }

  @override
  String get pagesReviewIntro =>
      'Store Desk does not submit it: when everything is ready, choose “Submit for Review” in App Store Connect. While it is in the draft, its text, screenshots and link cannot change. Once approved, Apple publishes it on its own.';

  @override
  String pagesReviewBlocked(String block) {
    String _temp0 = intl.Intl.selectLogic(
      block,
      {
        'pending':
            'Apply or discard this page\'s changes first: once in the draft they could no longer be sent.',
        'notReady': 'The latest version of this page is not in preparation.',
        'other': 'This page has no languages.',
      },
    );
    return '$_temp0';
  }

  @override
  String get pagesReviewAdd => 'Add to draft';

  @override
  String get pagesChanged =>
      'The page changed in App Store Connect. Nothing was sent: try again.';

  @override
  String get pagesShotsLibrary => 'Choose from the library…';

  @override
  String get pagesUnsentReason => 'Not sent';

  @override
  String get pagesKeywordsOk => 'Use these';

  @override
  String get pagesFewerSizes => 'Only the usual sizes';

  @override
  String pagesShotsReplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Some of the $count current screenshots are not in the library: applying removes them all and leaves only this draft.',
      one:
          'The current screenshot is not in the library: applying removes it and leaves only this draft.',
    );
    return '$_temp0';
  }
}
