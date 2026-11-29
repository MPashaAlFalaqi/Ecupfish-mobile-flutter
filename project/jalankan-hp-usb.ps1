$ErrorActionPreference = "Stop"

$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { "$env:LOCALAPPDATA\Android\Sdk" }
$adb = Join-Path $sdk "platform-tools\adb.exe"

if (-not (Test-Path $adb)) {
  Write-Host "adb.exe tidak ditemukan di $adb" -ForegroundColor Red
  exit 1
}

Write-Host "Memeriksa HP Android yang terhubung via USB..." -ForegroundColor Cyan
$devicesRaw = & $adb devices
Write-Host $devicesRaw

$attached = $devicesRaw | Select-String "^\S+\s+device$"
if (-not $attached) {
  Write-Host ""
  Write-Host "Belum ada HP Android yang terdeteksi dalam mode USB Debugging." -ForegroundColor Yellow
  Write-Host "Pastikan di HP Android:"
  Write-Host "1. Aktifkan Opsi Pengembang (Developer Options)"
  Write-Host "2. Nyalakan USB Debugging"
  Write-Host "3. Sambungkan kabel data USB ke laptop dan pilih 'Izinkan USB debugging' di layar HP"
  exit 1
}

Write-Host "Menyiapkan port forwarding USB (adb reverse tcp:3000 tcp:3000)..." -ForegroundColor Cyan
& $adb reverse tcp:3000 tcp:3000

# Jaga agar adb reverse tetap aktif selama flutter run berjalan (mengatasi reset USB di beberapa HP Android)
$keepAliveJob = Start-Job -ScriptBlock {
  param($adbPath)
  while ($true) {
    Start-Sleep -Seconds 3
    try {
      $rev = & $adbPath reverse --list 2>$null
      if (-not ($rev -match "tcp:3000")) {
        & $adbPath reverse tcp:3000 tcp:3000 2>$null | Out-Null
      }
    } catch {}
  }
} -ArgumentList $adb

try {
  Write-Host "Menjalankan aplikasi Flutter eCupFish di HP..." -ForegroundColor Green
  Set-Location $PSScriptRoot
  flutter run
} finally {
  Stop-Job $keepAliveJob -ErrorAction SilentlyContinue
  Remove-Job $keepAliveJob -Force -ErrorAction SilentlyContinue
}
