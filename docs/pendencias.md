# Pendências, ajustes e melhorias — Nordri

Lista-mestra única do que falta. **Atualizado em:** 21/11/2026 (T11 feito e T4/78 executados no Supabase local, aguardando validação e rodada em homologação; D31 decidida (manter aviso com confirmação); antes, A8 validado pelo responsável e registrado em `entregas_fase8.md` §9; T16 resolvido: teste desatualizado, registrado em `entregas_fase8.md` §9; T7 e A10 validados pelo responsável e registrados em `entregas_fase8.md` §9; T8 e T9 validados e registrados em `entregas_fase8.md` §9; A4 validado pelo responsável e registrado em `entregas_fase8.md` §9; antes, R1 validado e registrado em `entregas_fase8.md` §9; T15 corrigido e validado; T7 reduzido ao que falta e A9 registrado após testes de borda de período e conferência no emulador; T13 removido: tempo da lista aceito pelo responsável; T6 e T12 validados e registrados em `entregas_fase8.md` §9; resto era o T14, concluído em 21/11/2026. Antes, limpeza: planos P, GF, RL, IM, X, AT e T10 concluídos foram registrados em `entregas_fase8.md` §9).
Regras: cada item tem ID fixo (não reaproveitar). Concluiu → apagar a linha e registrar na entrega da fase. Achou algo fora da entrega em curso → registrar aqui, não resolver sozinho. Melhorias (M) só com aprovação.

## D — Decisões abertas (responsável)
| ID | Assunto | Situação |
|---|---|---|
| D5 | E-mail Resend / SMTP | Aprovado 12/11/2026; configurar na Entrega 79. Domínio `nordri.com.br`: DNS no Registro.br e Resend verificados em 04/12/2026; SMTP próprio ligado e validado na homologação (e-mail de recuperação de senha chegou, link abriu o app). Modelos de e-mail em português na homologação (05/12/2026). Falta repetir SMTP e modelos no Supabase de produção (por último). |

## R — Ações do responsável
- R2: Autorização dada em 21/11/2026 para usar o Supabase gerenciado nas próximas etapas (Entregas 77–79). Projeto de produção criado em 05/12/2026 (`nordri-producao`, ref `dyplomimvtspuykiacqf`, URL `https://dyplomimvtspuykiacqf.supabase.co`); migrations aplicadas; região São Paulo confirmada pelo responsável e chave publicável em `env/producao.json` (Git ignora). Ações irreversíveis ou em produção (`db push`, restauração, apagar dados) continuam sendo confirmadas antes.
- R7: Em `nordri-homologacao` a URL `br.com.nordri.app://login-callback` já foi incluída (04/12/2026). Falta incluí-la na produção, quando existir. No Supabase local, reiniciar com `supabase stop` e `supabase start` para ler o `config.toml`.
- R9: Login Google na produção configurado (05/12/2026; cliente "Nordri produção" no projeto Google Nordri). Falta: adicionar seu Gmail em Público-alvo → Usuários de teste e testar o login num build de produção; na Entrega 80, preencher página inicial e política em Identidade visual e só então **Publicar app** (em "Testando" só usuários de teste entram); incluir a URL pública da Web em Site URL/Redirect URLs do Supabase de produção.
- R4: Roteiro manual de validação da Fase 8 (`entregas_fase8.md` §8).
- R8: Chave de upload do Android criada em 05/12/2026 (fora do Git, com cópia). Política de privacidade preenchida (nome, contato `contato@nordri.com.br`, servidor em São Paulo); falta só a data, na publicação (Entrega 80). Material de lojas (`docs/publicacao_lojas.md`) aprovado para subir como está (05/12/2026, "sem anúncios"); se anúncios forem incluídos depois, atualizar a política, a descrição e a declaração "Contém anúncios"/Segurança dos dados da Play antes de publicar essa versão. Falta: revisar o texto da política e garantir que `contato@nordri.com.br` recebe mensagens (05/12/2026: encaminhamento ao Gmail configurado no ImprovMX e MX/SPF lançados no Registro.br, mas ainda não publicados no DNS; confirmar a publicação, clicar em "Verifique novamente" no ImprovMX e testar com um e-mail de fora).

## E — Entregas restantes da Fase 8 (detalhe em `entregas_fase8.md`)
- 75 (final): D1 fechada em 05/12/2026; chave de upload criada em 05/12/2026; falta o primeiro build real de loja · 77 backup (fluxo validado na homologação em 05/12/2026; produção na 79) · 78 regressão Android/Web validada em 21/11/2026 (registro em `entregas_fase8.md` §8) · 79 produção + SMTP (D5) + monitoramento (tratamento global de erros já feito) · 80 publicação Web (a política de privacidade, D12, deve informar a guarda de 12 meses dos apagados e da auditoria e o prazo dos backups da Entrega 77 — antigo X-H) · 81 publicação Android · 82 fechamento.

## T — Pendências técnicas
| ID | Item |
|---|---|
| T1 | Processo de promoção homologação → produção; validar grants/RLS/ownership em produção. Roteiro escrito em `docs/promocao_producao.md` (04/12/2026, aguarda validação); execução na Entrega 79 (05/12/2026: projeto criado, 32 migrations aplicadas, `pg_cron` e catálogo de segurança conferidos; Auth, login Google, SMTP e modelos de e-mail configurados em produção e conferidos pelo responsável em 05/12/2026; ownership/RLS/funções com contagens iguais à homologação; isolamento A×B na produção passou em 05/12/2026 com `tooling/test_isolation_producao.ps1` (7 testes, 2 contas de teste criadas e apagadas); faltam teste real do login Google e demais seções) |
| T2 | Backup (Entrega 77): fluxo validado na homologação em 05/12/2026 (repositório privado `nordri-backup`, segredos, dump diário cifrado e restauração no Supabase local com contagens iguais; `docs/backup.md`). Em 05/12/2026 `BACKUP_DATABASE_URL` foi apontado para a produção: dump verde (#4) e restauração ensaiada no Supabase local (0 usuários, 0 despesas, 2 excluídas = as 2 contas do teste A×B; 0 ressuscitadas). Aviso `schema "public" already exists` no pg_restore é inofensivo. Resta repetir o ensaio quando houver dados reais |
| T3 | Observabilidade. Vector do Supabase local reinicia em loop (diagnosticado em 20/11/2026): tenta ler o Docker por TCP `:2375` em IPv6 e recebe "Network unreachable"; é limitação do ambiente Docker/Windows, sem efeito no app (só a tela de Logs do Studio local fica vazia). Aceito; não afeta a produção. Monitoramento de produção segue na Entrega 79 |

## A — Ajustes e lacunas conhecidas (comportamento atual a corrigir ou aceito)
| ID | Item | Situação |
|---|---|---|
| A1 | Listas Web limitadas a 1.000 linhas (`remote_table_reader.dart`) | Aceito (D13) |
| A2 | Conflito aberto no servidor não chega ao celular após reinstalar | Aceito (D7) |
| A3 | Dados não sincronizados se perdem ao desinstalar | Aceito |
| A5 | Renomeação Porquinho → Norte: pacote Dart, nomes internos e `drift_schemas/porquinho/` mantidos por compatibilidade | Aceito |
| A6 | Contrato Web × celular só define porta de gravação e modo (`core/data_access.dart`) | Aceito |
| A7 | Ferramentas: a área "Em destaque" está pronta e testada só com ferramenta de teste (nenhuma ferramenta real em destaque) — antigo F3 | Aceito |
| A12 | Cadastro com e-mail já existente: o Supabase não revela se a conta existe e não envia e-mail; a mensagem pós-cadastro explica (spam, entrar ou "Esqueci minha senha"). Sem botão de reenviar | Aceito (05/12/2026) |
| A11 | Gestão de faturas: pela regra §7, com a fatura anterior paga antes do vencimento, a próxima só recebe assinaturas depois desse vencimento | Aceito (05/12/2026; (a) restaurar cobrança removida foi feito e validado) |

## M — Melhorias futuras (fora do MVP; não implementar sem aprovação)
| ID | Ideia | Origem |
|---|---|---|
| M1 | iOS | fora do MVP desde 10/11/2026 |
| M2 | Web offline | hoje somente online |
| M3 | Desfazer pagamento, reativar categoria, desfazer cancelamento | fora do MVP por ora (10/11/2026) |
| M5 | Criar subcategoria direto no formulário de lançamento ("+ Nova subcategoria", mostrando o campo mesmo sem subcategorias). Aguarda aprovação | 12/11/2026, pedido de criação de categoria no lançamento |
| M6 | Novas ferramentas propostas na referência visual da aba Ferramentas: Gasto por dia, E se eu gastar?, Comparar períodos, Nova conta fixa. Cada uma precisa de regra aprovada (ex.: contar hoje ou não, usar receitas pendentes ou não) e módulo próprio | 13/11/2026, referência visual "Norte Ferramentas" |
| M7 | Levar Itens de atenção, Recorrências e Exportar também para o catálogo de Ferramentas (hoje só em Mais) | 13/11/2026, mesma referência |
| M8 | Exportação fiel para ida e volta: id da série de recorrência, ícone e cor das categorias e opção de arquivo único combinado (permitiria importar a conta inteira numa importação só) | 18/11/2026, D30 (planejamento da importação CSV) |
| M9 | Recorrência só para frente: gerador (app e servidor) deixaria de preencher meses vazios desde o início do modelo, permitindo limpar ocorrências apagadas com mais de 12 meses (hoje ficam enquanto o modelo existir) | 19/11/2026, X-A (retenção D15) |
| M4 | Itens de `requisitos.md` §12 (contas, cartão detalhado, carteira, compartilhamento, importação de outros formatos; CSV aprovado no RF030) | baseline v0.5 |

Novas ideias: acrescentar linha com data e origem.

## Critérios de conclusão do MVP
Requisitos aprovados implementados; dinheiro livre coberto por testes unitários e de integração; competência correta; pagamento sem segunda dedução; edição/cancelamento recalculam e auditam; recorrências corretas; offline idempotente com conflitos apresentados; isolamento testado; Android e Web validados; documentação = comportamento; pendências bloqueadoras resolvidas ou excluídas formalmente.
