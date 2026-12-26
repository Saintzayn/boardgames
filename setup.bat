@echo off
rem Run once after downloading: creates the android and windows folders.
cd /d "%~dp0"
call flutter config --enable-windows-desktop || exit /b 1
call flutter create --platforms=android,windows --project-name boardgames . || exit /b 1
call dart tool\patch_android.dart || exit /b 1
call flutter pub get
