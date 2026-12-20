<#
.SYNOPSIS
    Installe Orb sur l'iPhone avec la configuration du .env local.
.DESCRIPTION
    1. Télécharge (ou réutilise) dist\Orb.ipa depuis la release orb-latest.
    2. Injecte le .env local dans l'IPA (orb-config.json, jamais poussé sur GitHub).
    3. Signe et installe via authlab (USB, iPhone déverrouillé).
    Au premier lancement, Orb applique cette config : URL, jeton (Keychain),
    transport, thème et personnalisation du profil. Plus rien à reconfigurer
    à chaque mise à jour : édite juste le .env, puis relance ce script.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\install-orb.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\install-orb.ps1 -DownloadIpa
#>
param(
    [string]$IpaPath = "",
    [string]$EnvPath = "",
    [string]$AuthlabPath = "C:\Users\Windows\Desktop\ios\lab\authlab\target\release\authlab.exe",
    [switch]$DownloadIpa
)

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
if (-not $EnvPath) { $EnvPath = Join-Path $Root ".env" }
if (-not (Test-Path -LiteralPath $EnvPath)) {
    throw "Fichier .env introuvable : $EnvPath — copie .env.example en .env et remplis ORB_TOKEN."
}
if (-not (Test-Path -LiteralPath $AuthlabPath)) {
    throw "authlab introuvable : $AuthlabPath (paramètre -AuthlabPath)"
}
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) { throw "Python introuvable dans le PATH (requis pour injecter la config dans l'IPA)." }

$DistDir = Join-Path $Root "dist"
New-Item -ItemType Directory -Force -Path $DistDir | Out-Null

if (-not $IpaPath) {
    $IpaPath = Join-Path $DistDir "Orb.ipa"
    if ($DownloadIpa -or -not (Test-Path -LiteralPath $IpaPath)) {
        Write-Host "Téléchargement de la dernière Orb.ipa (release orb-latest)..."
        curl.exe -sL --max-time 180 -o $IpaPath "https://github.com/ToKaySie/testperso/releases/download/orb-latest/Orb.ipa"
    }
}

$ConfiguredIpa = Join-Path $DistDir "Orb-configured.ipa"
Write-Host "Injection de la config .env dans l'IPA..."
& $python.Source (Join-Path $PSScriptRoot "inject_orb_config.py") $IpaPath $EnvPath $ConfiguredIpa
if ($LASTEXITCODE -ne 0) { throw "Échec de l'injection de la config (voir ci-dessus)." }

if (-not $env:ANISETTE_SERVER) { $env:ANISETTE_SERVER = "https://mac-ani.jkcoxson.com" }

Write-Host "Installation sur l'iPhone (USB, iPhone déverrouillé)..."
& $AuthlabPath install $ConfiguredIpa
if ($LASTEXITCODE -ne 0) { throw "Échec de l'installation authlab (voir ci-dessus)." }

Write-Host ""
Write-Host "Orb installée. Lance l'app : le profil doit déjà afficher l'URL du .env,"
Write-Host "et Messages utilisera le transport configuré sans ressaisie."
