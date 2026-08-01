# WAVE Camera App

HarmonyOS application for capturing photos and uploading them to WAVE-cloud.

## App Structure

```
WAVE-app/
├── AppScope/              App-level config (bundle name, icons)
├── entry/                 Main module
│   └── src/main/
│       ├── ets/
│       │   ├── entryability/       App lifecycle
│       │   ├── entrybackupability/  Backup support
│       │   └── pages/
│       │       ├── Index.ets       Camera + upload + dataset browser
│       │       └── Settings.ets    Server URL, auth token config
│       ├── module.json5            Permissions, abilities
│       └── resources/              Strings, colors, media
├── preview/               Web-based dev preview (browser)
├── build-profile.json5    Build config
├── hvigorfile.ts          Hvigor build entry
├── hvigor/                Hvigor config
└── oh-package.json5       Package manifest
```

## Prerequisites

- **Node.js** >= 18
- **devco-cli** (npm): `npm install -g @deveco/deveco-cli@latest`
- **Command Line Tools** from Huawei: https://developer.huawei.com/consumer/cn/download/

The CLI cannot download the SDK on its own. You need to download the Command
Line Tools zip manually from the link above (requires a Huawei developer
account). Once downloaded, extract it and point the environment variable at it:

```bash
# Extract to a permanent location
mkdir -p ~/.wave
unzip commandline-tools-linux-x64-6.1.1.300.zip -d ~/.wave/clt

# Fix version string so devecocli accepts it (HarmonyOS numbering differs)
# Edit ~/.wave/clt/version.txt and change the Version line to:
#   # Version: 26.0.0.300

# Set the path (add to ~/.bashrc or ~/.zshrc)
export DEVECO_CLI_CLT_PATH=$HOME/.wave/clt
```

Verify the setup:

```bash
devecocli --version   # should print 1.2.1
```

## Building the App

```bash
cd /home/vedaru/Projects/WAVE-app
export DEVECO_CLI_CLT_PATH=$HOME/.wave/clt

devecocli build
```

Output: `entry/build/default/outputs/default/entry-default-unsigned.hap`

The build runs `ohpm install` → `hvigor sync` → `hvigor build`. First build
downloads dependencies and takes ~3s; subsequent builds are incremental.

## Running on a Device

Connect a HarmonyOS phone via USB with **Developer Mode** and **USB Debugging**
enabled, then:

```bash
devecocli run
```

This builds, installs the .hap, and launches the app on the connected device.

List connected devices:

```bash
devecocli device list
```

### Common Commands

```bash
# Build only (no install)
devecocli build

# Build + install + launch
devecocli run

# View device logs (filter by level)
devecocli log
devecocli log --level E   # errors only

# Take a screenshot from the device
devecocli ui screenshot

# Inspect on-screen UI nodes
devecocli ui layout

# Tap/swipe on the device
devecocli ui click 540 1200
devecocli ui swipe 100 500 400 500

# Run Code Linter on .ets files
devecocli check lint

# Search local HarmonyOS docs
devecocli docs search camera
devecocli docs read @ohos.multimedia.camera

# Update the CLI itself
devecocli update
```

## Web Preview (for UI iteration on Linux)

A browser-based preview that mirrors the ArkUI layout and connects to
WAVE-cloud. Useful for rapid UI iteration without a physical device.

```bash
node preview/server.js
# → http://localhost:3333
```

The preview provides real camera access (via browser `getUserMedia`), dataset
browsing from your WAVE-cloud backend, and photo upload — all in the same
design language as the HarmonyOS app.

## App Flow

1. **First launch**: the app shows an auth prompt pointing you to Settings
2. **Settings**: enter your WAVE-cloud server URL and a JWT auth token
3. **After connecting**: the topbar shows your username, a dataset selector
   loads datasets from the cloud, and the camera area is ready
4. **Take Photo**: opens the system camera picker, previews the result
5. **Send to Cloud**: uploads the photo to the selected dataset via
   `POST /api/datasets/{id}/images` and refreshes the image grid

## Permissions

Declared in `entry/src/main/module.json5`:

| Permission | Purpose |
|---|---|
| `ohos.permission.CAMERA` | System camera picker |
| `ohos.permission.INTERNET` | API requests to WAVE-cloud |
| `ohos.permission.READ_MEDIA` | Read captured photos |
| `ohos.permission.WRITE_MEDIA` | Save temp files |
| `ohos.permission.MEDIA_LOCATION` | Photo metadata |

## WAVE-cloud API

The app uses these endpoints from your WAVE-cloud backend:

| Endpoint | Method | Purpose |
|---|---|---|
| `/api/auth/me` | GET | Verify JWT, get user info |
| `/api/datasets` | GET | List available datasets |
| `/api/datasets/{id}/browse` | GET | Browse images in a dataset |
| `/api/datasets/{id}/images` | POST | Upload a photo (multipart) |

Requires `Authorization: Bearer <JWT>` header on all requests.

Backend: https://github.com/vedaru/WAVE-cloud (or local at
`/home/vedaru/Projects/WAVE-cloud`)
