<#
Substitui, na nuvem (norte-homologacao), os dados da ferramenta Gestão de Faturas de UM usuário
pelos do Supabase local. Só mexe nas 7 tabelas card_bill_* dele; nada mais.
- Sem -Aplicar é só ensaio (conta linhas, não grava nem apaga).
- Com -Aplicar: salva antes uma cópia do que há na nuvem (JSON, em -Backup), apaga as linhas
  card_bill_* do usuário na nuvem e grava as do local. Sem transação única: se falhar no meio,
  corrija e rode de novo (a cópia de segurança fica no arquivo).
- A chave secreta é pedida no terminal (não fica em arquivo nem histórico).
- O e-mail do usuário vai em -Email (ou na variável NORTE_USER_EMAIL); ele só é usado para achar o
  id do usuário; nunca vai em URL.

Uso:
  powershell -NoProfile -ExecutionPolicy Bypass -File tooling/substituir_faturas_na_nuvem.ps1 -Email <email>            # ensaio
  powershell -NoProfile -ExecutionPolicy Bypass -File tooling/substituir_faturas_na_nuvem.ps1 -Email <email> -Aplicar   # grava
#>
param(
  [string]$Email = $env:NORTE_USER_EMAIL,
  [string]$LocalUrl = 'postgresql://postgres:postgres@127.0.0.1:54322/postgres',
  [string]$CloudApiUrl = 'https://fxjkulkyzpwgaeeiwbbl.supabase.co',
  [string]$Backup = "$env:TEMP\faturas_nuvem_backup.json",
  [int]$Lote = 200,
  [switch]$Aplicar
)
$ErrorActionPreference = 'Stop'
$env:PGCLIENTENCODING = 'UTF8'
if (-not $Email -or $Email -notmatch '^[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+$') { throw 'Informe -Email (ou NORTE_USER_EMAIL).' }
if ($CloudApiUrl -match 'localhost|127\.0\.0\.1|10\.0\.2\.2') { throw 'Destino precisa ser a nuvem.' }
$secure = Read-Host 'Chave SECRETA da homologacao (sb_secret_...)' -AsSecureString
$key = [System.Net.NetworkCredential]::new('', $secure).Password
if (-not $key.StartsWith('sb_secret_')) { throw 'Chave secreta invalida (deve comecar com sb_secret_).' }
$CloudApiUrl = $CloudApiUrl.TrimEnd('/')
$PSDefaultParameterValues['Invoke-RestMethod:UserAgent'] = 'norte-script/1.0'
$PSDefaultParameterValues['Invoke-WebRequest:UserAgent'] = 'norte-script/1.0'
$headers = @{ apikey = $key }

# Ordem de gravação respeita as chaves estrangeiras; apagar usa a ordem inversa.
$tabelas = @('card_bill_cards', 'card_bill_purchases', 'card_bill_installments', 'card_bill_subscriptions',
  'card_bill_invoices', 'card_bill_charges', 'card_bill_reserve_events')

function Falha-Http($e) {
  $d = $e.ErrorDetails.Message
  if (-not $d -and $e.Exception.Response) {
    try { $d = (New-Object IO.StreamReader($e.Exception.Response.GetResponseStream())).ReadToEnd() } catch {}
  }
  return "$($e.Exception.Message) $d"
}

function Conta-Nuvem($t) {
  $h = Invoke-WebRequest -Method Head -Uri "$CloudApiUrl/rest/v1/${t}?owner_id=eq.$cloudId&select=owner_id" -Headers ($headers + @{ Prefer = 'count=exact' }) -UseBasicParsing
  return [int](($h.Headers['Content-Range'] -join '') -replace '^.*/', '')
}

$cloudId = $null
for ($p = 1; $p -le 50 -and -not $cloudId; $p++) {
  $r = Invoke-RestMethod -Uri "$CloudApiUrl/auth/v1/admin/users?page=$p&per_page=200" -Headers $headers
  if (-not $r.users -or $r.users.Count -eq 0) { break }
  $u = $r.users | Where-Object { $_.email -eq $Email } | Select-Object -First 1
  if ($u) { $cloudId = $u.id }
}
if (-not $cloudId) { throw "Usuario nao existe na nuvem. Entre com ele uma vez no app ligado a homologacao." }
$localId = (& psql $LocalUrl -At -c "select id from auth.users where email='$Email'").Trim()
if (-not $localId) { throw 'Usuario nao existe no banco local.' }
Write-Host "Usuario local $localId -> nuvem $cloudId"
Write-Host ($(if ($Aplicar) { 'GRAVANDO na nuvem (substitui)' } else { 'ENSAIO (nada sera gravado)' }))
Write-Host ''
Write-Host ('{0,-28} {1,8} {2,10}' -f 'tabela', 'no local', 'na nuvem')

$utf8 = New-Object Text.UTF8Encoding $false
$totais = @{}
$nuvem = [ordered]@{}
foreach ($t in $tabelas) {
  $total = [int](& psql $LocalUrl -At -c "select count(*) from public.$t where owner_id='$localId'").Trim()
  $totais[$t] = $total
  $nuvem[$t] = Invoke-RestMethod -Uri "$CloudApiUrl/rest/v1/${t}?owner_id=eq.$cloudId&select=*&limit=100000" -Headers $headers
  Write-Host ('{0,-28} {1,8} {2,10}' -f $t, $total, (Conta-Nuvem $t))
}
if (-not $Aplicar) { Write-Host "`nEnsaio concluido. Rode com -Aplicar para substituir."; exit 0 }

($nuvem | ConvertTo-Json -Depth 20) | Set-Content -Path $Backup -Encoding UTF8
Write-Host "`nCopia do que havia na nuvem: $Backup"

# 1) apagar (ordem inversa)
for ($i = $tabelas.Count - 1; $i -ge 0; $i--) {
  $t = $tabelas[$i]
  try { Invoke-WebRequest -Method Delete -Uri "$CloudApiUrl/rest/v1/${t}?owner_id=eq.$cloudId" -Headers ($headers + @{ Prefer = 'return=minimal' }) -UseBasicParsing | Out-Null }
  catch { throw "Falha ao apagar $t na nuvem: $(Falha-Http $_)" }
}
# 2) gravar
foreach ($t in $tabelas) {
  $total = $totais[$t]
  if ($total -eq 0) { continue }
  $colunas = (& psql $LocalUrl -At -c "select string_agg(column_name, ',' order by ordinal_position) from information_schema.columns where table_schema='public' and table_name='$t'").Trim().Split(',')
  $lista = ($colunas | ForEach-Object { if ($_ -eq 'owner_id') { "'$cloudId'::uuid as owner_id" } else { "`"$_`"" } }) -join ', '
  $pk = (& psql $LocalUrl -At -c "select string_agg(a.attname, ',' order by array_position(i.indkey::int2[], a.attnum)) from pg_index i join pg_attribute a on a.attrelid=i.indrelid and a.attnum=any(i.indkey) where i.indrelid='public.$t'::regclass and i.indisprimary").Trim()
  for ($off = 0; $off -lt $total; $off += $Lote) {
    $json = (& psql $LocalUrl -At -c "select coalesce(json_agg(x), '[]'::json) from (select $lista from public.$t where owner_id='$localId' order by $pk limit $Lote offset $off) x") -join "`n"
    try { Invoke-WebRequest -Method Post -Uri "$CloudApiUrl/rest/v1/${t}" -Headers ($headers + @{ Prefer = 'return=minimal' }) -ContentType 'application/json; charset=utf-8' -Body $utf8.GetBytes($json) -UseBasicParsing | Out-Null }
    catch { throw "Falha ao gravar $t (linha $off): $(Falha-Http $_)`nCorrija e rode de novo; a copia anterior esta em $Backup." }
  }
}
Write-Host "`nConferencia na nuvem:"
foreach ($t in $tabelas) {
  $n = Conta-Nuvem $t
  Write-Host ('{0,-28} local {1,5}  nuvem {2,5} {3}' -f $t, $totais[$t], $n, $(if ($n -eq $totais[$t]) { 'ok' } else { 'DIFERENTE' }))
}
$key = $null
