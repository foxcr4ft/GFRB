# Implementation Log

## Baseline documental — 2026-11-21

### Repositório
- Repositório: https://github.com/foxcr4ft/GFRB
- Branch documental: `docs/project-baseline` (merge confirmado pelo usuário).
- Conteúdo: Project Charter, Decision Register, Map Registry, estado de auditorias/rastreabilidade e roadmap.

### Observação de integridade documental
A baseline é uma consolidação a partir do histórico disponível. Ela não afirma conter a transcrição integral de todos os documentos aprovados. Textos integrais serão incorporados quando recuperados, mantendo versão e natureza (original ou reconstrução editorial).

## Foundation 0.1 — 2026-11-21

### Branch
`implementation/foundation-0.1`

### Arquivos adicionados
- `src/ReplicatedStorage/Shared/ProjectConfig.luau`
- `src/ReplicatedStorage/Shared/MapRegistry.luau`
- `src/ServerScriptService/Services/PlayerLifecycleService.luau`
- `src/ServerScriptService/Bootstrap.server.luau`
- `src/StarterPlayer/StarterPlayerScripts/ClientBootstrap.client.luau`
- `default.project.json`
- `tests/manual/FOUNDATION_0_1.md`
- `docs/IMPLEMENTATION/FOUNDATION_0_1.md`

### Implementado
- Configuração compartilhada e imutável.
- Registro dos sete mapas com IDs permanentes e nomes oficiais.
- Bootstrap de servidor e cliente.
- Serviço mínimo de ciclo de vida do jogador.
- Verificação do número e continuidade dos IDs de mapa no cliente.
- Mapeamento de projeto Rojo.

### Testes e evidências
- Arquivos gravados na branch do GitHub: confirmado.
- Execução em Roblox Studio: NÃO EXECUTADA.
- Testes Luau automatizados: NÃO EXECUTADOS.
- Roteiro manual de aceitação criado em `tests/manual/FOUNDATION_0_1.md`.

### Limitações conhecidas
- Nenhuma persistência de dados nesta entrega.
- `SessionInitialized` significa apenas que o hook básico de sessão executou; não indica dados carregados.
- Não inclui criação de personagem, classes, progressão, combate, inventário, Sprites, missões, economia ou UI.

### Próximas ações
1. Revisar e integrar esta branch.
2. Executar roteiro manual no Roblox Studio e registrar evidências.
3. Recuperar/incorporar documentos integrais aprovados que ainda não constam no repositório.
4. Fechar contrato de dados do personagem e persistência antes de implementar DataStore.


## Foundation 0.1 — revalidação — 2026-11-23

- Corrigida a idempotência por jogador em PlayerLifecycleService, incluindo a corrida entre conexão do evento e enumeração inicial.
- Adicionados casos automatizados Luau compartilhados entre runner do Studio e Lune/CI: 10 passaram no Studio; workflow do GitHub Actions executou os testes e o build Rojo com sucesso.
- Studio: place Lua Etérea! (89394300657763), versão 0.748.0.7481526; place salvo no Team Create como versão 4, não publicado.
- Ressalva: os testes de remoção e jogadores múltiplos usam sinais/jogadores simulados; não foi executada uma sessão live com múltiplos clientes.
- Checklist e relatório atualizados. PR #2 permanece aberta e em draft, sem merge.


## Integração das PRs e início da etapa 2 — 2026-11-23

- PR #2 — Foundation 0.1: integrada à `main`; bootstrap, registro de mapas e ciclo básico de jogador validados.
- PR #3 — recuperação documental: integrada à `main`; preserva proveniência e limites da recuperação.
- PR #4 — Aethermoor Development Protocol: integrada à `main`; autonomia técnica com merge reservado ao usuário.
- Próxima etapa: contrato técnico de dados do personagem e persistência, antes de qualquer DataStore.
- Criada a proposta `docs/TECHNICAL/CHARACTER_DATA_PERSISTENCE_CONTRACT_0_1.md`, ainda não aprovada. DataStore não implementado.
- Atualizados roadmap, README e estado da Foundation para refletir as integrações reais.


## PR #5 — complementação da proposta de persistência — 2026-11-23

- Criado `docs/TECHNICAL/CHARACTER_DATA_PERSISTENCE_TECHNICAL_BASELINE_0_1.md` como proposta técnica complementar, sem substituir documentos aprovados.
- Registrada arquitetura candidata de registro agregado por conta (até três personagens), chave derivada no servidor, operações atômicas com `UpdateAsync()`, bloqueio de sessão com token/epoch, payload mínimo candidato, validação de tamanho, ambientes separados, salvamento, migração, falhas e matriz de testes.
- Regras de slot 1/2/3 e exclusão permanente imediata foram preservadas; disponibilidade de slots é derivada dos personagens existentes e seus níveis.
- Consultadas referências oficiais do Roblox Creator Hub para limites de DataStore, `UpdateAsync()`, budgets, acesso de Studio, session locking e `BindToClose()`.
- Pendências de produto/documentação preservadas: fluxo detalhado do HUB, personalização visual adicional, catálogo de classes e semântica de nível, domínios finais do MVP, experiência em indisponibilidade, política de privacidade/retenção e textos integrais dos Documentos 12/13.
- Nenhum código DataStore ou teste de persistência foi implementado/executado. PR #5 continua draft e não mesclada; merge reservado ao usuário.

## PR #5 — consolidação do contrato v0.2 — 2026-12-18

- Fonte: revisão dirigida à PR #5 com as 158 diretrizes recuperadas do Documento 04 na PR #8; decisões explícitas HP-01…HP-06 e MP-01…MP-05, seguidas de autorização de commit e merge pelo usuário.
- Criado `docs/TECHNICAL/CHARACTER_DATA_PERSISTENCE_CONTRACT_0_2.md`: 11 decisões aprovadas, arquitetura híbrida, progressão e slots, domínios candidatos, transações, política de salvamento/sessão/recuperação, HUB, privacidade, adendos 12/13 e matriz de testes. Catálogo de classes, curva ilustrativa, nível 65 e defaults candidatos não foram promovidos a balanceamento definitivo/cap efetivo/schema final.
- Atualizados README, roadmap, status, Decision Register e avisos nas duas propostas 0.1 para apontar à versão atual sem reescrever as decisões anteriores. Catálogo de documentos recuperados e arquivos de lore/registro territorial preservados.
- Verificações documentais: IDs HP/MP e valores operacionais conferidos contra aprovações; referências, escopo e pendências revisados. Não houve alteração de código, acesso real ao DataStore, teste de persistência Luau/Studio ou publicação. Não declarar etapa 2 IMPLEMENTED/TESTED.
- Limitações: Doc 04 parcial; Docs 12/13 sem texto integral; protocolo transacional detalhado, campos de gameplay, cap efetivo, calibração dos parâmetros, retenção/publicação e casos extremos de slots ainda dependem de especificação e validação. Merge desta PR documental expressamente autorizado; não é autorização geral para merges futuros ou gravação de dados reais.

## Fundação de persistência 0.2 — PR #9 — 2026-12-18

- Branch `implementation/persistence-foundation-0.2` baseada no merge da PR #5; entrega incremental autorizada pelo usuário, **sem dados reais**. Detalhes, decisões provisórias e comandos em [registro da fundação de persistência 0.2](PERSISTENCE_FOUNDATION_0_2.md).
- Adicionados Envelope, UpdateAdapter e SessionService server-only, 28 casos sintéticos e integração aos runners existentes. Validação estrutural, versionamento, lease/fencing, retry/replay, buffer, renovação, fechamento e gate de shutdown isolados; sem wiring real no bootstrap.
- Evidência: [GitHub Actions run 50326865220](https://github.com/foxcr4ft/GFRB/actions/runs/50326865220), commit `566918b62e6552b06059e8e99ec61b62e3d753d7` — 38/38 testes, 28 novos + 10 de regressão, compilação Luau e build Rojo aprovados.
- Validação local em Roblox Studio 0.751.0.7511587, 18/12/2026 às 18:21:48 UTC, commit `7b3a999e3c92f2ebe3afe040ab3d977f1ac999f9`. O console registrou `[SUMMARY] 38 run, 38 passed, 0 failed, 0.009s`. A suíte usou dados fictícios e armazenamento em memória. [Método e escopo da validação](PERSISTENCE_FOUNDATION_0_2.md#4-evidências-de-teste).
- Limites técnicos/lastOperationId são provisórios; não define schema de gameplay, slots/HUB ou comércio. Integração segura em experiência descartável, adendos/pendências v0.2 e calibração permanecem. PR #9 aberta; merge reservado ao usuário.

### Correção de reconciliação na PR #9 — 2026-12-18

- O serviço mantém a operação pendente se uma tentativa anterior tiver resposta incerta e a tentativa seguinte for rejeitada antes de consultar o registro. Após o intervalo de recuperação, a reconciliação reutiliza o mesmo ID e confirma a aquisição já gravada sem avançar a revisão nem renovar a concessão.
- Validação no Roblox Studio com dados fictícios. Antes da correção, o novo caso falhou como esperado. Após a correção, o console registrou `[SUMMARY] 39 run, 39 passed, 0 failed, 0.010s`. [Detalhes da regressão](PERSISTENCE_FOUNDATION_0_2.md#regressão-de-recuperação-de-resposta-incerta).

## Identidade e slots de personagem v0.2 — 18/12/2026

- [Contrato de identidade e slots](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md) documenta o agregado por conta, identidade estável, estados dos três slots e operações do HUB sob revisão e sessão válidas.
- Registradas a divergência após excluir o ocupante adicional e a proposta de independência dos slots. Os critérios de aceitação cobrem esses casos com dados fictícios, sem fixar a política final.
- Entrega documental. Nenhum código executável alterado e nenhuma execução nova em Studio ou CI alegada para esta etapa.

### Implementação isolada da PR #10

- Decisões confirmadas pelo usuário em 18/12/2026. O slot adicional vazio reabre imediatamente se outro personagem ativo da conta já atingiu o marco. O slot 3 pode ser ocupado com o slot 2 vazio.
- Adicionados CharacterSlots e recibos para mudanças críticas via SessionService. Os runners Lune e Studio compartilham os novos casos.
- Roblox Studio 0.751.0.7511598, servidor em Play de um place descartável (PlaceId e GameId 0), com 14 novos casos e dados fictícios. O console registrou `[SUMMARY] 53 run, 53 passed, 0 failed, 0.024s`. [Escopo da implementação](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md#6-interface-isolada-e-evidência).

### Regressão de recibo tardio na PR #10

- Uma confirmação tardia de uma mutação crítica pode concluir o recibo quando o ID da operação, a revisão, o token e o epoch correspondem à gravação. Se a concessão já expirou, a sessão fica em `LOCK_LOST`, sem liberar leitura ou novas mutações.
- No Studio, o novo caso falhou antes da correção e passou depois. Suíte local com dados fictícios: `[SUMMARY] 54 run, 54 passed, 0 failed, 0.017s`. [Evidência e cenário](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md#confirmação-tardia-de-exclusão).

### Reconciliação de exclusão após expiração na PR #10

- Na reconciliação de uma mutação crítica, o adaptador cancela a atualização ao encontrar a gravação anterior com o mesmo ID de operação, revisão esperada, token e epoch. O recibo confirma o registro observado sem regravar. Se a concessão venceu, a sessão continua bloqueada em `LOCK_LOST`.
- No Roblox Studio, o novo caso falhou antes da correção e passou depois. Suíte local com dados fictícios: `[SUMMARY] 55 run, 55 passed, 0 failed, 0.017s`. [Cenário e evidência](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md#resposta-perdida-e-reconciliação-após-expiração).

### Recibo indeterminado após troca de sessão na PR #10

- Se uma mutação crítica teve resposta incerta e outra sessão assumiu a conta, o recibo passa a `INDETERMINATE` quando a revisão posterior já não permite determinar se a operação anterior foi gravada. A sessão antiga fica em `LOCK_LOST`, e o recibo terminal não faz novas tentativas nem altera o registro atual.
- No Studio, a regressão falhou antes da correção e passou depois. Suíte local com dados fictícios: `[SUMMARY] 56 run, 56 passed, 0 failed, 0.022s`. [Cenário e evidência](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md#resultado-indeterminado-após-troca-de-sessão).
