# Color Water Sort — CSC303 Quiz 3

A complete, offline Color Water Sort puzzle game built with **Flutter + Dart** (Android).

## Features (mapped to the quiz requirements)
| Requirement | Where |
|---|---|
| Home screen (Play/Continue, Level Selection, Settings, How to Play, Achievements, Exit dialog) | `lib/screens/home_screen.dart` |
| Level selection (locked / unlocked / completed + stars) | `lib/screens/level_select_screen.dart` |
| Game screen (glass tubes, selection highlight, level, moves, controls) | `lib/screens/game_screen.dart` |
| Glass tube design (reflections, rim, glow, golden cap) | `lib/widgets/glass_tube.dart` |
| Liquid rendering (layers, shading, surface waves, no overflow) | `lib/widgets/liquid_renderer.dart` |
| Lift, tilt, pour stream, settle, bubbles animations | `lib/widgets/pour_animation.dart` |
| Game rules, undo history, validation | `lib/logic/water_logic.dart`, `lib/providers/game_provider.dart` |
| Solvable level generation + hint solver | `lib/logic/level_manager.dart`, `lib/logic/solver.dart` |
| Sounds, music, vibration | `lib/services/sound_manager.dart`, `assets/sounds/` |
| Local storage (SharedPreferences) | `lib/services/storage_service.dart`, `lib/providers/progress_provider.dart` |
| Win screen (stars, confetti, Next/Replay) | `lib/widgets/win_overlay.dart`, `lib/widgets/confetti.dart` |
| Achievements + level records | `lib/screens/achievements_screen.dart` |
| Settings (music / sound / vibration switches) | `lib/screens/settings_screen.dart` |

* 60 levels, 3 → 10 colors, tube capacity 4, 2–3 empty tubes, up to 2 extra tubes via **Add Tube**.
* Every level is generated from a fixed seed and **verified solvable** by a solver before it is shown.
* Pour rule: only the top continuous group moves, onto an empty tube or the same top color, as many units as fit.
* Stars: 3★ ≤ par + 25 %, 2★ ≤ par + 70 %, otherwise 1★ (par = solver result).
* State management: Provider. Fully offline (no INTERNET permission in release builds).

## Run
```bash
flutter pub get
flutter run
```
If Gradle complains about a missing wrapper or Android version, run once:
`flutter create --platforms=android --org com.masad .` (it only adds missing files).

## Screenshots to submit
Home, Level Selection, Gameplay (initial), a tube selected (lifted), mid-pour animation,
Hint highlight, Pause menu, Level Completed screen, Settings, How to Play, Achievements, Exit dialog.

## GitHub upload (Quiz 3 folder)
Upload: `lib/`, `android/`, `assets/`, `pubspec.yaml` (+ README). Do **not** upload `build/`, `ios/`, `linux/`,
`windows/` or dot-folders (`.dart_tool`, `.git`, `.idea`). Never upload `key.properties` or your `.jks` file.

## Publish on Google Play
1. Change `applicationId` / `namespace` in `android/app/build.gradle.kts` (and the Kotlin package folder) if you want your own id.
2. Create a keystore (keep it safe, you need it for every update):
   `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
3. Copy `android/key.properties.example` to `android/key.properties` and fill it in.
4. Bump `version:` in `pubspec.yaml` (e.g. `1.0.0+1`), then build the bundle:
   `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`
5. Play Console: create app → upload the `.aab` → use `store_assets/icon_512.png` (icon) and
   `store_assets/feature_graphic_1024x500.png` → add phone screenshots → complete Content rating,
   Data safety (this app collects no data) and a Privacy Policy URL.
6. Use the latest stable Flutter so `targetSdk` meets Google Play's current requirement.
