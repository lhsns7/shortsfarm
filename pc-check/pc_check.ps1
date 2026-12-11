# © 2026 피트스톱 · 쇼츠팜(SHORTS FARM) PC 점검기 · 사기 전에 내 PC로 쇼츠팜이 돌아가는지 확인해요
# 아무것도 설치하거나 바꾸지 않아요. 내 PC 정보를 읽어서 화면에만 보여 줘요(밖으로 보내지 않음).
$ErrorActionPreference = 'SilentlyContinue'
$Host.UI.RawUI.WindowTitle = '쇼츠팜 PC 점검'
$rows = @()
function Add-Row($name, $value, $level, $why) { $script:rows += [pscustomobject]@{N=$name; V=$value; L=$level; W=$why} }

# 1. 윈도
$os = Get-CimInstance Win32_OperatingSystem
$build = [int]$os.BuildNumber
$is64 = [Environment]::Is64BitOperatingSystem
$osName = if ($build -ge 22000) { '윈도우 11' } elseif ($build -ge 10240) { '윈도우 10' } else { $os.Caption }
if ($build -ge 10240 -and $is64) { Add-Row '윈도' "$osName (64비트)" 'good' '돼요' }
else { Add-Row '윈도' "$osName" 'bad' '윈도우 10 · 11 (64비트)가 필요해요' }

# 2. 그래픽카드
$smi = $null
foreach ($p in @('nvidia-smi', "$env:SystemRoot\System32\nvidia-smi.exe", "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe")) {
  $c = Get-Command $p -ErrorAction SilentlyContinue
  if ($c) { $smi = $c.Source; break }
}
$gpu = $null; $cuda = $null
if ($smi) {
  $q = & $smi --query-gpu=name,memory.total,driver_version,compute_cap --format=csv,noheader,nounits 2>$null
  if (-not $q) { $q = & $smi --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits 2>$null }
  $best = 0
  foreach ($line in @($q)) {
    $f = $line -split ',\s*'
    if ($f.Count -ge 3 -and [double]$f[1] -gt $best) {
      $best = [double]$f[1]
      $gpu = [pscustomobject]@{Name=$f[0]; Vram=[math]::Round([double]$f[1] / 1024, 1); Driver=$f[2]; Cap=$(if ($f.Count -ge 4) { $f[3] } else { '' })}
    }
  }
  $head = (& $smi 2>$null) -join ' '
  if ($head -match 'CUDA Version:\s*([0-9]+)\.([0-9]+)') { $cuda = [version]"$($Matches[1]).$($Matches[2])" }
}
if (-not $gpu) {
  $names = (Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' · '
  Add-Row '그래픽카드' $(if ($names) { $names } else { '못 찾음' }) 'bad' 'NVIDIA 그래픽카드가 필요해요 (그래픽 메모리 8GB 권장 · 6GB도 돼요). 맥 · 그래픽카드 없는 노트북은 안 돼요'
} else {
  Add-Row '그래픽카드' $gpu.Name 'good' 'NVIDIA · 돼요'
  $v = "$($gpu.Vram)GB"
  if ($gpu.Vram -ge 7.5) { Add-Row '그래픽 메모리' $v 'good' '8GB 이상 · 추천 설정 그대로 돼요' }
  elseif ($gpu.Vram -ge 5.5) { Add-Row '그래픽 메모리' $v 'slow' '6GB 남짓 · 작은 로컬 AI 모델로 돼요 (한 편이 조금 더 걸려요)' }
  else { Add-Row '그래픽 메모리' $v 'bad' '6GB보다 작아서 목소리 AI가 안 올라가요 (8GB 권장 · 최소 6GB)' }
  if ($gpu.Cap -and [double]$gpu.Cap -lt 5.0) { Add-Row '그래픽카드 세대' $gpu.Cap 'bad' '너무 옛 카드예요 (GTX 10 시리즈보다 새 카드가 필요해요)' }
  $okDrv = if ($cuda) { $cuda -ge [version]'12.4' } else { [double]$gpu.Driver -ge 551.61 }
  if ($okDrv) { Add-Row '드라이버' $gpu.Driver 'good' '돼요' }
  else { Add-Row '드라이버' $gpu.Driver 'slow' '드라이버가 옛것이에요 · 엔비디아 누리집에서 새 드라이버를 받으면 돼요 (무료)' }
}

# 3. 컴퓨터 메모리
$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
if ($ram -ge 15) { Add-Row '컴퓨터 메모리' "${ram}GB" 'good' '16GB 남짓 이상 · 돼요' }
elseif ($ram -ge 11) { Add-Row '컴퓨터 메모리' "${ram}GB" 'slow' '12GB 남짓 · 작은 로컬 AI 모델로 돼요' }
else { Add-Row '컴퓨터 메모리' "${ram}GB" 'bad' '모자라요 (16GB 권장 · 최소 12GB)' }

# 4. 디스크 여유 (가장 넉넉한 드라이브)
$disk = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Sort-Object FreeSpace -Descending | Select-Object -First 1
$free = [math]::Round($disk.FreeSpace / 1GB)
if ($free -ge 45) { Add-Row '디스크 여유' "$($disk.DeviceID) ${free}GB" 'good' '넉넉해요 (설치에 약 32~45GB)' }
elseif ($free -ge 32) { Add-Row '디스크 여유' "$($disk.DeviceID) ${free}GB" 'slow' '빠듯해요 · 작은 모델로 받으면 돼요 (약 32GB)' }
else { Add-Row '디스크 여유' "$($disk.DeviceID) ${free}GB" 'bad' '모자라요 · 약 32~45GB 비워 주세요' }

# 결과
$verdict = if ($rows | Where-Object { $_.L -eq 'bad' }) { '안 돼요' } elseif ($rows | Where-Object { $_.L -eq 'slow' }) { '느려요 (돼요, 조금 더 걸려요)' } else { '돼요' }
Write-Host ''
Write-Host '  쇼츠팜(SHORTS FARM) PC 점검' -ForegroundColor Yellow
Write-Host '  ─────────────────────────────'
foreach ($r in $rows) {
  $mark = switch ($r.L) { 'good' { 'O' } 'slow' { '△' } default { 'X' } }
  $col = switch ($r.L) { 'good' { 'Green' } 'slow' { 'Yellow' } default { 'Red' } }
  Write-Host ("  [{0}] {1} : {2}" -f $mark, $r.N, $r.V) -ForegroundColor $col
  Write-Host ("        {0}" -f $r.W)
}
Write-Host '  ─────────────────────────────'
$vc = if ($verdict -like '안*') { 'Red' } elseif ($verdict -like '느*') { 'Yellow' } else { 'Green' }
Write-Host "  결과: $verdict" -ForegroundColor $vc
Write-Host ''
Write-Host '  ※ 이 점검기는 아무것도 설치하거나 바꾸지 않고, 정보를 밖으로 보내지 않아요.'
Write-Host '  ※ 강의의 쇼츠는 전부 2019년에 나온 RTX 2070 SUPER (그래픽 메모리 8GB)로 만들었어요.'
Write-Host ''
