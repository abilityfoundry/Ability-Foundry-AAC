
# XOGO iPad AAC

An **iPad application** designed as an **Augmentative and Alternative Communication (AAC)** system. This project empowers users—especially children and people with disabilities—to communicate using customizable AAC boards, voice transcription, and text-to-speech features.

---

### ✨ Features

- **AAC Board Interface** – Displays customizable boards (grids) with buttons representing words or phrases.  
- **Voice Input** – Long press the microphone to record audio and transcribe speech via **OpenAI Whisper**.  
- **Text-to-Speech (TTS)** – Converts typed input to speech using **FlutterTTS** and **OpenAI TTS API**.  
- **Dynamic Suggestions** – Provides context-aware suggestions using **OpenAI completions**.  
- **Custom Keyboard** – Toggle between system and custom keyboard layouts.  
- **Firebase Integration** – Syncs tasks and user data with **Firebase Firestore** and supports authentication.  

---

### 🚀 Installation

#### 1. Clone the Repository

```bash
git clone https://github.com/abilityfoundry/xogo_ipad_aac.git
cd xogo-ipad-aac
```

#### 2. Install Dependencies

```bash
flutter pub get
```

#### 3. Setup Firebase

Follow [Firebase's Flutter setup guide](https://firebase.google.com/docs/flutter/setup) to configure Firebase. Update your configuration files accordingly.

#### 4. Configure OpenAI API

Add your **OpenAI API key** to `env/env.dart` (or a similar environment file):

```dart
const String openAIApiKey = 'your-api-key-here';
```

#### 5. Run the App

```bash
flutter run
```

---

### 🗂 Project Structure

#### `open_board_models.dart`
- **OpenBoard** – Represents a full AAC board.
- **OpenBoardButton** – Defines individual buttons (label, image, sub-board).
- **OpenBoardGrid** – Layout data (rows, columns, button IDs).
- **OpenBoardImage** – Image metadata (local or URL).

#### `open_board_aac_viewer.dart`
- Loads and renders AAC boards from JSON.
- Handles sub-board navigation.
- Top bar for back navigation & color customization.

#### `main.dart`
- App entry point.
- Initializes Firebase and OpenAI API.
- Sets up theme and `HomePage`.

#### `speaker_button.dart`
- Animated TTS play/pause button.
- Disables during audio playback.

#### `voice_input_button.dart`
- Records audio via `record` package.
- Sends audio to **OpenAI Whisper**.
- Returns transcribed text.

#### `suggestions_section.dart`
- Displays dynamic suggestions.
- Fetches completions via **OpenAI API**.
- Clickable suggestions update input field.

#### `top_bar.dart`
- Home, paste, delete, clear, send buttons.
- Includes **TTS** and **voice input**.
- Sends messages to Firestore as tasks.

#### `firestore_service.dart`
- Handles Firestore CRUD operations.
- Manages task completion and FCM token saving.

#### `homepage.dart`
- Main screen combining all features:
  - Side AAC board navigation
  - TopBar + Suggestions + AAC Viewer
  - TTS, board navigation, text management

#### `custom_keyboard_page.dart`
- Grid-based custom keyboard layout.
- Caps lock and system keyboard toggle.
- Reuses top bar and dynamic suggestions.

---

### 🎮 Usage

- **🎙 Voice Input** – Long press the mic icon to transcribe speech via Whisper.
- **🧭 AAC Board** – Tap buttons to add text or navigate sub-boards.
- **🔊 Text-to-Speech** – Tap the speaker to read the current text aloud.
- **⌨️ Custom Keyboard** – Use a dedicated layout for manual input.
- **✅ Task Management** – Tap **Send** to save messages to Firestore (with login).

---

### 📦 Dependencies

- `flutter` – Cross-platform framework  
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging`  
- `openai_dart_api` – OpenAI Whisper & TTS  
- `record` – Audio capture  
- `flutter_tts` – Text-to-speech  
- `just_audio` – Audio playback  
- `path_provider` – File storage  
- `flutter_svg` – SVG rendering  
- `font_awesome_flutter` – Icons  

---

### 🤝 Contributing

1. **Fork** the repo  
2. Create a **feature branch**  
3. **Commit** your changes  
4. **Open a Pull Request** with a clear description

---

### 📄 License

Include your license here (e.g., MIT, Apache 2.0, etc.)
