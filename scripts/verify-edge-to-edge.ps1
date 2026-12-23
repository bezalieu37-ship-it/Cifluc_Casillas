# verify-edge-to-edge.ps1 -- Play Console item 2: deprecated edge-to-edge APIs
# Uso: powershell -ExecutionPolicy Bypass -File scripts\verify-edge-to-edge.ps1 [caminho do APK]
# Esperado: apenas call sites de com.google.android.material (BottomSheetDialog /
# EdgeToEdgeUtils) -- classificados pelo Google como biblioteca nao removivel.
param(
  [string]$ApkPath = "android\app\build\outputs\apk\release\app-release.apk"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ApkPath)) {
  Write-Host "APK nao encontrado: $ApkPath"
  exit 1
}

$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = "$env:LOCALAPPDATA\Android\Sdk" }
$bt = Get-ChildItem "$sdk\build-tools" -Directory | Sort-Object Name -Descending | Select-Object -First 1
$dexdump = Join-Path $bt.FullName "dexdump.exe"

if (-not (Test-Path $dexdump)) { Write-Host "dexdump nao encontrado em $bt"; exit 1 }

Write-Host "=== Varredura: $ApkPath ==="

$patterns = @(
  'Landroid/view/Window;->setStatusBarColor',
  'Landroid/view/Window;->getStatusBarColor',
  'Landroid/view/Window;->setNavigationBarColor',
  'Landroid/view/Window;->getNavigationBarColor',
  'LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES',
  'LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT'
)

$smali = & $dexdump -d $ApkPath 2>$null | Out-String

$found = @{}
foreach ($p in $patterns) {
  $count = ([regex]::Matches($smali, [regex]::Escape($p))).Count
  if ($count -gt 0) { $found[$p] = $count }
}

if ($found.Count -eq 0) {
  Write-Host "PASS: nenhuma API edge-to-edge descontinuada encontrada."
  exit 0
}

Write-Host "RESIDUOS ENCONTRADOS:"
foreach ($k in $found.Keys) { Write-Host ("  {0} : {1} ocorrencia(s)" -f $k, $found[$k]) }

# Identificar de quais classes vêm os resíduos (material = aceito)
$lines = $smali -split "`n"
$flagged = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
  foreach ($p in $patterns) {
    $esc = [regex]::Escape($p)
    if ($lines[$i] -like "*$esc*") {
      for ($j = $i; $j -ge 0 -and $j -gt ($i - 300); $j--) {
        if ($lines[$j] -match "^\s*Class descriptor\s*:\s*'(.+)'") {
          $flagged += $Matches[1]
          break
        }
      }
    }
  }
}

$classes = $flagged | Sort-Object -Unique
Write-Host ""
Write-Host "Classes com residuos:"
if ($classes.Count -eq 0) {
  Write-Host "  (nao identificadas - ver smali manualmente)"
} else {
  $classes | ForEach-Object { Write-Host "  $_" }
}

$nonMaterial = @($classes | Where-Object { $_ -notmatch "com/google/android/material" })
if ($nonMaterial.Count -eq 0) {
  Write-Host ""
  Write-Host "PASS: residuos apenas em com.google.android.material (aceito pelo Play)."
  exit 0
} else {
  Write-Host ""
  Write-Host "FAIL: residuos FORA do material - corrigir:"
  $nonMaterial | ForEach-Object { Write-Host "  $_" }
  exit 1
}
