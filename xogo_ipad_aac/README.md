# XOGO IPAD AAC

An iPad application designed as an Augmentative and Alternative Communication (AAC) system. This project enables users—especially children and people with disabilities—to interact through customizable AAC boards. Users can input messages by tapping on customizable keys, record their voice for transcription via OpenAI Whisper, and use text-to-speech features for auditory feedback.

## Features

- **AAC Board Interface**: Displays customizable boards (grids) with buttons representing words or phrases.
- **Voice Input**: Long press the microphone button to record audio and automatically transcribe speech using OpenAI Whisper.
- **Text-to-Speech (TTS)**: Converts text input into speech using FlutterTTS as well as OpenAI’s TTS API.
- **Dynamic Suggestions**: Provides phrase suggestions based on the user’s current input, powered by OpenAI completions.
- **Custom Keyboard**: Includes an alternative custom keyboard layout that can be toggled with system keyboard support.
- **Firebase Integration**: Saves tasks and user data to Firebase Firestore and supports user authentication.


## Installation
Clone the Repository

bash
Copy
git clone https://github.com/yourusername/xogo-ipad-aac.git
cd xogo-ipad-aac
Install Dependencies
Run the following command to install all required Flutter packages:

bash
Copy
flutter pub get
Setup Firebase
Follow Firebase’s setup guide for Flutter to configure Firebase for your project. Update the configuration files accordingly.

Configure OpenAI API
Add your OpenAI API key to the environment settings (see the env/env.dart file or similar) to enable voice transcription and TTS functionalities.

Run the App
Use your preferred iPad simulator or device:

bash
Copy
flutter run
Project Structure
open_board_models.dart
Defines the data models for the AAC boards.

OpenBoard: Represents an AAC board with a unique ID, name, grid layout, buttons, and images.

OpenBoardButton: Represents individual buttons on the board, each containing properties like label, image reference, and optional sub-board loading data.

OpenBoardGrid: Specifies the grid layout, including the number of rows and columns, and the order of button IDs.

OpenBoardImage: Represents images associated with buttons, holding file paths or URLs.

open_board_aac_viewer.dart
Implements a widget to display an AAC board based on an OBF (Open Board Format) file.

Loads board configuration from JSON.

Renders the grid of buttons with support for sub-board navigation.

Includes a top bar with navigation controls (e.g., back to parent board, root board) and a text color customization button.

main.dart
The main entry point for the application.

Initializes Firebase and the OpenAI API key.

Sets up the MaterialApp with the home screen (HomePage) and the app’s theme.

speaker_button.dart
A custom button widget that manages text-to-speech.

Displays an animated play/pause icon.

Disables the button while audio is playing to prevent overlapping TTS actions.

voice_input_button.dart
A widget for recording and transcribing voice input.

Uses the record package to capture audio when long pressed.

Sends the recorded audio file to OpenAI Whisper for transcription.

Returns the recognized text to the parent widget for further processing.

suggestions_section.dart
Displays dynamic phrase suggestions based on the current text input.

Shows default suggestions when the input is empty.

Fetches context-aware suggestions using an OpenAI completion request when the input changes.

Presents suggestions as clickable buttons that can populate the text field.

top_bar.dart
Provides the top navigation bar of the application.

Contains the home button, paste, delete, clear, and send actions.

Integrates the speaker (TTS) and voice input buttons.

Interacts with Firebase Firestore to add tasks (e.g., sending messages).

firestore_service.dart
Handles Firestore operations such as:

Adding, updating, and deleting tasks.

Managing task completion status.

Saving FCM tokens for push notifications.

homepage.dart
The main UI screen that brings together all the functionalities:

Includes a side navigation bar for selecting different AAC boards (e.g., Food & Drink, Medication, Play, Personal Care, Import).

Integrates the TopBar, SuggestionsSection, and OpenBoardAACViewer widgets.

Manages text-to-speech using FlutterTTS and audio playback.

Routes navigation and board selection based on user interaction.

custom_keyboard_page.dart
Provides an alternative custom keyboard interface.

Displays a grid of keys (including alphanumeric and functional keys).

Allows toggling of caps lock.

Offers the option to switch to the system keyboard.

Integrates dynamic suggestions and reuses the top bar for a consistent user experience.

Usage
Voice Input: Long press the microphone icon to record your voice. The recorded audio is sent to OpenAI Whisper and transcribed into text.

AAC Board Navigation: Tap on any button on the AAC board to either append text to the input field or navigate to a sub-board.

Text-to-Speech: Tap the speaker button to have the current text read aloud.

Custom Keyboard: Access the custom keyboard page to manually input text with a dedicated layout.

Task Management: Use the send button in the top bar to add your current text as a task in Firestore (requires user authentication).

Dependencies
Flutter – Framework for building cross-platform apps.

Firebase Core, Auth, Firestore, Messaging – For backend services and real-time data management.

OpenAI Dart API – For voice transcription and text-to-speech services.

Record – Audio recording functionality.

FlutterTTS – Text-to-speech functionality.

JustAudio – Audio playback.

Path Provider – To manage file paths.

Flutter SVG – To render SVG images.

Font Awesome Flutter – For additional icon support.

Contributing
Contributions are welcome! If you have suggestions, bug fixes, or improvements:

Fork the repository.

Create a feature branch.

Commit your changes.

Open a pull request with a detailed description of your changes.

License
[Include your project’s license information here.]
