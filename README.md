# MeetingNotesMac

Simple macOS app to:
- record meeting audio
- transcribe locally with Whisper (`whisper.cpp`)
- generate English notes using an LLM API

## 1. Install dependencies

### Xcode
Install Xcode 15+.

### whisper.cpp
```bash
brew install whisper-cpp
```

Download an English model (example):
```bash
mkdir -p ~/models/whisper
cd ~/models/whisper
curl -L -o ggml-base.en.bin https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin
```

## 2. Open and run

```bash
cd /Users/bhargav/Documents/Kiran/Codex/meeting_notes_mac
open Package.swift
```

In Xcode:
- Select `MeetingNotesMac` scheme.
- Run.
- Allow microphone access when prompted.

## 3. Configure in app

Open `Settings` (gear button in the main window), then set:
- `Whisper Binary`: `/opt/homebrew/bin/whisper-cli` (or your local path)
- `Whisper Model`: full path to `ggml-*.bin`
- `Provider`: `OpenAI`, `Gemini`, `Ollama (Local)`, or `OpenAI-Compatible`
- `LLM Base URL`: provider endpoint (auto-filled when provider changes)
- `LLM Model`: model name for the selected provider
- `Model Preset`: quick dropdown for common models (includes `qwen3:30b` for Ollama)
- `LLM API Key`: key for provider (optional for local Ollama)

Click `Save`.

## 4. Use flow

1. Click `Start Recording`.
2. Click `Stop Recording` when done.
3. Click `Transcribe Latest`.
4. Click `Generate Notes`.

Alternative inputs:
- Click `Import Audio File` (or drop an audio file) then click `Transcribe Latest`.
- Click `Import Transcript (.txt)` (or drop a `.txt`/`.md` transcript) then click `Generate Notes` directly.

Recordings are saved under:
`~/Library/Application Support/MeetingNotesMac/Recordings`

Transcripts are saved under:
`~/Library/Application Support/MeetingNotesMac/Transcripts`

Notes are saved under:
`~/Library/Application Support/MeetingNotesMac/Notes`

## Notes

- Transcription is forced to English (`-l en`).
- This is intentionally minimal: no speaker diarization, no timeline UI, no sync.

## Build Clickable App Bundle

Create a clickable `.app` bundle and zip artifact:

```bash
cd /Users/bhargav/Documents/Kiran/Codex/meeting_notes_mac
./scripts/package_app.sh
```

Artifacts:
- App: `/Users/bhargav/Documents/Kiran/Codex/meeting_notes_mac/dist/MeetingNotesMac.app`
- Zip: `/Users/bhargav/Documents/Kiran/Codex/meeting_notes_mac/dist/MeetingNotesMac.zip`

The bundle includes `Sources/MeetingNotesMac/Resources/AppIcon.icns` as the app icon.
