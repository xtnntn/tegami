# Exercise the actual per-user installer only on an empty GitHub-hosted VM.
$ErrorActionPreference = 'Stop'
if ($env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'Requires a disposable GitHub-hosted runner' }
$version = (Get-Content package.json -Raw | ConvertFrom-Json).version
$setup = (Resolve-Path "dist/Tegami-$version-Windows-x64-Setup.exe").Path
$expected = (Get-Content "$setup.sha256").Split(' ')[0]
if ((Get-FileHash $setup).Hash -ne $expected) { throw 'Installer checksum mismatch' }

$root = Join-Path $env:LOCALAPPDATA 'Programs\Tegami'
$mail = Join-Path $env:LOCALAPPDATA 'Tegami'
$link = Join-Path ([Environment]::GetFolderPath('Programs')) 'Tegami.lnk'
$registry = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Tegami.Mailbox_is1'
foreach ($path in @($root, $mail, $link, $registry)) {
    if (Test-Path -LiteralPath $path) { throw "Expected a clean runner at $path" }
}

function Invoke-TegamiSetup([string]$File) {
    $result = Start-Process -FilePath $File -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/SP-' -WindowStyle Hidden -Wait -PassThru
    if ($result.ExitCode -ne 0) { throw "Setup exit code $($result.ExitCode)" }
}
function Assert-MailboxPreserved {
    foreach ($name in @('.env', 'post.sqlite')) {
        if ((Get-Content -LiteralPath (Join-Path $mail $name) -Raw) -ne 'offline fixture') {
            throw "Installer changed $name"
        }
    }
}

New-Item -ItemType Directory -Path $mail | Out-Null
foreach ($name in @('.env', 'post.sqlite')) {
    Set-Content -LiteralPath (Join-Path $mail $name) -Value 'offline fixture' -NoNewline
}
foreach ($pass in @('Install', 'Upgrade')) {
    Invoke-TegamiSetup $setup
    Assert-MailboxPreserved
    foreach ($name in @('Tegami.exe', 'resources\app\main.js', 'resources\app\settings.example',
                        'resources\app\Web\Yozai-Regular.woff2', 'unins000.exe')) {
        if (!(Test-Path -LiteralPath (Join-Path $root $name))) { throw "Missing $name" }
    }
    if (!(Test-Path -LiteralPath $link)) { throw 'Missing Start menu shortcut' }
    if ((Get-ItemProperty -LiteralPath $registry).DisplayVersion -ne $version) { throw 'Wrong uninstall entry' }
    if ((Get-ChildItem $root -Recurse -File -Force -Include '.env','*.sqlite*')) { throw 'Private data in installation' }
    Write-Host "PASS $pass and existing mailbox preserved"
}
Invoke-TegamiSetup (Join-Path $root 'unins000.exe')
Assert-MailboxPreserved
foreach ($path in @((Join-Path $root 'Tegami.exe'), $link, $registry)) {
    if (Test-Path -LiteralPath $path) { throw "Uninstall left $path" }
}
Write-Host 'PASS uninstall and existing mailbox preserved'
