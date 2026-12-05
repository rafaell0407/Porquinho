# Teste de isolamento A x B na PRODUÇÃO (Entrega 79, T1). Só este teste, dado mínimo.
# Uso: powershell -File tooling/test_isolation_producao.ps1 -PublishableKey sb_publishable_...
# (ou deixe em branco: lê SUPABASE_PUBLISHABLE_KEY de env/producao.json, que o Git ignora).
# O que faz: cria 2 contas de teste (it-N@teste.local, já confirmadas pela chave secreta),
# A cria 1 categoria e 1 conflito; B e anônimo tentam ler/alterar; confere que nada vaza.
# No fim apaga as contas de teste e todos os dados delas (delete_my_account).
# A chave secreta é pedida no terminal (não fica em arquivo, histórico nem chat).
param(
  [string]$PublishableKey = ''
)
$ErrorActionPreference = 'Continue'
$Url = 'https://dyplomimvtspuykiacqf.supabase.co'
if (-not $PublishableKey) {
  $file = Join-Path $PSScriptRoot '../env/producao.json'
  if (Test-Path $file) { $PublishableKey = (Get-Content $file -Raw | ConvertFrom-Json).SUPABASE_PUBLISHABLE_KEY }
}
if (-not $PublishableKey -or -not $PublishableKey.StartsWith('sb_publishable_')) {
  throw 'Chave publicável da produção ausente (env/producao.json ou -PublishableKey).'
}
$secure = Read-Host 'Chave SECRETA da PRODUÇÃO (sb_secret_...)' -AsSecureString
$secret = [System.Net.NetworkCredential]::new('', $secure).Password
if (-not $secret.StartsWith('sb_secret_')) { throw 'Chave secreta inválida (deve começar com sb_secret_).' }

flutter test test/integration/security_isolation_test.dart `
  "--dart-define=SUPABASE_URL=$Url" `
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=$PublishableKey" `
  "--dart-define=SUPABASE_SECRET_KEY=$secret"
$code = $LASTEXITCODE

& "$PSScriptRoot/cleanup_test_accounts.ps1" -Url $Url -PublishableKey $PublishableKey -Secret $secret -Producao
$secret = $null
exit $code
