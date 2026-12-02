# Installiert oder aktualisiert Personal Dashboard unter Windows. Die Daten liegen getrennt und bleiben erhalten.
#   irm https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.ps1 | iex
# Wahlweise vorher setzen: $env:VERSION = 'v0.9.0', $env:ZIEL = '<Ordner>', $env:OHNE_START = '1'
# Absichtlich ohne Umlaute: Windows PowerShell 5 liest sie je nach Einstellung falsch.

function Install-PersonalDashboard {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue' # sonst ist der Download in PowerShell 5 sehr langsam
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  $quelle = 'https://github.com/laith2727/personal-dashboard/releases'
  $url = "$quelle/latest/download/Personal-Dashboard-Windows.zip"
  if ($env:VERSION) { $url = "$quelle/download/$($env:VERSION)/Personal-Dashboard-Windows.zip" }
  $ziel = if ($env:ZIEL) { $env:ZIEL } else { Join-Path $env:LOCALAPPDATA 'Programs\Personal Dashboard' }
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('pd-' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  try {
    Write-Host 'Lade Personal Dashboard ...'
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile (Join-Path $tmp 'app.zip')
    $neu = Join-Path $tmp 'neu'
    Expand-Archive -Path (Join-Path $tmp 'app.zip') -DestinationPath $neu
    if (-not (Test-Path (Join-Path $neu 'personal_dashboard.exe'))) { throw 'Das Archiv enthaelt die App nicht. Nichts wurde geaendert.' }
    if (Get-Process -Name 'personal_dashboard' -ErrorAction SilentlyContinue) {
      throw 'Bitte schliessen Sie Personal Dashboard und starten Sie den Befehl noch einmal. Nichts wurde geaendert.'
    }
    # nur einen Ordner ersetzen, in dem wirklich die App liegt
    if ((Test-Path $ziel) -and (Get-ChildItem $ziel -Force) -and -not (Test-Path (Join-Path $ziel 'personal_dashboard.exe'))) {
      throw "Der Ordner $ziel ist nicht leer und enthaelt nicht die App. Nichts wurde geaendert."
    }
    $alt = Join-Path $tmp 'alt'
    if (Test-Path $ziel) { Move-Item -Path $ziel -Destination $alt }
    try {
      New-Item -ItemType Directory -Force -Path (Split-Path $ziel) | Out-Null
      Move-Item -Path $neu -Destination $ziel
    } catch {
      if (Test-Path $alt) { Move-Item -Path $alt -Destination $ziel }
      throw
    }
    $exe = Join-Path $ziel 'personal_dashboard.exe'
    $menue = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Personal Dashboard.lnk'
    $verknuepfung = (New-Object -ComObject WScript.Shell).CreateShortcut($menue)
    $verknuepfung.TargetPath = $exe
    $verknuepfung.WorkingDirectory = $ziel
    $verknuepfung.Save()
    Write-Host "Installiert in $ziel. Sie finden die App im Startmenue."
    if (-not $env:OHNE_START) { Start-Process $exe }
  } finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
  }
}

Install-PersonalDashboard
