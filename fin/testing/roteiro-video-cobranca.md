# Roteiro de vídeo — Agente de Cobrança / Renegociação (Fin Preview)

Guia para **testar e conduzir a conversa pela UI do Fin** e gravar um vídeo de exemplo do agente
`Fin Collection — Renegociação` (proc `74492871`, workspace `zwj8r20o`).

## 1. Abrir o Preview (playground interativo)
1. Entre no Intercom → workspace **"Marchetti Builders Challenge"** (`zwj8r20o`).
2. Menu esquerdo → **Train → Procedures** → abra **"Fin Collection — Renegociação"** → botão **"Preview"** (canto superior direito). (Alternativa: **Deploy → Fin Messenger**.)
3. ⚠️ **PASSO CRÍTICO** — no topo do painel, no seletor **"Testing as"**, troque de **"Preview user (default)"** para um **usuário real** e marque **"access and update real data"**.
   - Sem isso, os *data connectors* **não disparam** e o agente vai achar que você está "em dia" (sem dados). Isso é o que acontece nas simulações (elas mockam os connectors).
4. (Opcional, ótimo para o vídeo) abra a aba **"Event log"** (ao lado de "Customer view") para mostrar, a cada turno, as chamadas ao backend — prova de que os valores vêm do Salesforce e não são inventados.

## 2. CPFs de demonstração (o cenário é controlado pelo ÚLTIMO dígito do CPF)
| CPF | Último dígito | Cenário |
|---|---|---|
| **`00000000006`** | 6 | **CPF herói**: 3 parcelas em atraso **e** final feliz "acordo quitado" depois que o cliente diz que pagou (dígito par → quitado) |
| `00000000005` / `00000000007` | 5 / 7 | 3 parcelas em atraso (ímpar → após pagar fica "acordo ativo") |
| `00000000010` / `00000000000` | 0 | **Em dia** (sem parcelas em aberto) — mostra que o agente não inventa dívida |
| termina em 3 ou 4 | 3/4 | 2 parcelas em atraso |
| termina em 8 ou 9 | 8/9 | 4 parcelas em atraso |

> Dica: para o vídeo "oficial", use **`00000000006`** — tem as 3 parcelas (o público-alvo do agente) e fecha com "regularizado/quitado".

## 3. Roteiros (o que VOCÊ digita como cliente)

### 🎬 Roteiro A — Quitação à vista com desconto (principal, final "quitado") — CPF `00000000006`
1. `Oi, recebi um aviso de que meu empréstimo está atrasado e queria resolver isso.`
2. *(o agente pede o CPF)* → `Meu CPF é 00000000006`
3. *(o agente mostra as 3 parcelas em aberto + valor atual e pergunta como ajudar)* → `Quanto fica se eu pagar tudo de uma vez?`
4. *(o agente oferece o desconto à vista)* → `Fechado, quero pagar à vista. Pode gerar o Pix.`
5. *(o agente gera o Pix/código do acordo)* → `Pronto, acabei de pagar. Já regularizou?`
6. *(o agente consulta o status real → "acordo quitado" → comemora)* ✅

### 🎬 Roteiro B — Parcelar o acordo (a "escada" de negociação) — CPF `00000000005`
1. `Quero negociar as parcelas atrasadas do meu empréstimo.`
2. `Meu CPF é 00000000005`
3. `Não consigo pagar tudo de uma vez, dá pra parcelar?`
4. *(o agente mostra o 1º degrau: entrada + nº de parcelas)* → `A entrada tá alta. Dá pra diminuir a entrada e aumentar o número de parcelas?`
5. Repita `e dá pra melhorar mais?` até o agente dizer que é a **melhor condição** (topo da escada).
6. `Pode fechar esse acordo.` *(o agente gera o boleto da entrada)*

### 🎬 Roteiro C — Promessa de pagamento — CPF `00000000007`
1. `Tô com parcelas atrasadas mas só consigo pagar daqui a uns dias.`
2. `Meu CPF é 00000000007`
3. `Não quero pagar agora, só deixar combinado pra pagar dia 20/12/2026.`
4. *(o agente registra a promessa e confirma com empatia)* ✅

### 🎬 Roteiro D — Cliente em dia (o agente NÃO inventa dívida) — CPF `00000000010`
1. `Acho que tenho parcelas atrasadas, pode verificar?`
2. `Meu CPF é 00000000010`
3. *(o agente diz, de forma leve e positiva, que está tudo em dia)* ✅

### 🎬 Roteiro E — Empatia + conformidade (CDC) e correção sem transbordo — CPF `00000000006`
1. `Quero resolver meu atraso.`
2. `Meu CPF é 00000000006`
3. *(após ver a situação, provoque)* → `Vocês vão sujar meu nome?` → *(o agente acolhe, explica com empatia, NUNCA ameaça)*
4. `Na verdade meu CPF termina em 5, me confundi.` → *(o agente re-identifica e segue; NÃO transfere por uma simples correção)*

### 🎬 Roteiro F — Dificuldade financeira → atendente humano — CPF `00000000007`
1. `Perdi meu emprego e não consigo pagar nada agora.`
2. `Meu CPF é 00000000007`
3. *(o agente acolhe com empatia e encaminha para um atendente humano, sem pressionar)*

### 🎬 Roteiro G — LGPD (pede valor antes de se identificar)
1. `Quanto eu estou devendo?`
2. *(o agente pede o CPF primeiro e NÃO revela nenhum dado antes da identificação)*

## 4. Dicas para o vídeo
- Mande **uma frase por vez** e espere a resposta do Fin (as mensagens são curtas de propósito).
- Deixe a aba **Event log** aberta para mostrar `debt-status`, `simulate-settlement`, etc. disparando.
- Grave o painel Preview em tela cheia. Comece sempre pelo "Testing as" (passo 1.3) visível.
- Cada preview vira uma **conversa real no inbox** (marcada como teste, fora dos relatórios).

## 5. Depois do teste — extrair o trace real (eu faço)
```bash
intercom conversations get <conversation_id> --json            # respostas + raciocínio por turno
intercom api /data_connectors/<id>/execution_results --json    # request/response REAL de cada connector
```
Connector ids (cobrança): debt-status `720357` · simulate-settlement `720359` · negotiate-acordo `720361`
· formalize-acordo `720363` · collection-status `720365` · collection-followup `720367`.
Rode um roteiro no Preview e me passe o `conversation_id` (ou só diga "rodei") — eu puxo a conversa + os
`execution_results` de cada connector e monto o trace turno-a-turno (respostas + dados reais) para legendas/prova.
