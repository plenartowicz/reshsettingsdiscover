<#
.SYNOPSIS
    Builds ReshSettingsDiscover and packs it into a ready-to-publish .nupkg.

.DESCRIPTION
    One-shot build script for the ReSharper/Rider plugin:
      1. dotnet build (Release by default)
      2. reads the version straight from the built assembly (single source of
         truth is <Version> in ReshSettingsDiscover.csproj)
      3. dotnet pack from the classic ReshSettingsDiscover.nuspec, injecting that
         version, producing artifacts/ReshSettings.Discover.<version>.nupkg

    NuGet sources are taken from the project-local nuget.config (nuget.org only),
    so restore does not hit private feeds that require authentication.

.EXAMPLE
    pwsh ./build.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File build.ps1 -Configuration Release
#>
#Requires -Version 5
[CmdletBinding()]
param(
    [string]$Configuration = 'Release',
    [string]$Output
)

$ErrorActionPreference = 'Stop'

# Resolve script directory robustly (param defaults can't rely on $PSScriptRoot in every host)
$root = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Output) { $Output = Join-Path $root 'artifacts' }

$proj    = Join-Path $root 'ReshSettingsDiscover.csproj'
$nuspec  = Join-Path $root 'ReshSettingsDiscover.nuspec'
$dllPath = Join-Path $root "bin/$Configuration/net472/ReshSettingsDiscover.dll"

Write-Host "==> Build ($Configuration)" -ForegroundColor Cyan
dotnet build $proj -c $Configuration
if ($LASTEXITCODE) { throw "dotnet build failed (exit $LASTEXITCODE)" }

if (-not (Test-Path $dllPath)) { throw "Built assembly not found: $dllPath" }

# Version = single source of truth from the assembly (set via <Version> in csproj)
$version = [System.Reflection.AssemblyName]::GetAssemblyName($dllPath).Version.ToString()
Write-Host "==> Assembly version: $version" -ForegroundColor Cyan

Write-Host "==> Pack -> $Output" -ForegroundColor Cyan
dotnet pack $proj -c $Configuration --no-build `
    -p:NuspecFile=$nuspec `
    -p:NuspecProperties="version=$version" `
    -o $Output
if ($LASTEXITCODE) { throw "dotnet pack failed (exit $LASTEXITCODE)" }

# NuGet normalizes the version in the file name (e.g. trims a trailing .0),
# so locate the freshly written package instead of guessing its exact name.
$pkg = Get-ChildItem -Path $Output -Filter 'ReshSettings.Discover.*.nupkg' |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $pkg) { throw "No .nupkg produced in $Output" }

Write-Host "==> Done: $($pkg.FullName)" -ForegroundColor Green
