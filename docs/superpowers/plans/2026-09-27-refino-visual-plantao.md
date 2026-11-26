# Refino visual do AUREA Plantão — Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a fila e o prontuário respondem "quem precisa de mim e por quê" em um olhar, as cores de risco passam em contraste AA e o admin deixa de abrir telas com contadores. Tudo isso **sem mudar a direção de arte aprovada** (aurora do BT, só modo claro, cápsula de abas, faixa "Ao vivo").

**Architecture:** o refino fica nos tokens (`Sistema/`) e nas telas de maior uso (`Funcoes/Plantao`, `Funcoes/Prontuario`, `Funcoes/Admin/Inicio`, `Funcoes/Admin/Limiares`, `Funcoes/Admin/Orientacoes`). Nenhuma tela nova, nenhuma dependência nova. A única mudança fora do app é espelhar os tons clínicos no web, que o `Cores.swift` declara como espelho.

**Tech Stack:** SwiftUI iOS 17+, `@Observable`, XcodeGen; Next/Tailwind (`apps/web/src/app/globals.css`) só na Task 1.

**Spec:** `docs/BRIEFING-E-DCM.md` (aprovado em 25/09/2026, com as Revisões 1 e 2) é a autoridade. Este plano **não pode contrariar** P4 (só modo claro), P7 (cor só para faixa clínica; fila em 1 s; atender em 2 toques), a Revisão 1 (aurora, vidro, faixa "Ao vivo", número-herói em azul-gelo) nem o DCM (uma mola `0.35/0.86`, Plus Jakarta + IBM Plex Mono só em coluna, cápsula de 3 abas). Os achados vêm da inspeção no simulador em 27/09/2026 (admin e enfermagem).

**Worktree:** criar branch `feat/refino-visual` a partir do fim de `feat/emoji-nas-perguntas` (o plano de perguntas mexe nas mesmas telas de admin), num worktree novo `/Users/joaolopes/Projetos-Zenix/_worktrees/aurea-ios-refino`.

## Global Constraints

- **Não mudar:** `FundoVivo` (aurora), `P4 Light-only`, a cápsula de abas, a faixa "Ao vivo", o número-herói em `Cor.azulGelo`, o `Movimento` existente (uma mola).
- **Cor = só faixa clínica** (P7): nenhum botão, ícone ou gráfico novo usa tons de `Faixa`. `Faixa` só se usa a partir de uma `SituacaoClinica`.
- **IBM Plex Mono só em coluna.** Em frase, a fonte sans com `.monospacedDigit()`.
- **Todo texto na tela** segue a P6: clínico direto no dado. Proibido "Carregando…", "Algo deu errado", "Bem-vindo!".
- **Touch target ≥ 44pt.** Tudo o que é informação ganha `accessibilityLabel` completo.
- **Nomes em português,** no estilo e com a densidade de comentários do código existente (o comentário explica o porquê).
- **Commits** locais em PT-BR conventional, sem `Co-Authored-By`. Push só com OK do João.
- **Build de verificação:** `xcodebuild -scheme AureaPlantao -destination 'generic/platform=iOS Simulator' build` precisa terminar com `BUILD SUCCEEDED`. O projeto não tem target de testes; a prova visual é a Task 8.

## Review Focus

1. **Paciente com nome longo e valor longo na linha da fila** ("Maria Aparecida dos Santos Oliveira", "Diarreia · 12 evacuações em 24 h"). Nada trunca o valor medido: o nome quebra em 2 linhas e o valor fica inteiro. Verificado na Task 2 (prévia com dado extremo) e na Task 8.
2. **Paciente sem check-in** (silêncio) e **paciente verde** na mesma fila do vermelho. A linha continua legível e o selo não some. Tasks 2 e 8.
3. **Prontuário de paciente sem regra disparada.** O card "Por que está aqui" não aparece vazio; ele diz o que aconteceu ("Sem check-in desde ontem") ou não aparece. Task 4.
4. **Dynamic Type em tamanhos de acessibilidade** (XXXL). A linha da fila e o cabeçalho do prontuário se reorganizam sem cortar. Tasks 2, 4 e 8.
5. **Médico ou farmacêutico** (só `VER_HISTORICO`) abrindo o prontuário. Nenhum botão de registro aparece, nem o primário novo da Task 5. Task 5.

---

## Estrutura de arquivos

| Arquivo | Mudança |
|---|---|
| `AureaPlantao/Sistema/Cores.swift` | Tons de amarelo e silêncio que passam AA |
| `aurea/apps/web/src/app/globals.css` | Os mesmos tons (o espelho declarado) |
| `AureaPlantao/Sistema/Componentes/Componentes.swift` | `SeloClinico` ganha símbolo por situação; `SeletorDePilulas` ganha modo "mais filtros" |
| `AureaPlantao/Funcoes/Plantao/PlantaoView.swift` | Resumo compacto + linha de paciente nova + ações de deslizar |
| `AureaPlantao/Funcoes/Prontuario/ProntuarioView.swift` | Cabeçalho enxuto + card "Por que está aqui" + hierarquia de ações |
| `AureaPlantao/Funcoes/Admin/Inicio/InicioAdminView.swift` | Aviso de não validado no topo, reordenação, sem a lista duplicada |
| `AureaPlantao/Funcoes/Admin/Limiares/*` (tela da lista de conjuntos) | Contadores viram linha de estado |
| `AureaPlantao/Funcoes/Admin/Orientacoes/OrientacoesView.swift` | Idem |

---

### Task 1: Tons clínicos que passam AA

**Files:**
- Modify: `AureaPlantao/Sistema/Cores.swift` (`Faixa.tons`)
- Modify: `/Users/joaolopes/Projetos-Zenix/_worktrees/aurea-emoji/apps/web/src/app/globals.css` (as variáveis de amarelo e silêncio; localizar com `grep -n "A8701F\|6B7A70\|a8701f\|6b7a70" apps/web/src/app/globals.css`)

**Por quê:** a medição de 27/09 deu amarelo `#A8701F` sobre `#F9EDD8` = **3,62:1** e silêncio `#6B7A70` sobre `#ECEEE9` = **3,87:1**. O selo usa `Tipo.rotulo` (texto pequeno), que exige 4,5:1. Vermelho (5,5) e verde (4,75) passam.

- [ ] **Step 1: Registrar a prova antes**

```bash
python3 - <<'EOF'
def L(h):
    c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.03928 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    la,lb=sorted([L(a),L(b)],reverse=True); return round((la+0.05)/(lb+0.05),2)
for nome,t,f in [('amarelo','8A5A12','F9EDD8'),('silencio','5B6A60','ECEEE9')]:
    print(nome, cr(t,f), cr(t,'FFFFFF'))
EOF
```
Expected: `amarelo 5.11 5.91` e `silencio 4.89 5.71`

- [ ] **Step 2: Trocar em `Cores.swift`**

```swift
        case .amarelo: Tons(tinta: Color(hex: 0x8A5A12), fundo: Color(hex: 0xF9EDD8))
        case .silencio: Tons(tinta: Color(hex: 0x5B6A60), fundo: Color(hex: 0xECEEE9))
```

Acrescentar acima de `Faixa` o comentário: `/// Tintas medidas contra o próprio fundo do selo: todas ≥ 4,5:1 (WCAG AA, texto pequeno). Amarelo e silêncio escureceram em 27/09/2026 — os anteriores davam 3,6 e 3,9.`

- [ ] **Step 3: Espelhar no web** com os mesmos dois hex. Rodar `pnpm --filter @aurea/web conformidade`.
- [ ] **Step 4: Build** → `BUILD SUCCEEDED`
- [ ] **Step 5: Commit** — `fix(cores): amarelo e silêncio passam contraste AA no selo clínico`. No repo web, o commit fica no worktree `aurea-emoji`: `fix(cores): tons clínicos espelhados do app, contraste AA`.

---

### Task 2: Fila — o paciente é o destaque

**Files:**
- Modify: `AureaPlantao/Funcoes/Plantao/PlantaoView.swift`
- Modify: `AureaPlantao/Sistema/Componentes/Componentes.swift` (`SeloClinico` com símbolo)

**Diagnóstico (screenshot de 27/09):** o card "Precisam de você agora" ocupa cerca de 340pt para dizer "1 paciente". A linha do paciente, que é o que a enfermeira precisa, é um texto vermelho de 15pt. A referência do briefing para a fila é o **Flighty**, onde o status do item é o destaque.

**Especificação:**
- **Card de resumo** (continua com o número-herói em `azulGelo` e `numericText`, pela Revisão 1): altura máxima de **~150pt**.
  - Linha 1: rótulo "PRECISAM DE VOCÊ AGORA".
  - Linha 2: o número (54pt) e, à direita dele, a legenda "1 vermelho · 0 amarelo" em duas linhas curtas.
  - Linha 3 (apoio): "15 sem resposta hoje · 13 calados há 7+ dias".
  - Sai a barra de progresso: ela não diz nada que o número não diga.
- **Linha de paciente** (`LinhaDaFila`, nova `private struct` no mesmo arquivo):
  - Topo: `SeloClinico(situacao)` + tempo desde o check-in ("há 2 h", sans + `.monospacedDigit()`), alinhado à direita.
  - Nome: `Tipo` de título de linha 17pt semibold, até 2 linhas.
  - **Valor medido como destaque:** "7 evacuações/24 h" em IBM Plex Mono 20pt (é a coluna de valor, permitido pelo DCM), cor `Cor.texto`, **não vermelho**. A cor de risco fica só no selo e no filete lateral de 3pt.
  - Apoio: "Diarreia · D62 do ciclo".
  - Altura mínima 88pt, padding 16pt, `.superficie` padrão.
  - Ações de deslizar (`swipeActions` ou `contextMenu`, conforme o contêiner permitir): "Ligar" (`phone.fill`) e "Registrar conduta" (`square.and.pencil`). Cumpre a P7 "atender em 2 toques". Só aparecem para quem tem permissão, com o mesmo teste que o prontuário usa hoje.
  - `accessibilityLabel`: "\(nome). Situação \(situacao). \(valor). \(sintoma), dia \(d) do ciclo. Check-in há \(tempo)."
- **`SeloClinico`** ganha um símbolo antes do nome: vermelho `exclamationmark.triangle.fill`, amarelo `exclamationmark.circle.fill`, verde `checkmark.circle.fill`, silêncio `moon.zzz.fill`. O ponto de 7pt sai, e o símbolo fica em 11pt, peso semibold, com a tinta da faixa. Motivo: forma distinta por situação para daltonismo e luz ruim, sem depender só do nome.

- [ ] **Step 1: Ler** `PlantaoView.swift` e `PlantaoStore.swift` inteiros e listar de onde vêm valor medido, sintoma, dia do ciclo e hora do check-in. Se "hora do check-in" não vier no modelo, o topo mostra só o selo e isso vai para o relatório (não inventar dado).
- [ ] **Step 2: Implementar o `SeloClinico` com símbolo** e compilar.
- [ ] **Step 3: Implementar o card compacto e a `LinhaDaFila`.**
- [ ] **Step 4: `#Preview`** com os casos do Review Focus 1 e 2: nome longo com valor longo, silêncio, verde e vermelho na mesma lista, mais um com `.dynamicTypeSize(.accessibility3)`.
- [ ] **Step 5: Build** → `BUILD SUCCEEDED`
- [ ] **Step 6: Commit** — `feat(plantao): fila com o paciente como destaque e selo com forma por situação`

---

### Task 3: Filtros da fila sem corte

**Files:**
- Modify: `AureaPlantao/Sistema/Componentes/Componentes.swift` (`SeletorDePilulas`)
- Modify: `AureaPlantao/Funcoes/Plantao/PlantaoView.swift`

**Diagnóstico:** seis pílulas numa linha rolável, com "Vermelho" já cortado na tela de 402pt.

**Especificação:** três pílulas fixas, "Precisam de você (n)", "Todos (n)" e "Sem resposta (n)", e um quarto botão "Filtrar" (`line.3.horizontal.decrease`) que abre um `Menu` nativo com Vermelho, Amarelo e Verde, cada um com a contagem. Com um filtro do menu ativo, o quarto botão vira a pílula ativa com o nome ("Vermelho · 1") e um `xmark` para limpar. Haptic de seleção, como o DCM já define para filtro.

- [ ] Step 1: acrescentar ao `SeletorDePilulas` o parâmetro opcional `extras: [OpcaoDeSeletor<ID>]`, que vira o menu; sem extras, o componente se comporta como hoje (outros usos intactos).
- [ ] Step 2: usar na fila.
- [ ] Step 3: build → `BUILD SUCCEEDED`
- [ ] Step 4: Commit — `feat(plantao): filtros da fila cabem na tela; faixas em menu`

---

### Task 4: Prontuário — "por que está aqui" primeiro

**Files:**
- Modify: `AureaPlantao/Funcoes/Prontuario/ProntuarioView.swift`

**Diagnóstico:** o cabeçalho diz "Vermelho", mas o primeiro bloco diz "Último check-in: Sem resposta, hoje 00:08". O motivo que estava na fila (diarreia, 7 evacuações) não aparece. O nome em 34pt quebra "(fictício)" em duas linhas, e idade, ciclo e dia viram três caixinhas.

**Especificação:**
- **Cabeçalho:** nome em 28pt (até 2 linhas) com `SeloClinico` **na mesma linha** quando couber (`ViewThatFits`, senão embaixo). Abaixo, uma linha de apoio: "56 anos · Ciclo 3 · Dia 62 · Protocolo de demonstração". As três caixinhas saem.
- **Card "Por que está aqui"** (primeiro bloco, `.superficie(.destaque)` ou equivalente existente):
  - Para cada regra disparada da classificação que deu a situação atual: sintoma, **valor medido** em Plex Mono 22pt, o corte da regra em apoio ("corte: ≥ 6 em 24 h") e "check-in de hoje · 00:08".
  - Se houver valor do check-in anterior do mesmo campo: "antes: 5" em `textoFraco`.
  - Sem regra disparada e situação silêncio: "Sem check-in desde \(data)". Situação verde: o card não aparece.
- Os dados vêm do payload que o prontuário já recebe (a API tem `regrasDisparadas` em `rotas/painel.ts`). **Step 1 confirma**; se não vierem, parar e relatar como BLOCKED, sem simular.

- [ ] Step 1: ler `ProntuarioView.swift` e o modelo que ele decodifica; confirmar a presença de `regrasDisparadas` com valor observado e hora.
- [ ] Step 2: cabeçalho enxuto.
- [ ] Step 3: card "Por que está aqui", com os três estados do Review Focus 3.
- [ ] Step 4: `#Preview` dos três estados + `.accessibility3`.
- [ ] Step 5: build → `BUILD SUCCEEDED`
- [ ] Step 6: Commit — `feat(prontuario): o motivo da situação abre o prontuário`

---

### Task 5: Uma ação principal por seção no prontuário

**Files:**
- Modify: `AureaPlantao/Funcoes/Prontuario/ProntuarioView.swift`

**Diagnóstico:** quatro pílulas "+ Registrar" azul-claras idênticas (conduta, barreira, pendência, contexto) competem com o botão de ligar.

**Especificação:** "Registrar conduta" (a ação do check-in atual) vira `BotaoPrimario` de largura total dentro do card de condutas. Barreira, pendência e avaliar contexto viram `BotaoDeAcaoEmLinha` (texto com ícone, sem fundo), alinhados à direita do cabeçalho da seção. Tudo continua escondido para quem não tem permissão de registro (Review Focus 5); reaproveitar o teste de permissão que já existe no arquivo.

- [ ] Step 1: implementar
- [ ] Step 2: `#Preview` com perfil sem permissão (nenhum botão de registro)
- [ ] Step 3: build → `BUILD SUCCEEDED`
- [ ] Step 4: Commit — `refactor(prontuario): uma ação principal; registros secundários em linha`

---

### Task 6: Início do admin — o que pede decisão primeiro

**Files:**
- Modify: `AureaPlantao/Funcoes/Admin/Inicio/InicioAdminView.swift`

**Especificação:**
- Se o conjunto em vigor não tiver `validadoClinicamente`: `AvisoNaoValidado` (componente que já existe) **no topo**, acima do card do algoritmo. Hoje a informação é uma nota cinza no rodapé do card.
- **Card do algoritmo:** o título vira o estado ("Algoritmo provisório em uso" / "Algoritmo validado em uso"). A versão (`rascunho-0`) desce para apoio.
- **Ordem:** Esperando decisão → card do algoritmo → Registro de acessos.
- **A lista "Áreas" sai do Início** (é idêntica à aba Mais).

- [ ] Step 1: implementar · Step 2: build · Step 3: Commit — `feat(admin): início abre pelo que pede decisão`

---

### Task 7: Contadores viram linha de estado (Algoritmo e Orientações)

**Files:**
- Modify: a view da lista de conjuntos em `AureaPlantao/Funcoes/Admin/Limiares/` (localizar com `grep -ln "Conjuntos de limiares" AureaPlantao/Funcoes/Admin/Limiares`)
- Modify: `AureaPlantao/Funcoes/Admin/Orientacoes/OrientacoesView.swift`

**Especificação:**
- **Algoritmo:** os cartões "Publicado / Aguardam validação 3 / Conjuntos 3" saem. Fica uma linha de estado abaixo do subtítulo: "rascunho-0 em uso · 2 rascunhos esperando decisão". O título "Conjuntos de limiares" vira "Limiares" (cabe em 1 linha), e "Conjuntos de limiares" vai para o rótulo acima do título.
- **Orientações:** os 4 `CartaoDeIndicador` saem. Fica a linha "11 orientações · os 5 sintomas cobertos · 1 cita remédio". Se houver sintoma sem orientação, a linha diz qual, na tinta de texto e não em cor clínica. O conteúdo (filtros + textos) sobe para a primeira dobra.

- [ ] Step 1: implementar · Step 2: build · Step 3: Commit — `refactor(admin): contadores viram linha de estado em algoritmo e orientações`

---

### Task 8: Prova no simulador (design lead)

- [ ] Instalar o build no portal "AUREA Plantão iOS" e capturar antes e depois de: fila (enfermagem), prontuário do paciente vermelho, prontuário de um paciente sem check-in, Início do admin, Algoritmo, Orientações.
- [ ] Repetir a fila e o prontuário com `xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`.
- [ ] Conferir pela snapshot de acessibilidade do Maestri os `accessibilityLabel` da linha da fila e do selo.
- [ ] Montar a comparação antes/depois e levar ao João.

---

## Fora deste plano (precisa de decisão do João)

- **Intensidade da aurora no prontuário.** A aurora fica, como decidido na Revisão 1. Proposta opcional: reduzir a opacidade das manchas em ~40% só nas telas de leitura densa (prontuário), mantendo a intensidade atual nas abas. Só com o seu OK.
- **Modo escuro no plantão noturno:** P4 decidiu só modo claro. Fica registrado como ponto a reabrir, não como tarefa.

## Para o QA, não para design

- O botão de avatar "Sua conta" não abriu nada ao toque no admin (27/09, simulador).
- O prontuário do "Paciente Um" mostra "Vermelho" no cabeçalho e "Último check-in: Sem resposta, hoje 00:08" no primeiro bloco. A situação vem de qual check-in?
