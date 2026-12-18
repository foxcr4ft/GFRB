# Estado documental e rastreabilidade

**Versão:** 1.0 (baseline do repositório)

## 1. Auditorias concluídas

As auditorias documentais anteriores já foram realizadas no trabalho do projeto:

- Auditoria 1 — completude documental preliminar.
- Auditoria 2 — consistência e dependências entre documentos.
- Auditoria 3 — prontidão do projeto/MVP.

Não repetir essas auditorias como etapa de rotina. Retomar uma verificação somente se uma mudança concreta, regressão ou novo documento justificar.

## 2. Resultado consolidado

O projeto foi classificado como **PRONTIDÃO CONDICIONADA**, não como documentação pronta para implementação. O usuário posteriormente autorizou o início da programação.

A autorização para programar não elimina a necessidade de resolver pendências durante o desenvolvimento. Sistemas que dependem de fórmulas ou contratos ainda não definidos devem aguardar sua especificação, ou receber protótipos explicitamente identificados como provisórios.

## 3. Blocos de rastreabilidade

| Bloco | Tema | Registro |
|---|---|---|
| 1 | Identidade, mundo e progressão | Matriz temática v0.1; parcialmente consolidada |
| 2 | Classes, atributos, combate, habilidades, equipamentos e inventário | Matriz temática v0.1; parcialmente consolidada |
| 3 | Sprites, profissões, coleta, fabricação, aprimoramento e economia | Matriz temática v0.1; parcialmente consolidada |
| 4 | Missões, narrativa, multiplayer, guildas, eventos e social | Matriz temática v0.1; parcialmente consolidada |
| 5 | Interface, arquitetura, persistência, segurança, testes e operação | Matriz temática v0.1; parcialmente consolidada |
| 6 | MVP, dependências, ordem de implementação e pacote técnico | Proposta consolidada v0.1 |

## 4. Bloqueadores de prontidão conhecidos

- B-01 — escopo do MVP.
- B-02 — regras centrais e parâmetros.
- B-03 — arquitetura/persistência e contratos.
- B-04 — segurança.
- B-05 — testes e critérios de aceitação.
- B-06 — governança e operação.

Esses itens devem ser tratados dentro das etapas de implementação e especificação; não justificam repetir as auditorias já concluídas.

## 5. Limitações da baseline

Este repositório foi inicialmente vazio, contendo apenas README. Esta primeira carga registra regras, decisões, referências e estados conhecidos a partir do histórico consolidado do projeto. Ela não afirma conter a transcrição integral de todos os documentos aprovados.

Os textos integrais dos documentos devem ser adicionados quando forem disponibilizados/recuperados. Não reconstruir conteúdo ausente como se fosse original.

## 6. Controle de execução

Cada tarefa deve usar os estados:

- BACKLOG — ainda não iniciada.
- SPEC — especificação em elaboração.
- READY — dependências resolvidas e pronta.
- IN_PROGRESS — em desenvolvimento.
- IMPLEMENTED — código integrado, ainda sem validação completa.
- TESTED — testes executados e aprovados, com evidência.
- BLOCKED — depende de decisão, especificação ou correção.
- DEFERRED — planejada para etapa posterior.

Nunca usar IMPLEMENTED como sinônimo de TESTED.


## 7. Estado de execução — atualização 2026-11-23

- PR #2 — Foundation 0.1: MERGED; 10/10 testes Luau, GitHub Actions (testes e build Rojo) e validação Studio registrados.
- PR #3 — Document Recovery 0.1: MERGED.
- PR #4 — Aethermoor Development Protocol 0.1: MERGED.
- Etapa 2 — contrato de dados e persistência: SPEC IN PROGRESS.
- Proposta técnica 0.1 e Baseline Técnica Complementar 0.1 registradas na PR #5; ambas NÃO APROVADAS.
- A baseline cobre proposta de registro agregado por conta, chave derivada no servidor, payload mínimo candidato, UpdateAsync, lease/fencing token, salvamento, migração, falhas, limites oficiais e matriz de testes.
- DataStore: NÃO IMPLEMENTADO; nenhuma chamada real ao serviço foi adicionada.
- Decisões de produto registradas na proposta: até três personagens por conta; um slot inicial, segundo liberado no nível 25 e terceiro no nível 80; cada slot adicional permanece disponível enquanto existir um personagem criado nele, mesmo que o personagem que atingiu o marco seja excluído; se o próprio ocupante for excluído, o slot volta a ficar bloqueado imediatamente até novo marco de nível; criação inicial masculina/feminina por classe; HUB para criação/seleção/exclusão; exclusão permanente imediata após seleção e confirmação.
- Pendências de etapa 2: fluxo detalhado do HUB; personalização visual adicional; catálogo oficial de classes e semântica de nível; aprovação dos domínios persistentes do MVP; UX durante indisponibilidade prolongada; política de privacidade/retenção; confronto com os textos integrais dos Documentos 12 e 13, ainda não recuperados.

## 8. Atualização — 2026-12-18 — PR #5

- 11/11 soluções HP-01…06 e MP-01…05 APROVADAS (decisões de escopo/direção; parâmetros iniciais ajustáveis): [Contrato v0.2](../TECHNICAL/CHARACTER_DATA_PERSISTENCE_CONTRACT_0_2.md).
- Doc 04: 158 diretrizes recuperadas e aprovadas; texto integral não recuperado. Documentos 12/13 continuam aprovados sem texto integral; elaboração de adendos autorizada, detalhes futuros não automaticamente aprovados.
- Etapa 2: SPEC IN PROGRESS; domínio inicial, arquitetura híbrida, políticas de sessão/salvamento, HUB e proteção transacional especificados em baseline; campos candidatos e dependências explicitados.
- DataStore: NÃO IMPLEMENTADO, NÃO TESTADO; matriz de testes planejada, nenhum teste real alegado. Nenhum código ou dado de produção alterado.
- Seções anteriores são registros históricos datados. A versão vigente no escopo HP/MP é v0.2; ambas propostas 0.1 permanecem históricas. Não reabrir auditorias gerais. Merge documental autorizado expressamente pelo usuário.

## 9. Fundação de persistência 0.2 — 18/12/2026 — PR #9

- HP-03/HP-06/MP-01/02/03/05: núcleo isolado integrado à main pela PR #9 e verificado com fake UpdateAsync. [Merge](https://github.com/foxcr4ft/GFRB/commit/11af6bc4e1f02374bf98df2f721735568e2aff61). [Registro técnico](../IMPLEMENTATION/PERSISTENCE_FOUNDATION_0_2.md).
- TESTED (escopo **isolado**, commit `566918b62e6552b06059e8e99ec61b62e3d753d7`): [run 50326865220](https://github.com/foxcr4ft/GFRB/actions/runs/50326865220), 38/38 casos (28 novos + 10 anteriores), compilação Luau + build Rojo.
- TESTED (Roblox Studio, escopo **isolado**, commit `7b3a999e3c92f2ebe3afe040ab3d977f1ac999f9`): 38/38 em 18/12/2026, com dados fictícios e armazenamento em memória. Integração com DataStore real, carga e multicliente permanecem pendentes. [Evidência da execução](../IMPLEMENTATION/PERSISTENCE_FOUNDATION_0_2.md#4-evidências-de-teste).
- Etapa 2: IN_PROGRESS; nenhuma ligação ao bootstrap, acesso de produção ou uso de dados reais. Dados de gameplay, HUB/slots, transações distribuídas, migrações reais, teste de carga, integração descartável, shutdown coordenado e documentos 12/13 ainda pendentes conforme v0.2.
- Validação final da PR #9 com 39/39 no [GitHub Actions](https://github.com/foxcr4ft/GFRB/actions/runs/50361466376/job/155364335734) e no [Roblox Studio](../IMPLEMENTATION/PERSISTENCE_FOUNDATION_0_2.md#regressão-de-recuperação-de-resposta-incerta), com dados fictícios.

## 10. Identidade e slots de personagem — v0.2

- IMPLEMENTED + TESTED (escopo isolado, PR #10) — HP-01/03/06 e MP-02/04 detalhados no [contrato de identidade e slots](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md). Inclui disponibilidade, confirmação de mudanças críticas e recuperação por ID de operação.
- O slot adicional vazio reabre imediatamente se outro personagem ativo da conta já atingiu o marco. O slot 3 pode ser ocupado com o slot 2 vazio. Roblox Studio passou 55/55 com dados fictícios, incluindo confirmação tardia e reconciliação de exclusão após expiração. UI do HUB, ciclo de vida do jogador e integração de armazenamento permanecem pendentes.
