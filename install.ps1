# Vibe Learning：安裝，或者更新到最新（Windows）。
#
#   在 PowerShell 裡執行：
#   irm https://raw.githubusercontent.com/m89119/vibe-learning/main/install.ps1 | iex
#
# 做的事：
#   1. 確認這臺電腦上裝了 Claude Code
#   2. 把程式放到 ~\.claude\skills\vibe-learning\（它同時是一個 Claude Code skill，打 /vibe-learning 就能用）
#   3. 找一個 18 版以上的 Node；沒有就下載官方的一份，只放在 ~\.vibe-learning\_node\，不動系統
#   4. 執行 setup.mjs：在「開始」功能表裡做 Vibe Learning 捷徑、桌面放一個捷徑、開啟首頁
# 學習記錄在 ~\.vibe-learning\，更新時不動。不需要系統管理員權限。
#
# 測試用的環境變數（平時不用）：VIBE_LEARNING_SOURCE（從本地資料夾裝，不下載）、VIBE_LEARNING_DIR（裝到哪）、
# VIBE_LEARNING_HOME（資料目錄）、VIBE_LEARNING_APP_DIR、VIBE_LEARNING_DESKTOP、VIBE_LEARNING_STARTMENU、
# VIBE_LEARNING_NO_OPEN、VIBE_LEARNING_NODE_DOWNLOAD
# 寫法要能在 Windows 內建的 Windows PowerShell 5.1 上跑：不用 ?? 和 &&。這個檔案存成 UTF-8 加 BOM，5.1 才認得中文。

# 整個腳本包在一個函式裡：用 irm … | iex 執行時，先讀完整個腳本再執行
function Install-VibeLearning {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'   # 5.1 的下載進度條會讓下載慢很多
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

  $Repo = 'm89119/vibe-learning'
  $Branch = 'main'
  $Dir = if ($env:VIBE_LEARNING_DIR) { $env:VIBE_LEARNING_DIR } else { Join-Path $HOME '.claude\skills\vibe-learning' }
  $Data = if ($env:VIBE_LEARNING_HOME) { $env:VIBE_LEARNING_HOME } else { Join-Path $HOME '.vibe-learning' }
  $NodeMajor = 22

  function Step($t) { Write-Host ''; Write-Host "▶ $t" }
  function Fail($t) { Write-Host ''; Write-Host "✗ 沒裝好：$t" -ForegroundColor Red; throw 'vibe-learning-install-failed' }

  # ---------- 1. Claude Code ----------
  Step '檢查 Claude Code'
  $claude = ''
  foreach ($n in @('claude.exe', 'claude.cmd')) {
    $c = Get-Command $n -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $claude -and $c) { $claude = $c.Source }
  }
  $native = Join-Path $HOME '.local\bin\claude.exe'
  if (-not $claude -and (Test-Path $native)) { $claude = $native }
  if (-not $claude) { Fail '這臺電腦上找不到 Claude Code。先裝好它並登入（https://claude.com/claude-code），再執行一次。' }
  # 捷徑會記下 claude 所在的資料夾；這裡也加進 PATH，後面的步驟找得到它
  $env:PATH = (Split-Path $claude) + ';' + $env:PATH
  Write-Host "  找到了：$claude"

  # ---------- 2. 程式 ----------
  Step '下載 Vibe Learning'
  New-Item -ItemType Directory -Force -Path (Split-Path $Dir) | Out-Null
  if ((Test-Path $Dir) -and -not (Test-Path (Join-Path $Dir 'serve.mjs'))) {
    Fail "$Dir 已經有別的東西了（不是 Vibe Learning）。挪走它再執行一次。"
  }
  $git = Get-Command git -ErrorAction SilentlyContinue
  if ($env:VIBE_LEARNING_SOURCE) {
    Copy-Tree $env:VIBE_LEARNING_SOURCE $Dir
    Write-Host "  從 $($env:VIBE_LEARNING_SOURCE) 複製好了"
  } elseif ((Test-Path (Join-Path $Dir '.git')) -and $git) {
    & git -C $Dir pull --ff-only --quiet
    if ($LASTEXITCODE -ne 0) { Fail "$Dir 裡的檔案改過，沒法自動更新。用 git 自己合併一下，或者刪掉這個資料夾再裝。" }
    Write-Host '  更新好了'
  } elseif (-not (Test-Path $Dir) -and $git) {
    # core.autocrlf=false：檔案保持原本的換行，之後 git pull 才不會衝突
    & git -c core.autocrlf=false clone --quiet --depth 1 -b $Branch "https://github.com/$Repo.git" $Dir
    if ($LASTEXITCODE -ne 0) { Fail '下載失敗，看看網路（上 GitHub 要開代理的話，先開啟代理）。' }
    & git -C $Dir config core.autocrlf false
    Write-Host '  下載好了'
  } else {
    # 沒有 git：下載壓縮檔
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('vibe-learning-' + [Guid]::NewGuid())
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
      $zip = Join-Path $tmp 'src.zip'
      try { Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/$Repo/zip/refs/heads/$Branch" -OutFile $zip }
      catch { Fail '下載失敗，看看網路（上 GitHub 要開代理的話，先開啟代理）。' }
      Expand-Zip $zip $tmp
      $src = Get-ChildItem -Path $tmp -Directory | Select-Object -First 1
      if (-not $src -or -not (Test-Path (Join-Path $src.FullName 'serve.mjs'))) { Fail '下載下來的東西不對。' }
      Copy-Tree $src.FullName $Dir
    } finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
    Write-Host '  下載好了'
  }

  # ---------- 3. Node ----------
  Step '檢查 Node'
  function Test-Node($p) {
    if (-not $p -or -not (Test-Path $p)) { return $false }
    # 只問版本號，在 PowerShell 裡比（5.1 傳給外部程式的引數裡有雙引號會被吃掉）
    try { return [int](((& $p -v 2>$null) -replace '^v', '') -split '\.')[0] -ge 18 } catch { return $false }
  }
  $node = ''
  # VIBE_LEARNING_NODE_DOWNLOAD=1：測試用，不管有沒有 Node 都下載一份
  if (-not $env:VIBE_LEARNING_NODE_DOWNLOAD) {
    $cands = @((Join-Path $Data '_node\node.exe'))
    $g = Get-Command node.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($g) { $cands += $g.Source }
    $cands += (Join-Path $env:ProgramFiles 'nodejs\node.exe')
    foreach ($n in $cands) { if (-not $node -and (Test-Node $n)) { $node = $n } }
  }
  if (-not $node) {
    $arch = switch ($env:PROCESSOR_ARCHITECTURE) { 'AMD64' { 'x64' } 'ARM64' { 'arm64' } default { '' } }
    if (-not $arch) { Fail "不認識這臺電腦的處理器：$($env:PROCESSOR_ARCHITECTURE)" }
    $tmpn = Join-Path ([IO.Path]::GetTempPath()) ('vibe-learning-node-' + [Guid]::NewGuid())
    New-Item -ItemType Directory -Force -Path $tmpn | Out-Null
    $got = ''
    # 官方源連不上時，換國內的鏡像（內容一樣，下面會對校驗碼）
    foreach ($base in @("https://nodejs.org/dist/latest-v$NodeMajor.x", "https://npmmirror.com/mirrors/node/latest-v$NodeMajor.x")) {
      Write-Host "  沒有合適的 Node，從 $(([Uri]$base).Host) 下載一份（只給 Vibe Learning 用）"
      try { $sums = (Invoke-WebRequest -UseBasicParsing -Uri "$base/SHASUMS256.txt" -TimeoutSec 60).Content } catch { continue }
      if ($sums -is [byte[]]) { $sums = [Text.Encoding]::UTF8.GetString($sums) }
      $line = ($sums -split "`n") | Where-Object { $_ -match "\s(node-v[\d.]+-win-$arch\.zip)\s*$" } | Select-Object -First 1
      if (-not $line) { continue }
      $want, $file = ($line.Trim() -split '\s+')
      $zip = Join-Path $tmpn $file
      try { Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile $zip -TimeoutSec 900 } catch { continue }
      if ((Get-Sha256 $zip) -ne $want.ToLower()) { Write-Host '  校驗碼對不上，換一個源'; continue }
      $got = $zip; break
    }
    if (-not $got) { Remove-Item -Recurse -Force $tmpn -ErrorAction SilentlyContinue; Fail 'Node 下載失敗，看看網路。也可以自己從 https://nodejs.org 裝好 Node，再執行一次。' }
    Expand-Zip $got $tmpn
    $inner = Get-ChildItem -Path $tmpn -Directory | Select-Object -First 1
    $nd = Join-Path $Data '_node'
    if (Test-Path $nd) { Remove-Item -Recurse -Force $nd }
    New-Item -ItemType Directory -Force -Path $Data | Out-Null
    Move-Item $inner.FullName $nd
    Remove-Item -Recurse -Force $tmpn -ErrorAction SilentlyContinue
    $node = Join-Path $nd 'node.exe'
    if (-not (Test-Node $node)) { Fail "Node 裝上了卻執行不了：$node" }
  }
  Write-Host "  用這個：$node（$(& $node -v)）"

  # ---------- 4. 捷徑、開啟 ----------
  Step '做捷徑，開啟首頁'
  & $node (Join-Path $Dir 'setup.mjs')
  if ($LASTEXITCODE -ne 0) { Fail '最後一步出了問題，看上面的訊息。' }
}

# 解壓縮（用 .NET，不靠 Expand-Archive：有的環境載到的版本不相容）
function Expand-Zip($zip, $dest) {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [IO.Compression.ZipFile]::ExtractToDirectory($zip, $dest)
}

# 檔案的 SHA-256（用 .NET 算，不靠 Get-FileHash：有的環境載不到它）
function Get-Sha256($path) {
  $st = [IO.File]::OpenRead($path)
  try { return (([Security.Cryptography.SHA256]::Create().ComputeHash($st) | ForEach-Object { $_.ToString('x2') }) -join '') }
  finally { $st.Dispose() }
}

# 把 $from 的內容複製成 $to，$to 裡多出來的檔案刪掉（不動 .git 和 local）
function Copy-Tree($from, $to) {
  New-Item -ItemType Directory -Force -Path $to | Out-Null
  & robocopy $from $to /MIR /XD .git local /NFL /NDL /NJH /NJS /NP | Out-Null
  # robocopy：0–7 是成功，8 以上是出錯
  if ($LASTEXITCODE -ge 8) { throw "複製失敗：$from → $to" }
  $global:LASTEXITCODE = 0
}

try { Install-VibeLearning } catch { if ("$_" -ne 'vibe-learning-install-failed') { Write-Host "✗ 沒裝好：$_" -ForegroundColor Red } }
