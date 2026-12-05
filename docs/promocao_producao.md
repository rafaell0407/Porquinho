# Promoção homologação → produção — Nordri (T1, Entrega 79)

Roteiro e lista de conferência para criar o projeto de produção e levar para lá o que já foi validado em `norte-homologacao`. **Progresso (05/12/2026):** §3 (projeto `nordri-producao`) e §4 (32 migrations, `pg_cron`) feitos; do §6, o catálogo passou (`SECURITY_CATALOG_OK`). Os demais passos seguem pendentes. Todo passo marcado com ⚠️ mexe no Supabase gerenciado e só acontece com o responsável presente e confirmando (CLAUDE.md §3; R2).

## 1. Princípios
- Produção recebe **só migrations já aplicadas e testadas em homologação**, na mesma ordem. Nunca editar migration existente; correção = migration nova (primeiro local, depois homologação, depois produção).
- Chaves secretas (`sb_secret_*`, service role, senha do banco, chave do Resend, frase do backup) nunca entram no repositório nem no chat; ficam no gerenciador de senhas do responsável.
- O app só carrega a chave **publicável**. `tooling/build_release.ps1` recusa chave secreta e endereço local fora do ambiente local.
- Produção por último: só depois de zerar as demais pendências (decisão do responsável de 21/11/2026).

## 2. Antes de começar (pré-requisitos)
| Item | Quem | Situação |
|---|---|---|
| Domínio `nordri.com.br` ativo | responsável | ativo |
| Domínio verificado no Resend (SPF/DKIM) e chave de API só de envio | responsável | a fazer (D5) |
| Referências do projeto de produção (URL, chave publicável, referência do projeto) | responsável | a fazer (R2) |
| Plano pago do Supabase escolhido (D2) | responsável | a decidir |
| URLs de retorno e `br.com.nordri.app://login-callback` em homologação (R7) | responsável | feito em 04/12/2026 (produção: quando existir) |
| Homologação com as 32 migrations e testes de integração passando | agente | feito em 21/11/2026 |
| Decisão A11 (Gestão de faturas) | responsável | aberta |

## 3. Criação do projeto ⚠️ (responsável)
1. Criar o projeto de produção no painel do Supabase (região próxima dos usuários; anotar a região para a política de privacidade).
2. Guardar a senha do banco no gerenciador de senhas.
3. Informar ao agente, por canal seguro, só a URL e a referência do projeto (a chave publicável também pode ir em `env/producao.json`, que o Git ignora).

## 4. Banco ⚠️
1. Conferir quais migrations a homologação tem (`supabase migration list`, apontando para homologação) e que são iguais às de `supabase/migrations/` (hoje 32, até `20261119000300`).
2. Vincular ao projeto de produção e conferir o alvo antes de aplicar (`supabase link`, depois `migration list`: tudo "pendente" no remoto).
3. Aplicar com `supabase db push`, autorizado na hora pelo responsável. Conferir de novo com `migration list`: local = remoto.
4. Extensões: confirmar que o `pg_cron` está ligado (a limpeza diária de 12 meses depende dele; ver RN029) e que o agendamento `purge_expired_records` existe.

## 5. Auth ⚠️ (painel do Supabase, responsável)
- Senha mínima 8 (D6); confirmação de e-mail ligada; cadastro anônimo desligado.
- URLs de retorno: a URL pública da Web e `br.com.nordri.app://login-callback`. **Sem** `localhost` em produção.
- Login Google: credenciais do Google Cloud próprias de produção, com a URL de retorno do projeto de produção.
- SMTP: Resend com remetente do domínio (D5), por exemplo `nao-responda@nordri.com.br`. Testar confirmação de e-mail e recuperação de senha com uma conta real de teste.
- Limites de taxa (e-mails por hora, tentativas de login) revisados.

## 6. Conferência de segurança (grants, RLS, ownership)
Rodar em produção **depois** das migrations, antes de qualquer usuário real:
1. **Catálogo:** `supabase/tests/security_catalog_test.sql` (RLS em todas as tabelas, sem DML direto, nenhuma função para `anon`, `SECURITY DEFINER` com `search_path` vazio). Só leitura; pode rodar no editor SQL.
2. **Ownership:** as funções e tabelas do esquema `public` pertencem ao papel esperado (`postgres`), nenhuma ao `anon`/`authenticated`. Consulta de conferência em `pg_proc`/`pg_class` com `proowner`/`relowner`, comparada com a homologação.
3. **Isolamento A×B pela API:** `tooling/test_integration_homolog.ps1`, hoje com URL de homologação fixa, precisa de uma variante para produção. **Só criar essa variante com autorização e usando um grupo mínimo (isolamento e conta), porque os testes criam e apagam usuários de teste.** Não rodar volume/importação em produção.
4. **Chave secreta:** a de produção é pedida só no terminal, nunca gravada.
5. Registrar o resultado (data, o que passou) em `entregas_fase8.md` §9.

## 7. Backup ativo (Entrega 77, T2)
Seguir `docs/backup.md` §Montagem: repositório privado, `BACKUP_DATABASE_URL` (Session pooler de produção), `BACKUP_PASSPHRASE` (cópia fora do GitHub), 1ª rodada manual e conferência do artefato. Fazer o ensaio de restauração (`restaurar_backup.ps1`) com esse 1º arquivo antes de abrir o app ao público.

## 8. Monitoramento (D10, sem nova dependência)
- Painel do Supabase: alertas de uso, erros da API, espaço em disco.
- Verificação de disponibilidade da Web (serviço gratuito de ping, a escolher).
- Play Vitals depois da publicação Android.
- Tratamento global de erros do app já feito, sem valores nos registros.

## 9. Builds apontando para produção
Com `env/producao.json` (a partir de `env/producao.example.json`):
- `tooling/build_release.ps1 -Environment producao -Target web -Check` e depois sem `-Check`.
- `-Target aab` exige `android/key.properties` (chave de upload fora do Git; modelo em `android/key.properties.example`). Guardar a chave de upload em dois lugares seguros: perdê-la complica atualizações.
- Versão: `pubspec.yaml` está em `0.1.0+1`; definir a versão da 1ª publicação (cada envio à Play precisa de `versionCode` maior).

## 10. Plano de volta (se algo der errado)
- Antes do `db push`: projeto vazio, sem usuários; o retorno é apagar/recriar o projeto.
- Depois de ter usuários: correção só por migration nova; restauração pelo roteiro de `docs/backup.md`.
- Nenhuma migration destrutiva sem backup recente conferido.

## 11. Ordem resumida
Domínio e Resend → criar projeto → migrations → Auth e SMTP → conferência de segurança → backup ativo e ensaio → monitoramento → builds → só então publicar Web (Entrega 80) e Android (Entrega 81).

## 12. Ambientes e rotina depois do lançamento
| Ambiente | Uso | Ligação do app |
|---|---|---|
| Local (`supabase start`, Docker) | Testes de SQL, integração rápida, migration nova | Só na máquina |
| Homologação (`norte-homologacao`, ref `fxjkulkyzpwgaeeiwbbl`) | Testar no celular, emulador e Web como se fosse real (Google, e-mail, sincronização) | Dart-defines da homologação |
| Produção (`nordri-producao`, ref `dyplomimvtspuykiacqf`) | Só usuários reais | Só nos builds de loja (`build_release.ps1 -Environment producao`) |

- **Fluxo de mudança de banco:** migration nova → testar no local → aplicar na homologação (com autorização) e rodar os testes lá → só então promover para a produção (com confirmação na hora). Nunca editar migration existente.
- **Testes que criam e apagam usuários** (`test_integration_homolog.ps1`, volume, importação) rodam só na homologação. Na produção, só um grupo mínimo (isolamento e conta), com autorização.
- **Alvo padrão do CLI = homologação.** Depois da promoção, revincular à homologação (`supabase link --project-ref fxjkulkyzpwgaeeiwbbl`). Vincular à produção só para promover uma migration, e conferir o `Target:` antes de confirmar. Sem `--remote`/`--linked`, os comandos miram o banco local.
- **Dados reais nunca voltam para a homologação ou o local** sem anonimizar; restauração de backup só no roteiro de `docs/backup.md`.
