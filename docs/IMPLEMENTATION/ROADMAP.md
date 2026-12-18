# Roadmap de Implementação — Aethermoor

**Versão:** 1.3  
**Estado:** Plano de execução atualizado após as aprovações de persistência HP/MP (18/12/2026).

## Princípios

- Entregas pequenas, rastreáveis e testáveis.
- Servidor autoritativo para operações críticas.
- Multiplataforma desde o começo; não deixar controles móveis para o fim.
- Não codificar fórmulas ausentes por suposição.
- Registrar cada entrega e teste no repositório.
- Não declarar testes aprovados sem execução verificável.
- Merge de PR exige autorização explícita do usuário; nenhuma autorização implícita ou geral.

## Etapas

| Etapa | Escopo | Estado atual |
|---|---|---|
| 0 | Repositório, documentação-base e estrutura de projeto | IMPLEMENTED — PRs documentais #3 e #4 integradas |
| 1 | Fundação Roblox: bootstraps, configuração, serviços e registro de mapas | IMPLEMENTED + TESTED — PR #2 integrada; 10/10 testes Luau, CI e build Rojo aprovados; validação Studio registrada |
| 2 | Contrato de dados do personagem e persistência | IN_PROGRESS — fundação isolada na PR #9, identidade e slots implementados e testados em memória na PR #10; integração DataStore real pendente |
| 3 | Personagem, progressão, classes e atributos | BLOCKED por regras/formulas aprovadas |
| 4 | Combate, habilidades, inimigos e chefes | BLOCKED por especificação de combate |
| 5 | Inventário, itens e equipamentos | BLOCKED por contratos e regras |
| 6 | Mundo, interação, missões e recompensas | BLOCKED por escopo de conteúdo |
| 7 | Sprites, profissões, coleta e fabricação | BLOCKED por parâmetros e contratos |
| 8 | Economia e comércio | BLOCKED por regras econômicas |
| 9 | Multiplayer, grupos, instâncias e guildas | BLOCKED por regras de grupo |
| 10 | UI/UX e validação multiplataforma contínua | BACKLOG; protótipos dependem de contratos e escopo |
| 11 | Segurança, desempenho, testes integrados e aceitação | BACKLOG contínuo |
| 12 | Preparação de publicação, monitoramento e rollback | BACKLOG |

## Etapa 1 — resultado registrado

A Foundation 0.1 foi integrada à `main` pela PR #2. A entrega contém configuração compartilhada, registro dos sete mapas, bootstraps de servidor/cliente e ciclo de vida básico de jogador.

Evidências registradas:
- 10/10 testes Luau aprovados no Roblox Studio.
- GitHub Actions: suíte Luau e build Rojo aprovados no commit validado.
- Place salvo no Team Create, não publicado.
- Testes com múltiplos jogadores e saída usam sinais simulados; não houve teste live com múltiplos clientes.

A integração da Foundation não significa que persistência ou dados de personagem estejam implementados.

## Etapa 2 — contrato v0.2 (PR #5)

As decisões HP-01…HP-06 e MP-01…MP-05 foram aprovadas individualmente pelo usuário em 18/12/2026. O [Contrato de Persistência v0.2](../TECHNICAL/CHARACTER_DATA_PERSISTENCE_CONTRACT_0_2.md) consolida seu escopo, parâmetros operacionais iniciais, requisitos EXP-06/ATTR-08/INV-12/TRADE-11 e critérios de testes. O contrato 0.1 e a baseline complementar 0.1 são propostas históricas.

Ordem incremental:
1. Fundação: adaptador/mocks isolados, validação, envelope, lease/epoch, filas, erros, migrações e salvamento.
2. HUB, identidade e slots; um inicial e adicionais nos níveis 25/80, regras de existência/exclusão, opções masculina/feminina. Recálculo pelos personagens ativos e slot 3 independente do slot 2, conforme PR #10.
3. Progressão por curva segmentada, classes/especializações, atributos, inventário/equipamentos conforme seus contratos; referência territorial 65, não cap definitivo.
4. Economia e comércio: transações persistentes com reserva, decisão durável e recuperação idempotente; ativar somente após validar protocolo entre contas.
5. Demais domínios conforme escopo do MVP, preservando evolução independente dos Sprites e profissões, IDs territoriais e multiplataforma.

Pendências reais: campos/limites/defaults e migrações por domínio, catálogo/curva XP/nível máximo efetivo, personalização adicional, especificação de transações e testes, parâmetros operacionais calibrados, privacidade/retenção/publicação e textos integrais dos Documentos 12/13 (adendos autorizados, não substituição).

## Resultado incremental — PR #9 (18/12/2026)

- [Fundação isolada v0.2](PERSISTENCE_FOUNDATION_0_2.md) integrada à main pela PR #9. A suíte final de 39 casos passou no [GitHub Actions](https://github.com/foxcr4ft/GFRB/actions/runs/50361466376/job/155364335734) e no [Roblox Studio](PERSISTENCE_FOUNDATION_0_2.md#regressão-de-recuperação-de-resposta-incerta), com armazenamento fictício em memória. [Merge](https://github.com/foxcr4ft/GFRB/commit/11af6bc4e1f02374bf98df2f721735568e2aff61).
- [Identidade e slots](../TECHNICAL/CHARACTER_IDENTITY_AND_SLOTS_0_2.md) implementados na PR #10. A suíte isolada passou 55/55 no Roblox Studio, incluindo confirmação tardia e reconciliação de exclusão após expiração. UI do HUB, integração em DEV descartável e validação do ciclo de vida são etapas posteriores.

## Regra de avanço

A aprovação das direções HP e MP e o merge documental não equivalem a implementação, teste, validação de produção ou aprovação de todo o conteúdo de gameplay. São permitidos adaptadores e testes isolados de contratos definidos, sem gravar dados reais nem fixar comportamentos pendentes. A implementação persistente de cada domínio exige fonte, invariantes e critérios pertinentes resolvidos.
