# Run from the project using .\tool\run_qa.ps1 [-Device <adb serial>].
# A new, isolated debug workspace is used so no QA code enters lib/ or a Play build.
param([string]$Device, [switch]$PrepareOnly, [switch]$CheckUI, [switch]$BuildOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
if (!$PrepareOnly -and !$BuildOnly) {
    $connected = @(& $adb devices | ForEach-Object { if ($_ -match '^(\S+)\s+device$') { $Matches[1] } })
    if (!$Device -and $connected.Count -eq 1) { $Device = $connected[0] }
    if (!$Device -or $Device -notin $connected) { throw 'Connect one authorized phone or specify -Device.' }
}
$dir = Join-Path $env:TEMP ('SurveyCamQA-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $dir | Out-Null
Write-Output "QA workspace $dir"
foreach ($part in 'lib','Assets','pubspec.yaml','pubspec.lock','.metadata') {
    Copy-Item -LiteralPath (Join-Path $root $part) -Destination $dir -Recurse
}
& robocopy "$root\android" "$dir\android" /E /XD .gradle .kotlin .cxx build /XF key.properties *.jks *.keystore local.properties /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Android copy failed' }
function Update-SurveyCamQaSource([string]$file,[string]$needle,[string]$replacement) {
    $path = Join-Path $dir $file
    $content = [IO.File]::ReadAllText($path)
    if (!$content.Contains($needle)) { throw "QA template mismatch in $file" }
    [IO.File]::WriteAllText($path,$content.Replace($needle,$replacement))
}
$package = 'com.baishalya.surveycam.studioqa'
Update-SurveyCamQaSource 'android/app/build.gradle' 'applicationId "com.baishalya.surveycam"' "applicationId ""$package"""
$version = Select-String -LiteralPath "$root/pubspec.yaml" -Pattern '^version:\s*\S+\+(\d+)\s*$'
$codeNumber = $version.Matches[0].Groups[1].Value
Update-SurveyCamQaSource 'android/app/src/main/AndroidManifest.xml' 'android:label="SurveyCam"' "android:label=""SurveyCam QA $codeNumber"""
$m = 'lib/core/monetization'
Copy-Item -LiteralPath "$PSScriptRoot/qa_demo.dart.in" -Destination "$dir/$m/qa_demo.dart"
Update-SurveyCamQaSource 'lib/main.dart' "import 'app.dart';" "import 'app.dart'; import 'core/monetization/qa_demo.dart';"
Update-SurveyCamQaSource 'lib/main.dart' 'const ProviderScope(' 'ProviderScope(overrides: await qaOverrides(),'
Update-SurveyCamQaSource "$m/billing_controller.dart" 'verifier: PlayPurchaseVerifier(studio: true),' 'verifier: ref.watch(purchaseVerifierProvider),'
Update-SurveyCamQaSource "$m/studio_plans.dart" 'PlayPurchaseVerifier().verify(item)' 'ref.read(purchaseVerifierProvider).verify(item)'
Update-SurveyCamQaSource "$m/studio_plans.dart" "import 'purchase_verifier.dart';" ''
Update-SurveyCamQaSource "$m/pro_upgrade_screen.dart" "import 'package:url_launcher/url_launcher.dart';" "import 'qa_demo.dart';"
Update-SurveyCamQaSource "$m/pro_upgrade_screen.dart" "title: const Text('SurveyCam Premium'," "actions: const [QaMenu()], title: const Text('Premium',"
Update-SurveyCamQaSource "$m/pro_upgrade_screen.dart" 'onManage: _openPlaySubscriptions,' 'onManage: () => showQaMenu(context),'
Update-SurveyCamQaSource "$m/pro_upgrade_screen.dart" 'onPressed: _openPlaySubscriptions,' 'onPressed: () => showQaMenu(context),'
Update-SurveyCamQaSource "$m/pro_upgrade_screen.dart" '_PersonalPlans._openPlaySubscriptions' '() => showQaMenu(context)'
$screen = Join-Path $dir "$m/pro_upgrade_screen.dart"
$code = [IO.File]::ReadAllText($screen)
$code = $code -replace '(?s)  static final Uri _manageSubscriptionUri.*?;','' -replace '(?s)  static Future<void> _openPlaySubscriptions\(\) async \{.*?\n  \}', ''
[IO.File]::WriteAllText($screen,$code.Replace('Google Play verified','QA simulation').Replace('Your purchase was checked securely with Google Play.', 'Local test plan. No real payment.'))
Push-Location $dir
try {
    flutter pub get --offline
    if ($LASTEXITCODE) { throw 'Flutter dependency setup failed' }
    if ($CheckUI) {
        Copy-Item -LiteralPath "$PSScriptRoot/qa_demo_test.dart.in" -Destination "$dir/qa_demo_test.dart"
        flutter test --no-pub -r expanded --dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false --dart-define=SURVEYCAM_PRO_OFFER_ID=launch-2m-free qa_demo_test.dart
        if ($LASTEXITCODE) { throw 'QA profile check failed' }
    }
    if ($PrepareOnly) { return }
    flutter build apk --debug --target-platform 'android-arm64,android-x64' --no-pub --dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false --dart-define=SURVEYCAM_TEAM_REVIEWS=true --dart-define=SURVEYCAM_PRO_OFFER_ID=launch-2m-free --dart-define=SURVEYCAM_PRO_LAUNCH_OFFER_ENDS_AT=
    if ($LASTEXITCODE) { throw 'QA build failed' }
    $apk = "$dir\build\app\outputs\flutter-apk\app-debug.apk"
    $aapt = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools\*\aapt.exe" | Sort-Object FullName -Descending | Select-Object -First 1
    $details = & $aapt.FullName dump badging $apk
    if ($LASTEXITCODE -or !($details -like "package: name='$package' *") -or !($details -match '^application-debuggable')) { throw 'Expected an isolated debug APK' }
    $out = Join-Path $root 'build\qa'
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    Copy-Item -LiteralPath $apk -Destination "$out\SurveyCam-QA-$codeNumber.apk"
    if ($BuildOnly) { return }
    & $adb -s $Device install -r -t $apk
    if ($LASTEXITCODE) { throw 'QA install failed. No app data was cleared.' }
    & $adb -s $Device shell am start -W -n "$package/com.baishalya.surveycam.MainActivity"
    if ($LASTEXITCODE) { throw 'QA launch failed' }
} finally {
    Pop-Location
}
