# WAVE Camera App

HarmonyOS application for capturing photos and uploading them to WAVE-cloud.

## App Structure

```
WAVE-app/
├── AppScope/              # App-level configuration
│   └── app.json5          # Bundle name, version, API targets
├── entry/                 # Main module
│   └── src/main/
│       ├── ets/
│       │   ├── entryability/    # App lifecycle
│       │   ├── entrybackupability/  # Backup support
│       │   └── pages/
│       │       ├── Index.ets     # Camera + upload page
│       │       └── Settings.ets  # Server/API config
│       ├── module.json5          # Module manifest + permissions
│       └── resources/            # Strings, colors, profiles
├── build-profile.json5   # Build configuration
├── hvigorfile.ts         # Build entry point
├── hvigor/               # Hvigor build tool config
└── oh-package.json5      # Package manifest
```

## Features

- Take photos using the native system camera picker
- Preview captured photos before sending
- Upload to WAVE-cloud backend (`POST /api/datasets/{id}/images`)
- Lightweight — no custom camera viewfinder, uses the OS picker
- Configurable server URL, dataset ID, and JWT auth token via Settings

## Prerequisites

DevEco CLI is installed but needs the **Command Line Tools** SDK to build.

```bash
# Download Command Line Tools from:
# https://developer.huawei.com/consumer/cn/download/

# Set the path:
export DEVECO_CLI_CLT_PATH=/path/to/command-line-tools

# Then build and run:
cd WAVE-app
devecocli build
devecocli run
```

## WAVE-cloud API

The app uploads to `POST /api/datasets/{dataset_id}/images` with a multipart form `file` field.
Requires JWT Bearer auth header.

See `/home/vedaru/Projects/WAVE-cloud` for the backend.
