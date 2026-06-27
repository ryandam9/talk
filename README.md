# talk — OpenAI WebRTC Audio Session

A Flutter port of Simon Willison's
[`openai-webrtc.html`](https://github.com/simonw/tools/blob/main/openai-webrtc.html)
tool. It opens a live, two-way voice session with the OpenAI Realtime API over
WebRTC: speak into your microphone, hear the model reply, and watch token
usage, costs, transcripts and raw events update in real time.

Targets **Android**, **Linux desktop** and **macOS**.

## Features

Faithful to the original web app:

- Enter your OpenAI API token (stored locally, replacing `localStorage`).
- Pick a **voice** (Ash, Ballad, Coral, Sage, Verse), a **model**
  (`gpt-realtime-2`, `gpt-realtime-1.5`, `gpt-realtime-mini`, `gpt-realtime`)
  and a **transcribe model** for your speech (`gpt-4o-mini-transcribe`,
  `gpt-4o-transcribe`, `whisper-1`).
- Optionally paste a **document** to discuss — it is injected as the first
  user message when the data channel opens.
- **Start/Stop** the session and **Mute/Unmute** the microphone.
- Live **microphone activity indicator**.
- **Last transcript** of the model's reply.
- Per-interaction and cumulative **token counts and cost estimates**.
- A scrolling **event log** of the latest 50 realtime events.

## How it works

`lib/realtime_session.dart` reproduces the original connection flow with
[`flutter_webrtc`](https://pub.dev/packages/flutter_webrtc):

1. Capture the microphone via `getUserMedia`, explicitly enabling echo
   cancellation, noise suppression and auto gain control. (A browser turns
   these on for a bare `audio: true`; the native targets must request them or
   the model hears its own speaker output and replies to itself.)
2. Create an `RTCPeerConnection`, add the mic track, and open an
   `oai-events` data channel.
3. `createOffer` → `setLocalDescription`.
4. `POST` a multipart form (`sdp` + `session` JSON) to
   `https://api.openai.com/v1/realtime/calls` with a `Bearer` token.
5. Apply the SDP answer with `setRemoteDescription`; remote audio plays
   automatically.
6. Parse `response.done` events for transcripts and usage; cost math lives in
   `lib/pricing.dart`.

> The API token is sent directly to OpenAI from the device. As with the
> original tool, the cost calculations are best-effort estimates.

## Running

Requires the Flutter SDK (Dart 3.12+).

```bash
flutter pub get
```

### Android

```bash
flutter run -d android
```

The microphone permission is requested at runtime. `minSdk` is raised to 23
(required by `flutter_webrtc`).

### Linux

Linux desktop needs the usual Flutter Linux toolchain plus the WebRTC build
dependencies:

```bash
sudo apt-get install -y clang cmake ninja-build pkg-config \
  libgtk-3-dev liblzma-dev libpulse-dev
flutter run -d linux
```

### macOS

macOS desktop builds and runs out of the box — the microphone and network
(client + server, the latter needed by WebRTC for ICE) entitlements are already
set in `macos/Runner/DebugProfile.entitlements` and `Release.entitlements`.

```bash
flutter run -d macos
```

#### CocoaPods vs. Swift Package Manager

The build uses **CocoaPods** by default, which is fully supported. You can
optionally enable Flutter's Swift Package Manager integration:

```bash
flutter config --enable-swift-package-manager
```

With SPM enabled the build is *hybrid*: plugins that ship a `Package.swift` use
SPM, but `flutter_webrtc` has no SPM manifest yet, so it falls back to
CocoaPods. You'll see a "does not support Swift Package Manager for macos"
notice and `pod install` still runs — the app builds and behaves identically.
Pure SPM (no CocoaPods) isn't possible until `flutter_webrtc` adds SPM support
upstream. Revert to CocoaPods-only with:

```bash
flutter config --no-enable-swift-package-manager
```

## Testing

```bash
flutter test
```
