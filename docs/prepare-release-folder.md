# Prepare a release folder for Store Desk

This guide covers preparing store texts and images for a new version of any app and loading them into Store Desk. The folder format itself is in [Import a listing draft from a folder](import-draft.md). Store Desk never submits a version for review; you do that in App Store Connect and Play Console.

## Decided formats

| Store | Asset | Size | Notes |
| --- | --- | --- | --- |
| App Store | iPhone screenshots | **6.3" only: 1206×2622** | The size App Store Connect marks as required. No 6.9" set. Apple scales the 6.3" set for other iPhones. |
| App Store | iPad screenshots | 13": 2064×2752 | |
| App Store | Product page header | 3840×1646 PNG | No transparency. |
| App Store | Search results image | 3840×2560 | PNG or JPEG, no transparency. |
| Google Play | Phone screenshots | 1080×1920 | 2 to 8 images. |
| Google Play | 7" and 10" tablet screenshots | Same files as the iPad 13" set (2064×2752) | Google Play accepts them as they are: each side between 320 and 3840 px, long side at most twice the short one. |
| Google Play | Feature graphic | 1024×500 | |

Up to 10 screenshots per App Store size are allowed. All screenshots are PNG without transparency.

When a new App Store version is created, it copies the previous version's screenshots, including any 6.9" set. To drop that set, see [Remove a size you no longer ship](#remove-a-size-you-no-longer-ship).

## 1. Check what the stores have

1. In Store Desk, open the app and check **Versiones**. App Store needs a version in preparation before texts can be imported. Create one in Store Desk or in App Store Connect.
2. Decide which texts change. If only images change, the texts JSON from the previous release can be reused unchanged; the import then shows 0 text fields. A new App Store version starts with the previous version's texts, including What's New.

## 2. Generate the screenshots

Render the screenshots from the app's current code, one set per language and device, so the images match the release. For each language, write them to:

```
<lang>/app-store/iphone/      01-….png … (1206×2622)
<lang>/app-store/ipad-13/     01-….png … (2064×2752)
<lang>/google-play/           01-….png … (1080×1920)
<lang>/google-play/tablet-7/  copy of the iPad 13" set
<lang>/google-play/tablet-10/ copy of the iPad 13" set
```

- Number the files (`01-`, `02-`, …). Store Desk places them in file-name order.
- Use the same `<lang>` folder names as the keys of the texts JSON.
- Check a contact sheet of each language before importing, especially languages with non-Latin scripts.

Example: in Sudokuly, `tool/store_screenshots/generate.sh` renders all 15 languages into `build/store_screenshots/out/<store-locale>/…` and saves the iPhone set at 1206×2622. It needs Flutter, Pillow and fontTools, plus network access for the CJK fonts.

## 3. Generate the promotional images

For each language, add the following:

```
<lang>/app-store/header.png             3840×1646
<lang>/app-store/search-results.png     3840×2560
<lang>/google-play/feature-graphic.png  1024×500
```

Keep text inside Apple's safe areas: 1646×661 at (1097, 493) for the header, and 2168×1030 at (836, 765) for search results.

Example: in Sudokuly, `python3 tool/store_banners/banners.py RAW OUT FONTS franjas <locales…>` builds them from the screenshot renders.

## 4. Write the texts JSON

Put one `.json` file at the top of the folder, using the structure in [Texts JSON](import-draft.md#texts-json):

- Each language key sets `ios_locale` and `play_locale`, the store codes such as `ja` and `ja-JP`.
- Leave out any field you don't want to change.
- Check store limits before importing: App Store name and subtitle are 30 characters, keywords are 100, and promotional text is 170. Google Play title is 30 and the short description is 80.

## 5. Import, simulate, apply

1. In Store Desk, open the app, then **Textos → Importar borrador…**, and choose the folder.
2. Read the summary: the number of text fields, new languages, slots and images, plus every warning. Cancel if a number is unexpected. Nothing is saved until you confirm.
3. **Textos → Simular → Aplicar**, so that new languages exist in each store.
4. **Capturas → Aplicar**: App Store first, then Google Play.
5. Check the result. In Capturas, every cell should read as in the store. Through the MCP, `preview_texts` should show no pending steps, and `list_screenshots` should show the App Store slots per language.
6. Submit the version for review yourself, in App Store Connect and Play Console.

## Remove a size you no longer ship

If the App Store version still has screenshots for a size you no longer ship, such as the 6.9" set copied from the previous version:

1. In **Capturas**, select the languages in the matrix.
2. Click **Vaciar ranura…** and choose the column, such as iPhone 6.9".
3. Apply the screenshots. Store Desk removes those images from the store. Before you apply, **Dejar como en la tienda** undoes the change.

## Import into more than one slot of the same kind

The import folder holds one iPhone set per language. To fill a second iPhone size, import a second folder that contains only the texts JSON and the `iphone` folders. Each import replaces only the slots it fills.
