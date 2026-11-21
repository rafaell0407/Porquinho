<#
Copia os dados de UM usuário do Supabase local para a nuvem (norte-homologacao) pela API REST,
usando a chave secreta (service_role). Só adiciona: linhas com a mesma chave primária já existentes
na nuvem são ignoradas; nada é apagado nem alterado. Sem transação única: se falhar no meio, parte
já entrou; é seguro rodar de novo (o que já existe é ignorado).
- O usuário precisa já ter conta na nuvem (entrou ao menos uma vez); o id dele é buscado pelo e-mail.
- Sem -Aplicar é só um ensaio: não grava, mostra o que seria enviado e o que já existe na nuvem.
- A chave secreta vem da variável de ambiente NORTE_CLOUD_SECRET_KEY (não é gravada em arquivo).

Uso (PowerShell):
  $env:NORTE_CLOUD_SECRET_KEY = 'sb_secret_...'
  powershell -NoProfile -ExecutionPolicy Bypass -File tooling/copiar_usuario_para_nuvem.ps1            # ensaio
  powershell -NoProfile -ExecutionPolicy Bypass -File tooling/copiar_usuario_para_nuvem.ps1 -Aplicar   # grava
#>
param(
  [string]$Email = 'rafaell0407@gmail.com',
  [string]$LocalUrl = 'postgresql://postgres:postgres@127.0.0.1:54322/postgres',
  [string]$CloudApiUrl = 'https://fxjkulkyzpwgaeeiwbbl.supabase.co',
  [int]$Lote = 200,
  [switch]$Aplicar
)
$ErrorActionPreference = 'Stop'
$env:PGCLIENTENCODING = 'UTF8'
$key = $env:NORTE_CLOUD_SECRET_KEY
if (-not $key) { throw 'Defina NORTE_CLOUD_SECRET_KEY (veja o topo do arquivo).' }
if ($Email -notmatch '^[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+$') { throw 'E-mail inválido.' }
$CloudApiUrl = $CloudApiUrl.TrimEnd('/')
# O Supabase recusa chave secreta em requisições que parecem de navegador (User-Agent "Mozilla...").
$PSDefaultParameterValues['Invoke-RestMethod:UserAgent'] = 'norte-script/1.0'
$PSDefaultParameterValues['Invoke-WebRequest:UserAgent'] = 'norte-script/1.0'

$headers = @{ apikey = $key }
if ($key.StartsWith('eyJ')) { $headers['Authorization'] = "Bearer $key" }   # chave antiga (JWT)

# Ordem respeita as chaves estrangeiras.
$tabelas = @(
  'categories', 'subcategories',
  'income_recurrence_templates', 'expense_recurrence_templates', 'investment_recurrence_templates',
  'income_entries', 'expense_entries', 'investment_allocations',
  'period_settings', 'user_preferences',
  'card_bill_cards', 'card_bill_purchases', 'card_bill_installments', 'card_bill_subscriptions',
  'card_bill_invoices', 'card_bill_charges', 'card_bill_reserve_events',
  'audit_events'
)

function Falha-Http($e) {
  $d = $e.ErrorDetails.Message
  if (-not $d -and $e.Exception.Response) {
    try { $d = (New-Object IO.StreamReader($e.Exception.Response.GetResponseStream())).ReadToEnd() } catch {}
  }
  return "$($e.Exception.Message) $d"
}

# 1) id do usuário na nuvem
$cloudId = $null
for ($p = 1; $p -le 50 -and -not $cloudId; $p++) {
  $r = Invoke-RestMethod -Uri "$CloudApiUrl/auth/v1/admin/users?page=$p&per_page=200" -Headers $headers
  if (-not $r.users -or $r.users.Count -eq 0) { break }
  $u = $r.users | Where-Object { $_.email -eq $Email } | Select-Object -First 1
  if ($u) { $cloudId = $u.id }
}
if (-not $cloudId) { throw "O usuário $Email não existe na nuvem. Entre com ele uma vez no app apontado para a nuvem." }

$localId = (& psql $LocalUrl -At -c "select id from auth.users where email='$Email'").Trim()
if (-not $localId) { throw "Usuário $Email não existe no banco local." }
Write-Host "Usuário local $localId -> nuvem $cloudId"
Write-Host ($(if ($Aplicar) { 'GRAVANDO na nuvem' } else { 'ENSAIO (nada será gravado)' }))
Write-Host ''
Write-Host ('{0,-34} {1,8} {2,10} {3,10}' -f 'tabela', 'no local', 'já na nuvem', 'enviadas')

$utf8 = New-Object Text.UTF8Encoding $false
foreach ($t in $tabelas) {
  $colunas = (& psql $LocalUrl -At -c "select string_agg(column_name, ',' order by ordinal_position) from information_schema.columns where table_schema='public' and table_name='$t'").Trim().Split(',')
  $lista = ($colunas | ForEach-Object { if ($_ -eq 'owner_id') { "'$cloudId'::uuid as owner_id" } else { "`"$_`"" } }) -join ', '
  $pk = (& psql $LocalUrl -At -c "select string_agg(a.attname, ',' order by array_position(i.indkey::int2[], a.attnum)) from pg_index i join pg_attribute a on a.attrelid=i.indrelid and a.attnum=any(i.indkey) where i.indrelid='public.$t'::regclass and i.indisprimary").Trim()
  $total = [int](& psql $LocalUrl -At -c "select count(*) from public.$t where owner_id='$localId'").Trim()

  # já existe na nuvem?
  $existentes = 0
  try {
    $h = Invoke-WebRequest -Method Head -Uri "$CloudApiUrl/rest/v1/${t}?owner_id=eq.$cloudId&select=owner_id" -Headers ($headers + @{ Prefer = 'count=exact' }) -UseBasicParsing
    $existentes = [int](($h.Headers['Content-Range'] -join '') -replace '^.*/', '')
  } catch { throw "Falha ao consultar $t na nuvem: $(Falha-Http $_)" }

  $enviadas = 0
  if ($Aplicar -and $total -gt 0) {
    for ($off = 0; $off -lt $total; $off += $Lote) {
      $json = (& psql $LocalUrl -At -c "select coalesce(json_agg(x), '[]'::json) from (select $lista from public.$t where owner_id='$localId' order by $pk limit $Lote offset $off) x") -join "`n"
      $corpo = $utf8.GetBytes($json)
      try {
        Invoke-WebRequest -Method Post -Uri "$CloudApiUrl/rest/v1/${t}?on_conflict=$pk" -Headers ($headers + @{ Prefer = 'resolution=ignore-duplicates,return=minimal' }) -ContentType 'application/json; charset=utf-8' -Body $corpo -UseBasicParsing | Out-Null
      } catch { throw "Falha ao gravar $t (a partir da linha $off): $(Falha-Http $_)`nO que já entrou fica; rode de novo depois de corrigir." }
      $enviadas += [Math]::Min($Lote, $total - $off)
    }
  }
  Write-Host ('{0,-34} {1,8} {2,10} {3,10}' -f $t, $total, $existentes, $enviadas)
}
Write-Host ''
Write-Host ($(if ($Aplicar) { 'Concluído. Linhas que já existiam foram ignoradas.' } else { 'Ensaio concluído. Rode com -Aplicar para gravar.' }))
