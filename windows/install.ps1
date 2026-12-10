# Installe Pom sur Windows (à lancer dans PowerShell depuis le dossier pom\windows).
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
$ErrorActionPreference = "Stop"
$here   = Split-Path -Parent $MyInvocation.MyCommand.Path
$claude = Join-Path $env:USERPROFILE ".claude"
$dest   = Join-Path $env:LOCALAPPDATA "Pom"

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
  Write-Host "Il faut le SDK .NET 8 : https://dotnet.microsoft.com/download/dotnet/8.0" ; return
}
if (-not (Get-Command bash -ErrorAction SilentlyContinue)) {
  Write-Host "Il faut Git for Windows (Claude Code l'utilise aussi pour lancer les hooks) : https://git-scm.com/download/win" ; return
}

Write-Host "Construction de Pom…"
Get-Process Pom -ErrorAction SilentlyContinue | Stop-Process
dotnet publish "$here\Pom.csproj" -c Release -o $dest --nologo -v q
if ($LASTEXITCODE -ne 0) { Write-Host "La construction a échoué." ; return }

Write-Host "Branchement à Claude Code…"
New-Item -ItemType Directory -Force -Path "$claude\hooks", "$claude\compagnon-chat" | Out-Null
Copy-Item "$here\..\hooks\compagnon.sh" "$claude\hooks\compagnon.sh" -Force

# Ajoute les hooks à settings.json sans toucher au reste (copie de sécurité avant).
$settings = Join-Path $claude "settings.json"
$data = [pscustomobject]@{}
if (Test-Path $settings) {
  Copy-Item $settings "$settings.avant-pom" -Force
  $text = (Get-Content $settings -Raw)
  if ($text -and $text.Trim()) { $data = $text | ConvertFrom-Json }
}
if (-not $data.PSObject.Properties["hooks"]) { $data | Add-Member hooks ([pscustomobject]@{}) }
$wanted = @(
  @("UserPromptSubmit", $null, "working"), @("PreToolUse", $null, "pre"), @("PostToolUse", $null, "working"),
  @("Stop", $null, "idle"), @("Notification", "permission_prompt|elicitation_dialog", "attention")
)
foreach ($w in $wanted) {
  $event, $matcher, $mode = $w
  $list = @()
  if ($data.hooks.PSObject.Properties[$event]) {
    $list = @($data.hooks.$event | Where-Object { ($_ | ConvertTo-Json -Depth 10 -Compress) -notmatch "compagnon\.sh" })
  }
  $entry = [ordered]@{}
  if ($matcher) { $entry.matcher = $matcher }
  $entry.hooks = @([ordered]@{ type = "command"; command = "bash ~/.claude/hooks/compagnon.sh $mode" })
  $list += [pscustomobject]$entry
  $data.hooks | Add-Member -Force $event $list
}
$data | ConvertTo-Json -Depth 20 | Set-Content $settings -Encoding UTF8

# Lancement au démarrage de Windows.
$startup = [Environment]::GetFolderPath("Startup")
$link = (New-Object -ComObject WScript.Shell).CreateShortcut("$startup\Pom.lnk")
$link.TargetPath = "$dest\Pom.exe" ; $link.Save()

Start-Process "$dest\Pom.exe"
Write-Host "Pom est installé. Ctrl+Alt+I pour lui parler, Ctrl+Alt+U pour écrire à Claude Code, Ctrl+Alt+M pour le cacher."
