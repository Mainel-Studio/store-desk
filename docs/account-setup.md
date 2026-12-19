# Connect your store accounts

Store Desk can work with either store on its own. Configure credentials in the desktop app under **Cuentas** (Accounts), then link an app in the catalog.

## App Store Connect

1. In **Users and Access → Integrations**, select **App Store Connect API** and create a team API key. Choose a role that covers the operations you want to perform. Apple team keys apply across the account's apps.
2. Record the issuer ID and key ID, then download the `.p8` private key. Apple makes the private key available for download once.
3. In Store Desk, enter the issuer ID and key ID, select the `.p8` file, and click **Probar y guardar** (Test and save).

See [Apple's App Store Connect API setup guide](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/).

## Google Play

1. In Google Cloud, enable the Google Play Android Developer API and create a service account with a JSON key.
2. In Play Console under **Users and permissions**, invite the service account's email address and grant access to the apps and operations you need.
3. In Store Desk, click **Elegir JSON y guardar** (Choose JSON and save).

For automatic app discovery, open **APIs & Services → Library** in the Google Cloud project that owns the service account. Find **Google Play Developer Reporting API** and click **Enable**. The service account also needs access to the apps in Play Console. If discovery is unavailable, enter the Android package name manually when linking the app.

See [Google's Play Developer API setup guide](https://developers.google.com/android-publisher/getting_started).

## Storage and access

On macOS the desktop app keeps credentials in the data protection Keychain (service `com.mainelstudio.storedesk`), the same kind iOS apps use. Only Store Desk can read them, and it never shows a Keychain prompt, not even after a rebuild. The first time a new version opens, it moves the keys saved by earlier versions out of the login Keychain; macOS may ask once per key during that move. The standalone CLI and stdio MCP cannot read these keys: connect agents to the MCP served by the app (Settings → Accounts → MCP server).

**Sync keys with iCloud** (Settings → Accounts, macOS and iOS, off by default) moves the store keys to iCloud Keychain items (service `com.mainelstudio.storedesk.sync`, synchronizable, keychain group `$(AppIdentifierPrefix)com.mainelstudio.store-desk`). Every Mac, iPhone and iPad with the same Apple ID that turns the switch on reads the same keys, so they all get the same store permissions; for different permissions per device, create separate store accounts and leave the switch off. Turning it on keeps synced keys that already exist and deletes this device's local copies; turning it off copies the keys back to this device and deletes them from iCloud, so the other devices lose them. Copies are read back before anything is deleted. The MCP key never syncs.

Linked apps, settings, and local history are stored in `~/Library/Application Support/com.mainelstudio.store-desk/store_desk.json`. Keep that file and any exports private if they contain account or product details you do not want to share. An MCP client receives the catalog and pricing results it asks Store Desk to return.
