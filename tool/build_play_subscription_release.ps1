# Enable review marketing only after the Business Worker migration is live.
param([switch] $TeamReviews)
$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$bundleRelativePath = 'build\app\outputs\bundle\release\app-release.aab'

function Invoke-FlutterReleaseStep {
    param(
        [Parameter(Mandatory = $true)]
        [string[]] $Arguments
    )

    & flutter @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "flutter $($Arguments -join ' ') failed with exit code $LASTEXITCODE."
    }
}

Push-Location $repositoryRoot
try {
    Invoke-FlutterReleaseStep -Arguments @('pub', 'get')
    Write-Host 'Packaging only: this command never runs flutter analyze or flutter test.' -ForegroundColor Yellow
    Invoke-FlutterReleaseStep -Arguments @(
        'build',
        'appbundle',
        '--release',
        '--dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false',
        "--dart-define=SURVEYCAM_TEAM_REVIEWS=$($TeamReviews.IsPresent.ToString().ToLowerInvariant())",
        '--dart-define=SURVEYCAM_ALLOW_LOCAL_PLAY_VERIFICATION=false',
        '--dart-define=SURVEYCAM_PURCHASE_VERIFICATION_URL=https://baisalya-entitlement-api.baishalya1999.workers.dev/v1/google-play/verify',
        '--dart-define=SURVEYCAM_PRO_PRODUCT_ID=surveycam_pro',
        '--dart-define=SURVEYCAM_PRO_BASE_PLAN_ID=annual199',
        '--dart-define=SURVEYCAM_PRO_MONTHLY_BASE_PLAN_ID=monthly25',
        '--dart-define=SURVEYCAM_PRO_OFFER_ID=launch-2m-free',
        '--dart-define=SURVEYCAM_PRO_LAUNCH_OFFER_ENDS_AT=',
        '--dart-define=SURVEYCAM_ADMOB_REWARDED_ID=ca-app-pub-1529558529658186/7575240208'
    )

    $bundlePath = (Resolve-Path -LiteralPath $bundleRelativePath).Path
    $bundle = Get-Item -LiteralPath $bundlePath
    $hash = Get-FileHash -Algorithm SHA256 -LiteralPath $bundlePath

    Write-Host "Google Play AAB: $bundlePath" -ForegroundColor Green
    Write-Host "Size: $($bundle.Length) bytes"
    Write-Host "SHA-256: $($hash.Hash)"
} finally {
    Pop-Location
}
