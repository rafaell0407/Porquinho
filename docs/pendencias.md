# Pendências, ajustes e melhorias — Nordri

Lista-mestra única do que falta. **Atualizado em:** 21/11/2026 (T11 feito e T4/78 executados no Supabase local, aguardando validação e rodada em homologação; D31 decidida (manter aviso com confirmação); antes, A8 validado pelo responsável e registrado em `entregas_fase8.md` §9; T16 resolvido: teste desatualizado, registrado em `entregas_fase8.md` §9; T7 e A10 validados pelo responsável e registrados em `entregas_fase8.md` §9; T8 e T9 validados e registrados em `entregas_fase8.md` §9; A4 validado pelo responsável e registrado em `entregas_fase8.md` §9; antes, R1 validado e registrado em `entregas_fase8.md` §9; T15 corrigido e validado; T7 reduzido ao que falta e A9 registrado após testes de borda de período e conferência no emulador; T13 removido: tempo da lista aceito pelo responsável; T6 e T12 validados e registrados em `entregas_fase8.md` §9; resto era o T14, concluído em 21/11/2026. Antes, limpeza: planos P, GF, RL, IM, X, AT e T10 concluídos foram registrados em `entregas_fase8.md` §9).
Regras: cada item tem ID fixo (não reaproveitar). Concluiu → apagar a linha e registrar na entrega da fase. Achou algo fora da entrega em curso → registrar aqui, não resolver sozinho. Melhorias (M) só com aprovação.

## D — Decisões abertas (responsável)
| ID | Assunto | Situação |
|---|---|---|
| D5 | E-mail Resend / SMTP | Aprovado 12/11/2026; configurar na Entrega 79. Domínio `nordri.com.br`: DNS no Registro.br e Resend verificados em 04/12/2026; SMTP próprio ligado e validado na homologação (e-mail de recuperação de senha chegou, link abriu o app). Modelos de e-mail em português na homologação (05/12/2026). Falta repetir SMTP e modelos no Supabase de produção (por último). |

## R — Ações do responsável
- R2: Autorização dada em 21/11/2026 para usar o Supabase gerenciado nas próximas etapas (Entregas 77–79). Falta o responsável fornecer as referências (projeto de produção, URL, chaves por canal seguro, nunca no repositório). Ações irreversíveis ou em produção (`db push`, restauração, apagar dados) continuam sendo confirmadas antes.
- R7: Em `nordri-homologacao` a URL `br.com.nordri.app://login-callback` já foi incluída (04/12/2026). Falta incluí-la na produção, quando existir. No Supabase local, reiniciar com `supabase stop` e `supabase start` para ler o `config.toml`.
- R4: Roteiro manual de validação da Fase 8 (`entregas_fase8.md` §8).
- R8: Revisar o rascunho da política de privacidade (`web/politica-de-privacidade.html`, preencher os [colchetes]: nome, contato, região do servidor, data) e o material de lojas (`docs/publicacao_lojas.md`); definir o e-mail público de suporte e criar a chave de upload do Android.
- R6: Buscar o nome "Nordri" (decidido em 04/12/2026, substitui "Norte") no INPI antes de publicar nas lojas e, se possível, consultar advogado de propriedade intelectual.

## E — Entregas restantes da Fase 8 (detalhe em `entregas_fase8.md`)
- 75 (final): D1 fechada em 05/12/2026; falta a chave de upload (R8) e o primeiro build real de loja · 77 backup · 78 regressão Android/Web validada em 21/11/2026 (registro em `entregas_fase8.md` §8) · 79 produção + SMTP (D5) + monitoramento (tratamento global de erros já feito) · 80 publicação Web (a política de privacidade, D12, deve informar a guarda de 12 meses dos apagados e da auditoria e o prazo dos backups da Entrega 77 — antigo X-H) · 81 publicação Android · 82 fechamento.

## T — Pendências técnicas
| ID | Item |
|---|---|
| T1 | Processo de promoção homologação → produção; validar grants/RLS/ownership em produção. Roteiro escrito em `docs/promocao_producao.md` (04/12/2026, aguarda validação); execução na Entrega 79 |
| T2 | Backup (Entrega 77): material pronto e ensaiado no Supabase local (`docs/backup.md`). Falta o responsável montar o repositório privado e os segredos e rodar a 1ª vez contra produção |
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
| A11 | Gestão de faturas (27/11/2026): (a) cobrança de assinatura removida não pode ser restaurada pela tela; (b) pela regra §7, com a fatura anterior paga antes do vencimento, a próxima só recebe assinaturas depois desse vencimento | Aberto — decisão do responsável |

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
