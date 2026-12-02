<#
test-install.ps1 runs this after installing keynook from this bucket: keynook
uninstall must remove it with Scoop, with its shim and cached download, and
this bucket, when nothing else installed comes from it. It deletes the keys of
whoever runs it, so it runs on CI only. Keynook's releases test its updates.
#>
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'tests/keynook.ps1 runs on CI only: keynook uninstall deletes keys.' }
$scoopRoot = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $env:USERPROFILE 'scoop' }
$shim = Join-Path $scoopRoot 'shims\keynook.exe'
# Scoop runs once keynook has ended, from a PowerShell that writes this log and ends it with Done.
$log = Join-Path $env:TEMP 'keynook-after-exit.log'
Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
$others = @(((scoop export | Out-String | ConvertFrom-Json).apps) | Where-Object { $_.Source -eq 'tyldra' -and $_.Name -ne 'keynook' })
& $shim uninstall --yes
$deadline = (Get-Date).AddMinutes(3)
while (-not ((Test-Path $log) -and ((Get-Content -LiteralPath $log -Raw) -match '(?m)^Done\.\s*$'))) {
  if ((Get-Date) -gt $deadline) {
    if (Test-Path $log) { Get-Content $log | Out-Host }
    throw 'scoop uninstall after keynook uninstall took over 3 minutes'
  }
  Start-Sleep -Seconds 2
}
$left = @()
if (Test-Path (Join-Path $scoopRoot 'apps\keynook')) { $left += 'apps\keynook' }
if (Test-Path $shim) { $left += 'its shim' }
if (Get-ChildItem (Join-Path $scoopRoot 'cache') -Filter 'keynook*' -ErrorAction SilentlyContinue) { $left += 'its cached download' }
if ($others.Count -eq 0 -and (Test-Path (Join-Path $scoopRoot 'buckets\tyldra'))) { $left += 'the bucket' }
if ($left.Count -gt 0) {
  Get-Content $log | Out-Host
  throw "keynook uninstall left: $($left -join ', ')"
}
Write-Host 'keynook uninstall removes keynook, its shim, its download and the bucket'
