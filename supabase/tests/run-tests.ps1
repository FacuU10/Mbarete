# ============================================================
# Runner local de pruebas pgTAP — Supabase 1.1
# Levanta un contenedor desechable con el image oficial
# supabase/postgres, aplica harness + migración + pruebas y
# destruye el contenedor. NO toca Supabase remoto ni la pila
# local existente de otro proyecto.
#
# Nota: en este image `postgres` NO es superuser; los esquemas
# storage/auth son de `supabase_admin`. Por eso psql corre como
# supabase_admin.
#
# Uso:  powershell -ExecutionPolicy Bypass -File supabase/tests/run-tests.ps1
# ============================================================
param(
  [string]$Image = 'public.ecr.aws/supabase/postgres:17.12.0.002'
)

$ErrorActionPreference = 'Stop'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent (Split-Path -Parent $testsDir)
$name = "mbarete-supabase-test-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
$failed = $false

function Remove-TestContainer {
  param([string]$ContainerName)
  $existing = & docker ps -aq --filter "name=$ContainerName" 2>&1 | Out-String
  if ($existing.Trim()) {
    & docker rm -f $ContainerName 2>&1 | Out-Null
  }
}

function Invoke-PsqlFile {
  param([string]$File, [string]$Label)
  Write-Host "== $Label ==" -ForegroundColor Cyan
  $out = Get-Content $File -Raw -Encoding UTF8 |
    & docker exec -i $name psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -q 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) {
    Write-Host $out -ForegroundColor Red
    throw "Fallo al ejecutar $Label ($File)"
  }
}

Remove-TestContainer -ContainerName $name
& docker run -d --name $name -e POSTGRES_PASSWORD=postgres $Image 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el contenedor de prueba' }

try {
  # El image arranca un server TEMPORAL de init y luego lo reinicia:
  # esperar el marker de logs y recién después pedir consultas.
  $initDone = $false
  for ($i = 0; $i -lt 90; $i++) {
    # cmd /c fusiona stderr en stdout: evita NativeCommandError de PS 5.1
    $logs = (cmd /c "docker logs $name 2>&1" | Out-String)
    if ($logs -match 'init process complete') { $initDone = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $initDone) { throw 'El init del image no terminó en 180 s' }

  $ready = $false
  for ($i = 0; $i -lt 30; $i++) {
    & docker exec $name psql -U supabase_admin -d postgres -At -c 'select 1' 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $ready) { throw 'Postgres no aceptó consultas tras el init' }

  Invoke-PsqlFile -File (Join-Path $testsDir 'harness.sql') -Label 'harness (stubs + pgTAP)'

  $migrations = Get-ChildItem (Join-Path $repoRoot 'supabase\migrations\*.sql') | Sort-Object Name
  if (-not $migrations) { throw 'No hay migraciones en supabase/migrations/' }
  foreach ($migration in $migrations) {
    Invoke-PsqlFile -File $migration.FullName -Label "migración $($migration.Name)"
  }

  foreach ($suite in @('test_guest_memories.sql', 'test_guest_memories_concurrency.sql')) {
    Write-Host "== pgTAP: $suite ==" -ForegroundColor Cyan
    $out = Get-Content (Join-Path $testsDir $suite) -Raw -Encoding UTF8 |
      & docker exec -i $name psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -qAt 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    Write-Host $out
    if ($exitCode -ne 0 -or $out -notmatch '(?m)^1\.\.\d+' -or
        $out -match '(?m)^(not ok|# (Looks like|No tests run))') {
      $failed = $true
    }
  }
}
finally {
  Remove-TestContainer -ContainerName $name
}

if ($failed) {
  Write-Host 'RESULTADO: HAY FALLOS' -ForegroundColor Red
  exit 1
}
Write-Host 'RESULTADO: todas las pruebas pasaron' -ForegroundColor Green
exit 0
