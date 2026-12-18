# VisionAssist device protocol v1

This contract is implemented and tested by `DeviceProtocol` and `MockDeviceBridge`. It is not evidence that an HC-05 or STM32 board has been connected.

## HC-05 serial framing

The HC-05 link is line-oriented UTF-8 JSON: one JSON object followed by `\n`. `v` is protocol version 1 and `seq` is a non-negative, monotonically increasing sequence number per sender.

STM32 to app, distance in centimeters:

```json
{"v":1,"seq":12,"type":"distance","cm":45.7}
```

STM32 to app, status:

```json
{"v":1,"seq":13,"type":"status","message":"sensor_ready"}
```

App to STM32, bounded vibration pulse:

```json
{"v":1,"seq":14,"type":"vibration","enabled":true,"duration_ms":180}
```

Distance readings outside 0–400 cm, unknown versions, malformed frames, and unsupported message types are rejected. Vibration pulses are capped at 500 ms; a disabled pulse must have duration zero. The STM32 should acknowledge commands with a `status` message and enforce the same cap in firmware.

## ESP32-CAM

Video is independent of HC-05. The intended transport is an MJPEG HTTP stream on the local Wi-Fi network. The endpoint, authentication, TLS/cleartext policy, frame rate, and reconnect behavior must be confirmed with the actual ESP32 firmware before enabling a real stream.

## Safety and integration

- HC-SR04 distance remains an independent sensor input; it is not inferred by the detector.
- Obstacle messages have priority over visual detections.
- The mock bridge must be replaced with a transport adapter only after firmware behavior and wiring are verified.
- No app setting should claim that vibration or sensor messages reached physical hardware while the mock bridge is selected.
