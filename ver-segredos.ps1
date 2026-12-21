# Procurar chaves, tokens e passwords esquecidos no codigo de um projeto ANTES de o publicares (GitHub, site, app).
# Tudo corre no teu PC: nada e enviado para lado nenhum. NAO altera nem apaga nada: so mostra onde estao.
# Os valores encontrados aparecem tapados (so os primeiros 4 caracteres), para nao ficarem no ecra.
# Uso: powershell -ExecutionPolicy Bypass -File ver-segredos.ps1 -Pasta "C:\Users\eu\o-meu-projeto"
param([Parameter(Mandatory = $true)][string]$Pasta)
if (-not (Test-Path -LiteralPath $Pasta -PathType Container)) { Write-Host "A pasta nao existe: $Pasta" -ForegroundColor Yellow; exit 1 }

# Tipos de segredo mais comuns (formato publico das chaves de cada servico)
$tipos = [ordered]@{
  'Chave privada'         = '-----BEGIN [A-Z ]*PRIVATE KEY-----'
  'Chave AWS'             = 'AKIA[0-9A-Z]{16}'
  'Chave Google/Firebase' = 'AIza[0-9A-Za-z_\-]{35}'
  'Token GitHub'          = 'gh[pousr]_[0-9A-Za-z]{36}'
  'Chave Stripe (real)'   = 'sk_live_[0-9A-Za-z]{20,}'
  'Chave de IA (sk-)'     = 'sk-(?:ant-|proj-)?[0-9A-Za-z_\-]{20,}'
  'Token Slack'           = 'xox[baprs]-[0-9A-Za-z\-]{10,}'
  'Supabase service_role' = 'service_role[^\n]{0,40}eyJ[0-9A-Za-z_\-]{20,}'
  'Password no codigo'    = '(?i)(password|passwd|pwd|secret|api_?key|token)\s*[:=]\s*["''][^"''\s]{6,}["'']'
}
$ignorar = '\\(node_modules|\.git|\.venv|venv|dist|build|__pycache__)\\'
$ficheiros = Get-ChildItem -LiteralPath $Pasta -File -Recurse -Force -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -notmatch $ignorar -and $_.Length -lt 2MB -and
    $_.Extension -notmatch '^\.(png|jpe?g|gif|webp|mp4|mp3|wav|zip|exe|dll|pdf|ico|woff2?)$' }
Write-Host ("A ver {0} ficheiros..." -f @($ficheiros).Count) -ForegroundColor Cyan

$achados = @()
foreach ($f in $ficheiros) {
  $txt = Get-Content -LiteralPath $f.FullName -Raw -ErrorAction SilentlyContinue
  if (-not $txt) { continue }
  foreach ($t in $tipos.Keys) {
    foreach ($m in [regex]::Matches($txt, $tipos[$t])) {
      $linha = ($txt.Substring(0, $m.Index) -split "`n").Count
      $v = $m.Value -replace '\s+', ' '
      $tapado = $v.Substring(0, [Math]::Min(4, $v.Length)) + ('*' * 8)
      $achados += [pscustomobject]@{ Tipo = $t; Ficheiro = $f.FullName.Substring($Pasta.TrimEnd('\').Length + 1); Linha = $linha; Valor = $tapado }
    }
  }
}

# Ficheiros .env (costumam ter as chaves todas) e se o .gitignore os esconde
$envs = $ficheiros | Where-Object { $_.Name -like '.env*' -and $_.Name -notmatch 'exemplo|example|sample|template' }
$gi = Join-Path $Pasta '.gitignore'
$escondido = (Test-Path -LiteralPath $gi) -and ((Get-Content -LiteralPath $gi -ErrorAction SilentlyContinue) -match '^\s*/?\.env')

if ($achados) {
  $achados | Sort-Object Ficheiro, Linha | Format-Table -AutoSize | Out-String | Write-Host
  Write-Host ("[!] {0} segredos possiveis em {1} ficheiros." -f $achados.Count, @($achados.Ficheiro | Sort-Object -Unique).Count) -ForegroundColor Red
} else { Write-Host "[OK] Nao encontrei chaves nem passwords no codigo." -ForegroundColor Green }
foreach ($e in $envs) {
  if ($escondido) { Write-Host "[OK] $($e.Name) esta no .gitignore (nao vai para o GitHub)." -ForegroundColor Green }
  else { Write-Host "[!] $($e.Name) NAO esta no .gitignore: ia para o GitHub com o resto." -ForegroundColor Red }
}
Write-Host "Nada foi alterado. Tira as chaves do codigo, poe-nas num .env (no .gitignore) e, se alguma ja foi publicada, cancela-a e cria outra no site do servico." -ForegroundColor Yellow
