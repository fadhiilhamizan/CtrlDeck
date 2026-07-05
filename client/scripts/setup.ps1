# CtrlDeck client bootstrap (Windows) — run once after installing the Flutter SDK.
# Generates the Android platform scaffolding around the committed Dart source,
# injects the required permissions, and fetches packages.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host 'Flutter SDK not found on PATH.' -ForegroundColor Red
    Write-Host 'Install it from https://docs.flutter.dev/get-started/install/windows (includes Android toolchain setup), then re-run this script.'
    exit 1
}

Write-Host '[1/4] flutter create (adds missing platform files; existing source is preserved)' -ForegroundColor Cyan
flutter create --platforms android --org com.ctrldeck --project-name ctrldeck .
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# The template counter test doesn't apply to this app.
if (Test-Path 'test\widget_test.dart') { Remove-Item 'test\widget_test.dart' }

Write-Host '[2/4] Injecting Android permissions' -ForegroundColor Cyan
$manifest = 'android\app\src\main\AndroidManifest.xml'
$xml = Get-Content $manifest -Raw
$perms = @(
    'android.permission.INTERNET',                     # WebSocket to the host
    'android.permission.ACCESS_NETWORK_STATE',
    'android.permission.ACCESS_WIFI_STATE',
    'android.permission.CHANGE_WIFI_MULTICAST_STATE',  # mDNS discovery
    'android.permission.VIBRATE',                      # haptic profiles
    'android.permission.CAMERA'                        # QR pairing
)
foreach ($p in $perms) {
    if ($xml -notmatch [regex]::Escape($p)) {
        $xml = $xml -replace '<application', ("    <uses-permission android:name=""$p"" />" + "`r`n    <application")
    }
}
Set-Content $manifest $xml -Encoding utf8

Write-Host '[3/4] Ensuring minSdk >= 23 (camera/mDNS plugins)' -ForegroundColor Cyan
foreach ($gradle in @('android\app\build.gradle.kts', 'android\app\build.gradle')) {
    if (Test-Path $gradle) {
        $g = Get-Content $gradle -Raw
        $g = $g -replace 'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23'
        $g = $g -replace 'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 23'
        Set-Content $gradle $g -Encoding utf8
    }
}

Write-Host '[4/4] flutter pub get' -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ''
Write-Host 'Done. Next steps:' -ForegroundColor Green
Write-Host '  flutter test          # protocol model tests'
Write-Host '  flutter run           # launch on a connected Android device'
