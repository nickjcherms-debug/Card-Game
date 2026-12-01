# Windows PowerShell version of prepare_platforms.sh
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
flutter create --org com.nickcherms --project-name card_game_academy --platforms=android,ios,web . | Out-Null
if (Test-Path "ios/Runner/Assets.xcassets/AppIcon.appiconset") {
  Copy-Item "assets/icon/ios/Icon-App-*.png" "ios/Runner/Assets.xcassets/AppIcon.appiconset/" -Force
}
Write-Host "Platform folders ready."
