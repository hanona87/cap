# VisionAssist DeviceBridge protocol

The Flutter code defines and tests this message contract through `DeviceTelemetry`,
`VibrationCommand`, and `MockDeviceBridge`. There is no STM32, ESP32, ultrasonic,
or Bluetooth firmware in this repository. A future adapter can implement the
`DeviceBridge` interface without changes to the accessibility decision layer.

## Telemetry message

UTF-8 JSON, one message per newline when sent over a serial/Bluetooth stream:

```json
{
  "type": "telemetry",
  "ts_ms": 1790000000000,
  "distance_cm": 42,
  "battery_pct": 87,
  "heartbeat_id": 1044,
  "ultrasonic_ok": true
}
```

- `ts_ms`: non-negative UTC Unix epoch milliseconds.
- `distance_cm`: nullable numeric value from 0 to 300 for the exhibition simulator.
- `battery_pct`: nullable integer 0–100.
- `heartbeat_id`: non-negative integer, incremented by the sender.
- `ultrasonic_ok`: Boolean health flag; the app never infers this value from vision.

The UI shows Disconnected / Mock / Connected / Error. A production adapter must
declare the link lost when no heartbeat arrives for more than 3 seconds. On the
first loss, speak one localized warning; do not repeat until the link recovers.
The mock emits telemetry once per second and can simulate a timeout in tests.

## Vibration command

```json
{
  "type": "vibration_cmd",
  "pattern": "critical",
  "intensity": 80,
  "duration_ms": 300
}
```

`pattern` is one of `critical`, `warn`, `notify`, `off`. Intensity is 0–100 and
duration is 0–500 ms; `off` requires zero duration. The app maps critical and
warning distance decisions to bounded commands. `MockDeviceBridge` records the
serialized command for the Test Lab and never claims the actuator vibrated.

## Mock behavior

- `connect()` changes status to Mock and emits initial telemetry.
- Test Lab's 0–300 cm slider calls `setMockDistanceCm(int)` on the same bridge
  consumed by Live Assist.
- Heartbeats update `heartbeat_id`; telemetry and vibration schemas share the
  same validation path as a future transport.
- No pairing screen can connect to real Bluetooth; it remains clearly disabled
  until physical hardware, firmware behavior, permissions, and a transport adapter
  have been reviewed.

## Future ESP32-CAM

Implement `FrameSource` as a separate adapter and keep the current `PhoneCameraSource`
for device camera frames. `Esp32CamSource` deliberately throws
`UnimplementedError` before opening a network connection. Define and review stream
authentication, TLS, endpoint configuration, and reconnection behavior with the
actual firmware before implementing it.

Distance warnings always outrank visual results. Keep camera inference and
ultrasonic telemetry independent. This prototype is not a certified mobility aid
and must not be the sole source of navigation or road-crossing decisions.
