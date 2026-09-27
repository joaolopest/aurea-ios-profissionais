import SwiftUI

/// `GET /admin/sintomas` — o emoji que o admin escolheu para cada sintoma do check-in.
/// Sempre os mesmos 5 sintomas da árvore de triagem (`ArvoreDoAlgoritmo.sintomas`); `rotulo`
/// e `pergunta` já vêm prontos do servidor, então esta tela não duplica `NomesDoAlgoritmo`.
///
/// É decoração pura (ADR-005): o emoji aparece acima da primeira pergunta de porta no app do
/// paciente e não entra em nenhuma regra de classificação. Por isso `emoji` nunca é uma cor
/// ou um alerta — o servidor recusa 🔴🟡⚠️🚨 com 400, porque isso LERIA como faixa clínica.
struct PerguntaDoCheckIn: Decodable, Sendable, Identifiable, Hashable {
    let sintoma: String
    let rotulo: String
    let pergunta: String
    let emoji: String?
    let emojiSugerido: String?
    let atualizadoEm: Date?

    var id: String { sintoma }

    /// Cópia com outro emoji — usada na atualização otimista, antes (e depois) da resposta do `PUT`.
    func comEmoji(_ novo: String?) -> PerguntaDoCheckIn {
        PerguntaDoCheckIn(sintoma: sintoma, rotulo: rotulo, pergunta: pergunta,
                          emoji: novo, emojiSugerido: emojiSugerido, atualizadoEm: atualizadoEm)
    }
}

/// A API devolve `{ "sintomas": [...] }`, não um array solto.
private struct RespostaDeSintomas: Decodable, Sendable { let sintomas: [PerguntaDoCheckIn] }

@MainActor
@Observable
final class PerguntasDoCheckInStore {
    private(set) var carga: Carga<[PerguntaDoCheckIn]> = .carregando
    private let api: ClienteAPI

    nonisolated init(api: ClienteAPI = .compartilhado) {
        self.api = api
    }

    func carregar() async {
        let anterior = carga.valor
        do {
            let resposta: RespostaDeSintomas = try await api.obter("/admin/sintomas")
            carga = .pronto(resposta.sintomas)
        } catch {
            carga = .falhou(ErroDaAPI(error), anterior: anterior)
        }
    }

    /// `PUT /admin/sintomas/{sintoma}/emoji`. A linha muda na hora, sem esperar o servidor —
    /// e volta ao valor de antes se o `PUT` for recusado (400: emoji inválido, mais de um
    /// caractere, texto, ou cor/alerta). Sem o reverte, a tela mostraria "salvo" para um
    /// emoji que nunca chegou a existir no servidor.
    func salvarEmoji(sintoma: String, emoji: String?) async -> String? {
        guard var lista = carga.valor, let indice = lista.firstIndex(where: { $0.sintoma == sintoma }) else {
            return "Este sintoma não está mais na lista carregada. Puxe para atualizar."
        }
        let anterior = lista[indice]
        lista[indice] = anterior.comEmoji(emoji)
        carga = .pronto(lista)

        struct Corpo: Encodable, Sendable { let emoji: String? }
        do {
            let atualizado: PerguntaDoCheckIn = try await api.substituir(
                "/admin/sintomas/\(sintoma)/emoji", corpo: Corpo(emoji: emoji)
            )
            aplicar(atualizado)
            return nil
        } catch {
            aplicar(anterior)
            return ErroDaAPI(error).mensagem
        }
    }

    private func aplicar(_ pergunta: PerguntaDoCheckIn) {
        guard var lista = carga.valor, let indice = lista.firstIndex(where: { $0.sintoma == pergunta.sintoma }) else { return }
        lista[indice] = pergunta
        carga = .pronto(lista)
    }
}

/// A8-emoji — irmã de Orientações. Cada sintoma do check-in ganha um rosto: o emoji que o
/// paciente vê acima da pergunta de porta ("Você teve febre?"). Leitura para quem tem
/// EDITAR_ALGORITMO, PUBLICAR_ALGORITMO ou GERENCIAR_CADASTROS; escrita só para quem edita o
/// algoritmo — o mesmo corte de `Destino.perguntasDoCheckIn`.
struct PerguntasDoCheckInView: View {
    @State private var store = PerguntasDoCheckInStore()
    @State private var selecionada: PerguntaDoCheckIn?
    @Environment(Sessao.self) private var sessao

    /// Empurrada por `telaSecundaria`, que não é isolada no MainActor.
    nonisolated init() {}

    private var podeEditar: Bool { sessao.eu?.permissoes.contains("EDITAR_ALGORITMO") == true }

    var body: some View {
        TelaRolavel(aoAtualizar: { await store.carregar() }) {
            CabecalhoDeTela(
                rotulo: "Algoritmo",
                titulo: "Perguntas do check-in",
                contexto: "O emoji aparece acima da primeira pergunta de cada sintoma. É só apresentação — não muda a classificação."
            )

            ConteudoDaCarga(
                carga: store.carga,
                vazio: { $0.isEmpty },
                tituloVazio: "Nenhuma pergunta encontrada.",
                textoVazio: "O AUREA não devolveu nenhum sintoma do check-in.",
                iconeVazio: "face.smiling",
                tentarDeNovo: { Task { await store.carregar() } }
            ) { perguntas in
                if !podeEditar {
                    AvisoDoAdmin(texto: "Seu acesso só permite consultar. Mudar o emoji exige a permissão de editar o algoritmo.")
                }
                VStack(spacing: Espaco.s) {
                    ForEach(Array(ordenadas(perguntas).enumerated()), id: \.element.id) { i, pergunta in
                        LinhaDeSintoma(pergunta: pergunta, tocar: podeEditar ? {
                            Tato.selecao()
                            selecionada = pergunta
                        } : nil)
                        .entradaEscalonada(i)
                    }
                }
            }
        }
        .telaEmpurradaDoAdmin()
        .task { await store.carregar() }
        .encerraSessaoNo401(store.carga.erro)
        .sheet(item: $selecionada) { pergunta in
            FolhaDeEmojiDoSintoma(pergunta: pergunta, store: store)
        }
    }

    /// A ordem fixa da árvore de triagem primeiro; qualquer sintoma que o servidor mande e a
    /// árvore não conheça ainda aparece depois, em vez de sumir.
    private func ordenadas(_ perguntas: [PerguntaDoCheckIn]) -> [PerguntaDoCheckIn] {
        let porCodigo = Dictionary(uniqueKeysWithValues: perguntas.map { ($0.sintoma, $0) })
        let conhecidas = ArvoreDoAlgoritmo.sintomas.compactMap { porCodigo[$0] }
        let extras = perguntas.filter { !ArvoreDoAlgoritmo.sintomas.contains($0.sintoma) }.sorted { $0.sintoma < $1.sintoma }
        return conhecidas + extras
    }
}

/// Uma linha: o emoji grande, no quadrado contínuo que ecoa o cartão que o paciente vê no
/// check-in, e o rótulo/pergunta ao lado. `tocar == nil` desenha a linha sem seta — quem não
/// pode editar não tem por que ver um convite ao toque que a permissão vai recusar.
private struct LinhaDeSintoma: View {
    let pergunta: PerguntaDoCheckIn
    var tocar: (() -> Void)?

    var body: some View {
        Group {
            if let tocar {
                Button(action: tocar) { conteudo(mostrarSeta: true) }
                    .buttonStyle(.pressionavel)
            } else {
                conteudo(mostrarSeta: false)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(pergunta.rotulo). \(pergunta.pergunta)")
        .accessibilityValue(pergunta.emoji ?? "sem emoji")
    }

    @ViewBuilder
    private func conteudo(mostrarSeta: Bool) -> some View {
        HStack(spacing: Espaco.m) {
            rosto
            VStack(alignment: .leading, spacing: 3) {
                Text(pergunta.rotulo).font(Tipo.corpoForte).foregroundStyle(Cor.texto)
                Text(pergunta.pergunta).font(Tipo.apoio).foregroundStyle(Cor.textoSuave).lineLimit(2)
            }
            Spacer(minLength: 8)
            if mostrarSeta {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Cor.textoFraco.opacity(0.7))
            }
        }
        .padding(.horizontal, Espaco.m)
        .frame(minHeight: 66)
        .superficie(raio: Raio.linha)
        .contentShape(.rect)
    }

    @ViewBuilder
    private var rosto: some View {
        if let emoji = pergunta.emoji {
            Text(emoji)
                .font(.system(size: 40))
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: Raio.controle, style: .continuous).fill(Cor.azulGelo.opacity(0.35)))
        } else {
            RoundedRectangle(cornerRadius: Raio.controle, style: .continuous)
                .strokeBorder(Cor.fileteForte, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .frame(width: 56, height: 56)
                .overlay {
                    Text("Sem\nemoji")
                        .font(.system(size: 9, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Cor.textoFraco)
                }
        }
    }
}

/// Emojis curados para a grade: sintomas, sensações e cuidados do check-in oncológico —
/// nada de cor ou alerta (o servidor recusaria mesmo, mas a grade não deveria nem oferecer).
private let emojisCurados = [
    "🤒", "🌡️", "🥵", "🥶", "🤧", "😷", "🤢", "🤮",
    "😖", "😣", "😫", "😩", "😮‍💨", "🫁", "🤕", "🦴",
    "🧠", "🦷", "👄", "💧", "🚽", "🧻", "🍽️", "🥤",
    "😴", "🥱", "😵‍💫", "🫀", "💊", "🩹", "🩸", "🌀",
]

/// A folha de edição: prévia ao vivo de como o paciente vê, a grade curada, um campo para
/// emoji fora da grade e as duas saídas rápidas (usar o sugerido, remover). "Salvar" é a
/// única ação que fala com o servidor — tudo antes disso é só escolha local.
private struct FolhaDeEmojiDoSintoma: View {
    let pergunta: PerguntaDoCheckIn
    let store: PerguntasDoCheckInStore

    @State private var emojiEscolhido: String?
    @State private var outro = ""
    @State private var enviando = false
    @State private var erro: String?
    @State private var sucesso = false
    @Environment(\.dismiss) private var fechar

    init(pergunta: PerguntaDoCheckIn, store: PerguntasDoCheckInStore) {
        self.pergunta = pergunta
        self.store = store
        _emojiEscolhido = State(initialValue: pergunta.emoji)
    }

    var body: some View {
        FolhaDeFormulario(
            rotulo: "Perguntas do check-in",
            titulo: pergunta.rotulo,
            acao: "Salvar",
            enviando: enviando,
            erro: erro,
            enviar: { Task { await salvar() } }
        ) {
            previa
            grade
                // Um só disparo por escolha, venha ela da grade, do "outro emoji" ou dos atalhos.
                .sensoryFeedback(.selection, trigger: emojiEscolhido)
            campoDeOutroEmoji
            atalhos
        }
        .presentationDetents([.medium, .large])
        .sensoryFeedback(.success, trigger: sucesso)
    }

    // MARK: Prévia

    private var previa: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Como aparece no check-in").estiloDeRotulo()
            VStack(spacing: 10) {
                if let emojiEscolhido {
                    Text(emojiEscolhido).font(.system(size: 56))
                } else {
                    Image(systemName: "questionmark.square.dashed")
                        .font(.system(size: 32, weight: .regular))
                        .foregroundStyle(Cor.textoFraco)
                        .frame(width: 56, height: 56)
                }
                Text(pergunta.pergunta)
                    .font(Tipo.corpoForte)
                    .foregroundStyle(Cor.texto)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(Espaco.l)
            .superficie(.afundado, raio: Raio.linha)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Prévia de como o paciente vê: \(pergunta.pergunta)")
        .accessibilityValue(emojiEscolhido ?? "sem emoji")
    }

    // MARK: Grade curada

    private var grade: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Emojis sugeridos").estiloDeRotulo().accessibilityHidden(true)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: Espaco.s)], spacing: Espaco.s) {
                ForEach(emojisCurados, id: \.self) { emoji in
                    celula(emoji)
                }
            }
        }
    }

    private func celula(_ emoji: String) -> some View {
        let selecionado = emojiEscolhido == emoji
        return Button {
            outro = ""
            emojiEscolhido = emoji
        } label: {
            Text(emoji)
                .font(.system(size: 26))
                .frame(width: 52, height: 52)
                .background(Circle().fill(selecionado ? Cor.azulGelo.opacity(0.55) : Cor.fundoBaixo.opacity(0.6)))
                .overlay(Circle().strokeBorder(Cor.azulProfundo, lineWidth: selecionado ? 2 : 0))
        }
        .buttonStyle(.pressionavel)
        .accessibilityLabel(emoji)
        .accessibilityAddTraits(selecionado ? .isSelected : [])
    }

    // MARK: Outro emoji

    private var campoDeOutroEmoji: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Outro emoji").estiloDeRotulo().accessibilityHidden(true)
            TextField("Toque e escolha no teclado de emoji", text: campoDeOutroEmojiVinculo)
                .font(.system(size: 26))
                .multilineTextAlignment(.center)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
                .accessibilityLabel("Outro emoji")
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 52)
                .superficie(.afundado, raio: Raio.controle)
        }
    }

    /// O teclado de emoji entrega o texto inteiro a cada toque; guardar só o último
    /// caractere — um `Character` em Swift já é um grafema completo, então sequências com
    /// ZWJ como "😮‍💨" sobrevivem inteiras — é o que faz o campo se comportar como "um
    /// emoji", nunca como uma frase de vários.
    private var campoDeOutroEmojiVinculo: Binding<String> {
        Binding(
            get: { outro },
            set: { novo in
                guard let ultimo = novo.last else {
                    outro = ""
                    return
                }
                outro = String(ultimo)
                emojiEscolhido = outro
            }
        )
    }

    // MARK: Atalhos

    @ViewBuilder
    private var atalhos: some View {
        HStack(spacing: Espaco.s) {
            if let sugerido = pergunta.emojiSugerido {
                BotaoSecundario(titulo: "Usar o sugerido (\(sugerido))", icone: "sparkles") {
                    Tato.selecao()
                    outro = ""
                    emojiEscolhido = sugerido
                }
            }
            BotaoSecundario(titulo: "Remover emoji", icone: "xmark.circle") {
                Tato.selecao()
                outro = ""
                emojiEscolhido = nil
            }
        }
    }

    // MARK: Salvar

    private func salvar() async {
        enviando = true
        erro = nil
        let mensagem = await store.salvarEmoji(sintoma: pergunta.sintoma, emoji: emojiEscolhido)
        enviando = false
        if let mensagem {
            Tato.erro()
            erro = mensagem
        } else {
            sucesso.toggle()
            fechar()
        }
    }
}
