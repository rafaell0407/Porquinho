# Roda os testes de integração com o Supabase LOCAL (nunca o gerenciado).
# Uso: powershell -File tooling/test_integration_local.ps1 [-Grupo todos|leves|pesados] [-Tests arquivos...]
# Sem -Tests, roda test/integration em dois grupos (T11): leves em paralelo,
# depois pesados (importação, paridade, volume) um por vez. Com -Tests, roda só
# os arquivos dados, como antes. Chaves vêm de `supabase status`.
param(
  [string[]]$Tests = @(),
  [ValidateSet('todos', 'leves', 'pesados')][string]$Grupo = 'todos',
  [string[]]$Defines = @()
)
$ErrorActionPreference = 'Continue'
. "$PSScriptRoot/integration_groups.ps1"
$status = supabase status -o json 2>$null | ConvertFrom-Json
if (-not $status.PUBLISHABLE_KEY) { throw 'Supabase local parado: rode `supabase start`.' }
$envArgs = @(
  "--dart-define=SUPABASE_URL=$($status.API_URL)",
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=$($status.PUBLISHABLE_KEY)",
  "--dart-define=SUPABASE_SECRET_KEY=$($status.SECRET_KEY)"
)
if ($Tests.Count -gt 0) {
  flutter test @Tests @envArgs @Defines
  exit $LASTEXITCODE
}
$code = Invoke-IntegrationGroups -Group $Grupo -EnvArgs $envArgs -Defines $Defines
exit $code
