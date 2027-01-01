# HealthSync for Android

![Flutter](https://img.shields.io/badge/Flutter-3.47.0%2B-02569B)
![Dart](https://img.shields.io/badge/Dart-3.13.5%2B-0175C2)
![Android](https://img.shields.io/badge/Android-11%2B-267344)

HealthSync is a Flutter Android application for viewing live health readings, reviewing recorded symptoms and asking an on-device AI assistant about recent observations.

> **Before the first run**
>
> The default build uses simulated data. Use [live BLE mode](#build-and-run) to connect to a watch. Both modes check for the Gemma model at startup and may start a large download.

## Contents

- [Overview](#overview) · [Features](#features) · [Architecture](#architecture)
- [Technology stack](#technology-stack) · [Project structure](#project-structure)
- [Prerequisites and installation](#prerequisites-and-installation) · [Build and run](#build-and-run) · [Android permissions](#android-permissions)
- [BLE connectivity](#ble-connectivity) · [Local storage](#local-storage) · [On-device AI](#on-device-ai)
- [Notifications and SOS](#notifications-and-sos) · [Limitations and medical disclaimer](#limitations-and-medical-disclaimer)

## Overview

This university engineering project brings live monitoring, symptom records and conversational assistance into one Android app. Its objectives are to make incoming readings easy to interpret, preserve recent symptom records across sessions and let users ask questions using locally available context.

The dashboard accepts either simulated events or readings from a compatible HealthSync watch over Bluetooth Low Energy (BLE).

## Features

| Area | What the app displays or supports |
| --- | --- |
| Vital signs | Heart rate, blood oxygen saturation (SpO₂), skin temperature and a trend chart of up to 100 valid heart rate readings |
| Activity and motion | Steps toward a 10,000-step goal and three-axis accelerometer and gyroscope readings |
| Symptoms | Live symptom messages and a separate 14-day journal with individual and bulk deletion |
| Connection | Device discovery, search cancellation, disconnection and automatic retries |
| SOS | Dashboard status, silent Android notification and lock-screen presentation |
| Assistant | Typed questions, local voice transcription and responses informed by recent readings and journal entries |

## Architecture

[main.dart](lib/main.dart) selects one implementation of [SensorRepository](lib/data/sensor_repository.dart) at startup. Provider makes repositories and services available to the widget tree. Dart streams deliver readings and connection events to multiple consumers.

```mermaid
flowchart TD
    Watch["HealthSync watch"] <-->|BLE| Manager["BleManager"]
    Manager -->|Characteristic values| Handlers["Handlers and packet parsers"]
    Manager -->|Connection status| Live["BleSensorRepository"]
    Handlers --> Live
    Live --> Streams["SensorRepository streams"]
    Mock["MockSensorRepository"] --> Streams

    Streams --> Dashboard["Dashboard and alerts"]
    Dashboard -->|Start or stop| Foreground["Android foreground service"]
    Streams -->|Journal records| Journal["JournalRepository"]
    Journal <-->|JSON| Prefs[("Shared Preferences")]
    Journal -->|Entry ID in BLE mode| Live
    Live -->|Acknowledge| Ack["Journal handler"]
    Ack -->|BLE acknowledgement| Watch
    Journal --> JournalUI["Journal screen"]

    Streams --> Context["HealthContext"]
    Journal -->|Summary| Context
    Context -->|Prompt snapshot| Assistant["Assistant screen"]
    Mic["Phone microphone"] --> Moonshine["MoonshineVoiceService"]
    Moonshine -->|Transcript| Assistant
    Assistant <-->|Question and reply| Gemma["GemmaAssistantService"]
    Download["ModelDownloadService"] -->|Install| Model[("Local Gemma model")]
    Model --> Gemma

    Streams -->|SOS and connection status| SOS["SosAlertService"]
    SOS --> Notifier["SosNotifier"]
    Notifier -->|Android platform channel| Native["MainActivity"]
    Native --> Notification["SOS notification"]
    Notification --> Lock["SosLockScreenActivity"]
```

Only one repository supplies events per build. The dashboard starts the foreground service before requesting a connection. BLE discovery, subscriptions and packet processing run in the app. The journal acknowledgement travels back through the BLE repository and its journal handler.

## Technology stack

| Component | Role |
| --- | --- |
| Flutter, Dart, Material 3 | Android interface and application logic |
| `provider` | Dependency injection and observable state |
| `flutter_blue_plus`, `permission_handler` | BLE operations and runtime permissions |
| `shared_preferences`, `path_provider` | Journal persistence and application storage paths |
| `flutter_foreground_task`, `flutter_local_notifications` | Monitoring service, notification setup and permissions |
| Kotlin | Native SOS notifications and lock-screen activity |
| `flutter_edge_ai`, `flutter_edge_ai_litertlm`, `http` | Model management, LiteRT-LM inference and model downloads |
| `record`, `sherpa_onnx` | Microphone capture and Moonshine speech recognition |

See [pubspec.yaml](pubspec.yaml) for dependency constraints and bundled assets, and [pubspec.lock](pubspec.lock) for resolved versions.

## Project structure

```text
android/app/src/main/
├── AndroidManifest.xml       Permissions, service and activity declarations
└── kotlin/                   Android platform channel and SOS activities
assets/models/moonshine/      Speech recognition models and tokens
lib/
├── main.dart                 Startup and repository selection
├── ai/                       Gemma, model downloads and voice transcription
├── ble/                      Connections, handlers and packet parsers
├── core/                     BLE device and characteristic identifiers
├── data/                     Repositories and assistant health context
├── models/                   Sensor readings and journal records
├── services/                 Foreground monitoring and SOS notifications
└── ui/                       Dashboard, charts, alerts, journal and assistant
```

## Prerequisites and installation

### Device system requirements

**The recommended specifications are engineering estimates for running the on-device AI assistant.** They have not been validated through device benchmarks. The app does not enforce an 8 GB RAM or 5 GB free storage minimum.

| Specification | App requirement | Recommended for AI (estimates) |
| --- | --- | --- |
| Operating system | Android 11 (API 30) or later | Android 13 or later |
| Processor | No specific CPU model or core count required by the app | Modern 64-bit octa-core processor |
| RAM | No minimum enforced by the app | 8 GB or more |
| Free storage | The Gemma model alone occupies about 2.59 GB | 5 GB or more before setup |
| GPU | The app requests GPU acceleration for Gemma | LiteRT-LM-compatible GPU |
| Bluetooth | BLE for live monitoring | BLE for live monitoring |
| Microphone | Required for voice input | Built-in microphone |
| Internet | Required for the initial Gemma download | Stable Wi-Fi during setup |

### Development environment

| Requirement | Project configuration |
| --- | --- |
| Flutter | 3.47.0 or later for the locked dependencies |
| Dart | 3.13.5 or later within Dart 3 |
| Android toolchain | Android SDK Platform 37 and Java 17 compatibility |

### Installation

Clone or download this repository. Open the directory containing `pubspec.yaml`, connect an Android device with USB debugging enabled and run the following commands.

```bash
flutter doctor
flutter pub get
flutter devices
```

Resolve any Android toolchain issues reported by Flutter and confirm that the intended device appears in the device list.

## Build and run

### Mock mode

```bash
flutter run
```

Tap **Connect** to start simulated readings, symptoms, a journal record and an SOS event. The shared connection flow can still request Android permissions.

> **Mock and live modes share journal storage** when using the same app installation. Delete simulated entries individually before interpreting the journal or using it as assistant context.

### Live BLE mode

```bash
flutter run --dart-define=USE_MOCK=false
```

Enable Bluetooth, make the compatible watch discoverable and tap **Connect**. Grant the requested permissions. Use **Cancel** to stop a search or **Disconnect** to end monitoring.

### Release APK

Release builds require local release configuration. With that configuration in place, build the live BLE version with the following command.

```bash
flutter build apk --release --dart-define=USE_MOCK=false
```

## Android permissions

The [Android manifest](android/app/src/main/AndroidManifest.xml) declares the following permissions. Runtime requests depend on the feature and Android version.

| Permission | Purpose |
| --- | --- |
| `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` | Discover and connect to nearby devices on Android 12 and later |
| `BLUETOOTH`, `BLUETOOTH_ADMIN`, `ACCESS_FINE_LOCATION` | Legacy BLE access and scanning, limited to API 30 in the manifest |
| `POST_NOTIFICATIONS` | Monitoring and SOS notifications |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_CONNECTED_DEVICE`, `WAKE_LOCK` | Support the connected-device monitoring service |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Allow the app to request a battery optimization exemption |
| `USE_FULL_SCREEN_INTENT` | Request full-screen SOS presentation |
| `RECORD_AUDIO` | Capture voice input for the assistant |
| `INTERNET` | Download the Gemma model |
| `RUN_USER_INITIATED_JOBS`, `VIBRATE` | Additional manifest declarations. The SOS channel disables vibration. |

Notification setup runs at startup. When connecting, the app requests BLE access, checks notification permission and may prompt for a battery optimization exemption.

## BLE connectivity

[BleManager](lib/ble/ble_manager.dart) scans for up to 10 seconds per attempt. It matches the device name or advertised service UUID from [BleConfig](lib/core/ble_config.dart). After connecting, it discovers services, subscribes to notifications and then reads supported characteristics for initial values.

| Incoming data | Processing |
| --- | --- |
| Sensor packet | Check packet length and validity bits. Invalid heart rate and SpO₂ values become unavailable. Temperature has no separate validity flag. |
| Steps | Update the latest count and goal progress. |
| SOS | Update the dashboard and notification state. |
| Symptom text | Group messages into live sessions using the completion marker. |
| Journal fragments | Reassemble and parse each record before passing it to the journal repository. |

The app also writes time synchronization data and journal acknowledgements. After an unexpected disconnect, it schedules another connection attempt after three seconds while monitoring remains requested. Each new connection repeats discovery and subscription setup.

## Local storage

[JournalRepository](lib/data/journal_repository.dart) serializes symptom records as JSON in Shared Preferences. It loads saved entries at startup and checks for expired records every minute.

- Records expire after 14 days, measured from the recorded time or first receipt if the recorded time is unknown.
- The repository saves a new entry before acknowledging its ID. A repeated ID already in storage is acknowledged without adding a duplicate.
- Users can delete one entry or clear the journal from the journal screen.

Live sensor values, step counts, the heart rate chart and live symptom messages remain in memory. The app does not maintain a continuous history of vital signs. Gemma is installed separately from the journal. Moonshine assets ship with the app.

## On-device AI

### AI model downloads

| Model | Format | Source | Download |
| --- | --- | --- | --- |
| Gemma 4 E2B IT | `.litertlm` | Hugging Face | [Direct download](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/b3ca0d2f076785a8f4b2219ddbd2bdb99954eae1/gemma-4-E2B-it.litertlm) |
| Moonshine Tiny English (Quantized) | `.ort` files in a `.tar.bz2` archive | Sherpa-ONNX GitHub Releases | [Direct download](https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-moonshine-tiny-en-quantized-2026-02-27.tar.bz2) |

HealthSync downloads Gemma automatically at startup if needed and bundles Moonshine for offline speech recognition. Normal use requires no manual downloads.

### Gemma setup

At startup, [ModelDownloadService](lib/ai/model_download_service.dart) checks for the generic Gemma 4 E2B IT model and downloads it if needed. Open the assistant to follow progress. Use **Retry** after a download failure or **Retry loading** if the installed model fails to open.

[GemmaAssistantService](lib/ai/gemma_assistant_service.dart) runs inference locally through LiteRT-LM with a GPU preference, a 2,048-token context and a maximum of 192 output tokens per reply.

When a question is sent, [HealthContext](lib/data/health_context.dart) supplies the connection state, latest packet time and age, heart rate and SpO₂ availability, skin temperature and a journal summary. The summary includes up to five recent entries and up to three recurring symptoms. Steps, motion and SOS history are outside this prompt.

### Voice input

Grant microphone access and use the assistant's microphone control to start and stop recording. [MoonshineVoiceService](lib/ai/moonshine_voice_service.dart) transcribes speech locally using the bundled Moonshine models. Review or edit the transcript in the text field before sending it.

## Notifications and SOS

The [foreground service](lib/services/background_service.dart) displays a monitoring notification while running. [SosAlertService](lib/services/sos_alert_service.dart) separately listens for SOS and connection events.

| Event | Android app behavior |
| --- | --- |
| SOS becomes active | Shows a dashboard warning and a silent, ongoing notification. Android receives a full-screen intent for the lock-screen activity. |
| Connection drops during an active SOS | Keeps the warning visible and marks the status as unknown. |
| Active SOS is confirmed again | Updates the existing warning. |
| An inactive SOS reading arrives | Clears the SOS notification and dismisses the SOS activity if visible. |

**SOS alerts are local to the phone.** The app does not call emergency services or message external contacts.

## Limitations and medical disclaimer

- Readings can become stale after disconnection. Check the connection status before interpreting them.
- Android background restrictions, process termination and full-screen notification settings can interrupt monitoring or limit alert visibility. Monitoring does not start automatically after reboot.
- Model loading and response time depend on device resources. Transcriptions and AI-generated answers can contain errors.
- Journal records use Shared Preferences without an application-level encryption layer.

> HealthSync is an educational engineering project. It is not a certified medical device. Do not rely on readings, AI responses or SOS notifications for diagnosis, treatment or emergency response. Seek qualified medical advice for health concerns.
