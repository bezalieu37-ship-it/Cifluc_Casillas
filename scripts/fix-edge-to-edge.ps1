# fix-edge-to-edge.ps1 -- Play Console item 2: removes deprecated edge-to-edge API calls
# (Window.setStatusBarColor/getStatusBarColor/setNavigationBarColor/getNavigationBarColor)
# from React Native classes in the final dex of an APK/AAB.
#
# WHY: RN 0.81.5 is consumed as a PREBUILT AAR from Maven (node_modules source patches do
# NOT reach the dex), so the only effective fix is a post-build dex patch. Classes under
# com/facebook/react/* are patched; com/google/android/material/* is NEVER touched
# (Google accepts material's usage as non-removable library code).
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\fix-edge-to-edge.ps1 -DexFile in.dex -OutFile out.dex
#   powershell -ExecutionPolicy Bypass -File scripts\fix-edge-to-edge.ps1 -InputApk in.apk -OutputApk out.apk
#   powershell -ExecutionPolicy Bypass -File scripts\fix-edge-to-edge.ps1 -InputAab in.aab -OutputAab out.aab
#
# Requires: JDK (java/jarsigner), Android build-tools (dexdump/zipalign/apksigner),
#           smali/baksmali jars in $SmaliLibs (see docs/play-store-materials.md).
param(
  [string]$DexFile,
  [string]$OutFile,
  [string]$InputApk,
  [string]$OutputApk,
  [string]$InputAab,
  [string]$OutputAab,
  [string]$SmaliLibs = "$env:LOCALAPPDATA\casillas-smali\libs",
  [string]$KeystoreProps = (Join-Path $PSScriptRoot "..\android\keystore.properties")
)

$ErrorActionPreference = "Stop"
$script:PatchedMethods = 0

function Fail($msg) { Write-Host "FAIL: $msg"; exit 1 }

function Get-Tools {
  $sdk = $env:ANDROID_HOME
  if (-not $sdk) { $sdk = "$env:LOCALAPPDATA\Android\Sdk" }
  $bt = Get-ChildItem "$sdk\build-tools" -Directory | Sort-Object Name -Descending | Select-Object -First 1
  return @{
    dexdump  = Join-Path $bt.FullName "dexdump.exe"
    zipalign = Join-Path $bt.FullName "zipalign.exe"
    apksigner = Join-Path $bt.FullName "apksigner.bat"
  }
}

function Test-SmaliLibs {
  if (-not (Test-Path (Join-Path $SmaliLibs "smali-2.5.2.jar"))) {
    Fail "smali jars not found in '$SmaliLibs'. See docs/play-store-materials.md (gradle copyLibs bootstrap)."
  }
}

function Find-TargetString([string]$dexPath) {
  # Pre-check: the dex string pool stores method NAMES (not "Lclass;->name" composites),
  # so a latin1 byte scan for the plain names is enough to decide if a dex needs patching.
  $bytes = [IO.File]::ReadAllBytes($dexPath)
  $text = [Text.Encoding]::GetEncoding(28591).GetString($bytes)  # latin1, byte-preserving
  foreach ($m in @("setStatusBarColor", "getStatusBarColor", "setNavigationBarColor", "getNavigationBarColor")) {
    if ($text.Contains($m)) { return $true }
  }
  return $false
}

function Patch-SmaliTree([string]$dir) {
  $files = Get-ChildItem -Recurse $dir -Filter *.smali | Where-Object {
    $_.FullName -match '\\com\\facebook\\react\\' -and $_.FullName -notmatch '\\com\\google\\android\\material\\'
  }
  $changed = 0
  $invokeGet = 'invoke-virtual \{[^}]+\}, Landroid/view/Window;->get(?:StatusBar|NavigationBar)Color\(\)I(?:\r?\n[ \t]*(?:\.line \d+|:\w+:)?[ \t]*)*\r?\n[ \t]*move-result (?<reg>\w+)'
  $invokeSet = '[ \t]*invoke-virtual \{[^}]+\}, Landroid/view/Window;->set(?:StatusBar|NavigationBar)Color\(I\)V[ \t]*\r?\n'
  foreach ($f in $files) {
    $text = [IO.File]::ReadAllText($f.FullName)
    $orig = $text
    # get*()I must be paired with its move-result: replace both with const/4 reg, 0
    $text = [regex]::Replace($text, $invokeGet, 'const/4 ${reg}, 0x0')
    # set*(I)V is void: drop the call (register args need no stack fixup in dex)
    $text = [regex]::Replace($text, $invokeSet, '')
    if ($text -ne $orig) {
      [IO.File]::WriteAllText($f.FullName, $text)
      $changed++
    }
  }
  $script:PatchedMethods += $changed
  return $changed
}

function Invoke-DexdumpScan([string]$dexPath) {
  $t = Get-Tools
  $lines = & $t.dexdump -d $dexPath 2>&1
  $patterns = @("Landroid/view/Window;.setStatusBarColor", "Landroid/view/Window;.getStatusBarColor",
                "Landroid/view/Window;.setNavigationBarColor", "Landroid/view/Window;.getNavigationBarColor",
                "LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES", "LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT")
  $rn = 0; $mat = 0; $where = @()
  $curClass = ""
  foreach ($line in $lines) {
    if ($line -match "Class descriptor\s*:\s*'(.+)'") { $curClass = $Matches[1] }
    foreach ($p in $patterns) {
      if ($line -like "*$p*") {
        if ($curClass -match "com/google/android/material") { $mat++ }
        else { $rn++; $where += "$curClass [$p]" }
      }
    }
  }
  return @{ rn = $rn; material = $mat; where = $where }
}

function Convert-Dex([string]$inDex, [string]$outDex) {
  # Returns $true if at least one RN call site was patched and the output dex written.
  Test-SmaliLibs
  $work = Join-Path ([IO.Path]::GetTempPath()) ("smali-" + [guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Path $work | Out-Null
  $smaliDir = Join-Path $work "smali"
  try {
    & java -cp "$SmaliLibs\*" org.jf.baksmali.Main d $inDex -o $smaliDir
    if ($LASTEXITCODE -ne 0) { Fail "baksmali failed on $inDex" }
    $n = Patch-SmaliTree $smaliDir
    if ($n -eq 0) { return $false }
    & java -cp "$SmaliLibs\*" org.jf.smali.Main a $smaliDir -o $outDex
    if ($LASTEXITCODE -ne 0) { Fail "smali assemble failed on $inDex" }
    Write-Host "  patched $n smali file(s): $([IO.Path]::GetFileName($inDex)) -> $([IO.Path]::GetFileName($outDex))"
    return $true
  } finally {
    Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
  }
}

function Get-DexEntryNames([string]$zipPath) {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
  try {
    return @($zip.Entries | Where-Object { $_.FullName -match '(^|/)classes\d*\.dex$' } | ForEach-Object { $_.FullName })
  } finally { $zip.Dispose() }
}

function Replace-DexEntries([string]$zipPath, [hashtable]$patched) {
  # Update mode: untouched entries keep their exact bytes.
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Update)
  try {
    foreach ($name in @($patched.Keys)) {
      $old = $zip.GetEntry($name)
      if ($null -eq $old) { Fail "entry $name missing in $zipPath" }
      $old.Delete()
      $new = $zip.CreateEntry($name, [IO.Compression.CompressionLevel]::Optimal)
      $s = $new.Open()
      $bytes = [IO.File]::ReadAllBytes($patched[$name])
      $s.Write($bytes, 0, $bytes.Length)
      $s.Dispose()
    }
    # stale v1 signature files must go (we re-sign below)
    $stale = @($zip.Entries | Where-Object {
      $_.FullName -match '^META-INF/[^/]+\.(SF|RSA|DSA|EC)$' -or $_.FullName -eq 'META-INF/MANIFEST.MF'
    })
    foreach ($e in $stale) { $e.Delete() }
  } finally { $zip.Dispose() }
}

function Get-KeystoreInfo {
  if (-not (Test-Path $KeystoreProps)) { Fail "keystore.properties not found: $KeystoreProps" }
  $props = @{}
  Get-Content $KeystoreProps | ForEach-Object {
    if ($_ -match '^\s*([^#=]+)=(.*)$') { $props[$Matches[1].Trim()] = $Matches[2].Trim() }
  }
  $sf = $props["storeFile"]
  # Gradle's app/build.gradle resolves storeFile relative to the project dir (android/app/)
  if (-not [IO.Path]::IsPathRooted($sf)) { $sf = Join-Path (Resolve-Path (Join-Path $PSScriptRoot "..\android\app")).Path $sf }
  return @{ path = $sf; storePass = $props["storePassword"]; keyAlias = $props["keyAlias"]; keyPass = $props["keyPassword"] }
}

function Test-ContainerDex([string]$container, [string[]]$names) {
  # report scan results for every dex entry of the final artifact
  $work = Join-Path ([IO.Path]::GetTempPath()) ("scan-" + [guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Path $work | Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  try {
    $zip = [IO.Compression.ZipFile]::OpenRead($container)
    $total = @{ rn = 0 }
    try {
      foreach ($n in $names) {
        $e = $zip.GetEntry($n)
        $dst = Join-Path $work ([IO.Path]::GetFileName($n))
        $in = $e.Open(); $fs = [IO.File]::Create($dst); $in.CopyTo($fs); $in.Dispose(); $fs.Dispose()
        $r = Invoke-DexdumpScan $dst
        Write-Host ("  {0}: RN residues={1}" -f $n, $r.rn)
        $total.rn += $r.rn
      }
    } finally { $zip.Dispose() }
    return $total
  } finally { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
}

# ------------------------- low-level dex mode -------------------------
if ($DexFile) {
  if (-not $OutFile) { Fail "-OutFile is required with -DexFile" }
  if (-not (Convert-Dex $DexFile $OutFile)) { Fail "no patchable RN call sites in $DexFile" }
  $r = Invoke-DexdumpScan $OutFile
  Write-Host ("scan: RN residues={0} (expect 0); material residues={1} (accepted)" -f $r.rn, $r.material)
  if ($r.rn -gt 0) { $r.where | ForEach-Object { Write-Host "  $_" }; Fail "RN residues remain after patch" }
  Write-Host "PASS"
  exit 0
}

# ----------------------------- APK mode ------------------------------
if ($InputApk) {
  if (-not $OutputApk) { Fail "-OutputApk is required with -InputApk" }
  $t = Get-Tools
  $work = Join-Path ([IO.Path]::GetTempPath()) ("apk-" + [guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Path $work | Out-Null
  try {
    $copy = Join-Path $work "in.apk"
    Copy-Item $InputApk $copy
    $names = Get-DexEntryNames $copy
    Write-Host "dex entries: $($names -join ', ')"
    $patched = @{}
    foreach ($n in $names) {
      $raw = Join-Path $work ([IO.Path]::GetFileName($n))
      Add-Type -AssemblyName System.IO.Compression.FileSystem
      $zip = [IO.Compression.ZipFile]::OpenRead($copy)
      try { $e = $zip.GetEntry($n); $in = $e.Open(); $fs = [IO.File]::Create($raw); $in.CopyTo($fs); $in.Dispose(); $fs.Dispose() } finally { $zip.Dispose() }
      if (Find-TargetString $raw) {
        $p = Join-Path $work ([IO.Path]::GetFileName($n) + ".patched")
        if (Convert-Dex $raw $p) { $patched[$n] = $p }
        else { Write-Host "  $n : no patchable call sites, skipped" }
      } else { Write-Host "  $n : no target strings, skipped" }
    }
    if ($patched.Count -eq 0) { Fail "nothing to patch in $InputApk" }
    Replace-DexEntries $copy $patched
    $aligned = Join-Path $work "aligned.apk"
    & $t.zipalign -f -p 4 $copy $aligned
    if ($LASTEXITCODE -ne 0) { Fail "zipalign failed" }
    $ks = Get-KeystoreInfo
    & $t.apksigner sign --ks $ks.path --ks-key-alias $ks.keyAlias --ks-pass "pass:$($ks.storePass)" --key-pass "pass:$($ks.keyPass)" --out $OutputApk $aligned
    if ($LASTEXITCODE -ne 0) { Fail "apksigner failed" }
    $r = Test-ContainerDex $OutputApk $names
    if ($r.rn -gt 0) { Fail "RN residues remain in $OutputApk" }
    Write-Host "PASS: $OutputApk"
  } finally { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
  exit 0
}

# ----------------------------- AAB mode ------------------------------
if ($InputAab) {
  if (-not $OutputAab) { Fail "-OutputAab is required with -InputAab" }
  $work = Join-Path ([IO.Path]::GetTempPath()) ("aab-" + [guid]::NewGuid().ToString("N"))
  New-Item -ItemType Directory -Path $work | Out-Null
  try {
    $copy = Join-Path $work "in.aab"
    Copy-Item $InputAab $copy
    $names = Get-DexEntryNames $copy
    Write-Host "dex entries: $($names -join ', ')"
    $patched = @{}
    foreach ($n in $names) {
      $raw = Join-Path $work ([IO.Path]::GetFileName($n))
      Add-Type -AssemblyName System.IO.Compression.FileSystem
      $zip = [IO.Compression.ZipFile]::OpenRead($copy)
      try { $e = $zip.GetEntry($n); $in = $e.Open(); $fs = [IO.File]::Create($raw); $in.CopyTo($fs); $in.Dispose(); $fs.Dispose() } finally { $zip.Dispose() }
      if (Find-TargetString $raw) {
        $p = Join-Path $work ([IO.Path]::GetFileName($n) + ".patched")
        if (Convert-Dex $raw $p) { $patched[$n] = $p }
        else { Write-Host "  $n : no patchable call sites, skipped" }
      } else { Write-Host "  $n : no target strings, skipped" }
    }
    if ($patched.Count -eq 0) { Fail "nothing to patch in $InputAab" }
    Replace-DexEntries $copy $patched
    if (Test-Path $OutputAab) { Remove-Item $OutputAab -Force }
    Copy-Item $copy $OutputAab
    $ks = Get-KeystoreInfo
    & jarsigner -keystore $ks.path -storepass $ks.storePass -keypass $ks.keyPass -signedjar $OutputAab $copy $ks.keyAlias
    if ($LASTEXITCODE -ne 0) { Fail "jarsigner failed" }
    $r = Test-ContainerDex $OutputAab $names
    if ($r.rn -gt 0) { Fail "RN residues remain in $OutputAab" }
    Write-Host "PASS: $OutputAab"
  } finally { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
  exit 0
}

Fail "no input given (-DexFile / -InputApk / -InputAab)"
