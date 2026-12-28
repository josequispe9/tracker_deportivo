# Setup Guide

## Prerequisites

1. **Flutter SDK**
   ```bash
   sudo snap install flutter --classic
   flutter doctor
   ```

2. **Android Studio**
   ```bash
   sudo snap install android-studio --classic
   ```
   - Open Android Studio and complete the setup wizard
   - Install Flutter plugin (Settings → Plugins → Flutter)

3. **Accept licenses**
   ```bash
   flutter doctor --android-licenses
   ```

4. **Verify setup**
   ```bash
   flutter doctor
   ```

## Project Setup

1. **Initialize Flutter project**
   
   Since the project structure already exists, run from the project root:
   ```bash
   cd /home/josequispe/Desktop/github/tracker_deportivo
   flutter create . --project-name tracker_deportivo --org com.josequispe
   ```
   
   This will generate:
   - `android/` folder with Android config
   - `ios/` folder (for future)
   - `test/` folder
   - Other Flutter boilerplate

2. **Get dependencies**
   ```bash
   flutter pub get
   ```

3. **Generate code**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

4. **Run the app**
   ```bash
   # List available devices
   flutter devices
   
   # Run on connected device
   flutter run
   ```

## Android Configuration

After `flutter create`, update these files:

### android/app/src/main/AndroidManifest.xml

Add these permissions inside `<manifest>`:
```xml
<!-- Location permissions -->
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />

<!-- Camera permissions -->
<uses-permission android:name="android.permission.CAMERA" />

<!-- Storage permissions -->
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />

<!-- Keep GPS running in background -->
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
```

### android/app/build.gradle

Update `minSdkVersion` to 21:
```gradle
defaultConfig {
    minSdkVersion 21
    targetSdkVersion flutter.targetSdkVersion
    // ...
}
```

## Troubleshooting

### "No connected devices"
- Enable USB debugging on your phone
- Run `adb devices` to verify connection
- Try `flutter doctor` for more info

### Build errors with generated code
```bash
flutter clean
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### Isar build issues on Linux
```bash
sudo apt-get install libclang-dev
```
