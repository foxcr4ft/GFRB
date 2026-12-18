# Aethermoor — Contrato de identidade e slots de personagem v0.2

**Estado** — Implementação isolada validada no Roblox Studio na PR #10. As decisões de produto da seção 5 foram confirmadas em 18/12/2026.

**Fontes** — [Contrato de persistência v0.2](CHARACTER_DATA_PERSISTENCE_CONTRACT_0_2.md), em especial HP-01, HP-03, HP-06, MP-02, MP-04 e as seções 3, 4 e 6. A [fundação isolada](../IMPLEMENTATION/PERSISTENCE_FOUNDATION_0_2.md) fornece o envelope e a sessão. As duas propostas 0.1 são referências históricas para o conflito descrito abaixo.

## 1. Identidade e invariantes

| Campo ou conceito | Contrato |
| --- | --- |
| `ownerUserId` | Identificador estável da conta Roblox. O serviço obtém o valor da sessão autenticada no servidor. Nos testes isolados, a identidade vem de uma dependência fictícia. O cliente informa apenas o alvo da ação, e o servidor resolve o proprietário. |
| `characterId` | Identificador opaco, imutável e único por personagem, atribuído no servidor ao preparar a criação. A exclusão ou reutilização de um slot jamais reaproveita a identidade anterior. O gerador da implementação isolada é injetado. GUID de servidor é a opção técnica candidata para a integração futura. |
| `slotIndex` | Inteiro entre 1 e 3, único entre os personagens ativos da conta. Cada personagem permanece associado ao seu slot durante o ciclo de vida descrito neste contrato. |
| Nível de personagem | Inteiro positivo da progressão autoritativa do próprio personagem. A regra de slots recebe esse valor do servidor. Nível de Sprite ou profissão fica fora do cálculo. Caminho definitivo do nível no schema, XP, curva e cap efetivo pertencem ao contrato de progressão. |
| Classe e apresentação | A criação informa a classe e a apresentação masculina ou feminina prevista no HUB. Um catálogo injetado valida a combinação no servidor. O catálogo oficial e a personalização adicional permanecem pendentes. |
| `revision` e sessão | São metadados do envelope por conta. Uma mutação só pode ser confirmada sob a sessão proprietária, com lease válido, epoch e revisão esperada. O cliente nunca escolhe a chave de armazenamento. |

O agregado por conta usa a forma existente `payload.ownerUserId` e `payload.characters[characterId]`. A chave do mapa é a identidade do personagem. O slot é um atributo da entrada. O serviço deriva a lista de três slots a partir do agregado validado. O limite é de três entradas ativas e cada personagem tem estado de gameplay próprio. Na primeira aquisição confirmada de uma conta comprovadamente nova, o índice está vazio. Falha de leitura, propriedade divergente, schema inválido ou versão incompatível bloqueiam o HUB e as mutações.

Ao repetir uma operação de criação, o servidor reutiliza o mesmo ID de operação e o mesmo `characterId` preparado. Um novo personagem no mesmo slot recebe um novo ID. Detectar colisão com um personagem ativo deve rejeitar o candidato sem sobrescrever a entrada. A garantia de que exclusões sobrevivem a restaurações e migrações pertence ao procedimento de recuperação da HP-06 e deve ser verificada antes de integração.

## 2. Estados dos três slots

Os estados públicos do HUB são **ocupado**, **disponível** e **bloqueado**. A situação de carregamento ou indisponibilidade da conta é um estado do HUB. A disponibilidade só é apresentada quando o servidor tem um perfil válido e uma sessão autorizada.

| Slot | Ocupado | Vazio |
| --- | --- | --- |
| 1 | Continua selecionável sob sessão válida. | Disponível. É o único disponível numa conta nova. |
| 2 | O ocupante permanece selecionável mesmo após a exclusão do personagem que liberou esse slot. | Marco de nível 25 ou superior. Sem personagem ativo elegível, fica bloqueado. Se outro personagem ativo já cumprir o marco, o slot reabre imediatamente após a exclusão do ocupante. |
| 3 | O ocupante permanece selecionável mesmo após a exclusão do personagem que liberou esse slot. | Marco de nível 80 ou superior. Sem personagem ativo elegível, fica bloqueado. Se outro personagem ativo já cumprir o marco, o slot reabre imediatamente após a exclusão do ocupante. O slot 2 pode estar vazio. |

O cálculo usa o nível de personagens ativos da mesma conta. Cruzar um marco habilita a criação elegível durante o fluxo aprovado, sem conceder um direito permanente por ter atingido o nível no passado. Cap efetivo abaixo de 80 mantém a liberação do terceiro slot indisponível enquanto não houver progressão correspondente. Não há requisito de região ou chefe. Uma mudança de elegibilidade por progressão deve ser confirmada antes de o HUB oferecer criação com base no novo nível.

## 3. Operações do HUB

1. **Listar.** Após a aquisição e a validação da conta, o servidor devolve os três estados em ordem de slot e apenas os campos de apresentação necessários. Nos slots bloqueados por nível, apresenta o marco correspondente.
2. **Criar.** Receber slot, classe e apresentação. O servidor verifica sessão, revisão, posição vazia, elegibilidade e catálogo. Prepara um ID estável e confirma a inserção no agregado em uma só operação. Só então o HUB mostra a criação concluída.
3. **Selecionar.** Resolver o ID dentro da conta autenticada, revalidar a existência e a sessão e vincular a seleção à sessão atual antes de entrar no mundo. A seleção da sessão pode ficar em memória.
4. **Excluir.** Exibir uma única confirmação com identidade do personagem, perdas e efeitos conhecidos nos slots. Confirmada a ação, o servidor revalida propriedade, ID, revisão/estado e sessão. Perfil alterado ou ocupante substituído após a confirmação exige revalidação e impede que uma ação antiga exclua o substituto. Impedir a exclusão enquanto houver operação comercial incompatível sem resolução. Remover o personagem do índice ativo e recalcular disponibilidade na mesma operação, sem espera de 24 horas nem fluxo de restauração no HUB.
5. **Reconciliar.** Criação e exclusão são operações críticas. O HUB só comunica sucesso após confirmação. Em caso de resposta perdida, manter o ID e reconciliar a mesma operação antes de aceitar uma mutação concorrente. A reconciliação preserva a identidade criada e evita reaplicar a exclusão. O controle de revisão e lease impede que uma sessão antiga confirme mudanças após perder a sessão.

A unidade de mudança é o agregado da conta. Uma intenção ainda não confirmada pode existir no servidor durante a reconciliação, mas o HUB usa o último resultado confirmado para comunicar criação ou exclusão concluída.

## 4. Critérios de aceitação em memória

| Cenário | Resultado esperado |
| --- | --- |
| Conta nova, erro de carga e registro inválido | Conta nova com índice vazio e apenas slot 1 disponível. Erro ou corrupção bloqueiam as ações e preservam o registro original. |
| Identidade, propriedade e integridade | ID de outra conta e ID antigo de ocupante são rejeitados. Slots repetidos, fora de 1–3 ou quarto personagem invalidam o candidato. Recriar no mesmo slot gera outro ID. |
| Limiares de nível | 24 não abre o slot 2 e 25/26 abrem em estado inicial aplicável. 79 não abre o slot 3 e 80/81 abrem em estado inicial aplicável. O slot 3 aceita criação com o slot 2 vazio. Nível de Sprite e profissão não altera o resultado. |
| Exclusão de quem liberou o slot | Slot adicional ocupado continua selecionável. Se estiver vazio e não sobrar personagem elegível, fica bloqueado. |
| Exclusão do ocupante adicional | Sem outro personagem elegível, bloqueia. Com outro já elegível, reabre imediatamente. |
| Criação simultânea e exclusão desatualizada | Duas criações disputando o mesmo slot resultam em uma única ocupação. Uma exclusão com revisão ou ID anterior não remove o novo ocupante. |
| Resposta perdida e perda de sessão | Reconciliar o mesmo ID sem duplicar criação ou reaplicar exclusão. Uma sessão antiga não confirma uma mutação após perder o lease. |

## 5. Decisões de produto aprovadas

Em 18/12/2026, o usuário confirmou as duas regras na conversa da PR #10.

1. O slot adicional vazio reabre imediatamente se outro personagem ativo já atingiu o nível exigido. O cálculo usa o estado atual, sem exigir um novo marco. Essa decisão resolve a divergência das propostas 0.1.
2. A elegibilidade dos slots adicionais é independente. O slot 3 pode ser ocupado com o slot 2 vazio. A posição de personagens existentes é preservada.

## 6. Interface isolada e evidência

- `CharacterSlots.characterPolicy(isAppearanceAllowed)` é injetada no envelope. O registro isolado guarda `slotIndex`, `classId`, `presentation` (`Masculine` ou `Feminine`) e `level`. O nível inicial 1 é o valor técnico candidato usado nesta fatia. O servidor fornece catálogo, predicado de exclusão e alocador de IDs. O alocador deve emitir IDs globalmente únicos, inclusive após exclusão.
- `list`, `select` e `previewDelete` usam o agregado confirmado. A seleção só resolve enquanto o personagem existir sob a mesma sessão e epoch. A prévia de exclusão devolve personagem, revisão e disponibilidade resultante. O predicado de exclusão bloqueia ações incompatíveis.
- `create` e `delete` recebem a revisão exibida e devolvem um recibo de `SessionService.commitPayload` quando a operação é aceita. `status()` indica `PENDING`, `CONFIRMED`, `REJECTED` ou `INDETERMINATE`. `retry()` reconcilia a mesma operação e respeita a janela de recuperação. Tick e fechamento também podem reconciliar esse recibo. Mudanças já preparadas para autosave precisam ser confirmadas antes de uma mutação crítica.
- Roblox Studio 0.751.0.7511598, servidor em Play de um place descartável (PlaceId e GameId 0), com 14 novos casos e dados fictícios. O console registrou `[SUMMARY] 53 run, 53 passed, 0 failed, 0.024s`. O Bootstrap estava ausente e o runner automático desativado. O runner foi invocado no servidor.
- A UI do HUB, o vínculo ao ciclo de vida do jogador, o catálogo oficial, as migrações e a validação de integração em DEV são entregas posteriores.

### Confirmação tardia de exclusão

Uma confirmação tardia de uma mutação crítica pode concluir o recibo quando o ID da operação, a revisão, o token e o epoch correspondem à gravação. Se a concessão já expirou, a sessão fica em `LOCK_LOST`, sem liberar leitura ou novas mutações.

O teste atrasou a resposta do armazenamento em memória até a expiração da sessão, depois de gravar a exclusão. Antes da correção, o recibo retornou `REJECTED` (53 aprovados e 1 falha). Depois, retornou `CONFIRMED`, a sessão antiga permaneceu bloqueada e uma nova sessão mostrou o slot adicional disponível. Roblox Studio 0.751.0.7511598, no servidor de um place local e com dados fictícios, registrou `[SUMMARY] 54 run, 54 passed, 0 failed, 0.017s`.

### Resposta perdida e reconciliação após expiração

Na reconciliação de uma mutação crítica, o adaptador cancela a atualização ao encontrar a gravação anterior com o mesmo ID de operação, revisão esperada, token e epoch. O recibo confirma o registro observado sem regravar. Se a concessão venceu, a sessão continua bloqueada em `LOCK_LOST`.

A regressão gravou a exclusão em memória, perdeu a resposta, avançou o relógio fictício além da concessão e tentou reconciliar. Antes da correção, o recibo retornou `REJECTED` (54 aprovações e 1 falha). Após a correção, retornou `CONFIRMED`, o contador de gravações e a revisão ficaram iguais e a sessão antiga continuou bloqueada. O Roblox Studio 0.751.0.7511598 registrou `[SUMMARY] 55 run, 55 passed, 0 failed, 0.017s` no servidor em Play do place local, com dados exclusivamente fictícios.

### Resultado indeterminado após troca de sessão

Se uma mutação crítica teve resposta incerta e outra sessão assumiu a conta, o recibo passa a `INDETERMINATE` quando a revisão posterior já não permite determinar se a operação anterior foi gravada. A sessão antiga fica em `LOCK_LOST`, e o recibo terminal não faz novas tentativas nem altera o registro atual.

O teste simulou a exclusão em memória com resposta perdida e deixou uma segunda sessão assumir a conta antes da reconciliação. Sem a correção, o recibo retornou `REJECTED` (55 aprovados e 1 falha). Com a correção, retornou `INDETERMINATE` com motivo `OUTCOME_INDETERMINATE`, sem alterar o registro da nova sessão ou escrever de novo. A nova sessão continuou a mostrar o slot disponível. No Roblox Studio 0.751.0.7511598, o servidor do place local registrou `[SUMMARY] 56 run, 56 passed, 0 failed, 0.022s` com dados fictícios.
