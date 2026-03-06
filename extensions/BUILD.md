# Browser Extension Build Guide

## Shared Source

All extensions share the same core code in `shared/`:
- `mfwa-api.js` — API client for communicating with mfwa daemon
- `popup.html` + `popup.js` — Extension popup UI
- `background.js` — Background service worker (badge counts, request monitoring)
- `content.js` — Content script (inline block indicators, banner notifications)

## Chrome / Edge / Brave / Arc / Opera

1. Copy shared files into `chrome/`:
   ```bash
   cp shared/*.js shared/*.html chrome/
   ```
2. Load as unpacked extension:
   - Navigate to `chrome://extensions`
   - Enable "Developer mode"
   - Click "Load unpacked"
   - Select the `chrome/` directory
3. For distribution: `zip -r mfwa-chrome.zip chrome/`

## Firefox

1. Copy shared files into `firefox/`:
   ```bash
   cp shared/*.js shared/*.html firefox/
   ```
2. Load as temporary extension:
   - Navigate to `about:debugging#/runtime/this-firefox`
   - Click "Load Temporary Add-on"
   - Select `firefox/manifest.json`
3. For distribution: `zip -r mfwa-firefox.zip firefox/`

## Safari

Safari Web Extensions require an Xcode project wrapper:

1. Create the Xcode project:
   ```bash
   xcrun safari-web-extension-converter safari/ \
     --project-location safari/xcode \
     --app-name "mfwa Safari Extension" \
     --bundle-identifier io.hedonistic.mfwa.safari \
     --swift \
     --macos-only \
     --no-open
   ```
2. Copy shared files into the generated extension resources
3. Build in Xcode: `xcodebuild -project safari/xcode/*.xcodeproj -scheme "mfwa Safari Extension"`
4. Enable in Safari: Preferences > Extensions > mfwa

## Icons

Icons needed (in each browser's `icons/` directory):
- `icon-16.png` — toolbar icon (small)
- `icon-32.png` — toolbar icon (retina)
- `icon-48.png` — extension management page
- `icon-128.png` — Chrome Web Store / install dialog

Generate from the mfwa app icon:
```bash
sips -z 16 16 source.png --out icons/icon-16.png
sips -z 32 32 source.png --out icons/icon-32.png
sips -z 48 48 source.png --out icons/icon-48.png
sips -z 128 128 source.png --out icons/icon-128.png
```

## API Dependency

All extensions require the mfwa daemon running locally on port 9876.
The extension gracefully handles the daemon being offline (shows "not running" state).
No extension functionality works without the daemon — by design, all intelligence
lives in the daemon, not the extension.
