#requires -Version 5.1
<#
.SYNOPSIS
  MS SQL Server backup with verification, isolated rotation, and Statuser Heartbeat reporting.

.DESCRIPTION
  Runs BACKUP DATABASE via sqlcmd -b (so T-SQL errors return a non-zero exit code),
  verifies the resulting .bak file is non-empty, removes older backups in an isolated
  server+database directory, and sends an HTTP POST heartbeat to Statuser (or /fail on error).
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:STATUSER_HEARTBEAT_URL) {
  $HeartbeatUrl = $env:STATUSER_HEARTBEAT_URL.TrimEnd('/')
} elseif ($env:STATUSER_HEARTBEAT_TOKEN) {
  $HeartbeatUrl = "https://hb.statuser.cloud/$($env:STATUSER_HEARTBEAT_TOKEN)"
} else {
  throw 'Set STATUSER_HEARTBEAT_URL or STATUSER_HEARTBEAT_TOKEN environment variable.'
}

function Send-Heartbeat {
  param(
    [Parameter(Mandatory = $true)][string]$Url,
    [Parameter(Mandatory = $true)][string]$Kind
  )
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    try {
      Invoke-RestMethod -Uri $Url -Method Post -TimeoutSec 10 | Out-Null
      return $true
    } catch {
      if ($attempt -eq 3) {
        [Console]::Error.WriteLine("Warning: failed to send Statuser $Kind heartbeat.")
        return $false
      }
      Start-Sleep -Seconds 2
    }
  }
}

$PrevSqlCmdPassword = $env:SQLCMDPASSWORD
$BackupMutex = $null
$HasMutex = $false

try {
  $Server        = if ($env:MSSQL_SERVER) { $env:MSSQL_SERVER } else { 'localhost' }
  $Database      = $env:MSSQL_DATABASE
  $User          = $env:MSSQL_USER
  $Password      = $env:MSSQL_PASSWORD
  $BackupDir     = if ($env:BACKUP_DIR) { $env:BACKUP_DIR } else { 'C:\Backups\MSSQL' }
  $RetentionDays = if ($env:RETENTION_DAYS) { $env:RETENTION_DAYS } else { '14' }
  $Compression   = if ($env:MSSQL_COMPRESSION) { $env:MSSQL_COMPRESSION.Trim().ToLowerInvariant() } else { 'false' }

  if ([string]::IsNullOrWhiteSpace($Database)) {
    throw 'MSSQL_DATABASE environment variable is required.'
  }

  $RetentionInt = 0
  if (-not [int]::TryParse($RetentionDays, [ref]$RetentionInt) -or $RetentionInt -lt 0) {
    throw 'RETENTION_DAYS must be a non-negative integer.'
  }

  if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    throw 'sqlcmd was not found in PATH.'
  }

  $SafeServer  = ($Server -replace '[^a-zA-Z0-9._-]', '_')
  $SafeDbName  = ($Database -replace '[^a-zA-Z0-9._-]', '_')
  $HashBytes   = [System.Security.Cryptography.SHA256]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes("$Server`:$Database"))
  $ScopeHash   = -join ($HashBytes[0..3] | ForEach-Object { $_.ToString('x2') })
  $TargetDir   = Join-Path (Join-Path $BackupDir $SafeServer) "$SafeDbName-$ScopeHash"

  try {
    $BackupMutex = New-Object System.Threading.Mutex($false, "Global\StatuserBackupMssql_$ScopeHash")
  } catch {
    $BackupMutex = New-Object System.Threading.Mutex($false, "Local\StatuserBackupMssql_$ScopeHash")
  }
  try {
    $HasMutex = $BackupMutex.WaitOne([TimeSpan]::FromSeconds(30))
  } catch [System.Threading.AbandonedMutexException] {
    $HasMutex = $true
  }
  if (-not $HasMutex) {
    throw "Another backup for [$Database] on [$Server] is already running."
  }

  if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
  }

  $Timestamp   = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
  $RunId       = "$PID-" + [Guid]::NewGuid().ToString('N').Substring(0, 8)
  $BackupPath  = Join-Path $TargetDir "$Timestamp-$RunId.bak"
  $EscapedDb   = $Database.Replace(']', ']]')
  $EscapedPath = $BackupPath.Replace("'", "''")

  $WithOptions = @('CHECKSUM', 'INIT', 'STATS = 10')
  if ($Compression -in @('1', 'true', 'yes', 'on')) {
    $WithOptions = @('COMPRESSION') + $WithOptions
  }
  $SqlQuery = "BACKUP DATABASE [$EscapedDb] TO DISK = N'$EscapedPath' WITH $($WithOptions -join ', ');"

  if (-not [string]::IsNullOrWhiteSpace($User)) {
    if ([string]::IsNullOrEmpty($Password)) {
      throw 'MSSQL_PASSWORD is required when MSSQL_USER is set.'
    }
    $env:SQLCMDPASSWORD = $Password
    $SqlArgs = @('-S', $Server, '-U', $User, '-b', '-Q', $SqlQuery)
  } else {
    $SqlArgs = @('-S', $Server, '-E', '-b', '-Q', $SqlQuery)
  }

  & sqlcmd @SqlArgs
  if ($LASTEXITCODE -ne 0) {
    throw "sqlcmd failed with exit code $LASTEXITCODE."
  }

  if (-not (Test-Path -LiteralPath $BackupPath)) {
    throw "Backup file was not created at $BackupPath."
  }
  $FileInfo = Get-Item -LiteralPath $BackupPath
  if ($FileInfo.Length -le 0) {
    throw "Backup file is empty: $BackupPath."
  }

  $Cutoff = (Get-Date).AddDays(-$RetentionInt)
  Get-ChildItem -LiteralPath $TargetDir -Filter '*.bak' -File |
    Sort-Object LastWriteTime -Descending |
    Select-Object -Skip 1 |
    Where-Object { $_.FullName -ne $BackupPath -and $_.LastWriteTime -lt $Cutoff } |
    Remove-Item -Force

  [void](Send-Heartbeat -Url $HeartbeatUrl -Kind 'ok')
  Write-Output "MS SQL backup saved: $BackupPath"
} catch {
  [void](Send-Heartbeat -Url "$HeartbeatUrl/fail" -Kind 'fail')
  throw
} finally {
  if ($HasMutex -and $null -ne $BackupMutex) {
    $BackupMutex.ReleaseMutex()
  }
  if ($null -ne $BackupMutex) {
    $BackupMutex.Dispose()
  }
  if ($null -eq $PrevSqlCmdPassword) {
    Remove-Item Env:SQLCMDPASSWORD -ErrorAction SilentlyContinue
  } else {
    $env:SQLCMDPASSWORD = $PrevSqlCmdPassword
  }
}
