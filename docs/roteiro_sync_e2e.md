# Roteiro — sincronização ponta a ponta (T4) e regressão manual (Entrega 78)

Roteiro manual para conferir, num aparelho Android e no navegador, que os dados vão e voltam do servidor sem perda, sem duplicar e com conflitos mostrados ao usuário. Complementa os testes automáticos de integração (`tooling/test_integration_local.ps1` e `tooling/test_integration_homolog.ps1`). Vale para o Supabase local e para a homologação (`norte-homologacao`), **nunca produção**.

## Preparação
| Item | Supabase local | Homologação |
|---|---|---|
| Servidor | `supabase start` | já no ar |
| Android | emulador `Medium_Phone_API_37.0`; `flutter run -d emulator-5554 --dart-define=SUPABASE_URL=http://10.0.2.2:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=<chave local>` | `flutter run -d <aparelho> --dart-define-from-file=env/homologacao.json` (arquivo real ignorado pelo Git, criado a partir de `env/homologacao.example.json`) |
| Web | `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 3000 …` e abrir http://127.0.0.1:3000 | mesmo comando com `--dart-define-from-file=env/homologacao.json`, porta 3000; abrir http://localhost:3000 (URL de retorno cadastrada) |
| Conta | criar com e-mail `*@teste.local` (confirmação pelo Mailpit, http://127.0.0.1:54324) | conta de teste com Google ou e-mail confirmado; nunca conta real |

Onde olhar: a faixa no topo (aparece só sem conexão), **Mais → Sincronizar agora** (mostra "Sincronizando…", "Sincronizado às HH:MM" ou "Sem conexão. Tentaremos de novo automaticamente.") e **Mais → Itens que precisam de atenção**.

Comandos úteis do emulador (Android 16): sem rede `adb shell cmd connectivity airplane-mode enable` (volta com `disable`); rede lenta `adb emu network speed gsm` e atraso `adb emu network delay gprs` (volta com `full` e `none`); fechar o app à força `adb shell am force-stop br.com.nordri.app`.

## A. Ida e volta (celular ⇄ servidor ⇄ Web)
| # | Passo | Esperado |
|---|---|---|
| A1 | Celular online: criar 1 receita, 1 despesa avulsa, 1 investimento e 1 categoria nova | "Sincronizado" em até ~5 s (RN043); os 4 aparecem na Web após recarregar |
| A2 | Web: editar o valor da despesa; criar uma receita | Celular, após "Sincronizar agora", mostra o valor novo e a receita; dinheiro livre igual nos dois |
| A3 | Web: apagar a receita criada em A2 | Some no celular após sincronizar; dinheiro livre igual nos dois |
| A4 | Celular: criar despesa recorrente mensal (valor fixo) | Ocorrência do período aparece uma única vez no celular e na Web, mesmo sincronizando várias vezes |

## B. Sem conexão e volta
| # | Passo | Esperado |
|---|---|---|
| B1 | Celular em modo avião: criar 3 lançamentos, editar 1 deles duas vezes, apagar outro antigo | Salvo na hora; faixa "Sem conexão. N item(ns) salvos neste aparelho…"; dinheiro livre já atualizado |
| B2 | Desligar o modo avião | Faixa some e o estado volta a "Sincronizado" em até ~15 s, sem tocar em nada |
| B3 | Conferir na Web | Mesmos lançamentos, só a última edição, o apagado ausente; nada duplicado |
| B4 | Rede lenta (`gsm` + `gprs`): criar 2 lançamentos e sincronizar | Termina sem erro (pode demorar); nada duplicado |

## C. Interrupção
| # | Passo | Esperado |
|---|---|---|
| C1 | Em modo avião, criar 5 lançamentos; desligar o modo avião e, logo ao aparecer "Sincronizando…", fechar o app à força | Ao reabrir, sincroniza sozinho; na Web, os 5 aparecem uma vez cada |
| C2 | Na Web, criar 10 lançamentos; no celular, tocar em "Sincronizar agora" e fechar o app à força durante o download | Ao reabrir e sincronizar, os 10 aparecem uma vez cada |

## D. Conflito entre aparelhos
| # | Passo | Esperado |
|---|---|---|
| D1 | Celular em modo avião: mudar o valor de uma despesa. Web: mudar o valor da mesma despesa para outro valor | — |
| D2 | Desligar o modo avião | "Itens que precisam de atenção" mostra o conflito com as duas versões; o resto sincroniza normalmente |
| D3 | Resolver com "Manter a minha" | Web e celular mostram o valor do celular; dinheiro livre igual |
| D4 | Repetir D1–D2 e resolver com "Manter a do servidor"; repetir e resolver editando um terceiro valor | Os dois mostram o valor escolhido |
| D5 | Celular offline: editar uma despesa. Web: apagar a mesma | Conflito (cancelamento × edição) aparece em "Itens que precisam de atenção" |

## E. Sessão e conta
| # | Passo | Esperado |
|---|---|---|
| E1 | Celular com item pendente (modo avião): tentar sair da conta | Saída bloqueada com aviso de pendências |
| E2 | Sem pendências: sair e entrar com outra conta de teste | Não aparece nenhum dado da conta anterior |
| E3 | Voltar à primeira conta | Dados baixados de novo, totais iguais à Web |

## F. Somente Web (Entrega 78)
Navegadores: Chrome e Edge (bloqueiam publicação); Firefox (registrar, não bloqueia).
| # | Passo | Esperado |
|---|---|---|
| F1 | Login, Home, Lançamentos, Ferramentas, Mais | Abrem sem erro, sem rolagem horizontal da página |
| F2 | Relatórios (os cinco), Importação de CSV (arquivo pequeno), Apagar todos (conta de teste) e Exportar dados | Funcionam como no celular; exportação baixa os quatro arquivos |
| F3 | Desligar a rede do navegador (DevTools → Offline) e tentar salvar | Aviso "Sem conexão. No navegador não é possível salvar sem internet."; nada salvo pela metade |

## G. Medições RN043 (registrar, não bloqueia)
Celular com dados locais: Dashboard até 1 s; lista de lançamentos até 1 s; salvar localmente até 500 ms; atualizar o dinheiro livre até 300 ms; sincronizar lote pequeno (até 10 itens) em conexão normal até 5 s. Medir no emulador e, se possível, num aparelho físico; anotar aparelho, quantidade de lançamentos e tempos. Volume grande já medido pelo teste automático de desempenho (T6).

## Registro
Anotar data, ambiente (local/homologação), aparelho/navegador, resultado por passo (OK / falhou + o que apareceu) em `docs/entregas_fase8.md` §8, linha da Entrega 78 (e do T4, quando for contra a homologação).
