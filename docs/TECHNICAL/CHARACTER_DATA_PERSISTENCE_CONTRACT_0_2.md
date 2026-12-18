# Aethermoor — Contrato Técnico de Dados do Personagem e Persistência v0.2

**Data da consolidação:** 18/12/2026  
**Estado:** BASELINE DE ESPECIFICAÇÃO — decisões HP-01 a HP-06 e MP-01 a MP-05 aprovadas; parâmetros iniciais sujeitos a testes; dependências abertas explicitadas.  
**PR:** [#5](https://github.com/foxcr4ft/GFRB/pull/5) — entrega exclusivamente documental.  
**Origem:** revisão da PR #5 à luz dos 158 requisitos recuperados do Documento 04; propostas de alta e média prioridade aprovadas individualmente pelo usuário em conversa; autorização expressa posterior para registrar, commitar e mesclar.

## 1. Hierarquia e escopo

- [Contrato 0.1](CHARACTER_DATA_PERSISTENCE_CONTRACT_0_1.md) e [Baseline Complementar 0.1](CHARACTER_DATA_PERSISTENCE_TECHNICAL_BASELINE_0_1.md): preservados como propostas históricas, não promovidos integralmente a aprovados. Este adendo v0.2 prevalece no escopo das aprovações abaixo.
- [Documento 04 — excertos aprovados](../design/CHARACTER_PROGRESSION_APPROVED_EXCERPTS.md): 158 requisitos (EXP 8, ATTR 8, SKILL 12, GEAR 36, INV 15, TRADE 14, ECO 50, MAST 15), incorporados pela PR #8 em 14/12/2026; recuperação parcial, não documento integral.
- [Documento 01](../PROJECT_VISION_AND_IDENTITY_v1_0.md), [Documento 03](../world/WORLD_AND_EXPLORATION_v1_0.md), [Registro Oficial de Mapas](../world/MAP_REGISTRY.md), [Adendo de lore v0.4](../world/LORE_RECONCILIATION_APPROVED_v0_4.md), [Project Charter](../PROJECT_CHARTER.md), [Decision Register](../DECISIONS.md) e [Development Protocol](../DEVELOPMENT/DEVELOPMENT_PROTOCOL.md) preservam suas respectivas autoridades.
- O usuário aprovou HP-01…HP-06 e MP-01…MP-05 em separado. A lista DATA-01…DATA-12 da revisão preliminar não foi aprovada em bloco; somente o conteúdo confirmado por decisões anteriores ou pelas aprovações HP/MP é normativo. Propostas de detalhe permanecem candidatas.
- Não implementa DataStore nem aprova automaticamente fórmulas, catálogos, valores, limites de conteúdo, novos campos definitivos, regras econômicas ou mudança de família de classe. Não autoriza gravar dados reais por si só.

## 2. Registro de decisões (11/11)

Todas as decisões abaixo têm origem nas propostas e respostas expressas do usuário de 18/12/2026. Estado APROVADO = direção especificada, não código implementado ou testado.

| ID | Decisão aprovada | Rastreabilidade / consequência |
|---|---|---|
| HP-01 | Curva de XP segmentada, configurável; nível 65 como referência territorial de planejamento para sete territórios; limite efetivo condicionado ao conteúdo disponível; preservar slots 25/80 | EXP-01…08, MAST-01; progressão separada de Sprites; sem balanceamento definitivo |
| HP-02 | Modelo candidato de cinco famílias de classes e especializações independentes; nomes e balanceamento a refinar | DEC-006/007, SKILL-04/06; preservar progresso e troca gratuita de especializações desbloqueadas |
| HP-03 | Arquitetura híbrida, registro agregado por conta e registros separados para sistemas coletivos, domínios modulares | OPEN-015; versionamento, validação, isolamento de personagens, propriedade |
| HP-04 | Negociações persistentes com reservas, confirmações, recuperação e defesa contra duplicação | INV-10…13, TRADE-09…12, ECO-10; protocolo entre chaves antes de habilitar comércio |
| HP-05 | Elaborar adendos técnicos para Documentos 12 e 13 preservando aprovação histórica, em paralelo à recuperação dos textos originais | Seção 8; não reconstruir originais nem promover novos detalhes sem aprovação |
| HP-06 | Política de recuperação, privacidade, retenção limitada e exclusão segura | OPEN-015/016/019; restauração não pode ressuscitar personagem ou duplicar bens |
| MP-01 | Salvamento híbrido; ciclo inicial 60 s distribuído, gravações críticas prioritárias | Seção 6.1; parâmetros ajustáveis/testáveis |
| MP-02 | Bloqueio de sessão, renovação e proteção contra sessões concorrentes | Seção 6.2; lease inicial 180 s |
| MP-03 | Tentativas progressivas limitadas; encerramento coordenado | Seção 6.3; até cinco tentativas por ciclo e janela interna de 25 s |
| MP-04 | HUB de criação, seleção e exclusão imediata após confirmação; interface multiplataforma | Seção 4; preservar regras anteriores de slots |
| MP-05 | Estado seguro de carregamento/indisponibilidade, restrição de operações críticas, proteção de perfis existentes | Seção 6.4; referência inicial de espera de 30 s |

## 3. Progressão, classes e domínios (HP-01…03)

### 3.1 Progressão e território
- EXP-06: personagem, Sprite e profissões possuem evolução independente; nível de Sprite/profissão nunca libera slot de personagem. ECO-19 preserva proficiência individual. MAST-01 separa maestria do nível geral.
- O servidor concede XP e valida atributos/modificadores (ATTR-08), habilidades/efeitos (SKILL-12); nunca aceita resultados, níveis, saldos ou estatísticas derivados do cliente. ATTR-01 separa atributos principais, derivados e especiais. Persistir dados permanentes autoritativos; recalcular estatísticas derivadas de fontes legítimas.
- XP por combate, missões, exploração, masmorras, contribuição coletiva e eventos elegíveis, conforme contratos de recompensas; preservar EXP-01…08. Modelo de curva segmentada configurável. Campos candidatos: level, xpIntoLevel, progressionVersion. Nível e XP permanecem consistentes, inclusive em evolução de múltiplos níveis; migração de balanceamento não reduz níveis silenciosamente.
- Simulação ilustrativa da proposta (nível atual → XP necessário ao próximo): 1→100; 10→500; 18→900; 26→1500; 34→2200; 42→3000; 50→4200; 64→7000; 79→10500. **Não é tabela ou fórmula utilizável em produção**; recompensas, curva completa, tempo-alvo e limite efetivo ainda dependem de especificação/testes.
- Nível 25 está na faixa planejada de Starkrock (18–26, ID 3). Nível 80 está fora das faixas atuais; West Land (ID 7) tem faixa planejada 50–65, não prova de cap. Nível 65 é referência de planejamento da entrega dos sete mapas, não decisão de cap inicial. Se cap efetivo <80, o terceiro slot fica indisponível até existir progressão correspondente. Não reduzir marco, inventar regiões, exigir derrota de chefe ou tornar passagem territorial condição artificial de slot.
- Usar IDs permanentes 1…7; separar descoberta, acesso físico, progresso narrativo e acesso/elegibilidade ao conteúdo. Último ponto seguro e destino de retorno validados no servidor; nenhum dado de teleporte cliente é fonte de inventário, moeda ou progresso.

### 3.2 Classes
- Cinco famílias e troca gratuita de especializações desbloqueadas; guardar progresso por especialização, não sobrescrevê-lo na troca (SKILL-06). Família/classe têm ID estável distinto de nome visível; apresentação inicial masculina/feminina. Mudança completa de família não está aprovada.
- Catálogo candidato da proposta, **nomes não definitivos** (modelo de uma especialização funcional inicial por família, segunda após validação; total planejado de dez no modelo):
  - Bastião — Guardião / Vanguarda (defesa e proteção).
  - Duelista — Espadachim / Dançarino de Lâminas (dano físico e mobilidade).
  - Patrulheiro — Atirador / Rastreador (distância e controle).
  - Arcanista — Elementalista / Tecelão Arcano (dano mágico e controle).
  - Luminar — Restaurador / Protetor Astral (cura e suporte).
- Nomes, IDs oficiais, conteúdo e requisitos de desbloqueio, quantidade final jogável, fórmulas, habilidades e balanceamento continuam abertos; nenhum catálogo final ou classe nova foi implementado.

### 3.3 Domínios modulares e implementação incremental

A arquitetura aprovada suporta os domínios abaixo; a lista é um **modelo de organização e campos candidatos**, não um schema de produção completo nem aprovação de que cada sistema estará no primeiro lançamento.

| Domínio | Dados candidatos / invariantes | Fase de referência |
|---|---|---|
| Conta / identidade | UserId Roblox, índice de personagens, IDs estáveis, slot, classe/apresentação, versão; até 3 personagens | Fundação / HUB |
| Progressão | level, xpIntoLevel, progressionVersion; autoridade de servidor | Fundação / progressão |
| Atributos | pontos permanentes distribuídos/disponíveis; derivados calculados | Progressão |
| Especializações / habilidades | ativa, desbloqueadas, progresso por especialização, habilidades adquiridas/evolução | Progressão |
| Inventário / equipamento | instância única quando aplicável, quantidade, propriedade/localização, aprimoramentos, vinculação/origem, descarte/reciclagem confirmados | Inventário |
| Economia | saldos por moeda; criação distinta de transferência; valores não negativos | Economia |
| Mundo / missões / facções | IDs de mapa, descobertas, retorno seguro, objetivos, progresso, recompensas resgatadas e reputação quando especificada | Conteúdo |
| Sprites / profissões | identidade, evolução, equipamentos/habilidades independentes, proficiência/receitas, progresso produtivo, autoria conforme DEC-017 | Expansão conforme MVP |
| Forja da Alma / maestrias | estágios, componentes e progresso horizontal, preservando requisitos de design; acesso sem monetização | Conforme escopo aprovado |
| Comércio / guildas | transações, membros, permissões, armazém e histórico em contratos próprios | Sistemas coletivos |

Não presumir compartilhamento de inventário/saldo entre personagens; conta e armazenamento de guilda são domínios distintos (INV-07). GEAR-21 mantém ressalva de drops exclusivos; GEAR-10/INV-03/04/13/TRADE-05/06/DEC-016 exigem vinculação, identidade, origem e registros relevantes. GEAR-29 não introduzir XP de equipamento no lançamento. Os detalhes pendentes de escopo, campos, tipos, limites, defaults e migração de cada domínio devem ser aprovados ou explicitamente excluídos antes de uso real.

Campos iniciais candidatos para testes isolados: level inteiro positivo (1), xpIntoLevel inteiro não negativo (0), characterId GUID de servidor não reutilizável, slot inteiro 1…3 (primeiro = 1), classe/apresentação validadas, conta comprovadamente nova com coleção vazia, revision inicial 1. Valores de vida, mana, ouro, itens, atributos e Sprites NÃO são definidos por este adendo.

## 4. HUB e slots (MP-04)

O [contrato de identidade e slots v0.2](CHARACTER_IDENTITY_AND_SLOTS_0_2.md) detalha o índice por conta, as invariantes e os cenários de aceitação. As decisões pendentes da seção 4 continuam explícitas no detalhamento.

- Ao entrar, carregar e validar conta/bloqueio antes do HUB; apresentar slots ocupados, disponíveis ou bloqueados (níveis 25/80 visíveis). Controles utilizáveis por mouse/teclado, toque, tablet e gamepad; foco e confirmações acessíveis, sem depender de hover.
- Criação: escolher slot vazio elegível → classe → apresentação masculina/feminina → confirmar → servidor valida/cria de forma atômica → HUB após confirmação persistente. Seleção: servidor revalida personagem e sessão → entrar no mundo. Não é obrigatório persistir a seleção da sessão. Personalização avançada não decidida.
- Até 3 personagens por conta, slot 1 inicial, slot 2 a partir do nível 25 e slot 3 a partir do nível 80 do personagem. Se o personagem que abriu um slot é excluído enquanto nele existe outro personagem, esse slot ocupado continua válido; sem ocupante nem personagem elegível, o adicional é bloqueado. Não há direito permanente por nível atingido no passado. O v0.1 contém formulações divergentes sobre exclusão do próprio ocupante quando outro personagem ainda satisfaz o marco; a baseline candidata recalcula pelo estado atual e propõe slots independentes. Não tratar esse caso extremo como aprovação autônoma de DATA-09: explicitar/validar a interpretação antes de fixar o comportamento de produção.
- Exclusão: selecionar personagem, apresentar uma única confirmação com identidade, perdas e efeitos de slots; o servidor verifica propriedade, existência, identidade estável, autorização da sessão e revisão/estado esperado. Depois da confirmação válida, remover o personagem do estado ativo imediatamente, sem espera de 24h, restauração ou desistência. Resolver ou impedir operações comerciais incompatíveis antes de aceitar a confirmação final. Se a resposta da gravação for incerta, reconciliar pelo identificador da operação, não relatar sucesso antes de confirmação. Recalcular disponibilidade na mesma operação; não reutilizar o ID. Excluir personagem e excluir dados pessoais da conta são operações distintas.

## 5. Arquitetura híbrida e integridade de operações (HP-03/04)

### 5.1 Registros e autoridade
- Registro agregado por conta, chave derivada pelo servidor de UserId (padrão candidato u:<UserId>), com até três perfis isolados, índice e envelope versionado. Registros separados somente para sistemas compartilhados (guildas, transações; mercado conforme contrato próprio). Não aceitar chave ou payload autoritativo do cliente.
- Envelope técnico de referência: schemaVersion, revision monotônica, updatedAt do servidor, sessão (jobId, token, lockEpoch, expiresAt) e payload (ownerUserId, characters[characterId]). Identificadores imutáveis; validar unicidade de slot/propriedade. Nome de store, limite efetivo de payload e estratégia de divisão continuam parâmetros técnicos a validar.
- Serializar/validar tipos, tamanho, profundidade e limites antes de salvar; não truncar dados para caber. Medir perfis com três personagens; respeitar budgets de leitura/escrita e isolar DEV/teste de PROD em experiência/ambiente separado. Não acessar dados reais no Studio.
- Adotar UpdateAsync para operações por chave, validação de token/epoch e revisão, callbacks puros sem yield e efeitos externos; serializar fila por conta/chave e evitar snapshots desatualizados. Gerar IDs/timestamps necessários fora de callbacks reexecutáveis. Validar na leitura e pré-gravação, sem substituir perfil inválido por padrão. Não usar SetAsync para alterar estado concorrente.
- Migrações determinísticas e sequenciais em cópia candidata sob lease, validação e versão conhecida; falhar fechado em erro/versão futura, nunca rebaixar de modo destrutivo. Definir compatibilidade, backup/retenção e rollback que preservem exclusão, operações econômicas e identidade.

### 5.2 INV-12 e TRADE-11
Atualização de uma chave não fornece transação atômica entre duas contas. Antes de habilitar comércio, especificar e testar protocolo com identidade/transação persistente, reservas, decisão definitiva e recuperação idempotente:
1. Gerar ID único da operação, registrar participantes/identidade e versão da oferta; validar propriedade, item instanciado quando único, quantidades/saldos, capacidade, vínculo e elegibilidade.
2. Ambos confirmam a mesma versão; oferta alterada invalida confirmações (TRADE-09/10).
3. Reservar os bens persistentemente em cada registro, tornando-os indisponíveis a outras operações; manter histórico mínimo relevante e rastreabilidade (INV-13/TRADE-12).
4. Decidir de forma persistente e exclusiva concluir ou cancelar após verificar reservas. Antes de decisão de concluir, recuperar/cancelar seguindo estado persistido; impedir corrida entre cancelamento e decisão.
5. Após compromisso de concluir, aplicar transferências idempotentes (uma vez por ID) e reconciliar ambas as contas até a conclusão. Se houver interrupção depois da decisão definitiva de concluir, retomar até completar, não devolver indiscriminadamente. Não anunciar sucesso antes da confirmação dos registros envolvidos.
6. Tratar respostas incertas, concorrência, perda de sessão, desconexão e reinício; impedir negativos, duplicação, perda indevida ou reaplicação. Nunca eliminar marcadores necessários antes de garantir a reconciliação e janela de repetição segura.

Este é um requisito arquitetural aprovado, **não um algoritmo de transação distribuída validado**. O protocolo detalhado (estados, ordenação, coordenação, recuperação, retenção de operações) e testes de falhas em todos os pontos devem ser concluídos antes da ativação. Arsenal de guilda/mercado não pode contornar essa garantia.

## 6. Política operacional (MP-01…05)

Parâmetros iniciais aprovados para configuração e calibração, não limites imutáveis nem condições comprovadas de produção:

| Parâmetro | Referência inicial |
|---|---:|
| Autosave híbrido | 60 s |
| Jitter periódico | até ±10 s |
| Distribuição inicial | ao longo de 0…60 s |
| Lease | 180 s desde aquisição/renovação confirmada |
| Renovação | ciclo aproximado de 60 s |
| Margem local de segurança | 30 s antes da expiração |
| Tentativas por ciclo | até 5 (imediata, espera 1, 2, 4, 8 s + jitter) |
| Janela operacional interna de encerramento | até 25 s (BindToClose aguarda até 30 s na plataforma) |
| Espera inicial de recuperação de carga | referência de 30 s, tentativa manual respeitando limites |

### 6.1 MP-01 — Salvamento
- Cache autoritativo no servidor, estado sujo e coalescência. Atualizar XP comum, combate/coleta em memória; não gravar por cada monstro. Priorizar persistência em marcos 25/80, itens únicos relevantes, criação e exclusão; transações seguem seu protocolo durável. Salvamento final ao sair e no encerramento; confirmar persistência antes de relatar operações críticas como concluídas.
- Distribuir requisições, medir volume, tamanho, latência, throttling, budgets e falhas; configurar parâmetros sem migração do perfil, calibrar por testes. Coalescer renovação com autosave quando possível; perfis limpos ainda renovam o lease. Exemplo de dimensionamento de operações periódicas por minuto = contas simultâneas × 60 / intervalo em s; não inclui carga, saída, transações ou retries.

### 6.2 MP-02 — Sessão
- Somente uma sessão por conta. Aquisição, renovação e liberação condicionais no armazenamento; token/epoch gerados no servidor, epoch monotônico a cada aquisição; toda mutação persistente verifica propriedade, validade e revisão/estado. Não liberar lease de outra sessão. Expiração contada da última renovação confirmada.
- Se não for possível renovar com segurança, restringir mutações ao aproximar-se da margem; ao perder lease, bloquear imediatamente alterações e gravações da sessão antiga. Ignorar/reconciliar retornos atrasados; não permitir gravação antiga após troca de token/epoch.
- Salvar e liberar condicionalmente na mesma gravação final confirmada; se falhar, registrar e deixar expirar, não liberar à força deixando dados não confirmados.

### 6.3 MP-03 — Retry e encerramento
- pcall, backoff exponencial com jitter e orçamento; até cinco tentativas por ciclo para falhas transitórias, espera-base acumulada 15 s (exclui latência das requisições/jitter). Não repetir cegamente erro definitivo, perfil incompatível, sessão perdida ou mutação com resultado incerto. Verificar ID/estado e revisão da operação para distinguir erro de resposta de falha real.
- PlayerRemoving e BindToClose: bloquear novas mutações, consolidar, priorizar operações críticas, gravar e liberar condicionalmente em paralelo com concorrência controlada dentro da janela interna de até 25 s; limite de plataforma 30 s. Não reportar sucesso ou descartar pendências silenciosamente, nem prometer zero perda em pane. Coordenar ambos os hooks para não repetir salvamento final.
- Esses parâmetros serão validados sob carga, tamanhos próximos ao limite, concorrência, falhas parciais e shutdown; não significam teste executado.

### 6.4 MP-05 — Indisponibilidade
| Estado | Conduta |
|---|---|
| NOT_LOADED / LOADING | bloquear mutações e HUB ativo até carga/validação e aquisição de sessão |
| READY | autorizar gameplay conforme contrato |
| SAVE_PENDING / SAVING | coordenar operações, sem anunciar confirmação prematura |
| DEGRADED | preservar memória, restringir operações críticas e recuperar com limites; bloquear todas as mutações persistentes se propriedade não garantida |
| LOCK_LOST | bloquear alterações/gravações da sessão antiga imediatamente |
| FAILED | impedir gameplay persistente; oferecer nova tentativa controlada ou saída |
| CLOSING | impedir novas mutações e tentar salvamento final |

- Erro de leitura não significa ausência; perfil inicial somente após confirmação de inexistência. Falha prolongada: tela segura de indisponibilidade, referência de espera 30 s, botão de nova tentativa respeitando servidor e saída. Não criar perfil vazio ou deixar jogador operar sem persistência. Janela de espera é parâmetro de produto, não garantia de término da requisição.

## 7. Recuperação, privacidade e retenção (HP-06)

- Falha de leitura: não mutar, tentar controladamente. Falha transitória de escrita: preservar memória e recuperar/reconciliar. Perfil corrompido/incompatível: isolar, sinalizar sem sobrescrita automática. Concorrência: somente proprietário válido.
- Restaurar versões sob procedimento operacional validado, sem reintroduzir personagens excluídos, duplicar bens ou repetir recompensas. Versionamento nativo não é backup completo; reconfirmar limites/documentação Roblox antes da implementação. Exclusão de personagem não oferece fluxo de restauração no jogo nem promete apagamento instantâneo de históricos internos da plataforma.
- Dados ativos enquanto necessários e sujeitos a exclusão de conta; personagem excluído removido imediatamente do estado ativo. Diagnóstico técnico sem payload/PII desnecessária; 30 dias como referência inicial proposta de retenção de diagnóstico a validar. Operações comerciais não resolvidas preservadas até resolução segura; para as concluídas, apenas registros necessários à integridade, recuperação/auditoria, prazo de retenção a definir. Não descartar marcadores de reconciliação prematuramente.
- Minimizar dados pessoais: UserId e identificadores necessários; não coletar nome civil, CPF, endereço, telefone, e-mail, nascimento, segredos/credenciais. Planejar RTBF/modelos automatizados Roblox para chaves da conta e procedimento próprio para compartilhados (guildas/transações), histórico e cópias. Política de retenção/publicação e obrigações aplicáveis devem ser verificadas antes de publicação; não prometer conformidade abrangente sem validação.

## 8. HP-05 — Adendos dos Documentos 12/13

Escopo aprovado de elaboração em paralelo à recuperação direcionada, sem repetir auditorias gerais: Documento 12 (modularidade, autoridade servidor/cliente, comunicação, validações remotas, multiplataforma, sessão, organização Luau, desempenho e dependências); Documento 13 (perfis, versões/migração, concorrência, salvamento, integridade, economia, transações/antiduplicação, privacidade, exclusão e testes). Este v0.2 registra decisões aplicáveis; adendos detalhados posteriores devem ter proveniência e aprovação próprias. Os originais seguem APROVADOS — TEXTO INTEGRAL NÃO RECUPERADO. Não os substituir, inventar conteúdo ou alegar que o confronto integral ocorreu.

## 9. Pendências e critério de avanço

- OPEN-001/002/003/004/005…: escopo jogável inicial e cap efetivo, tabela/curva de XP/recompensas, oficiais IDs e catálogos, fórmulas/valores/defaults de gameplay, habilidades/atributos, equipamento/inventário, Sprites/profissões, economia/missões, maestria e limites por domínio. Personalização adicional e mudança de família não aprovadas.
- OPEN-015/016/017/018/019: contrato campo a campo/invariantes/migração de cada domínio antes de uso real; detalhe e verificação do protocolo de transações, política operacional de recuperação/backup/retenção/RTBF/publicação, medição de orçamento/perfil e parâmetros; textos integrais dos Docs 12/13 e confronto; esclarecer caso extremo de disponibilidade de slot descrito na seção 4.
- Implementação incremental: (1) adaptador, envelope, validação, sessões, falhas, mocks/testes isolados; (2) HUB/identidade e slots, progressão quando contratada; (3) inventário/equipamentos; (4) economia/comércio somente após protocolo verificado; (5) demais domínios conforme escopo. Não exigir design definitivo de sistemas futuros para desenvolver interfaces/testes independentes. Não gravar dados reais nem liberar sistemas críticos antes do contrato particular, validação e critérios de aceitação pertinentes.

## 10. Matriz mínima de testes (a executar, não executada)

| Grupo | Casos obrigatórios |
|---|---|
| Leitura e validação | inexistência vs erro; perfil corrompido, tipos/limites; versão futura; inicialização não confundir com READY; falha de carga sem perfil vazio |
| Perfis/slots | nível 24/25/26 e 79/80/81 sintéticos; criação simultânea, limite 3, propriedade; excluir liberador com adicional vazio/ocupado; excluir ocupante com/sem outro elegível, esclarecer caso pendente; slot independente como caso candidato; exclusão imediata/resultado incerto; não reutilizar ID |
| Progressão | personagem vs Sprite/profissão independentes, multi-level, migração sem perda, especializações preservadas, atributos/efeitos cliente inválidos e validação servidor |
| Inventário/economia | identidade, origem/vínculo, propriedade, transferências inválidas, saldo não negativo, duplicação/retry e confirmação adequada |
| Comércio | oferta alterada, confirmações, reservas, interrupção antes/depois da decisão; falha entre gravações, recuperação idempotente, reconexão, disputa com exclusão, conservação bens/moedas e histórico |
| Concorrência e salvamento | duas sessões, epoch antigo, lease expirado, renovação de perfil limpo, autosave/jitter, budgets/throttling e fila, retry/resultado incerto, PlayerRemoving/BindToClose, timeout e perda do lease |
| Migração/recuperação | falha no meio, versão desconhecida, rollback não ressuscitar excluídos nem itens transferidos, validação de tamanho e limites, isolamento DEV/PROD, exclusão/RTBF |
| Mundo / plataformas | IDs canônicos, retorno seguro, transferência/reconexão entre servidores, HUB/controle/avisos em PC, celular, tablet e console; sessão real com múltiplos clientes em ambiente de teste |

Testar em mocks e adaptadores isolados; depois integração de DataStore em experiência descartável e sessão real Studio/Roblox. Nenhum teste de persistência foi executado nesta entrega; nenhuma chamada real ou código foi adicionado.

## 11. Referências técnicas oficiais
- [Data stores](https://create.roblox.com/docs/cloud-services/data-stores)
- [Boas práticas](https://create.roblox.com/docs/cloud-services/data-stores/best-practices)
- [Limites e erros](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)
- [Dados e compras / session locking](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing)
- [DataModel / BindToClose](https://create.roblox.com/docs/reference/engine/classes/DataModel)
- [Versionamento e cache](https://create.roblox.com/docs/cloud-services/data-stores/versioning-listing-and-caching)
- [RTBF](https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten) e [webhooks de exclusão](https://create.roblox.com/docs/cloud/webhooks/automate-right-to-erasure)

**Situação de entrega:** decisões HP/MP aprovadas; contrato v0.2 documental; DataStore não implementado nem testado; etapa 2 em especificação incremental, dependências reais preservadas; merge documental expressamente autorizado, sem autorização automática de publicação ou gravação de perfis reais.
