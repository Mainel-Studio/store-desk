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

The macOS login Keychain holds credentials under the service name `com.mainelstudio.storedesk`. Only the desktop app reads them without asking. The CLI and the stdio MCP read them through `/usr/bin/security`, so macOS asks for permission each time they need a key: choose **Allow**, not **Always Allow**, which would let any program of your account read the keys silently. An agent can use the MCP served by the app (Settings) instead, which needs no prompt. Run the desktop app, CLI, and MCP under the same macOS account so they can use the same Keychain entries. Versions after 1.0.2 move entries saved by 1.0.2 and earlier to this stricter access the first time the app opens.

Linked apps, settings, and local history are stored in `~/Library/Application Support/com.mainelstudio.store-desk/store_desk.json`. Keep that file and any exports private if they contain account or product details you do not want to share. An MCP client receives the catalog and pricing results it asks Store Desk to return.
