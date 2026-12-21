# Vigiar precos e apanhar descontos falsos.
# Le uma lista de produtos (um link por linha, com preco-alvo opcional: "link | 59,99"),
# guarda o preco de cada dia num historico e avisa quando:
#   - o preco desce abaixo do teu alvo;
#   - o "desconto" de hoje e falso: o produto ja esteve mais barato nos ultimos 30 dias.
# Tudo corre no teu PC. Nao compra nada, nao faz login, so le a pagina publica do produto.
# Uso: powershell -ExecutionPolicy Bypass -File vigiar-precos.ps1 -Lista produtos.txt
param(
  [Parameter(Mandatory = $true)][string]$Lista,
  [string]$Historico = (Join-Path (Split-Path -Parent $Lista) 'historico-precos.csv')
)
$ErrorActionPreference = 'Stop'
$cult = [Globalization.CultureInfo]::InvariantCulture
function Num($s) { $s = "$s".Trim() -replace '[^\d,.]', ''; if ($s -match ',\d{1,2}$') { $s = $s -replace '\.', '' -replace ',', '.' } else { $s = $s -replace ',', '' }; [double]::Parse($s, $cult) }

function Ler-Pagina($link) {
  if (Test-Path -LiteralPath $link) { return Get-Content -LiteralPath $link -Raw -Encoding UTF8 }
  $r = Invoke-WebRequest -Uri $link -UseBasicParsing -TimeoutSec 20 -Headers @{ 'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'; 'Accept-Language' = 'pt-PT,pt;q=0.9' }
  return $r.Content
}

function Achar-Preco($html) {
  # 1) dados estruturados da loja (JSON-LD schema.org) 2) meta tags 3) itemprop
  $padroes = @(
    '"price"\s*:\s*"?([\d.,]+)"?',
    'property="(?:product:price:amount|og:price:amount)"\s+content="([\d.,]+)"',
    'itemprop="price"\s+content="([\d.,]+)"'
  )
  foreach ($p in $padroes) { $m = [regex]::Match($html, $p); if ($m.Success) { return Num $m.Groups[1].Value } }
  return $null
}

function Achar-Nome($html, $link) {
  $m = [regex]::Match($html, '<title>\s*([^<]{3,80})'); if ($m.Success) { return $m.Groups[1].Value.Trim() }
  return $link
}

$hoje = (Get-Date).ToString('yyyy-MM-dd')
$hist = @(); if (Test-Path -LiteralPath $Historico) { $hist = @(Import-Csv -LiteralPath $Historico -Delimiter ';') }
$novas = @()

foreach ($l in Get-Content -LiteralPath $Lista -Encoding UTF8) {
  $l = $l.Trim(); if (-not $l -or $l.StartsWith('#')) { continue }
  $partes = $l -split '\s*\|\s*'; $link = $partes[0]; $alvo = if ($partes.Count -gt 1) { Num $partes[1] } else { $null }
  try { $html = Ler-Pagina $link } catch { Write-Host "[?] Nao consegui abrir: $link" -ForegroundColor DarkYellow; continue }
  $preco = Achar-Preco $html
  if ($null -eq $preco) { Write-Host "[?] Nao encontrei o preco em: $link" -ForegroundColor DarkYellow; continue }
  $nome = Achar-Nome $html $link
  $novas += [pscustomobject]@{ Data = $hoje; Link = $link; Produto = $nome; Preco = $preco.ToString('0.00', $cult) }

  $antes = $hist | Where-Object { $_.Link -eq $link -and $_.Data -lt $hoje -and $_.Data -ge (Get-Date).AddDays(-30).ToString('yyyy-MM-dd') }
  Write-Host ""
  Write-Host ("{0}" -f $nome) -ForegroundColor Cyan
  Write-Host ("  Hoje: {0:N2} EUR" -f $preco)
  if ($antes) {
    $min = ($antes | ForEach-Object { [double]::Parse($_.Preco, $cult) } | Measure-Object -Minimum).Minimum
    $quando = ($antes | Where-Object { [double]::Parse($_.Preco, $cult) -eq $min } | Select-Object -First 1).Data
    Write-Host ("  Mais barato nos ultimos 30 dias: {0:N2} EUR ({1})" -f $min, $quando)
    if ($preco -gt $min) { Write-Host ("  [!] DESCONTO FALSO? Ja esteve {0:N2} EUR mais barato. Espera." -f ($preco - $min)) -ForegroundColor Red }
    elseif ($preco -lt $min) { Write-Host "  [OK] Preco mais baixo dos ultimos 30 dias." -ForegroundColor Green }
  } else { Write-Host "  (primeiro registo: amanha ja ha comparacao)" -ForegroundColor DarkGray }
  if ($null -ne $alvo -and $preco -le $alvo) { Write-Host ("  [$] BAIXOU do teu alvo ({0:N2} EUR). Altura de comprar." -f $alvo) -ForegroundColor Green; [console]::Beep(880, 300) }
}

if ($novas) {
  $todas = @($hist | Where-Object { -not ($_.Data -eq $hoje -and ($novas.Link -contains $_.Link)) }) + $novas
  $todas | Export-Csv -LiteralPath $Historico -Delimiter ';' -NoTypeInformation -Encoding UTF8
}
