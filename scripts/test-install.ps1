<#
Installs manifests from a bucket the way people do, checks that Scoop made
what each asks for (a command in PATH for a command-line tool, a Start menu
shortcut for an app), then removes each and checks that nothing is left: with
tests/<name>.ps1 when the tool has its own uninstall, else with scoop
uninstall. CI runs it on Windows; it needs Scoop, and changes the computer it
runs on, so never run it on your own.

  scripts/test-install.ps1 -Names 'keynook other'   manifests of this bucket
  scripts/test-install.ps1 -Fixtures                two made-up tools, a
      command-line tool and an app, also updated from 1.0.0 to 1.1.0, so a
      change here is proven before any tool publishes
#>
param([string]$Names = '', [switch]$Fixtures)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
if (-not $env:CI) { throw 'test-install.ps1 runs on CI only: it installs and removes programs.' }
$repository = Split-Path $PSScriptRoot
$scoopRoot = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $env:USERPROFILE 'scoop' }
$menu = Join-Path ([Environment]::GetFolderPath('Programs')) 'Scoop Apps'
$arch = if ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture -eq 'Arm64') { 'arm64' } else { '64bit' }

function Fail($message) {
  Write-Host "::error::$message"
  exit 1
}

# What a manifest puts in PATH (names) and the Start menu (labels), at its top
# or for this architecture.
function Get-Promise($manifest) {
  $parts = @($manifest)
  if ($manifest.architecture.$arch) { $parts += $manifest.architecture.$arch }
  $commands = @()
  $shortcuts = @()
  foreach ($part in $parts) {
    foreach ($bin in @($part.bin | Where-Object { $_ })) {
      # A name on its own, or a list: the program, then the name to call it.
      $name = if ($bin -is [array] -and $bin.Count -gt 1) { $bin[1] } else { @($bin)[0] }
      $commands += [IO.Path]::GetFileNameWithoutExtension($name)
    }
    foreach ($shortcut in @($part.shortcuts | Where-Object { $_ })) { $shortcuts += @($shortcut)[1] }
  }
  @{ Commands = $commands; Shortcuts = $shortcuts }
}

function Test-Present($name, $promise) {
  $found = @()
  if (Test-Path (Join-Path $scoopRoot "apps\$name\current")) { $found += "apps\$name" }
  foreach ($command in $promise.Commands) {
    if (Get-ChildItem (Join-Path $scoopRoot 'shims') -Filter "$command.*" -ErrorAction SilentlyContinue) { $found += "command $command" }
  }
  foreach ($shortcut in $promise.Shortcuts) {
    if (Test-Path (Join-Path $menu "$shortcut.lnk")) { $found += "shortcut $shortcut" }
  }
  $found
}

# The folder as a bucket of its own. Scoop clones a bucket with git, takes a
# folder only as a file:/// address, and needs a branch, not the detached merge
# commit a pull request's checkout has.
function Add-Bucket($folder) {
  if (-not ((scoop bucket list).Name -contains 'tyldra')) {
    scoop bucket add tyldra "file:///$($folder -replace '\\', '/')"
  }
}

function Install-Manifest($name, $manifest) {
  scoop install "tyldra/$name" | Out-Host
  $promise = Get-Promise $manifest
  $found = @(Test-Present $name $promise)
  $expected = 1 + $promise.Commands.Count + $promise.Shortcuts.Count
  if ($found.Count -ne $expected) { Fail "$name installs only: $($found -join ', ')" }
  Write-Host "$name installs: $($found -join ', ')"
}

function Remove-Manifest($name, $manifest) {
  $test = Join-Path $repository "tests\$name.ps1"
  if (Test-Path $test) { & $test } else { scoop uninstall $name | Out-Host }
  $left = @(Test-Present $name (Get-Promise $manifest))
  if ($left.Count -gt 0) { Fail "removing $name left: $($left -join ', ')" }
  Write-Host "$name is removed"
}

if ($Fixtures) {
  $work = Join-Path $env:RUNNER_TEMP 'fixtures'
  $bucket = Join-Path $work 'bucket-repository'
  $served = Join-Path $work 'served'
  New-Item -ItemType Directory -Force -Path (Join-Path $bucket 'bucket'), $served | Out-Null
  git -C $bucket init --quiet -b main
  git -C $bucket config user.name ci
  git -C $bucket config user.email ci@example.invalid
  $python = Start-Process python -ArgumentList '-m', 'http.server', '8000', '--bind', '127.0.0.1', '--directory', $served -PassThru -WindowStyle Hidden

  # Writes both manifests at a version, and commits them to the bucket.
  function Publish-Fixtures($version) {
    $tools = @{
      'tyldra-test-cli' = @{ bin = 'tyldra-test-cli.cmd' }
      'tyldra-test-app' = @{ shortcuts = @(, @('tyldra-test-app.exe', 'Tyldra test app')) }
    }
    foreach ($name in $tools.Keys) {
      $files = Join-Path $work "$name-$version"
      New-Item -ItemType Directory -Force -Path $files | Out-Null
      if ($name -eq 'tyldra-test-cli') {
        Set-Content (Join-Path $files "$name.cmd") "@echo $version"
      } else {
        Copy-Item "$env:SystemRoot\System32\where.exe" (Join-Path $files "$name.exe")
      }
      $archive = Join-Path $served "$name-$version.zip"
      Compress-Archive -Force -Path (Join-Path $files '*') -DestinationPath $archive
      $manifest = [ordered]@{
        version = $version
        description = 'Stands in for a tool in this bucket''s tests'
        homepage = 'https://github.com/tyldra/scoop-bucket'
        license = 'Apache-2.0'
        url = "http://127.0.0.1:8000/$name-$version.zip"
        hash = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLower()
      }
      foreach ($field in $tools[$name].Keys) { $manifest[$field] = $tools[$name][$field] }
      $manifest | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $bucket "bucket\$name.json")
    }
    git -C $bucket add bucket
    git -C $bucket commit --quiet -m $version
  }

  try {
    Publish-Fixtures '1.0.0'
    Add-Bucket $bucket
    $fixtureNames = 'tyldra-test-cli', 'tyldra-test-app'
    foreach ($name in $fixtureNames) {
      Install-Manifest $name (Get-Content (Join-Path $bucket "bucket\$name.json") -Raw | ConvertFrom-Json)
    }
    Publish-Fixtures '1.1.0'
    scoop update | Out-Host
    foreach ($name in $fixtureNames) {
      scoop update $name | Out-Host
      $installed = (Get-Content (Join-Path $scoopRoot "apps\$name\current\manifest.json") -Raw | ConvertFrom-Json).version
      if ($installed -ne '1.1.0') { Fail "$name is at $installed after scoop update, not 1.1.0" }
      Write-Host "$name updates to 1.1.0"
      Remove-Manifest $name (Get-Content (Join-Path $bucket "bucket\$name.json") -Raw | ConvertFrom-Json)
    }
    scoop bucket rm tyldra | Out-Host
  } finally {
    Stop-Process -Id $python.Id -ErrorAction SilentlyContinue
  }
}

$list = @($Names -split ' ' | Where-Object { $_ })
if ($list.Count -gt 0) {
  $bucket = Join-Path $env:RUNNER_TEMP 'bucket'
  Copy-Item -Recurse $repository $bucket
  git -C $bucket checkout --quiet -B main
  foreach ($name in $list) {
    $manifest = Get-Content (Join-Path $repository "bucket\$name.json") -Raw | ConvertFrom-Json
    # A tool's own uninstall may remove the bucket with it.
    Add-Bucket $bucket
    Install-Manifest $name $manifest
    Remove-Manifest $name $manifest
  }
}
