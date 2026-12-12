### Run on Windows Desktop 

> **Prerequisite:** Building for Windows desktop requires **Visual Studio 2022** with the **"Desktop development with C++"** workload installed, as well as **Windows Developer Mode** enabled. If `flutter run -d windows` fails with a CMake or Visual Studio error, run `flutter doctor -v` to verify your C++ toolchain.

1. Navigate to the app directory from the repository root:
   ```powershell
   cd rep_rank

   flutter pub get

   flutter config --enable-windows-desktop
   flutter run -d windows

## Run on iOS (macOS only)
 ```powershell
cd rep_rank
flutter pub get
flutter run -d ios
