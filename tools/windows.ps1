$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
function Assert-ExitCode {
    if ($LASTEXITCODE -ne 0) { throw "Process failed with exit code $LASTEXITCODE" }
}
$cache = Join-Path $env:TEMP "bacia-tools-4.4.1"
New-Item -ItemType Directory -Force $cache,dist | Out-Null
$release = "https://github.com/godotengine/godot/releases/download/4.4.1-stable"
$editor = "$cache/Godot_v4.4.1-stable_win64_console.exe"
if (!(Test-Path $editor)) {
    curl.exe -fsSL --retry 3 "$release/Godot_v4.4.1-stable_win64.exe.zip" -o "$cache/editor.zip"
    Assert-ExitCode
    Expand-Archive "$cache/editor.zip" $cache -Force
}
$template = "$env:APPDATA/Godot/export_templates/4.4.1.stable"
if (!(Test-Path "$template/windows_release_x86_64.exe")) {
    New-Item -ItemType Directory -Force $template | Out-Null
    curl.exe -fsSL --retry 3 "$release/Godot_v4.4.1-stable_export_templates.tpz" -o "$cache/templates.zip"
    Assert-ExitCode
    tar -xf "$cache/templates.zip" -C $template --strip-components 1 templates/windows_release_x86_64.exe
    Assert-ExitCode
}
if (!(Test-Path native/godot-cpp/SConstruct)) {
    git clone --quiet --depth 1 --branch godot-4.4.1-stable https://github.com/godotengine/godot-cpp.git native/godot-cpp
    Assert-ExitCode
}
if ((git -C native/godot-cpp rev-parse HEAD) -ne "e4b7c25e721ce3435a029087e3917a30aa73f06b") { throw "Unexpected godot-cpp version" }
cargo build --locked --release -p game-server
Assert-ExitCode
Copy-Item target/release/game-server.exe dist -Force
Push-Location native
try {
    scons -j3 platform=windows arch=x86_64 target=template_release "build_profile=$PWD/profile.json"
    Assert-ExitCode
} finally { Pop-Location }
New-Item -ItemType Directory -Force game-client/.godot | Out-Null
Set-Content game-client/.godot/extension_list.cfg "res://bacia.gdextension" -Encoding ascii
& $editor --headless --path game-client --import
Assert-ExitCode
& $editor --headless --path game-client --export-release "Windows Desktop" "$root/dist/BaciaDosSinos.exe"
Assert-ExitCode
foreach ($file in @("BaciaDosSinos.exe","BaciaDosSinos.pck","bacia.dll","game-server.exe")) {
    if (!(Test-Path "dist/$file")) { throw "Missing $file" }
}
$log = "$cache/smoke.log"
$process = Start-Process "$root/dist/BaciaDosSinos.exe" -ArgumentList "--headless --log-file `"$log`" -- --test" -PassThru
if (!$process.WaitForExit(30000)) { $process.Kill(); throw "Smoke test timed out" }
Get-Content $log
if ($process.ExitCode -ne 0 -or !(Select-String -Path $log -Pattern "smoke snapshots=") -or (Select-String -Path $log -Pattern "SCRIPT ERROR|ERROR:")) { throw "Export smoke test failed" }
