# Getting started {#start}

Store Desk manages your App Store, Google Play and Microsoft Store apps in one place: regional prices, discounts, listing texts, screenshots, versions and metrics.

## The basic flow

1. Connect your accounts in **Settings › Accounts** (App Store Connect, Google Play, Microsoft Store or the ones you use).
2. In **Apps**, click **Fetch apps** to bring in your apps from the stores.
3. Pick an app in the switcher at the top of the sidebar. You will see its sections: **Overview**, **Pricing**, **Listing** (Texts, Screenshots & images and, on the App Store, Pages) and **Versions**. Games also have **Games**.
4. Make your changes. They are saved as a **draft** on this device.
5. Click **Simulate** to see exactly which requests would be sent. Nothing is sent.
6. Click **Apply** and confirm. Store Desk reads the store again right before sending.
7. Check the result in **History**.

## What Store Desk never does

- It sends nothing until you click **Apply** and confirm.
- It does not submit App Store versions for review and does not release versions. You do that in App Store Connect and Play Console.
- On Google Play, a release always stays as a draft on the track you chose. You roll it out from Play Console.
- On Microsoft Store, changes go to a Partner Center submission with **manual publishing**. It only goes to certification when you click **Send to certification** in Versions, and it doesn't go live until you publish it in Partner Center.

> On Google Play, text and screenshot changes are sent for review when you apply them, because Google does not let you save them without sending them. With managed publishing turned on (Play Console › Publishing overview), they are not published until you click «Publish» there.

## The sidebar

- At the top, the app switcher. «All apps» shows the general Overview and the app list.
- A dot next to a section means it has a draft that is not applied yet.
- At the bottom you see the state of each account (green: connected; grey: not connected; red: failing). Click it to open **Settings › Accounts**.
- **Help** opens this guide. On the Mac it is also in the **Help** menu (⌘?).

# Set up your accounts {#accounts}

Store Desk works with one store or with several. Accounts are set up in **Settings › Accounts**.

## App Store Connect

1. In App Store Connect, go to **Users and Access › Integrations › App Store Connect API**.
2. Create a **team key** with the **App Manager** or **Admin** role. Team keys work for every app in the account.
3. Write down the **Issuer ID** and the **Key ID** and download the **.p8** file. Apple lets you download it only once: keep it somewhere safe.
4. In Store Desk, enter the Issuer ID and the Key ID, click **Choose .p8**, pick the file and click **Test and save**.

If the test fails, check that both IDs belong to the same key and that the key is not revoked.

## Google Play

1. In Google Cloud, create a project (or use one you have) and enable the **Google Play Android Developer API**.
2. Create a **service account** and download its key in **JSON** format.
3. In Play Console, go to **Users and permissions**, invite the service account's email and give it access to your apps with permission to manage products, prices and the store listing.
4. In Store Desk, click **Choose JSON and save** and pick the file.

So that **Fetch apps** can list your Google apps, also enable the **Google Play Developer Reporting API** in the same Google Cloud project (APIs & Services › Library). Without it, you can type the Android package by hand when you create the app.

## Microsoft Store

Microsoft uses a Microsoft Entra ID application associated with your Partner Center account.

1. In Partner Center, open **Account settings › User management › Microsoft Entra applications** and click **Add Microsoft Entra applications** (or create a new one).
2. Give it the **Manager** role. Without it, Store Desk can read but not change anything.
3. Open the application and click **Add key**. Write down the **tenant ID**, the **client ID** and the **client secret**. The secret is shown only once and expires: when it does, create another one and change it here.
4. In Store Desk, enter the three values under **Microsoft Store** and click **Test and save**. Store Desk lists your apps to check that it works.

Microsoft Store only appears in the sidebar when it is connected.

## Where keys are stored

- On the Mac, in the protected macOS Keychain, never in the app's files. Only Store Desk can read them, and it never asks for permission. The first time you open a new version, it moves keys saved by earlier versions there, and macOS may ask once for each.
- On iPhone and iPad, in the device Keychain.
- On Windows, encrypted for your user account.

### Sync keys with iCloud

On the Mac, iPhone and iPad, **Settings › Accounts › Sync keys with iCloud** stores the keys in iCloud Keychain. It is off by default.

- Your other devices with the same Apple ID use the same keys as soon as they turn the option on too. You don't need to link the accounts again.
- Every device that syncs has the same permissions. If you want different permissions on the Mac and the iPhone (for example, read-only on the iPhone), create separate accounts in each store and leave the option off.
- If synced keys from another device already exist when you turn it on, those are used and this device's keys are deleted.
- Removing or changing an account affects every device that syncs.
- When you turn it off, the keys stay only on this device and are deleted from iCloud: the other devices lose them.
- iCloud Keychain must be on. The MCP server key is never synced.

## View and change an account

A connected account only shows its status: whether it is **Connected**, which key it uses, and whether **Overview statistics** are **On** (with the vendor number or the reports bucket) or **Not set up**. Its details stay hidden, so you can't change them by accident.

- To see or change the details, click **Change**. There you can choose another .p8 or JSON, type the vendor number or the bucket and click **Test and save**. **Cancel** closes the form without saving.
- To remove the key from this device, click **Remove**. Store Desk asks you to confirm before deleting it.

# Reports for the Overview {#reports}

Downloads, revenue and ratings in the Overview come from each store's reports. To read them, each account needs one more value in **Settings › Accounts**.

## App Store: vendor number

1. In App Store Connect, open **Payments and Financial Reports** and copy your **vendor number** (digits only).
2. In Store Desk, enter it in **Vendor number** and click **Save and check**.

If it says there are no reports from the last 7 days, check the number. If it says the key has no permission, the key needs access to sales reports.

## Google Play: reports bucket

1. In Play Console, open **Download reports** and click **Copy Cloud Storage URI**. It looks like `gs://pubsite_prod_…`.
2. In Store Desk, paste it in **Reports bucket** and click **Save and check**.

To read Google **revenue**, the service account also needs the account permission **View financial data** in Play Console. Without it, downloads and ratings work, but revenue does not.

## Estimate downloads with Firebase

Google Play takes several days to publish downloads and the App Store takes about one. If your app uses Firebase, Store Desk can estimate the missing days, on Android and on iOS. It is optional and you only set it up once. It uses the Google Play service account, also for iOS apps.

**1. Enable the APIs in Google Cloud**

1. In Google Cloud, pick at the top the project of the service account you use in Store Desk.
2. In **APIs & Services › Library**, search for **Google Analytics Data API** and click **Enable**.
3. Do the same with **Google Analytics Admin API**.

**2. Copy the service account's email**

In **Settings › Accounts › Google Play Console**, next to **Estimate with Firebase**, click **Copy email**. It ends in `.iam.gserviceaccount.com`.

**3. Give it access in Google Analytics**

1. In Google Analytics, pick your app's property. There is one per Firebase project.
2. Go to **Admin** and, under **Property**, open **Access Management**. You need to be an administrator of the property.
3. Click **+ › Add users** and paste the email.
4. Clear the email notification, pick the **Viewer** role and click **Add**.
5. Repeat for each property. If several are in the same Analytics account, you can do it once in the **Access Management** of the **Account**, which gives access to all of them.

**4. Turn it on in Store Desk**

In **Settings › Accounts › Google Play Console**, next to **Estimate with Firebase**, click **Turn on**. Store Desk recognizes each app by its package on Android and its bundle ID on iOS, and says in which stores it found it. If you give access to another property later, click **Check again**.

> If Analytics rejects the email, check that you copied it correctly and try again after a few minutes. If an app is not in Analytics, check in the Firebase console, under **Project settings › Integrations**, that Google Analytics is enabled. If you enable it now, there is only data from that moment on.

## Local copy of reports

Reports already downloaded are kept on this device and only missing ones are requested. **Delete local copy** makes Store Desk download them again. Careful: Apple keeps daily and monthly reports only for a limited time; reports the store no longer has cannot be recovered.

# AdMob {#admob}

AdMob adds ad revenue to the Overview. It is read-only.

1. In **Settings › Accounts › AdMob**, click **Link AdMob** and sign in with your Google account in the browser.
2. When the data arrives, click **Link apps** to say which Store Desk app each AdMob app belongs to. Apps that match are linked automatically. You can **Ignore** the ones you don't want to see.
3. **Update** requests the data again.

To use AdMob on the iPhone without linking again, on the Mac click **Export** (row «Use on iPhone»), move the file to the iPhone with AirDrop or iCloud Drive, import it with **Import from Mac** and delete the file afterwards. The file is not encrypted and gives read access to your account. If **Sync keys with iCloud** is on on both devices, you don't need this: the iPhone already uses the Mac's AdMob account.

**Unlink** deletes the credential from this device. Revenue already saved is kept.

# Apps {#apps}

The **Apps** page (with «All apps» picked) lists the apps Store Desk manages.

## Bring in apps from the stores

Click **Fetch apps**. Store Desk reads the apps in each connected store and lets you choose which ones to add. If an app is on the App Store and Google Play with the same identifier, Store Desk offers to join them into one («Same app in more than one store»). A Microsoft Store app is offered joined to the app with the same name, because Partner Center has no bundle id. You can keep them **Separate**.

## Create an app by hand

Click **New app**, give it a name, pick the App Store Connect app and type the **Android package**. **Test** checks that the Google account can access that package.

## App actions

In each app's actions menu:

- **Edit**: change the name or the link with each store. This is where you link the **Microsoft Store** app (you pick its Partner Center app). If it is a game, turn on **This is a game** and enter its Play Games ID.
- **Choose icon…** and **Refresh icon**: if each store has a different icon, choose which one Store Desk uses.
- **Merge with an app from another store…**: join two apps that are the same, whatever their stores and even if their names differ. It lists registered apps and apps from your store accounts where this app isn't yet.
- **Split off App Store…**, **Split off Google Play…**, **Split off Microsoft Store…**: move that store to a new app; the rest stays here.
- **Remove from Store Desk**: removes it from Store Desk. The stores do not change and its history is kept.

> A Store Desk app is one Apple ID and one Google package. A universal app (iOS and macOS in the same Apple record) is one app. A Mac app with its own record is a different app.

# Overview and metrics {#overview}

## Overview of all apps

With «All apps» picked, **Overview** shows the totals for all your apps and a card per app with downloads, revenue and rating.

- **Date range**: 7 days, 30 days, 90 days, 1 year or All. Each figure is compared with the previous period.
- **Chart**: click Downloads, Revenue or Ads in the totals to see how it evolved; click the same figure again to hide it. The grey line is the previous period. You can split the total by store or by app.
- **Changes in this period**: what you applied from Store Desk, numbered on the chart too, with the daily average of the 7 days before and the 7 days after in that app and those stores. The date is when it was sent: a version or new texts can go live later. The difference shows what happened, not why.
- **Revenue** is always revenue minus refunds, on every screen.
- **Google Play downloads** count every install, reinstalls included.
- **Estimated downloads**: if you turn on the estimate with Firebase, downloads include the ones calculated for the days Google Play or the App Store have not published yet, and below you see how many they are; on a phone, tap that note to see the days and stores. In the 7-day and 30-day charts they use a dashed line. Firebase counts the first time the app is opened after installing it, not the download, and Store Desk adjusts it with how much the two figures have differed in each app's recent weeks. They also appear in the widgets. They are not used in the comparison with the previous period or in «Changes in this period». When the store's figure arrives, it replaces them.
- **Rating**: on the App Store, the average of the countries where you have downloads; on Google Play, the average Google reports; on Microsoft Store, the average of all star ratings.
- **Microsoft Store**: app downloads and revenue from the app and its add-ons, without taxes and in US dollars. Microsoft doesn't give refunds in its API, so they are not subtracted.
- Only the cards of the stores the app is in are shown. If a store is linked but its account is not connected, the card says so.
- **Not applied yet** lists the drafts of every app that you have not applied.

## How data is updated

The first time an account can read reports, Store Desk downloads the whole history and keeps it per day on this device. After that it only asks for what is new. Changing the date range does not use the network: it only filters the saved data. **Refresh** (or **Refresh all**) forces a new read.

Stores publish reports with a delay: «Data until…» shows the last day available.

## Overview of one app

Picking an app opens its Overview: the totals for the period with their chart and changes, publishing state in each store and what is pending in that app. Without access to the reports, you only see each store's card.

# Pricing {#pricing}

In **Pricing** you set the price of the app, its products (in-app purchases) and its subscriptions in each country.

## How Store Desk works out the price

For each country, Store Desk starts from a **base price in US$**, adjusts it for **purchasing power** (purchasing power parity, PPP) and converts it to the local currency.

- **Min. factor** and **Max. factor** limit how far the price can go below or above the base.
- **Ending**: automatic, always .99, or round numbers.
- On Apple the closest real **price point** is chosen. On Google the price is rounded and the store's limits are respected (turn on **US$10,000 limit** if your Google account allows higher prices).
- By default **each store's exchange rates** are used. If a store does not give its own, the PPP table's rate is used and the row warns you: check it before applying.
- Each app uses the default PPP table unless you pick another one in Pricing.

## Change prices

1. Pick a product in the list on the left.
2. Enter the base price and adjust the factors and the ending.
3. The table shows, for each country, the current price, the proposed one and the difference. Use search and the filters (With changes, No exchange rate, Fallback exchange rate).
4. Tick the territories you want to change (**All** or **None** to go faster).
5. Click **Simulate** to see the requests, then **Apply**.

**Export CSV** saves the table to a file.

## Good to know

- **Apple, in-app purchases**: the whole price schedule is sent. Manual prices you don't tick are kept, and so are dated prices (discounts or scheduled changes).
- **Apple, subscriptions**: by default current subscribers keep their price. Change it in **Settings › General**.
- **Google**: only regions the product already has are changed. For subscriptions, the new price is for new subscribers; migrating current ones is done in Play Console.
- The app's price on Google Play is managed in Play Console. Free apps are not edited.

# Discounts {#discounts}

Temporary discounts are created from **Pricing**, with the product picked: **Show discounts › New discount**.

1. Enter the **percentage** (1 to 99), the **first day** and the **last day** (included). Days are read in the time zone shown, the same for both stores.
2. Choose the **stores**.
3. Check the table: rows with ⚠ have a real discount more than 5 points away from the one you asked for, or are at the store's minimum price.
4. Click **Simulate** and then **Apply**.

Limits:

- A discount lasts at most one year and starts tomorrow at the earliest (Pacific time on the App Store).
- There can be only one scheduled or active discount per product.
- On the App Store, the product must be approved.
- For now there are no discounts for the app price or for subscriptions.

To end a discount, remove it from its row in the discount list and confirm with **Remove**. A discount created outside Store Desk is removed from App Store Connect.

# PPP tables {#ppp}

**Settings › PPP** holds the price level index per country and the fallback exchange rates the price calculation uses.

- **Built-in** holds the factory values. It is read-only: **Duplicate** makes a copy you can change.
- **New PPP** creates a new table. **Use as default** makes it the default for every app.
- Each saved change creates a **new version**. You can open earlier versions; saving one creates another version with those values.
- **Import CSV…** loads values in the form `ISO;value` (indices, United States = 1) or `CURRENCY;units per US$1` (exchange rates).
- **Download current rates** (ExchangeRate-API) and **Download from the World Bank** (price level index) bring in public data. They only work on a table of your own, not the built-in one.

If a value is more than double or less than half the factory one (or an exchange rate more than three times or less than a third), Store Desk asks you to confirm in case it is a typo.

History records which table and version each price change used.

# Listing texts {#texts}

In **Texts** you edit each store's listing texts, per language.

## Which fields there are

- **App Store**: name, subtitle, privacy policy URL and support URL (whole listing); description, keywords and promotional text (version).
- **Google Play**: title, short description and full description.
- **Microsoft Store**: description, short description, product features and keywords (one per line) and what's new in this version. The name is one of your reserved names and is changed in Partner Center.
- **What's new** is written in **Versions**, when you prepare the version.

Each field carries a tag: **Version** (ships with that version) or **Whole listing** (changes for everyone as soon as it is approved).

## Read-only fields

On the App Store, description, keywords and what's new can only change while a version is being prepared. Name and subtitle, while there is editable app information. To unlock them, click **Prepare version**, enter the number and apply: the version is created when you apply, together with the texts.

## Editing

- The language list shows which languages have changes or warnings. Use the **With changes** and **With warnings** filters.
- Store Desk warns about what the store would reject: texts over the limit, empty required fields, repeated keywords or keywords already in the name, spaces next to commas.
- **Add language…** adds a new language; you can copy the texts of another one.
- **Copy URLs to other languages…** fills the privacy and support URLs in languages that don't have them.
- **Discard** returns a field, a language or the whole draft to the store's text.

## Simulate and apply

**Simulate** shows what will be sent, what is left out and why, and the **conflicts**: texts that changed in the store after you started editing. **Apply** reads the store again and does not send a field that changed in the meantime.

> Reading Google Play opens and closes an edit. If someone has another edit open with the same account, it may be interrupted.

## Microsoft Store

Texts are read from the Partner Center submission in progress or, if there is none, from the last published one. When you apply, Store Desk creates a new submission (a copy of the last published one) or uses the one not sent yet, puts the texts in it and saves it with manual publishing. **It does not send it to certification**: you do that in **Versions** or in Partner Center, when the submission has everything you want.

Limits: 20 features of 200 characters and 7 keywords of 40 characters, with 21 words in total.

> If a submission is already in certification, nothing can change until it finishes. And if you edit in Partner Center a submission that Store Desk created, Microsoft no longer lets the API change it: finish that submission there.

# Import draft (listings from a folder) {#import}

**Import draft…**, in **Texts**, loads an app's texts and images from a folder on disk in one go. It is for preparing a version in many languages without filling field by field. Nothing is sent to the stores: afterwards you review, simulate and apply as usual.

## Folder layout

```
<folder>/
├── listings.json                texts (required)
├── es/                          a language, as in the JSON
│   ├── app-store/
│   │   ├── iphone/              iPhone screenshots
│   │   ├── ipad-13/             iPad 13" screenshots
│   │   ├── header.png           header (optional)
│   │   └── search-results.png   search (optional)
│   └── google-play/
│       ├── 01-….png             phone screenshots
│       ├── tablet-7/            7" tablet (optional)
│       ├── tablet-10/           10" tablet (optional)
│       └── feature-graphic.png  feature graphic (optional)
└── ja/ …
```

- Each language folder name must match a key in the JSON (`es`, `ja`, `zh-Hans`…). Folders that match no key are ignored. They can be at any depth.
- Images in PNG or JPEG, up to 50 MB. They are placed in file-name order: number them (`01-`, `02-`…).
- Everything is optional except the JSON. A folder with only `google-play/` changes only Google Play images.

## The texts JSON

Store Desk reads the first `.json` in the folder with this shape (up to 5 MB). The top-level key is the language:

```
{
  "es": {
    "ios_locale": "es-ES",
    "play_locale": "es-ES",
    "ios": {
      "name": "…", "subtitle": "…",
      "keywords": "…,…,…", "promo": "…",
      "description": "…", "whats_new": "…",
      "privacy_url": "…", "support_url": "…"
    },
    "play": { "title": "…", "short": "…", "full": "…" }
  }
}
```

- `ios_locale` is the App Store code (`es-ES`, `ja`, `zh-Hans`…) and `play_locale` the Google Play one (`es-ES`, `ja-JP`…). Without one of them, that language is not touched in that store. At least one is needed.
- Any field can be left out. Empty ones are ignored.
- Google Play release notes don't go here: they are written in **Versions**.

## Where each image goes

- `app-store/iphone/` and `app-store/ipad-13/`: to the first iPhone or iPad size that accepts every image, up to 10.
- `app-store/header.*`: product page header (3840×1646 or 5244×2950, PNG without transparency).
- `app-store/search-results.*`: search results image (1920×1280 to 3840×2560, or 5244×2950).
- `google-play/*`: phone screenshots, 2 to 8.
- `google-play/tablet-7/` and `tablet-10/`: tablet screenshots, up to 8.
- `google-play/feature-graphic.*`: feature graphic, 1024×500.

## What the import does

1. Choose the folder. Store Desk reads it together with the stores' current listings.
2. A summary shows how many text fields, new languages, slots and images are imported, and warnings about anything skipped. If something looks wrong, cancel: nothing is saved until you click **Save to draft**.
3. Each text enters the draft as a change on top of the store's current value. Languages the store doesn't have are added as new languages. Each imported slot replaces the one in the draft; everything else is kept.

> On the App Store, texts need an editable version or a version prepared in Store Desk. Prepare it before importing.

## Order to apply

1. **Texts › Simulate › Apply**, so the new languages exist in each store.
2. **Screenshots & images › Apply**, App Store first and then Google Play.
3. Submit the version for review yourself in App Store Connect and Play Console.

To fill a second slot of the same kind (for example another iPhone size), import another folder with only the JSON and the `iphone` folders. Each import replaces only the slots it fills.

# Screenshots and images {#screenshots}

In **Screenshots & images** you manage each store's screenshots and promotional images, per language and device.

## The matrix

The main view is a table: one row per language and one column per device. Each cell shows whether it matches the store, has a draft not applied yet, is missing a required set, has an image that doesn't fit, or the language doesn't exist in that store. Use search, the filters (**With changes**, **Incomplete**, **With problems**) and **Main devices only** to focus.

You can select several languages and:

- **Copy screenshots from another language…**
- **Empty slot…**: leaves a column empty; when you apply, its images are removed from the store. Useful for a size you no longer ship.
- **Leave as in the store**: removes your changes from the draft.

## Edit one language

Click a language to open its editor. Each device is a collapsible group showing what is in the store and the draft. The **Image library** on the right keeps your images (they are copied into Store Desk); it shows only those that fit the open group. You can reorder, take out or add images, bring them from another language or use the App Store ones on Google Play.

## Promotional images

- **App Store**: product page header and search results image, one per device. They go with the version being prepared and only show on iOS and iPadOS 27 or later.
- **Google Play**: feature graphic (1024×500), icon (512×512) and TV banner (Android TV apps only).

## Apply

- **App Store**: the screenshots in the slots that change are replaced. The version must be in preparation. The App Store takes a little while to process each image.
- **Google Play**: first **Upload and validate**, which tests the slots in a temporary edit without sending anything. Then choose **Send to Google Play for review** or **Keep local draft**.

If the App Store is still processing images or something is left half done, the slot says so: apply again in a few minutes.

# Versions {#versions}

**Versions** shows the app's versions in each store and lets you prepare the next one. Store Desk prepares the version; it never submits it for review or releases it.

## See the versions

Each store has its card with the version's state (in preparation, in review, ready for release, released…), the build or version codes, the release type and the rollout percentage. Below, **Version content by language** sums up what's new, screenshots, promotional images and texts, and lists the languages that need attention.

## Prepare a new version

Click **Prepare new version** and enter the **version number**. Then, for each store:

**App Store**

- **Platform** (if the app has several).
- **Build**: pick one already processed. Store Desk does not upload Apple binaries: upload it first with Xcode or Transporter.
- **Release**: manual, after approval or scheduled (with a date).
- **7-day phased release**: turn the gradual release on or off.
- **What's new** per language.

**Google Play**

- **Track**: production, open testing, closed testing, internal testing or a custom one.
- **App bundle (.aab)**, optional: it is uploaded when you apply and its versionCode is added to the release. Without an .aab, tick a versionCode already on Google Play.
- **Release name** and **what's new** per language (up to 500 characters). **Copy from App Store** reuses Apple's.

Then **Simulate** and **Apply**. On the App Store the version is created and its data filled in. On Google Play the release stays **as a draft** on the chosen track; you roll it out from Play Console.

> On the Mac, permission to read the .aab lasts while Store Desk is open. If you quit the app before applying, pick the file again.

**Discard draft** deletes what you prepared on this device, without touching the stores.

## Microsoft Store

If the app is on Microsoft Store, its card appears at the top: the submission in progress (its status, its packages and what Microsoft says) and the last published one.

- **Upload MSIX package**: pick the .msix (or .msixbundle) and confirm. It is added to the submission not sent yet (or a new one) and uploaded to Partner Center. It is not sent to certification.
- **Send to certification**: sends the submission in progress, with everything in it (texts, packages…), to Microsoft certification with **manual publishing**. When Microsoft approves it, you publish it in Partner Center.

# Custom product pages {#pages}

**Pages**, inside **Listing**, brings together your App Store custom product pages: versions of your listing with their own promotional text and screenshots, each with its own link. Apple allows up to 70 per app, only for iPhone and iPad apps that are already published. Google Play does not let you manage its own from outside Play Console.

## See a page and copy its link

Choose a page in the list to see its state, languages, text, screenshots and keywords. **Copy link** copies the address so you can use it in ads, emails or social posts.

## Create a page

Click **New page**, give it a name (only you see it) and choose what to start from: the app's published version, another page or a blank one. It is created in App Store Connect in preparation: nobody sees it yet.

## Edit

- The **promotional text** (170 characters), the **screenshots** and the **keywords** belong to each language. **When the app opens, go to** is a deep link into your app, the same in every language (iOS 18 or later).
- Screenshots come from the same image library as **Screenshots & images**.
- Changes are saved as a draft. **Simulate** shows what would be sent and **Apply** sends it once you confirm.
- An approved page cannot change directly: click **Prepare new version**. The published one stays live, with the same link, until Apple approves the new one.

## Keywords

With **Assign keywords…** you choose which searches can show this page instead of the default one. The list comes from the keywords of your app's approved version. Use each keyword on one page only.

> On a published page, a keyword change may show on the App Store when you apply it, without review. Store Desk warns you first.

## Show, hide and review

- **⋯ › Hide on the App Store…** makes people who open the link stop seeing the page. You can show it again.
- **⋯ › Add for review on the App Store…** adds it to a draft submission. Store Desk does not submit it: choose **Submit for Review** in App Store Connect. Once Apple approves it, it is published on its own.

Store Desk does not delete pages or languages; do that in App Store Connect.

# Games {#games}

**Games** brings together the achievements and leaderboards of Game Center (App Store) and Play Games Services (Google Play). Those with the same name in both stores share a row.

The section appears if the app's published page has Game Center. If not, open **Edit** in the app's actions menu and turn on **This is a game**.

## Connect Google Play

1. In Play Console, open the game and go to **Grow › Play Games Services › Setup and management › Configuration**. Copy the **project ID** (numbers only).
2. In Store Desk, open **Games**, paste the ID and click **Bring in achievements**. If the section isn't there, open **Edit** in the app's actions menu and turn on **This is a game**.
3. The service account needs permission to edit games in Play Console › Users and permissions.

The App Store needs nothing else: the same API key is used. If the game does not have Game Center yet, turn it on in App Store Connect first.

You don't need to import what is already in the stores: Store Desk reads it when you open Games.

## Review

- Switch between **Achievements**, **Leaderboards** and **Sets** (App Store only). Choose one in the list and its details open next to it.
- **⋯ › To review** shows those with missing languages, missing icons or different details in each store. Remove the filter with the ✕.
- Below the list you see the points used: the App Store allows 1000 in total and Google Play 2000.
- If two rows are the same achievement under different names, open the App Store one and use **⋯ › Match with Google Play…**.

## Create and edit

Click **New achievement** (or **New leaderboard**, or **New set**) or choose one in the list. Texts come first: switch language in the drop-down, which also adds or removes languages. Points and the other details are below, in **Details › Change**. **Also create in…** copies to the other store an item that is in only one.

- Locked fields can no longer be changed because the item is published.
- **⋯ › Archived** (App Store) removes it from the game without deleting it. Store Desk does not delete achievements or leaderboards.
- **Recurring** (App Store) resets a leaderboard every so often.
- **⋯ › Reorder in App Store** changes the order players see.

## Import achievements from a file

To create or complete many App Store achievements at once, use **⋯ › Import achievements from a file…**. You need a UTF-8 CSV with one row per achievement and language; **Save a template** gives you one with examples (not on iPhone or iPad).

- **id**, **reference_name**, **points**, **hidden** and **repeatable** belong to the achievement: its first row is enough. In the others, repeat the **id** or leave it empty.
- **locale**, **name**, **before_earned** and **earned** belong to each language.
- **icon** is the file name of the icon. If you give it in one language only, it is used for all.

Choose the CSV and the icons together, or a ZIP with everything. Before importing you see what goes in and what doesn't. Nothing is sent until you click **Apply**.

You can import the same file again. An achievement that already exists is matched by its **id** (or by **reference_name** if there is no id) and only what changes goes in: texts, new languages and icons. An empty cell deletes nothing, and the points of a published achievement don't change. If the file says an achievement has its changes in the draft, you only have to apply them.

For Google Play, import achievements in Play Console, which does accept icons.

## Icons

- **App Store**: one 1024 × 1024 PNG or JPEG per language. It is uploaded when you apply.
- **Google Play**: Google does not allow sending icons from outside Play Console. For new achievements, choose a 512 × 512 icon and use **⋯ › Achievements ZIP for Play Console**. Import it in Play Console and remove those achievements from the draft: if you also apply them, they are created twice.

## Add for review in the App Store

**⋯ › Add for review in the App Store…** adds the prepared achievements, leaderboards and sets to a draft submission in one go, without opening each one. It uses the draft that already exists or creates a new one. Anything incomplete or with changes not applied yet is listed with the reason.

Store Desk does not submit the draft: when everything is ready, click **Submit for Review** in App Store Connect. While an item is in the draft, its texts and icons can't be changed; to change them, first remove it from the draft in App Store Connect.

The first achievements, leaderboards or sets of an app must go with an app version that uses Game Center. Add that version to the same draft in App Store Connect.

## Apply

**Simulate** shows what would be sent; **Apply** sends it once you confirm. Nothing is submitted for review or published:

- **App Store**: texts and icons are left ready. Then add them for review, as explained above.
- **Google Play**: they stay as a draft. Publish them yourself in Play Console › Play Games Services.

> On the App Store, the points, visibility, order and other details of an item already published may change for players as soon as you apply, without review. Store Desk warns you first.

# Drafts and «Not applied yet» {#drafts}

Everything you change in Texts, Screenshots & images, Pages, Versions and Games is saved as a draft on this device until you apply it. You can quit Store Desk and carry on another day.

- In the sidebar, a dot marks sections with a draft.
- **Not applied yet**, in the Overview, lists the drafts of every app; **Open** takes you to each one.
- The pending bar on each screen sums up what will change and has **Discard**.
- Drafts are not shared between devices: what you prepare on the Mac does not show up on the iPhone.

# History {#history}

**History** keeps everything sent to the stores, grouped by day: prices, discounts, texts, versions, screenshots, pages and games.

- Filter by kind, search by app or detail, or tick **Only with failures**.
- Each entry shows whether it was applied, partial or failed. Open it to see the detail of each request.
- History is local: it is not deleted when you remove an app.

# Settings {#settings}

## General

- **Appearance**: system, light or dark.
- **Language**: system, Spanish or English.
- **Use each store's exchange rates**: when off, the PPP table's rates are used.
- **Keep the price for current Apple subscribers**: when off, price drops apply to everyone and increases ask for their consent.
- **Google Play regions version**: fallback only; change it if Google asks for a newer one.
- **Copy backup**: copies your local data (apps, settings, tables, history) to the clipboard. It does not include keys.
- **View-only mode**: see below.
- **Demo mode**: see below.

## View-only mode

With **View-only mode** on, you see downloads, revenue, prices, texts, screenshots, versions and games, but you cannot edit them or send anything to the stores. It uses the same keys: you don't need others with fewer permissions.

- It is off by default and is set on each device. You can have it on your phone and not on your computer.
- To edit, click **Turn on editing** in the bar shown inside each app. To go back to only viewing, turn it on again in Settings › General.
- Drafts are not lost: they are still there when you turn editing on again.
- What only changes Store Desk is still available: importing, creating or removing apps, accounts and PPP tables.

## Demo mode

With **Demo mode** on, Store Desk shows sample apps with made-up data and store publishing turned off. Use it to explore the app or take screenshots without touching your accounts. Turning it off (or restarting the app) takes you back to your data.

# AI agents (MCP) {#mcp}

The **MCP server** lets AI agents on this computer (Claude, Cursor…) look up your apps, products, prices, texts, versions and screenshots. It is **read-only**: an agent cannot change anything in the stores.

1. In **Settings › Accounts › MCP server**, turn on **Serve AI agents**.
2. In **How to connect an agent**, copy your agent's block (Claude Code, Cursor and others, Claude Desktop). It already has the address and the key.
3. Paste it into the agent's configuration.

- It only works while Store Desk is open and only from this computer.
- Don't share the key. **New key** invalidates the old one at once; you will need to update it in each agent.
- If it says the port is busy, quit the other program using it and click **Retry**.

# Widgets {#widgets}

Store Desk has widgets for the Mac desktop and the iPhone and iPad Home Screen, in small and medium sizes. They show downloads and revenue for the period you choose (today, 7 days, 30 days, 90 days or this month), the change on the previous period and how many drafts you have not applied yet. In «Edit Widget» you also choose which figures appear: downloads, revenue and ads (these, if you connected AdMob). The medium one adds a daily chart, and there you choose whether it shows downloads, revenue, ads, or revenue and ads together, and whether it uses bars or a line. If you turned on the estimate with Firebase on that device, downloads include the estimated ones and the widget says how many they are.

Widgets use the data saved on the device: open Store Desk now and then so they stay up to date.

# Common problems {#troubleshooting}

## Google Play

- **«Sends this app for review automatically»**: for some apps Google does not let you save changes without sending them. Nothing was applied. Check Play Console › Publishing overview.
- **Google daily limit**: Google limits queries and saved changes per day. They reset at midnight in California (around 9:00 in Spain).
- **My apps are not listed**: enable the Google Play Developer Reporting API or type the package by hand.
- **No Google revenue**: the service account lacks the «View financial data» permission.
- **The estimate with Firebase shows an error**: if it says an API has not been used or is disabled, enable it in the Google Cloud project it names and wait a few minutes. If no app matches, give the service account viewer access to the Google Analytics property of each Firebase project.

## Microsoft Store

- **«A submission is in progress»**: the submission is already in certification or publishing. Wait until it finishes.
- **The API can't change the submission**: it was edited in Partner Center. Finish or delete it there.
- **It doesn't connect**: check that the Entra ID application has the Manager role in Partner Center and that the client secret hasn't expired.

## App Store

- **Read-only fields**: prepare a new version (in Texts or in Versions).
- **«The App Store is still processing the images»**: wait a few minutes and apply again.
- **No builds**: upload the build with Xcode or Transporter and wait for it to finish processing.

## In general

- **Choosing a .p8 or JSON does nothing**: if the file is in iCloud and not downloaded, Store Desk cannot read it and says so after 15 seconds. In Finder, right-click it › **Download Now** and choose it again.
- **The store is busy (503)**: Store Desk sends in batches and retries on its own.
- **«The store changed»**: someone changed something in the store while you were editing. Nothing was sent: simulate again.
- **macOS asks for Keychain permission**: this only happens once, while keys from an earlier version are moved. Click «Always Allow».
- **The local data file could not be read**: Store Desk keeps a copy of the file as it was and tells you where.
- **The buttons to edit or apply are missing**: view-only mode may be on. Click **Turn on editing** in the app's bar.
- **Something fails and it is not on this list**: open **About › Report a bug** to tell us on GitHub. For questions and ideas, use **About › Community**.

# Your data {#data}

- Store Desk connects directly to App Store Connect, Google Play, Microsoft Partner Center and AdMob. There is no server in between.
- Keys go to the device Keychain (or, on Windows, encrypted for your user). They only leave it if you turn on **Sync keys with iCloud**: then they go to your iCloud Keychain, managed by Apple, and never to Mainel Studio.
- Apps, settings, drafts and history live in a local file. On the Mac: `~/Library/Application Support/com.mainelstudio.store-desk/store_desk.json`.
- Images you add to the library are copied into Store Desk's folder.
- Store Desk includes no AI model. An agent connected over MCP only receives what it asks for.
