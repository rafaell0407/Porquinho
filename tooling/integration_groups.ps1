# Grupos da suíte de integração (T11). Incluído por test_integration_local.ps1
# e test_integration_homolog.ps1 (dot-source); não roda sozinho.
#
# Rodar tudo de uma vez punha a importação de 20 mil linhas, o volume (T6) e a
# paridade com mais de 1.000 linhas disputando o servidor com os testes curtos,
# que passavam do limite de 30 s (e a paridade dos 5 min) na homologação.
# Agora: primeiro os leves, em paralelo; depois os pesados, um arquivo por vez.

$IntegrationHeavy = @(
  'test/integration/import_test.dart',
  'test/integration/parity_test.dart',
  'test/integration/performance_test.dart'
)

function Get-IntegrationLight {
  $heavyNames = $IntegrationHeavy | ForEach-Object { Split-Path $_ -Leaf }
  Get-ChildItem -Path 'test/integration' -Filter '*_test.dart' -File |
    Where-Object { $heavyNames -notcontains $_.Name } |
    Sort-Object Name |
    ForEach-Object { "test/integration/$($_.Name)" }
}

# Roda os grupos pedidos com os mesmos argumentos de ambiente ($EnvArgs).
# $Group: todos | leves | pesados. $LightTimeout: limite por teste dos leves
# (ex.: '2m' na homologação, onde cada chamada atravessa a internet).
# Devolve 0 só se todos os grupos rodados passaram.
function Invoke-IntegrationGroups {
  param(
    [string]$Group,
    [string[]]$EnvArgs,
    [string[]]$Defines = @(),
    [string]$LightTimeout = ''
  )
  $code = 0
  if ($Group -in @('todos', 'leves')) {
    Write-Host "`n=== Integração: testes leves (em paralelo) ===" -ForegroundColor Cyan
    $light = @(Get-IntegrationLight)
    $extra = @()
    if ($LightTimeout) { $extra += "--timeout=$LightTimeout" }
    flutter test @light @EnvArgs @extra @Defines | Out-Host
    if ($LASTEXITCODE -ne 0) { $code = $LASTEXITCODE }
  }
  if ($Group -in @('todos', 'pesados')) {
    Write-Host "`n=== Integração: testes pesados (um arquivo por vez) ===" -ForegroundColor Cyan
    # -j 1: um arquivo por vez; os limites ficam nos próprios testes.
    flutter test @IntegrationHeavy -j 1 @EnvArgs @Defines | Out-Host
    if ($LASTEXITCODE -ne 0) { $code = $LASTEXITCODE }
  }
  return $code
}
