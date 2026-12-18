# Aethermoor — Fundação de persistência 0.2 (fatia isolada)
  
**Data:** 18/12/2026  
**PR:** [#9 — feat: isolated persistence foundation v0.2](https://github.com/foxcr4ft/GFRB/pull/9)  
**Branch:** `implementation/persistence-foundation-0.2`  
**Base:** `2def683fc3cb938594f70728708e92223a0e2fd4` (PR #5 mesclada)  
**Estado:** código implementado na branch e suíte isolada aprovada no GitHub Actions e no Roblox Studio. PR #9 aberta para revisão. Integração com o DataStore real pendente.  
**Contrato:** [v0.2](../TECHNICAL/CHARACTER_DATA_PERSISTENCE_CONTRACT_0_2.md) — HP-03/HP-06 e MP-01/MP-02/MP-03/MP-05; não promove outras pendências a aprovadas.

## 1. Escopo e isolamento

O núcleo é um conjunto de ModuleScripts server-only com dependências explícitas. Nenhum código em Bootstrap, PlayerLifecycleService, cliente, RemoteEvent, configurações de loja ou dados reais foi alterado. Não chama `game:GetService("DataStoreService")`, `GetDataStore`, nem habilita acesso a API do Studio. O armazenamento de teste é exclusivamente em memória; identificadores, relógio, servidor, perfil e schema de personagem usados nos testes são fictícios. A execução no Studio ocorreu em um place local e isolado.

## 2. Arquivos e APIs

| Arquivo | Responsabilidade |
|---|---|
| `src/ServerScriptService/Services/Persistence/Envelope.luau` | Validação estrutural e defensiva da versão, revisão, timestamps, proprietário, sessão, índice de personagens, limites e valores serializáveis. Copia apenas valores validados; migração explícita N→N+1 em cópia candidata. |
| `src/ServerScriptService/Services/Persistence/UpdateAdapter.luau` | Adaptador de objeto UpdateAsync injetado; diferencia confirmação, cancelamento e resultado desconhecido; preserva metadados/IDs existentes quando fornecidos. Classificador opcional somente para erros comprovadamente definitivos. |
| `src/ServerScriptService/Services/Persistence/SessionService.luau` | Serviço isolado: open, getState, getSnapshot, stagePayload, save, tick, close, beginShutdown. Serializa operações por conta, mantém snapshot confirmado e buffer validado, usa token/epoch, revisão esperada e lastOperationId para replay. |
| `tests/roblox/UnitTest/Cases/PersistenceFoundation_Test.luau` | 28 casos compartilhados e fake UpdateAsync determinístico, inclusive erro antes/depois de commit e callback repetido. |
| `tests/run.luau`, `tests/roblox/UnitTest/RunUnitTest.luau` | Runner Lune e runner Studio compartilhado (script de execução continua Disabled no projeto). |

O service requer adaptador, envelope e dependências injetadas (clock monotonicamente adequado em segundos, gerador de IDs únicos, espera, jobId, fonte aleatória e verificação de orçamento opcional). O relógio de teste não consulta serviços externos. Antes de wiring real, implementar/revisar fornecedores server-side, identificadores GUID, orçamento e integração do ciclo de vida.

## 3. Requisitos cobertos e limitações

| Requisito | Cobertura nesta fatia |
|---|---|
| HP-03, MP-02 | Envelope técnico v1 separado da versão documental 0.2; chave candidata u:<UserId>; revisão monotônica; aquisição/renovação/liberação condicional e epoch persistente mesmo após release. Bloqueio e fencing testados em memória. |
| MP-01 | Buffer/cache validado, agendamento acionável por tick, 60 s ±10 s e distribuição inicial, renovação mesmo limpa. Não há loop ativo no bootstrap. |
| MP-02 | Lease 180 s, margem de 30 s; perda/expiração/token ou revisão divergente bloqueiam alterações/gravações. |
| MP-03 | Até cinco tentativas/ciclo, backoff 1/2/4/8 s com jitter, orçamento injetado, novo ciclo não antes de 30 s; shutdown gate de 25 s e final save+release idempotente. Coordenação real PlayerRemoving/BindToClose, paralelismo limitado e saída no meio de carga são futuras integrações. Requisição em andamento não é cancelável pela janela interna; gate impede novas tentativas após prazo. |
| HP-06, MP-05 | Perfil vazio só a partir de ausência observada por operação atômica bem-sucedida; dados inválidos/versão futura falham fechado; estado degradado e bloqueio de mutações quando incerto/perdido. Recuperação de backup/RTBF/retenção e UX real ainda pendentes. |
| INV-12 / TRADE-11 | Proteções fundamentais de uma única chave contra replay/concorrência; NÃO implementa inventário, transações distribuídas, reservas, comércio ou deduplicação durável entre contas. |
| MP-04 / HP-01 / HP-02 | Suporte estrutural a índice com até três slots únicos; NÃO implementa elegibilidade 25/80, criação/exclusão/HUB, nível/XP ou classes. |

### Decisões técnicas provisórias, reversíveis

- Envelope inicial v1, `lastOperationId` técnico e epoch retido após liberação. Motivação: detectar commit com resposta perdida e impedir reaplicação enquanto as mutações da chave são serializadas. O identificador de última operação não é histórico completo nem protocolo de comércio; substituição por solução mais abrangente exige esquema/migração. Não reaproveitar IDs.
- Limites conservadores iniciais **somente técnicos para protótipo/mocks**: profundidade 16, até 4096 nós e estimativa superior de 64 KiB (inclui overhead; até seis bytes por byte de string). Não fixam capacidade de inventário ou limite de DataStore. Configuráveis no envelope; comparar com serialização real, orçamento e tamanhos representativos antes de qualquer uso em DataStore real.
- Política padrão do envelope rejeita personagens não vazios: somente índice/owner estrutural; teste injeta validador de `marker` fictício. Esta API não é criação de personagem; não expor `stagePayload`/snapshot técnico ao cliente, integrar serviço de domínio validado primeiro. getSnapshot retorna cópia do último envelope confirmado, não buffer de gameplay. Não há catálogo, defaults de classe, atributos ou outros campos oficiais inventados.
- Apenas versões explicitamente registradas são migráveis; o carregador v1 rejeita qualquer outra versão. Utilitário de migração demonstrado em schema sintético, não existe legacy real aprovado. Validar destino antes de salvar.
- Backoff com jitter até 25% da espera-base é ajuste operacional provisório; novo ciclo após intervalo de recuperação de 30 s. Erro ambíguo mantém a mesma operação até resolver; não cria outra sobre snapshot possivelmente antigo. Estado de falha/lost lease não implica recuperação automática ou retorno ao gameplay. Sem perda zero garantida.

## 4. Evidências de teste

- GitHub Actions [run 50326865220](https://github.com/foxcr4ft/GFRB/actions/runs/50326865220), job [155243981373](https://github.com/foxcr4ft/GFRB/actions/runs/50326865220/job/155243981373), commit `566918b62e6552b06059e8e99ec61b62e3d753d7`.
- Execução concluída **success**. Logs do job confirmam: `[SUMMARY] 38 run, 38 passed, 0 failed`; 28 testes novos de persistência + 10 da Foundation 0.1. Compilação sintática Luau (15 arquivos) e `rojo build default.project.json --output "$RUNNER_TEMP/Aethermoor.rbxlx"` concluíram com sucesso.
- Lune 0.11.1 e Rojo 7.7.1, instalados com verificação de SHA pelo workflow existente.
- Execução no Roblox Studio 0.751.0.7511587, 18/12/2026 às 18:21:48 UTC, commit `7b3a999e3c92f2ebe3afe040ab3d977f1ac999f9`. O console do servidor registrou `[SUMMARY] 38 run, 38 passed, 0 failed, 0.009s`. Passaram 28 testes de persistência e 10 de regressão (2 ProjectConfig, 3 MapRegistry e 5 PlayerLifecycle).
- A sessão ocorreu em um place local descartável (PlaceId e GameId iguais a 0), com 12 fontes conferidas contra o commit testado. O executor rodou no servidor em Play, com a execução automática do runner desativada e o Bootstrap fora do place. Os testes usaram apenas dados fictícios, armazenamento em memória e sinais de ciclo de vida simulados.
- Permanecem fora do escopo a análise estática completa de tipos, testes em dispositivo, DataStore real, carga e sessões multicliente.
- Cobertura: ausência vs falha; política padrão; isolamento entre contas, cache e cópias; agendamento limpo; dois proprietários, callback tardio, epoch/revisão, margem; respostas incertas e replay; limite de retries/orçamento/erros definitivos; metadados; versão/corrupção/owner; slots inválidos e duplicados; limites/ciclos/arrays; migração/rollback sintéticos; shutdown gate e release.
- Para repetir a validação de CI, faça o checkout do commit indicado acima e execute `lune run tests/run.luau` e `rojo build default.project.json --output Aethermoor.rbxlx` com as versões indicadas.
- Para repetir no Studio, monte um place local descartável com os ModuleScripts da suíte e suas dependências do commit indicado, mantendo o runner em `ServerStorage.UnitTest`. Mantenha o acesso às APIs desativado, o Bootstrap fora do place e a execução automática do runner desativada. Inicie Play e execute `require(game:GetService("ServerStorage").UnitTest.RunUnitTest)()` na barra de comandos do servidor.

### Regressão de recuperação de resposta incerta

O serviço mantém a operação pendente se uma tentativa anterior tiver resposta incerta e a tentativa seguinte for rejeitada antes de consultar o registro. Após o intervalo de recuperação, a reconciliação reutiliza o mesmo ID e confirma a aquisição já gravada sem avançar a revisão nem renovar a concessão.

- No Roblox Studio 0.751.0.7511598, em 18/12/2026, o novo caso reproduziu a falha antes da correção (38 aprovados e 1 falha, com `DEFINITIVE_ERROR` no lugar de `UNKNOWN_OPERATION`). Depois da correção, passaram os 29 casos de persistência e os 10 casos existentes. O console registrou `[SUMMARY] 39 run, 39 passed, 0 failed, 0.010s`.
- O runner foi executado no servidor em Play no mesmo place local descartável (PlaceId e GameId iguais a 0), com dados fictícios e armazenamento em memória. As fontes do módulo corrigido e do teste foram conferidas com o conteúdo desta revisão.

## 5. Próximos passos (não executados)

1. Revisar a PR e a evidência da suíte isolada no Studio. Verificar a integração dos módulos e avaliar um teste multicliente em uma experiência DEV descartável.
2. Especificar schema real de identidade/classes e regras pendentes de slot; integrar controlador HUB e PlayerLifecycle somente quando aprovados.
3. Definir adaptador de serviço real exclusivo de experiência DEV, checagem de budgets, JSONEncode real, gerador GUID, agendamento/cancelamento e coordenação de shutdown; testar em ambiente descartável com identificadores sintéticos. Não configurar loja de produção.
4. Delinear protocolo de transações entre chaves, rollback/backup/RTBF, retenção, monitoramento e validação de carga; não habilitar comércio antes da verificação dos requisitos.
5. Preservar pendências de produto/v0.2 (curva XP, catálogo, campos completos, cap real, personalização, documentos 12/13); não repetir auditorias gerais.

**Merge:** não executado; depende de autorização expressa do usuário.
