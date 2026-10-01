# Ability Foundry AAC

Ability Foundry AAC is an iPad application built as an Augmentative and Alternative Communication (AAC) system. It is specifically designed to help children and people with disabilities communicate more effectively through customizable AAC boards. The app supports voice-to-text transcription via OpenAI Whisper, text-to-speech (TTS) capabilities, dynamic phrase suggestions, and both custom and system keyboard inputs.

## Features

- **AAC Board Interface**: Display customizable AAC boards with grids of buttons. Each button can represent a word, phrase, or command.
- **Voice Input**: Record audio by long-pressing the microphone icon. The app transcribes speech to text using OpenAI Whisper.
- **Text-to-Speech (TTS)**: Convert text input into speech using FlutterTTS and OpenAI’s TTS API.
- **Dynamic Suggestions**: Provide context-aware phrase suggestions based on the current text input using OpenAI completions.
- **Custom Keyboard**: Offer an alternative custom keyboard layout with alphanumeric keys, functional keys, and support for toggling caps lock.
- **Firebase Integration**: Manage tasks and user data by integrating with Firebase Firestore and Firebase Auth.

## Installation

1. **Clone the Repository**

   ```bash
   git clone https://github.com/abilityfoundry/Ability-Foundry-AAC.git
   cd Ability-Foundry-AAC/ability-foundry-aac
   ```

2. **Install Flutter (via FVM)**  
   The project pins its Flutter version in `.fvmrc`. Install [FVM](https://fvm.app), then:

   ```bash
   fvm install
   fvm flutter pub get
   ```

3. **Create `.env`**  
   `.env` and `lib/env/` are gitignored. Create `ability-foundry-aac/.env` with:

   ```
   OPENAI_API_KEY=...
   FIREBASE_API_KEY_ANDROID=...
   FIREBASE_APP_ID_ANDROID=...
   FIREBASE_API_KEY_IOS=...
   FIREBASE_APP_ID_IOS=...
   FIREBASE_MESSAGING_SENDER_ID=...
   FIREBASE_PROJECT_ID=...
   FIREBASE_STORAGE_BUCKET=...
   FIREBASE_IOS_BUNDLE_ID=...
   ```

   The Firebase values come from `ios/Runner/GoogleService-Info.plist` and `android/app/google-services.json`. `lib/env/env.dart` and `lib/env/firebase_env.dart` declare these fields with [envied](https://pub.dev/packages/envied); generate the code with:

   ```bash
   fvm dart run build_runner build --delete-conflicting-outputs
   ```

   build_runner doesn't notice edits to `.env`. After changing it, run `fvm dart run build_runner clean` first, then the build command above.

4. **Run the App**  
   Open `ios/AbilityFoundryAAC.xcworkspace` in Xcode, or from the terminal:
   ```bash
   fvm flutter run
   ```
   The bundle ID / application ID is `com.abilityfoundry.aac` on iOS, macOS, and Android.

## File Structure and Main Functions

### `open_board_models.dart`

This file defines the data models for AAC boards:

- **OpenBoard**: Represents an entire AAC board including its unique ID, name, grid, buttons, and images.
- **OpenBoardButton**: Represents individual buttons on a board. Each button has a label, an optional image reference, and may include data for loading sub-boards.
- **OpenBoardGrid**: Specifies the grid structure (rows, columns, and button order).
- **OpenBoardImage**: Handles images associated with buttons by storing file paths or URLs.

### `open_board_aac_viewer.dart`

This widget displays an AAC board based on an Open Board Format (OBF) file:

- `_loadBoard(String path)`: Loads board JSON data from assets.
- `_openSubBoard(String subPath)`: Navigates to a sub-board by loading a new board file.
- `_goParent()` and `_goRoot()`: Navigate back to the parent board or the root board.
- `_chooseTextColor()`: Presents a dialog for choosing the text color.
- `_buildImageWidget(OpenBoardImage? img)`: Renders images on board buttons, supporting both SVG and raster formats.

### `main.dart`

The entry point of the application:

- `main()`: Initializes Firebase, sets the OpenAI API key, and starts the app.
- `MyApp`: A StatelessWidget that sets up the MaterialApp with a consistent theme and routes to the HomePage.

### `speaker_button.dart`

A custom animated button widget for text-to-speech control:

- Manages an AnimationController to animate a play/pause icon.
- Disables user interaction while audio is playing.

### `voice_input_button.dart`

A widget for voice input and transcription:

- `_startRecording()`: Begins audio recording using the record package.
- `_stopRecording()`: Stops recording, sends the audio file to OpenAI Whisper for transcription, and returns the recognized text.

### `suggestions_section.dart`

This widget displays dynamic text suggestions based on the current input:

- `_fetchSuggestions(String input)`: Uses OpenAI completions to generate suggestions if the input is not empty, or returns default suggestions.

### `top_bar.dart`

A composite widget that forms the top navigation bar:

- Contains buttons for home navigation, paste, delete one character, clear all, and send actions.
- Integrates the SpeakerButton and VoiceInputButton widgets.
- `_sendTask()`: Saves the current text as a task in Firestore if the user is authenticated.

### `firestore_service.dart`

Handles Firebase Firestore interactions:

- `addTaskForClient(...)`: Adds a new task to Firestore.
- `deleteTask(String taskId)`, `completeTask(String taskId)`, `updateTaskCompletion(String taskId, bool completed)`: Manage task statuses.
- `saveTokenToFirestore(String token)`: Saves device tokens for push notifications.

### `homepage.dart`

The main user interface that integrates all functionalities:

- `_initializeTts()`: Configures the FlutterTTS engine.
- `_speakText()` and `_speakTextOpenAI()`: Convert text input into speech using FlutterTTS or OpenAI’s TTS API.
- Navigation functions (`_onNavTap`) for switching between different AAC boards.
- Text management functions: `_deleteOneCharacter()`, `_clearAllCharacters()`, `_pasteFromClipboard()`.
- `_openKeyboardPage()`: Routes to the custom keyboard interface.

### `custom_keyboard_page.dart`

Provides a custom keyboard interface with additional features:

- `_onKeyTap(String keyValue)`: Inserts the tapped key into the text field.
- `_toggleCaps()`: Switches between uppercase and lowercase inputs.
- `_switchToSystemKeyboard()`: Allows the user to toggle to the system keyboard.

## Usage

- **Voice Input**: Long press the microphone icon (provided by VoiceInputButton) to record your voice. The app will transcribe your speech using OpenAI Whisper.
- **AAC Board Navigation**: Tap on any button in the AAC board (rendered by OpenBoardAACViewer) to append text or navigate to a sub-board.
- **Text-to-Speech**: Press the speaker button (managed by SpeakerButton) to have your text read aloud.
- **Custom Keyboard**: Use the custom keyboard page for manual text entry, toggle caps lock, or switch to the system keyboard.
- **Task Management**: Press the send button in the top bar to save your current input as a task in Firebase Firestore.

## Dependencies

- **Flutter**: The primary framework for building the application.
- **Firebase Core, Auth, Firestore, Messaging**: For user authentication, real-time database, and push notifications.
- **OpenAI Dart API**: For integrating voice transcription (Whisper) and text-to-speech services.
- **Record**: For audio recording functionalities.
- **FlutterTTS**: To convert text into spoken words.
- **JustAudio**: For playing back generated audio files.
- **Path Provider**: For managing file system paths.
- **Flutter SVG**: For rendering SVG images.
- **Font Awesome Flutter**: For additional iconography.

## Contributing

Contributions are welcome! To contribute:

1. Fork the repository.
2. Create a feature branch.
3. Commit your changes.
4. Open a pull request with a detailed description of your changes.
