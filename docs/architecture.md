# SmartSol architecture: eight-sensor version

## Design decision

The first version is a **single-insole, eight-region, raw-signal system**. It produces reliable, timestamped sensor values locally before it attempts wireless streaming, visual design, database storage, or machine learning. Eight regions are sufficient for regional load features and event experiments; they are not enough to reconstruct a measured high-resolution pressure image.

## Components and boundaries

| Layer | Responsibility now | Future contract |
| --- | --- | --- |
| Sensor electronics | Convert each Velostat element's resistance change into a bounded 0--3.3 V signal. | Record topology, resistor value, supply, sensor construction, and channel/foot-region map with each calibration profile. |
| ESP32 acquisition | Select channels, acquire raw codes, detect obvious ADC rails/static periods, timestamp and sequence frames. | Expose exactly the same ordered 8-channel frame to BLE. |
| BLE transport | Not implemented in Phase 1. | Custom GATT measurement notifications, connection state, sequence-based loss detection, and a control/calibration characteristic. |
| Flutter application | Not implemented in Phase 1. | Android-first connection, live eight-region plantar display, recording controls, device status and offline session review. |
| Local persistence | Not implemented in Phase 1. | SQLite stores sessions, raw/compact frames, sensor map, calibration profile, quality flags, derived metrics and predictions. |
| Analytics / ML | Not implemented in Phase 1. | Reproducible Python feature extraction, rule-based gait-event baseline, then evaluated personalized-change experiments. |
| Insights | Not implemented in Phase 1. | Deterministic text from structured metrics, quality flags and uncertainty—not raw streams and not diagnoses. |

## Planned data contracts

### Phase 1 serial frame (implemented)

```text
timestamp_ms,sequence,heel_medial,heel_lateral,midfoot_lateral,mth1,mth2_3,mth5,big_toe,toes_2_4,near_rail_mask,static_mask
```

The KiCad schematic defines the displayed eight-zone order. A calibration profile must still retain the sensor map, circuit revision, and validation date so an exported session cannot lose its hardware provenance.

### BLE measurement frame v1 (design target, not yet implemented)

```text
protocol_version:u8 | flags:u8 | sequence:u16 | timestamp_ms:u32 |
raw_ch0:u16 ... raw_ch7:u16
```

This is 24 bytes before BLE framing, so it exceeds the 20-byte application payload commonly available before an ATT MTU increase. The Phase 2 implementation must either negotiate a sufficiently large MTU and verify it on the target Android device, or fragment frames explicitly; it must not silently truncate measurements. A sequence gap is recorded as packet loss, not filled with invented samples.

## Future mobile presentation rules

- A pressure display uses a fixed session or calibrated scale, never an independently auto-scaled frame that hides changing load.
- The UI names all eight measured regions. A smooth visual overlay is explicitly labelled as interpolation.
- Metrics appear only once the data-quality state supports them. Step count, cadence, and gait events require a validated algorithm and test protocol.
- Session recordings remain usable without an internet connection.

## Research and safety boundary

The system is a gait-monitoring research prototype. A raw ADC code, baseline difference, regional load index, or model score is not a diagnosis, pressure in kPa, treatment recommendation, or evidence of clinical accuracy. Reports will state data quality and uncertainty, and participant recordings require appropriate consent.

