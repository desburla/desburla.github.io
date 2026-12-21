# Encontrar fotos e ficheiros repetidos numa pasta (copias exatas, mesmo que tenham nomes diferentes).
# Tudo corre no teu PC: nada e enviado para lado nenhum. NAO apaga nada: so mostra a lista.
# Com -Mover, passa as copias (fica sempre o original mais antigo) para uma pasta "_repetidos", que podes rever e apagar tu.
# Uso: powershell -ExecutionPolicy Bypass -File ver-repetidos.ps1 -Pasta "C:\Users\eu\Pictures" [-Mover]
param([Parameter(Mandatory = $true)][string]$Pasta, [switch]$Mover)
if (-not (Test-Path -LiteralPath $Pasta -PathType Container)) { Write-Host "A pasta nao existe: $Pasta" -ForegroundColor Yellow; exit 1 }
$destino = Join-Path $Pasta '_repetidos'
$ficheiros = Get-ChildItem -LiteralPath $Pasta -File -Recurse -ErrorAction SilentlyContinue |
  Where-Object { $_.Length -gt 0 -and $_.FullName -notlike "$destino*" }
Write-Host ("A ver {0} ficheiros..." -f @($ficheiros).Count) -ForegroundColor Cyan
# 1.o filtro rapido: so ficheiros com o mesmo tamanho podem ser iguais; depois confirma com SHA-256
$grupos = $ficheiros | Group-Object Length | Where-Object Count -ge 2 | ForEach-Object {
  $_.Group | ForEach-Object { [pscustomobject]@{ F = $_; H = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash } }
} | Group-Object H | Where-Object Count -ge 2
if (-not $grupos) { Write-Host "[OK] Nao ha ficheiros repetidos." -ForegroundColor Green; exit }
$total = 0; $copias = 0
foreach ($g in $grupos) {
  $lista = $g.Group.F | Sort-Object LastWriteTime, FullName
  $orig = $lista[0]; $resto = $lista | Select-Object -Skip 1
  $total += ($resto | Measure-Object Length -Sum).Sum; $copias += @($resto).Count
  Write-Host ("{0}  ({1:N1} MB) x{2}" -f $orig.Name, ($orig.Length / 1MB), $lista.Count) -ForegroundColor White
  foreach ($r in $resto) {
    Write-Host "   copia: $($r.FullName)" -ForegroundColor DarkGray
    if ($Mover) {
      New-Item -ItemType Directory -Force -Path $destino | Out-Null
      $novo = Join-Path $destino $r.Name; $n = 1
      while (Test-Path -LiteralPath $novo) { $novo = Join-Path $destino ("{0}_{1}{2}" -f $r.BaseName, $n, $r.Extension); $n++ }
      Move-Item -LiteralPath $r.FullName -Destination $novo
    }
  }
}
Write-Host ("[!] {0} copias repetidas a ocupar {1:N2} GB." -f $copias, ($total / 1GB)) -ForegroundColor Yellow
if ($Mover) { Write-Host "Copias movidas para $destino. Reve e apaga tu." -ForegroundColor Yellow }
else { Write-Host "Nada foi apagado. Corre outra vez com -Mover para as juntar numa pasta e decidires." -ForegroundColor Yellow }
