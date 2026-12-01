# Resume as execucoes do modo "-Until week" (F05 + economia da semana): capitulos, Dentinhos, sessao, esperas,
# compras com dia, renda por fonte (carroca, banca, historia, outros) e moedas no fim.
#   powershell -ExecutionPolicy Bypass -File tools\week_report.ps1 -Dir build/economy/econ_semana_r4
param([string]$Dir = "build/economy/f05_depois")
$root = Split-Path -Parent $PSScriptRoot
foreach ($p in "muito", "regular", "perde_dia") {
  foreach ($f in Get-ChildItem "$root/$Dir/${p}_s*/week.json" -ErrorAction SilentlyContinue | Sort-Object FullName) {
    $d = Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    $c = $d.chapters
    $days = (2..10 | ForEach-Object { $c."$_".day }) -join ","
    $teeth = if ($d.phases.teething) { $d.phases.teething.day } else { "-" }
    $c10 = $c."10".day
    $sess = (2..10 | ForEach-Object { $c."$_".session_min } | Measure-Object -Sum).Sum
    "{0,-9} {1,-12} cap2-10 fecha no dia {2} (dias: {3}) | Dentinhos dia {4} | 1a sessao {5} min | sessao cap2-10 {6:N0} min | maior espera {7} min | caixa min {8} | patinhas {9} | erros {10}" -f $d.profile, (Split-Path -Leaf (Split-Path $f.FullName)), $c10, $days, $teeth, $d.first_session_min, $sess, $d.max_wait_min, $d.min_coins, $d.paws, $d.errors.Count
    if ($null -ne $d.income_src) {
      # renda a partir do dia em que o capitulo 4 comecou (a carroca so existe dai)
      $start = [int]$c."3".day
      $cart = 0; $all = 0
      foreach ($row in $d.days) {
        if ([int]$row.day -lt $start -or $null -eq $row.income_src) { continue }
        foreach ($prop in $row.income_src.PSObject.Properties) { $all += [int]$prop.Value; if ($prop.Name -like "carro*") { $cart += [int]$prop.Value } }
      }
      $share = if ($all -gt 0) { [math]::Round(100.0 * $cart / $all) } else { 0 }
      $bought = ($d.bought.PSObject.Properties | ForEach-Object { "$($_.Name)@$($_.Value)" }) -join " "
      $src = $d.income_src
      $srcCart = ($src.PSObject.Properties | Where-Object { $_.Name -like "carro*" }).Value
      $srcHist = ($src.PSObject.Properties | Where-Object { $_.Name -like "hist*" }).Value
      "          renda: carroca {0} banca {1} historia {2} outros {3} (carroca = {4}% da renda do cap. 4 em diante) | compras: {5} | moedas no fim {6} | falta de moeda {7}x/{8} | cheio silo {9} despensa {10} | pedidos carroca {11} | vovo {12}" -f $srcCart, $src.banca, $srcHist, $src.outros, $share, $bought, $d.end_coins, $d.funds_calls, $d.funds_short, $d.full_hits.silo, $d.full_hits.fridge, $d.cart_done, @($d.grandma_done).Count
    }
  }
}
