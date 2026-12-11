# Import a listing draft from a folder

For the whole process, from generating images to applying, see [Prepare a release folder](prepare-release-folder.md).

**Importar borrador…** (Import draft) on the **Textos** page loads store texts and images for one app from a folder on disk into the app's local draft. Nothing is sent to App Store or Google Play. After the import, review the draft, then use **Simular** and **Aplicar** as usual.

## Folder layout

```
<folder>/
├── <any-name>.json                 # listing texts, required
├── <lang>/                         # one folder per language key in the JSON
│   ├── app-store/
│   │   ├── iphone/                 # iPhone screenshots, in file-name order
│   │   │   ├── 01-….png
│   │   │   └── …
│   │   ├── ipad-13/                # iPad 13" screenshots, in file-name order
│   │   │   └── …
│   │   ├── header.png              # product page header (optional)
│   │   └── search-results.png      # search results image (optional)
│   └── google-play/
│       ├── 01-….png                # phone screenshots, in file-name order
│       ├── …
│       ├── tablet-7/               # 7" tablet screenshots (optional)
│       ├── tablet-10/              # 10" tablet screenshots (optional)
│       └── feature-graphic.png     # feature graphic (optional)
└── <lang>/…
```

- `<lang>` must match a top-level key in the JSON, such as `es`, `ja`, or `zh-Hans`. Folders that match no key are ignored. The key itself is not a store locale. Store locales come from `ios_locale` and `play_locale`.
- The `<lang>` folder can be anywhere below the chosen folder. Store Desk searches recursively and does not follow symbolic links.
- Images must be PNG or JPEG (`.png`, `.jpg`, `.jpeg`). Files larger than 50 MB are skipped. Other files are ignored.
- Screenshots are placed in file-name order. A number prefix such as `01-`, `02-`, … keeps the order explicit.
- Every part is optional except the JSON. For example, a folder that has only `google-play/` updates only Google Play images.

## Texts JSON

Store Desk reads the first `.json` file in path order, up to 5 MB, that has this structure. The top level is an object keyed by language:

```json
{
  "es": {
    "ios_locale": "es-ES",
    "play_locale": "es-ES",
    "ios": {
      "name": "…",
      "subtitle": "…",
      "keywords": "…,…,…",
      "promo": "…",
      "description": "…",
      "whats_new": "…"
    },
    "play": {
      "title": "…",
      "short": "…",
      "full": "…"
    }
  },
  "ja": { "ios_locale": "ja", "play_locale": "ja-JP", "ios": { … }, "play": { … } }
}
```

| Key | Store field |
| --- | --- |
| `ios_locale` | App Store locale code, such as `en-US`, `de-DE`, `ja`, or `zh-Hans`. Leave it out to skip App Store for that language. |
| `play_locale` | Google Play language code, such as `en-US`, `ja-JP`, or `zh-TW`. Leave it out to skip Google Play for that language. |
| `ios.name` | App Store name (app information) |
| `ios.subtitle` | App Store subtitle (app information) |
| `ios.keywords` | Keywords (version) |
| `ios.promo` | Promotional text (version) |
| `ios.description` | Description (version) |
| `ios.whats_new` | What's New (version) |
| `play.title` | Google Play title |
| `play.short` | Short description |
| `play.full` | Full description |

Each language needs at least one of `ios_locale` or `play_locale`. Any field can be left out. Empty fields and fields that are not text are ignored. Other keys are ignored.

## Images and where they go

| File | Store slot | Requirements checked |
| --- | --- | --- |
| `app-store/iphone/*` | The first iPhone size whose specification accepts every image. We ship 6.3" (1206×2622), see [Prepare a release folder](prepare-release-folder.md#decided-formats) | App Store image specifications for that size, up to 10 images |
| `app-store/ipad-13/*` | The first iPad size whose specification accepts every image, such as 13" | App Store image specifications for that size, up to 10 images |
| `app-store/header.*` | Product page header, all devices | 3840×1646 or 5244×2950 PNG, no transparency |
| `app-store/search-results.*` | Search results image, all devices | 1920×1280 to 3840×2560, or 5244×2950; PNG or JPEG, no transparency |
| `google-play/*` | Phone screenshots | Google Play limits, 2 to 8 images |
| `google-play/tablet-7/*` | 7" tablet screenshots | Google Play limits, up to 8 images |
| `google-play/tablet-10/*` | 10" tablet screenshots | Google Play limits, up to 8 images |
| `google-play/feature-graphic.*` | Feature graphic | 1024×500 |

The App Store sizes come from App Store Connect each time you import. The values above are those App Store Connect reported on 2026-12-10. If no slot accepts an image, Store Desk lists the image in the summary and does not import it.

## What the import does

- **Texts:** Each field is added to the draft as an edit against the current store value. A locale the store does not have yet is added as a new language. App Store texts need an editable version, or a version prepared in Store Desk. App Store name and subtitle also need editable app information. When two languages map to the same store locale, the first one wins.
- **Images:** The images used are copied into the app's image library. Each imported slot replaces that slot in the draft. Other slots and other draft edits are kept.
- **Summary:** Before anything is saved, a dialog shows the number of text fields, new languages, image slots, and images, and every warning. Nothing changes until you confirm.

## Apply order

1. **Textos → Simular → Aplicar**, so new languages exist in each store.
2. **Capturas → Aplicar**, for App Store and then for Google Play.

Neither step submits the version for review.
