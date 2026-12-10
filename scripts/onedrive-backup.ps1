param(
  [string]$Source = 'D:\Claw\workspace',
  [string]$DestinationRoot = $null,
  [string[]]$ExcludeDirs = @('.git','node_modules','dist','build','coverage','.next','.cache','tmp','temp','out','bin','obj'),
  [int]$RetentionDays = 30,
  [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Resolve-OneDriveRoot {
  $candidates = @(
    $env:OneDriveCommercial,
    $env:OneDrive,
    $env:OneDriveConsumer
  ) | Where-Object { $_ -and $_.Trim() -ne '' }

  foreach ($candidate in $candidates) {
    if (Test-Path -LiteralPath $candidate) { return $candidate }
  }

  throw 'OneDrive 경로를 찾지 못했습니다. OneDrive가 로그인되어 있는지 확인하세요.'
}

if (-not (Test-Path -LiteralPath $Source)) {
  throw "원본 workspace를 찾지 못했습니다: $Source"
}

if (-not $DestinationRoot) {
  $DestinationRoot = Join-Path (Resolve-OneDriveRoot) 'Claw-backups'
}

$timestamp = Get-Date -Format 'yyyy-MM-dd'
# 증분 백업: 날짜별 폴더 대신 단일 'current' 폴더를 유지하고 변경분만 복사
$destination = Join-Path $DestinationRoot 'current'
$logRoot = Join-Path $DestinationRoot 'logs'
$logFile = Join-Path $logRoot ("backup-$timestamp.log")
$archiveRoot = Join-Path $DestinationRoot 'archives'
$archiveFile = Join-Path $archiveRoot ("backup-$timestamp.zip")

New-Item -ItemType Directory -Force -Path $destination | Out-Null
New-Item -ItemType Directory -Force -Path $logRoot | Out-Null

$robocopyArgs = @(
  $Source,
  $destination,
  '/E',
  '/R:2',
  '/W:2',
  '/COPY:DAT',
  '/DCOPY:DAT',
  '/XJ',
  '/FFT',
  '/NP',
  "/LOG+:$logFile"
)

foreach ($dir in $ExcludeDirs) {
  $robocopyArgs += @('/XD', (Join-Path $Source $dir))
}

Write-Host "Source      : $Source"
Write-Host "Destination : $destination"
Write-Host "Log         : $logFile"

if ($DryRun) {
  Write-Host 'DryRun enabled. robocopy는 실행하지 않습니다.'
  exit 0
}

& robocopy @robocopyArgs | Out-Host
$code = $LASTEXITCODE

# Robocopy exit codes 0-7 are success/info, 8+ are failure.
if ($code -ge 8) {
  throw "Robocopy failed with exit code $code"
}

Write-Host "백업 완료. Robocopy exit code: $code"

# --- Archive: current 폴더를 날짜별 ZIP으로 압축 보관 ---
New-Item -ItemType Directory -Force -Path $archiveRoot | Out-Null
if (Test-Path -LiteralPath $archiveFile) { Remove-Item -LiteralPath $archiveFile -Force }
Write-Host "압축 생성 중: $archiveFile"
Compress-Archive -Path (Join-Path $destination '*') -DestinationPath $archiveFile -CompressionLevel Optimal
$zipSizeMB = [math]::Round((Get-Item -LiteralPath $archiveFile).Length / 1MB, 1)
Write-Host "압축 완료: $archiveFile (${zipSizeMB} MB)"

# --- Retention: 오래된 날짜별 백업 폴더(구 방식)/로그 정리 (기본 30일) ---
if ($RetentionDays -gt 0) {
  $cutoff = (Get-Date).Date.AddDays(-$RetentionDays)

  Get-ChildItem -LiteralPath $DestinationRoot -Directory |
    Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}$' } |
    ForEach-Object {
      $folderDate = [datetime]::ParseExact($_.Name, 'yyyy-MM-dd', $null)
      if ($folderDate -lt $cutoff) {
        Write-Host "오래된 백업 삭제: $($_.FullName)"
        Remove-Item -LiteralPath $_.FullName -Recurse -Force
      }
    }

  if (Test-Path -LiteralPath $archiveRoot) {
    Get-ChildItem -LiteralPath $archiveRoot -File -Filter 'backup-*.zip' |
      ForEach-Object {
        if ($_.Name -match '^backup-(\d{4}-\d{2}-\d{2})\.zip$') {
          $zipDate = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null)
          if ($zipDate -lt $cutoff) {
            Write-Host "오래된 압축 백업 삭제: $($_.FullName)"
            Remove-Item -LiteralPath $_.FullName -Force
          }
        }
      }
  }

  if (Test-Path -LiteralPath $logRoot) {
    Get-ChildItem -LiteralPath $logRoot -File -Filter 'backup-*.log' |
      ForEach-Object {
        if ($_.Name -match '^backup-(\d{4}-\d{2}-\d{2})\.log$') {
          $logDate = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null)
          if ($logDate -lt $cutoff) {
            Write-Host "오래된 로그 삭제: $($_.FullName)"
            Remove-Item -LiteralPath $_.FullName -Force
          }
        }
      }
  }

  Write-Host "보관 주기 정리 완료 (보관: ${RetentionDays}일)"
}
