# VisionAssist Flutter app

Cross-platform Android/web shell for the VisionAssist prototype.

## Setup

```sh
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter test
flutter build web
```

`sqflite_common_ffi_web:setup` generates the SQLite WASM runtime and worker required by browsers. Keep those generated files with the application.

## Implemented here

- SQLite-backed local gallery for Android and web.
- Person enrollment requires an explicit local-use consent checkbox. Photos are kept as SQLite BLOBs; there is no upload path.
- Arabic/English UI phrases and OS text-to-speech.
- Local camera preview and a bounded TFLite YOLO loader/inference path using the 640-pixel letterbox contract.
- `MockDeviceBridge`, HC-05 line framing/parser, sensor warning decision logic, and a clearly marked simulation Test Lab.
- Android/web packaging scaffold.

## Required external artifacts

There are no model weights in this repository. Add a notebook artifact package only after TFLite runtime parity passes:

```sh
python3 ../tools/import_ai_artifacts.py /path/to/VisionAssist_AI_Artifacts_v4.zip
```

The importer requires a current `models/yolo/best.tflite`, class list, decision thresholds, letterbox configuration, SHA-256 metadata, and an independent `PASS` parity record. The resulting `assets/models/model_manifest.json` is checked by the app at load time.

InsightFace/OpenCLIP embeddings and recognition thresholds also require consented images and held-out session splits. Until those models and galleries are delivered, the app stores enrollment photos locally but does not claim or fabricate recognition.

## Hardware boundary

The deployed composition root uses `MockDeviceBridge`. A real HC-05 transport, ESP32-CAM stream, STM32 vibration commands, and device latency measurements are not implemented or tested without the physical boards. Web builds remain in mock mode because browsers do not provide the HC-05 Bluetooth SPP transport.

See [../docs/DEVICE_PROTOCOL.md](../docs/DEVICE_PROTOCOL.md) for the mock protocol contract.
