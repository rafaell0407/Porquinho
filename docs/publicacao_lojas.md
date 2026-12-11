# Preparo da publicação — Web e Google Play (Entregas 80 e 81)

Material de preparo. **Rascunho: nada foi publicado, enviado ou configurado.** Exigências das lojas mudam; conferir cada item na documentação oficial do Play Console na hora de preencher (marcado "confirmar" onde há dúvida). Pré-requisitos: Entrega 79 (produção) e `docs/promocao_producao.md`.

## 1. Estado do projeto para publicar
| Item | Situação |
|---|---|
| `applicationId` | `br.com.nordri.app` (**não muda depois de publicar**; confirmar em D1) |
| Nome exibido | Nordri (`AndroidManifest.xml`, manifesto Web) |
| Ícone Android | adaptável com versão monocromática, feito em 17/11/2026 |
| Ícone Web | trocado nesta rodada (`tooling/gerar_icone_web.py`); manifesto com cores do tema escuro |
| Assinatura | `build.gradle.kts` lê `android/key.properties` (fora do Git); sem o arquivo cai na chave de debug. Chave de upload criada em 05/12/2026 (`nordri-upload.jks`, fora do Git, com cópia em segundo lugar) |
| Versão | `pubspec.yaml` em `0.1.0+1`; definir a da 1ª publicação |
| `allowBackup` | `false` (já feito) |
| Permissões | `INTERNET`, `USE_BIOMETRIC`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED` (nada de localização, contatos, câmera, armazenamento) |
| Política de privacidade | rascunho em `web/politica-de-privacidade.html` (preencher [colchetes]) |
| Página de exclusão de conta | `web/excluir-conta.html` (atualizada com cópias de segurança) |
| Exclusão dentro do app | Mais → Excluir conta (Entrega 73) |

Pendências para este material virar publicação: URL pública da política e da página de exclusão (Entrega 80), contato de suporte, chave de upload, produção no ar.

## 2. Web (Entrega 80, Cloudflare Pages — D11)
1. Domínio: `nordri.com.br` (ou `app.nordri.com.br`) apontado para o Cloudflare Pages. Se o DNS ficar no Registro.br, é um registro CNAME; se migrar o DNS para o Cloudflare, trocar os servidores DNS no Registro.br (conflita com os registros do Resend se não forem copiados).
2. Build: `tooling/build_release.ps1 -Environment producao -Target web`.
3. HTTPS obrigatório (automático no Pages). Cabeçalhos de segurança a configurar (arquivo `_headers` no build): `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `X-Frame-Options: DENY`/`frame-ancestors 'none'` e uma CSP que permita só o próprio site e o domínio do Supabase (testar antes: o Flutter Web exige ajustes de CSP).
4. Recursos do Flutter (fontes, CanvasKit) servidos pelo próprio site, sem CDN de terceiros (já previsto na Entrega 80).
5. URLs públicas: `/politica-de-privacidade.html` e `/excluir-conta.html` (estão em `web/`, entram no build).
6. Supabase Auth: incluir a URL pública nas URLs de retorno (e tirar `localhost` na produção).
7. Conferir a Web em Chrome, Edge e Firefox depois de publicada.

## 3. Google Play (Entrega 81)

### 3.1 Conta e prazos
- Conta de desenvolvedor (taxa única; **confirmar valor atual**). Pessoa física exige verificação de identidade.
- **Confirmar:** contas pessoais novas costumam precisar de **teste fechado com um número mínimo de testadores por um período mínimo** (na última regra conhecida, 12 testadores por 14 dias seguidos) antes de pedir produção. Planejar esse prazo e recrutar os testadores cedo.
- Faixas: teste interno (rápido, até 100 pessoas) → teste fechado → produção.

### 3.2 Ficha da loja (rascunho)
- **Nome:** Nordri
- **Categoria:** Finanças
- **Descrição curta (≤ 80 caracteres):** "Veja quanto dinheiro livre você tem no período, sem planilha."
- **Descrição completa (rascunho):**
  > O Nordri mostra uma conta simples: quanto dinheiro livre você tem no período. Receitas contabilizadas, menos despesas, menos investimentos.
  >
  > • Lançamentos de receitas, despesas e investimentos, com categorias e subcategorias coloridas
  > • Recorrências mensais (aluguel, salário, assinaturas) com confirmação e valor ajustável
  > • Período do seu jeito: mês-calendário ou ciclo com dia inicial
  > • Alertas de vencimento no celular
  > • Funciona offline e sincroniza quando a conexão volta
  > • Relatórios por categoria, por período e evolução do dinheiro livre
  > • Ferramentas: calculadora de juros compostos, à vista ou parcelado, gestão de faturas de cartões
  > • Bloqueio por PIN ou biometria
  > • Exporte seus dados em CSV; a importação de CSV é feita pela versão Web
  >
  > O Nordri não se conecta ao seu banco e não mostra saldo bancário: você registra, ele calcula. Sem anúncios.
  >
  > Seus dados são só seus: ficam isolados por conta e você pode excluí-la a qualquer momento pelo app.
- **Revisado em 11/12/2026** contra o app (mapa de telas e manifesto): todos os itens existem; a linha de exportar/importar foi corrigida (a exportação CSV existe no app, a importação só na Web). O texto só pode citar o que existe e está validado; revisar de novo se algo mudar.
- **Imagens prontas (11/12/2026), em `docs/loja_play/`:** `icone_512.png`, `grafico_destaque_1024x500.png` e 6 capturas de celular (`01`–`06`: Home, Lançamentos, Ferramentas e Relatórios no tema claro; Home e Lançamentos no escuro), 1110×2220 (proporção 2:1, o máximo aceito), sem a barra de status, feitas em build de release no emulador com conta e dados fictícios (Supabase local). A Home ficou com poucos elementos (sem cartões de atenção e "a receber") por causa dos dados de exemplo; refazer com mais dados se quiser uma captura mais cheia. **Imagem de referência antiga abaixo (requisitos):** ícone 512×512 PNG (gerar de `web/icons/Icon-512.png`), gráfico de recursos 1024×500, no mínimo 2 capturas de telefone (recomendado 4–8: Home, Lançamentos, Relatórios, Ferramentas, tema escuro e claro). Capturas feitas no emulador com **dados fictícios**, nunca de conta real.
- **Contato:** e-mail de suporte público (ex.: `contato@nordri.com.br`) e site.

### 3.3 Segurança dos dados (formulário "Data safety") — rascunho de respostas
| Pergunta | Resposta proposta |
|---|---|
| O app coleta dados? | Sim |
| Compartilha com terceiros? | Não para publicidade ou venda. Provedores que processam em nome do app (Supabase, Resend) são "prestadores de serviço", que normalmente não contam como compartilhamento (**confirmar** o enquadramento atual) |
| Tipos coletados | Informações pessoais: e-mail. Informações financeiras: outras informações financeiras (lançamentos, categorias). Identificadores do app/conta |
| Obrigatório ou opcional | Obrigatório (sem conta o app não funciona) |
| Finalidade | Funcionalidade do app, gerenciamento da conta |
| Criptografia em trânsito | Sim (HTTPS) |
| Usuário pode pedir exclusão | Sim: no app (Mais → Excluir conta) e pela página web de exclusão |
| Dados de localização, contatos, fotos, saúde | Não coleta |
| Anúncios | Não |
| Chamadas a outros serviços | A calculadora "À vista ou parcelado" busca a taxa pública (CDI/Selic) no Banco Central, sem enviar nenhum dado do usuário; não há SDK de anúncios, de análise (analytics) nem de relatório de falhas de terceiros no app (`pubspec.yaml` conferido em 11/12/2026) |

### 3.4 Declarações e formulários
- **URL da política de privacidade** (a pública da Web) e **URL de exclusão de conta** (obrigatória para apps com conta).
- **Classificação de conteúdo:** questionário (sem violência, jogo de azar, etc.; app utilitário). Resultado esperado: livre.
- **Público-alvo:** adultos (18+); não é voltado a crianças.
- **Anúncios:** "não contém".
- **Recursos financeiros (declaração de apps financeiros):** o app é de controle pessoal; **não** oferece empréstimo, não movimenta dinheiro, não é corretora nem faz aconselhamento. Marcar a opção que descreve "gestão financeira pessoal / ferramentas, sem serviços financeiros" (**confirmar** as opções atuais). As calculadoras são simulações educativas; manter os avisos já exibidos no app.
- **Permissões sensíveis (conferidas no manifesto em 11/12/2026: `INTERNET`, `USE_BIOMETRIC`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`):** nenhuma das usadas é restrita. `POST_NOTIFICATIONS` (alertas de vencimento) e `RECEIVE_BOOT_COMPLETED` (reagendar alertas após reiniciar) justificadas na ficha se pedido.
- **Acesso ao app para revisão:** conta de teste (e-mail e senha de uma conta **só para revisão**, com dados fictícios), informada no campo de instruções de acesso. O login por e-mail e senha serve; não precisa ser conta Google. Criar essa conta **na produção** na hora do envio (a conta usada nas capturas existe só no Supabase local).
- **Exportação de apps / assinatura do Play (Play App Signing):** aceitar; enviar o `.aab` assinado com a chave de upload.

### 3.5 Lista de conferência final
1. `build_release.ps1 -Environment producao -Target aab` com `key.properties` real; versão e `versionCode` corretos.
2. Teste interno: instalar pela loja, entrar com e-mail e Google, criar lançamento, sincronizar, excluir uma conta de teste.
3. Roteiro `docs/roteiro_sync_e2e.md` contra produção (grupo mínimo, com autorização).
4. Política e página de exclusão no ar e abrindo sem login.
5. Ficha, imagens, Data safety e classificação preenchidos.
6. Teste fechado cumprindo o prazo exigido; depois pedir produção.
7. Backup ativo com o primeiro ensaio de restauração feito (`docs/backup.md`).

## 4. O que precisa de você (responsável)
- Revisar o texto da política (D12; nome, contato e região já preenchidos em 05/12/2026; falta só a data, na publicação).
- Garantir que `contato@nordri.com.br` existe e recebe mensagens.
- Criar a conta de desenvolvedor da Google e verificar a identidade.
- Escolher as capturas de tela e revisar a descrição da loja.
- R6: consulta ao INPI feita pelo responsável em 05/12/2026: "Nordri" está livre. Nada a fazer.
