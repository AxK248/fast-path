@echo off
setlocal DisableDelayedExpansion

set "ACTION=%~1"

if /i "%ACTION%"=="query" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
      "$u = [Environment]::GetEnvironmentVariable('Path', 'User');" ^
      "$m = [Environment]::GetEnvironmentVariable('Path', 'Machine');" ^
      "Write-Output ('USER_PATH=' + $u);" ^
	  "Write-Output ('');" ^
      "Write-Output ('MACHINE_PATH=' + $m)"
	if /i not "%~2"=="--global" (
		echo.
		echo PATH_CURRENT=%PATH%
	)
	exit /b 0
)

if /i not "%ACTION%"=="add" if /i not "%ACTION%"=="rm" (
    echo Error: First argument must be 'add', 'rm' or 'query'.
	echo Usage: reg-path ^<query^|add^|rm^> [--global] ^<path1;path2; ..]
    exit /b 1
)
shift

set "SCOPE=User"
set "RAW_PATHS="

:parse_args
if "%~1"=="" goto :args_done
if /i "%~1"=="--global" (
    set "SCOPE=Machine"
) else (
    set "ARG=%~1"
    setlocal EnableDelayedExpansion
    if defined RAW_PATHS (
        for /f "delims=" %%A in ("!RAW_PATHS!;!ARG!") do (
            endlocal
            set "RAW_PATHS=%%A"
        )
    ) else (
        for /f "delims=" %%A in ("!ARG!") do (
            endlocal
            set "RAW_PATHS=%%A"
        )
    )
)
shift
goto :parse_args

:args_done
if not defined RAW_PATHS (
    echo Error: No path provided.
    exit /b 1
)

if /i "%ACTION%"=="rm" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$scope = $env:SCOPE;" ^
    "$raw = $env:RAW_PATHS -split ';';" ^
    "$current = [Environment]::GetEnvironmentVariable('Path', $scope);" ^
    "$paths = if ($current) { $current -split ';' | Where-Object { $_ -ne '' } } else { @() };" ^
    "$removed = @();" ^
    "foreach ($t in $raw) {" ^
    "  $t = $t.Trim();" ^
    "  if (-not $t) { continue };" ^
    "  $item = Get-Item -LiteralPath $t -ErrorAction SilentlyContinue;" ^
    "  $targetPath = if ($item) { if ($item.PSIsContainer) { $item.FullName } else { $item.DirectoryName } } else { $t };" ^
    "  if ($targetPath.Length -gt 3) { $targetPath = $targetPath.TrimEnd('\') };" ^
    "  $newPaths = @($paths | Where-Object { $(if ($_.Length -gt 3) { $_.TrimEnd('\') } else { $_ }) -ne $targetPath });" ^
    "  if ($newPaths.Count -lt $paths.Count) {" ^
    "    $paths = $newPaths;" ^
    "    $removed += $targetPath;" ^
    "  } else {" ^
    "    Write-Host ('PATH not found [' + $scope + ']: ' + $targetPath);" ^
    "  }" ^
    "};" ^
    "if ($removed.Count -gt 0) {" ^
    "  try {" ^
    "    [Environment]::SetEnvironmentVariable('Path', ($paths -join ';'), $scope);" ^
    "    foreach ($p in $removed) { Write-Host ('PATH Removed [' + $scope + ']: ' + $p) };" ^
    "    Write-Host 'Please restart your terminal to update PATH.';" ^
    "  } catch {" ^
    "    Write-Host 'Error: Run as Administrator for --global';" ^
    "    exit 1;" ^
    "  }" ^
    "}"
)

if /i "%ACTION%"=="add" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
      "$scope = $env:SCOPE;" ^
      "$raw = $env:RAW_PATHS -split ';';" ^
      "$current = [Environment]::GetEnvironmentVariable('Path', $scope);" ^
      "$paths = if ($current) { $current -split ';' | Where-Object { $_ -ne '' } } else { @() };" ^
      "$added = @();" ^
      "foreach ($t in $raw) {" ^
      "  $t = $t.Trim();" ^
      "  if (-not $t) { continue };" ^
      "  $item = Get-Item -LiteralPath $t -ErrorAction SilentlyContinue;" ^
      "  if (-not $item) { Write-Host ('Path not found: ' + $t); continue };" ^
      "  $newPath = if ($item.PSIsContainer) { $item.FullName } else { $item.DirectoryName };" ^
      "  if ($newPath.Length -gt 3) { $newPath = $newPath.TrimEnd('\') };" ^
      "  $normalized = $paths | ForEach-Object { if ($_.Length -gt 3) { $_.TrimEnd('\') } else { $_ } };" ^
      "  if ($normalized -notcontains $newPath) {" ^
      "    $paths += $newPath;" ^
      "    $added += $newPath;" ^
      "  } else {" ^
      "    Write-Host ('PATH already exists [' + $scope + ']: ' + $newPath);" ^
      "  }" ^
      "};" ^
      "if ($added.Count -gt 0) {" ^
      "  try {" ^
      "    [Environment]::SetEnvironmentVariable('Path', ($paths -join ';'), $scope);" ^
      "    foreach ($p in $added) { Write-Host ('PATH Added [' + $scope + ']: ' + $p) };" ^
      "    Write-Host 'Please restart your terminal to update PATH.';" ^
      "  } catch {" ^
      "    Write-Host 'Error: Run as Administrator for --global';" ^
      "    exit 1;" ^
      "  }" ^
      "}"
)
