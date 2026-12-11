param(
    [Parameter(Mandatory)][string]$Email,
    [Parameter(Mandatory)][ValidateSet('signup', 'recovery')][string]$Type,
    [string]$Serial = 'emulator-5554',
    [switch]$ColdStart,
    [switch]$ReleaseFixture
)

$ErrorActionPreference = 'Stop'
if ($Email -notmatch '^[a-zA-Z0-9._+-]+@example\.com$') {
    throw 'Use a disposable example.com fixture address.'
}
$adb = Join-Path $env:LOCALAPPDATA 'Android/Sdk/platform-tools/adb.exe'
$encodedQuery = [Uri]::EscapeDataString("to:$Email")
$mailbox = "http://127.0.0.1:55424/view/latest.html?query=$encodedQuery"
$expectedCallback = if ($ReleaseFixture) {
    'https://rep-rank-callback.invalid/auth/callback'
} else {
    'reprank-dev://auth/callback'
}
$callbackPattern = '^' + [regex]::Escape($expectedCallback) + '\?code=[a-zA-Z0-9_-]+$'
$link = $null
for ($attempt = 0; $attempt -lt 20 -and !$link; $attempt++) {
    try {
        $html = (Invoke-WebRequest -UseBasicParsing -Uri $mailbox -TimeoutSec 5).Content
        $match = [regex]::Match($html, 'href="([^"]+type=' + $Type + '[^"]*)"')
        if ($match.Success) {
            $link = [Uri][Net.WebUtility]::HtmlDecode($match.Groups[1].Value)
        }
    } catch {
        # The capture mailbox can be empty while the application sends mail.
    }
    if (!$link) { Start-Sleep -Milliseconds 300 }
}
if (!$link -or $link.Scheme -ne 'http' -or $link.Host -ne '127.0.0.1' -or
    $link.Port -ne 55421 -or $link.AbsolutePath -ne '/auth/v1/verify') {
    throw 'Expected a verification link from the disposable confirmation stack.'
}

Add-Type -AssemblyName System.Net.Http
$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect = $false
$client = [System.Net.Http.HttpClient]::new($handler)
try {
    $response = $client.GetAsync($link).GetAwaiter().GetResult()
    try {
        $redirect = $response.Headers.Location.AbsoluteUri
        if ([int]$response.StatusCode -notin @(302, 303) -or
            $redirect -notmatch $callbackPattern) {
            throw 'Expected an allowlisted, single-use PKCE callback.'
        }
    } finally {
        $response.Dispose()
    }
} finally {
    $client.Dispose()
}

if ($ColdStart) {
    & $adb -s $Serial shell am force-stop com.example.rep_rank
    if ($LASTEXITCODE) { throw 'Could not stop Rep Rank before callback dispatch.' }
}
# The disposable HTTPS domain cannot publish Digital Asset Links. Scope the
# intent to the package while still requiring Android to match its filter.
$route = @()
if ($ReleaseFixture) { $route = @('-p', 'com.example.rep_rank') }
# Suppress Activity Manager's Intent echo, which contains the single-use code.
$dispatch = & $adb -s $Serial shell am start -W -a android.intent.action.VIEW `
    -c android.intent.category.BROWSABLE @route -d $redirect
$exitCode = $LASTEXITCODE
if ($exitCode -or ( -not ($dispatch -match '^Status: ok')) -or
    ( -not ($dispatch -match '^Activity: com\.example\.rep_rank/'))) {
    throw 'Android did not route the callback to Rep Rank.'
}
$dispatch | Where-Object { $_ -match '^(Status|LaunchState|Activity):' }
