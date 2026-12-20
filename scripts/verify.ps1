<#
.SYNOPSIS
    Tier 1 instant offline verification gate for Roblox Devkit Starter Kit projects.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
$StepCount = 0

$rokitBin = Join-Path $env:USERPROFILE '.rokit\bin'
if (Test-Path -LiteralPath $rokitBin) {
    $env:PATH = "$rokitBin;$env:PATH"
}

function Fail-Step {
    param(
        [string]$Step,
        [string]$Message
    )
    Write-Host "FAIL [$Step]:`n$Message" -ForegroundColor Red
    exit 1
}

function Invoke-GateCli {
    param(
        [string]$Step,
        [string]$Exe,
        [string[]]$Arguments
    )
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $Exe @Arguments 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevPref
    }
    if ($code -ne 0) {
        $detail = ($out | ForEach-Object { $_.ToString() }) -join "`n"
        Fail-Step -Step $Step -Message $detail
    }
}

Push-Location $ProjectRoot
try {
    # 1. UTF-8 BOM guard
    $StepCount++
    $bomExts = @('.luau', '.lua', '.json', '.toml', '.yml', '.yaml', '.blink', '.ps1', '.md', '.luaurc', '.gitignore', '.gitattributes')
    $scanFiles = Get-ChildItem -LiteralPath $ProjectRoot -Recurse -File -Force | Where-Object {
        $rel = $_.FullName.Substring($ProjectRoot.Length).TrimStart('\')
        -not ($rel -match '^(\.git|Packages|ServerPackages|dist|\.tools)(\\|$)')
    }
    foreach ($f in $scanFiles) {
        $ext = $f.Extension.ToLowerInvariant()
        $name = $f.Name.ToLowerInvariant()
        if (($bomExts -contains $ext) -or ($bomExts -contains $name)) {
            if ($f.Length -ge 3) {
                $fs = [System.IO.File]::OpenRead($f.FullName)
                try {
                    $buf = New-Object byte[] 3
                    $read = $fs.Read($buf, 0, 3)
                    if ($read -eq 3 -and $buf[0] -eq 0xEF -and $buf[1] -eq 0xBB -and $buf[2] -eq 0xBF) {
                        $rel = $f.FullName.Substring($ProjectRoot.Length + 1)
                        Fail-Step -Step 'utf8-bom' -Message "UTF-8 BOM detected in $rel"
                    }
                } finally {
                    $fs.Dispose()
                }
            }
        }
    }

    # 2. Bare __STUDIO_DEV__ guard across src/ and tests/
    $StepCount++
    $luauGuardFiles = @($scanFiles | Where-Object {
        $rel = $_.FullName.Substring($ProjectRoot.Length + 1)
        $ext = $_.Extension.ToLowerInvariant()
        (($ext -in @('.luau', '.lua')) -and ($rel -match '^(src|tests)\\') -and (-not ($rel -match '^(src\\shared\\Generated|tests\\vendor)\\')))
    })
    foreach ($lf in $luauGuardFiles) {
        $lines = [System.IO.File]::ReadAllLines($lf.FullName)
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '\bif\s+__STUDIO_DEV__\s+then\b') {
                $rel = $lf.FullName.Substring($ProjectRoot.Length + 1)
                Fail-Step -Step 'studio-dev-guard' -Message "${rel}:$($i + 1): use 'if __STUDIO_DEV__ ~= false and RunService:IsStudio() then' so Studio dev does not evaluate falsy"
            }
        }
    }

    # 3. Antigravity plugin manifest link health check
    $StepCount++
    $pluginsManifestPath = Join-Path $ProjectRoot '.agents\plugins.json'
    if (Test-Path -LiteralPath $pluginsManifestPath) {
        try {
            $manifest = [System.IO.File]::ReadAllText($pluginsManifestPath) | ConvertFrom-Json
        } catch {
            Fail-Step -Step 'plugins-link' -Message "Invalid JSON in .agents/plugins.json: $($_.Exception.Message)"
        }
        $entries = @()
        if ($manifest -and $manifest.PSObject.Properties['entries']) {
            $entries = @($manifest.entries)
        }
        if ($entries.Count -eq 0) {
            Fail-Step -Step 'plugins-link' -Message '.agents/plugins.json has no entries'
        }
        foreach ($entry in $entries) {
            $p = [string]$entry.path
            if ([string]::IsNullOrWhiteSpace($p) -or (-not (Test-Path -LiteralPath $p))) {
                Fail-Step -Step 'plugins-link' -Message ".agents/plugins.json path does not exist: '$p' (run <roblox-devkit>/scripts/link-plugin.ps1 -ProjectDir . to relink on this device)"
            }
            if ($entry.PSObject.Properties['include_only'] -and $entry.include_only) {
                foreach ($pluginName in @($entry.include_only)) {
                    $pluginJsonPath = Join-Path (Join-Path $p ([string]$pluginName)) 'plugin.json'
                    if (-not (Test-Path -LiteralPath $pluginJsonPath)) {
                        Fail-Step -Step 'plugins-link' -Message "Plugin '$pluginName' missing manifest at $pluginJsonPath"
                    }
                }
            }
        }
    } else {
        Write-Host "[NOTE] .agents/plugins.json not found; run <roblox-devkit>/scripts/link-plugin.ps1 -ProjectDir . to link the Antigravity plugin on this device." -ForegroundColor Yellow
    }

    # 4. Blink IDL freshness check
    $StepCount++
    $blinkCfg = Join-Path $ProjectRoot 'blink.blink'
    if (-not (Test-Path -LiteralPath $blinkCfg)) {
        Fail-Step -Step 'blink-freshness' -Message 'Missing blink.blink at project root'
    }
    $blinkTemp = Join-Path ([System.IO.Path]::GetTempPath()) ("devkit-blink-" + [System.Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $blinkTemp -Force | Out-Null
    try {
        Copy-Item -LiteralPath $blinkCfg -Destination (Join-Path $blinkTemp 'blink.blink') -Force
        $rokitCfg = Join-Path $ProjectRoot 'rokit.toml'
        if (Test-Path -LiteralPath $rokitCfg) {
            Copy-Item -LiteralPath $rokitCfg -Destination (Join-Path $blinkTemp 'rokit.toml') -Force
        }
        Push-Location $blinkTemp
        try {
            Invoke-GateCli -Step 'blink-freshness' -Exe 'blink' -Arguments @('blink.blink', '--yes', '--quiet')
        } finally {
            Pop-Location
        }
        foreach ($netName in @('Client.luau', 'Server.luau', 'Types.luau')) {
            $genPath = Join-Path $blinkTemp (Join-Path 'src\shared\Generated\Net' $netName)
            $committedPath = Join-Path $ProjectRoot (Join-Path 'src\shared\Generated\Net' $netName)
            if (-not (Test-Path -LiteralPath $committedPath)) {
                Fail-Step -Step 'blink-freshness' -Message "Missing committed $committedPath (run: blink blink.blink --yes)"
            }
            $expected = ([System.IO.File]::ReadAllText($genPath)).Replace("`r`n", "`n")
            $actual = ([System.IO.File]::ReadAllText($committedPath)).Replace("`r`n", "`n")
            if ($expected -ne $actual) {
                Fail-Step -Step 'blink-freshness' -Message "Stale generated file src/shared/Generated/Net/$netName (re-run: blink blink.blink --yes)"
            }
        }
    } finally {
        if (Test-Path -LiteralPath $blinkTemp) {
            Remove-Item -LiteralPath $blinkTemp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    # 5. Rojo sourcemap
    $StepCount++
    Invoke-GateCli -Step 'rojo-sourcemap' -Exe 'rojo' -Arguments @('sourcemap', 'default.project.json', '--output', 'sourcemap.json', '--include-non-scripts')

    # 6. Selene lint
    $StepCount++
    if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot 'roblox.yml'))) {
        Fail-Step -Step 'selene' -Message 'Missing roblox.yml (run: powershell -ExecutionPolicy Bypass -File scripts/sync-packages.ps1)'
    }
    Invoke-GateCli -Step 'selene' -Exe 'selene' -Arguments @('src')

    # 7. StyLua check
    $StepCount++
    Invoke-GateCli -Step 'stylua' -Exe 'stylua' -Arguments @('--check', 'src', 'tests')

    # 8. luau-lsp analyze (LuauSolverV2=false locked per Phase 1)
    $StepCount++
    $globalTypes = Join-Path $ProjectRoot '.tools\globalTypes.d.luau'
    if (-not (Test-Path -LiteralPath $globalTypes)) {
        Fail-Step -Step 'luau-lsp' -Message 'Missing .tools/globalTypes.d.luau (run: powershell -ExecutionPolicy Bypass -File scripts/sync-packages.ps1)'
    }
    Invoke-GateCli -Step 'luau-lsp' -Exe 'luau-lsp' -Arguments @(
        'analyze',
        '--flag:LuauSolverV2=false',
        '--sourcemap=sourcemap.json',
        '--definitions=.tools/globalTypes.d.luau',
        '--definitions=types/devkitGlobals.d.luau',
        'src'
    )

    # 9. Lune Frktest unit tests
    $StepCount++
    Invoke-GateCli -Step 'lune-tests' -Exe 'lune' -Arguments @('run', 'tests/unit/run.luau')

    # 10. Hot-loop instrumentation & anti-pattern audit
    $StepCount++
    Invoke-GateCli -Step 'audit-hotloops' -Exe 'lune' -Arguments @('run', 'scripts/perf/audit_hotloops.luau')

    # 11. Reviewed HQ & backdrop export catalog validation
    $StepCount++
    Invoke-GateCli -Step 'hq-validate' -Exe 'lune' -Arguments @('run', 'scripts/lobby/hq', 'validate', 'assets/exports/SkyCarrierLobby.rbxm')

    $StepCount++
    Invoke-GateCli -Step 'sky-validate' -Exe 'lune' -Arguments @('run', 'scripts/lobby/sky', 'validate', 'assets/exports/SkyCarrierBackdrop.rbxm')

    # 12. Offline .rbxl/.rbxm World Audit (requires at least one target)
    $StepCount++
    Invoke-GateCli -Step 'audit-rbxl' -Exe 'lune' -Arguments @('run', 'scripts/perf/audit_rbxl.luau', '--require-targets')

    $Stopwatch.Stop()
    Write-Host "PASS: $StepCount verify checks green ($($Stopwatch.ElapsedMilliseconds) ms)." -ForegroundColor Green
} finally {
    Pop-Location
}
exit 0
