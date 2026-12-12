### Run on Windows Desktop

From the repository root, run the following commands in **PowerShell**:

```powershell
cd rep_rank
flutter pub get
flutter config --enable-windows-desktop
flutter run -d windows
```

> **Note:** You only need to run `flutter config --enable-windows-desktop` once per machine.

### Run on iOS *(macOS only)*

Requires **Xcode** and **CocoaPods**. From the repository root, run:

```bash
cd rep_rank
flutter pub get
flutter run -d ios
```
