# PlaysTime – Main menu prototype (Godot 4.3, Android)

## Opening the project
1. Install **Godot 4.3** (https://godotengine.org).
2. In Godot, choose *Import* and select `project.godot` in this folder.
3. Press **F5** to run the menu.

## What's in it
- **Night scene of the +Plays Co. factory:** a slow cinematic camera, animated chimney and cooling-tower smoke, sparks, blinking red warning lights on the chimneys, glowing windows, street lamps and a car driving by.
- **Music:** `assets/audio/plays_theme.mp3`, looping and fading in when the menu opens.
- **Buttons:** PLAY, CHAPTERS, SETTINGS, CREDITS, QUIT.
- **Settings:** volume, music, sensitivity, graphics (Low/Medium/High), FPS display, vibration, language (EN/CZ). They are saved to `user://settings.cfg`.
- **PLAY** a **CHAPTERS** zatím ukazují „coming soon“ (prototyp bez hratelných kapitol).
- **Android:** the Back button closes the open panel or quits the game. Landscape orientation, Mobile renderer.

## Android export (APK)
1. In Godot, go to *Editor → Manage Export Templates → Download*.
2. Set *Editor Settings → Export → Android*:
   - Java SDK path (JDK 17)
   - Android SDK path
   - debug keystore
3. Go to *Project → Export → Android* (already set up in `export_presets.cfg`), then *Export Project* → `PlaysTime.apk`.

## Files
- `scripts/main_menu.gd`: the menu and the animated scene.
- `scripts/settings.gd`: settings, autoloaded as `Settings`.
- `scripts/ui_kit.gd`: button styles.

- `assets/models/`: GLB model of the menu factory.
