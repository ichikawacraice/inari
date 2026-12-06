import InariNucleo
import SwiftUI

struct CartaoView: View {
    let pendencia: Pendencia
    /// Já decidido: mostra o desfecho no lugar dos botões.
    var desfecho: Desfecho? = nil
    /// Modo da ilha. Perguntas usam cartão completo quando precisam mostrar as opções.
    var modo: ModoDaIlha = .normal
    /// O Inari tem a permissão de Acessibilidade: o cartão de sessão sugerida ganha os botões do app.
    var apertaNoClaude = false
    /// Motivo da última resposta pela ilha que não chegou à sessão (INA-F56).
    var falhaDoEnvio: String? = nil
    /// Manda a resposta à sessão (INA-F56); só o cartão que aceita resposta chama.
    var aoResponder: (String) -> Void = { _ in }
    /// O campo de texto precisa do teclado: a ilha aberta sozinha ainda não é janela-chave.
    var aoPedirTeclado: () -> Void = {}
    let aoAgir: (Acao, [String: [String]]) -> Void

    @State private var expandido = false
    @State private var escolhas: [String: [String]] = [:]
    @State private var resposta = ""
    @FocusState private var campoComFoco: Bool

    private var modelo: ModeloDeCartao {
        cartao(de: pendencia, tituloDaSessao: TitulosDeSessao.compartilhado.titulo(de: pendencia),
            apertaNoClaude: apertaNoClaude)
    }

    var body: some View {
        let m = modelo
        if modo == .compacto && m.perguntas.isEmpty && !pendencia.ehPerguntaNoApp {
            linha(m)
        } else {
            cartaoNormal(m)
        }
    }

    // MARK: - Linha compacta

    private func linha(_ m: ModeloDeCartao) -> some View {
        let medidas = MedidasDaIlha.de(.compacto)
        return HStack(spacing: 8) {
            Circle().fill(Paleta.laranja).frame(width: 6, height: 6)
            selo(m.produto)
            Text(m.cabecalho).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                .lineLimit(1).layoutPriority(1)
            // A pergunta pendente (INA-F52) vale mais que o resumo na linha única.
            Text(m.nota ?? m.destaque ?? m.corpo).font(.system(size: 12))
                .foregroundStyle(m.nota == nil && m.destaque == nil ? Paleta.secundario : Paleta.laranja)
                .lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 8)
            if let desfecho {
                Text(desfecho.rotulo).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paleta.secundario)
            } else {
                botoes(m, altura: medidas.botao, incluirAbrirSessao: false)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: medidas.linhaDeAviso)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 10))
        .help(m.dica)
    }

    // MARK: - Cartão normal

    private func cartaoNormal(_ m: ModeloDeCartao) -> some View {
        let medidas = MedidasDaIlha.de(.normal)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                selo(m.produto)
                Text(m.cabecalho).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                    .lineLimit(1)
                Text(m.titulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 8)
                Text(quando(pendencia.criadaEm)).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
            }
            .help(m.dica)
            if !m.corpo.isEmpty { corpo(m) }
            if let destaque = m.destaque, !expandido {
                Text(destaque).font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.laranja)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(m.perguntas, id: \.texto) { pergunta in
                perguntaView(pergunta)
            }
            if let nota = m.nota {
                Text(nota).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paleta.laranja)
            }
            if m.aceitaResposta && desfecho == nil { responder(m, altura: medidas.botao) }
            if desfecho == nil, let regra = m.regraSempre {
                Text(regra).font(.system(size: 11))
                    .foregroundStyle(m.regraSempreArriscada ? Paleta.laranja : Paleta.secundario)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            HStack(spacing: 8) {
                if let desfecho {
                    Text(desfecho.rotulo).font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.secundario)
                } else {
                    botoes(m, altura: medidas.botao, incluirAbrirSessao: true)
                }
            }
            // Mesma altura com e sem botões: o cartão decidido não encolhe sob o cursor.
            .frame(minHeight: medidas.botao, alignment: .leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    /// Primeira ação (que não é abrir no Claude) = cheio; segunda = contorno; abrir = texto à direita.
    /// Sem ação a decidir (só Dispensar), abrir a sessão vira o botão cheio, também no compacto.
    @ViewBuilder private func botoes(_ m: ModeloDeCartao, altura: CGFloat, incluirAbrirSessao: Bool) -> some View {
        let normais = m.acoes.filter { $0 != .abrirNoClaude && (incluirAbrirSessao || $0 != .permitirSempre) }
        let abrirEhPrincipal = m.acoes.contains(.abrirNoClaude) && normais.allSatisfy { $0 == .dispensar }
        if abrirEhPrincipal {
            let abrir = pendencia.ehPerguntaNoApp ? rotulo(.abrirNoClaude) : tr("Abrir sessão", "Open session")
            Button(abrir) { aoAgir(.abrirNoClaude, escolhas) }
                .buttonStyle(BotaoCheio(altura: altura))
        }
        ForEach(Array(normais.enumerated()), id: \.element) { i, acao in
            if i == 0 && !abrirEhPrincipal {
                Button(rotulo(acao)) { aoAgir(acao, escolhas) }
                    .buttonStyle(BotaoCheio(altura: altura))
                    .disabled(acao == .responder && !respondivel(m))
            } else {
                Button(rotulo(acao)) { aoAgir(acao, escolhas) }
                    .buttonStyle(BotaoContorno(altura: altura))
                    .disabled(acao == .responder && !respondivel(m))
            }
        }
        if incluirAbrirSessao && !abrirEhPrincipal && m.acoes.contains(.abrirNoClaude) {
            Spacer(minLength: 8)
            Button(tr("Abrir sessão", "Open session")) { aoAgir(.abrirNoClaude, escolhas) }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Paleta.secundario)
        }
    }

    // MARK: - Responder pela ilha (INA-F56)

    /// Botões rápidos e o campo "Responder…". O campo só pega o teclado no clique: a ilha não rouba o foco.
    /// Enter envia; Esc limpa e solta o campo (outro Esc fecha a ilha, como sempre).
    @ViewBuilder private func responder(_ m: ModeloDeCartao, altura: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !m.respostasRapidas.isEmpty {
                HStack(spacing: 6) {
                    ForEach(m.respostasRapidas, id: \.self) { opcao in
                        Button(opcao) { aoResponder(opcao) }
                            .buttonStyle(BotaoContorno(altura: altura))
                    }
                }
            }
            HStack(spacing: 8) {
                TextField(tr("Responder…", "Reply…"), text: $resposta, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(Paleta.texto)
                    .lineLimit(1...4)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 7))
                    .focused($campoComFoco)
                    .onTapGesture {
                        aoPedirTeclado()
                        campoComFoco = true
                    }
                    .onSubmit(enviarResposta)
                    .onExitCommand {
                        resposta = ""
                        campoComFoco = false
                    }
                Button(tr("Enviar", "Send"), action: enviarResposta)
                    .buttonStyle(BotaoContorno(altura: altura))
                    .disabled(respostaLimpa.isEmpty)
            }
            if let falhaDoEnvio {
                Text(falhaDoEnvio).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paleta.laranja)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var respostaLimpa: String { resposta.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func enviarResposta() {
        guard !respostaLimpa.isEmpty else { return }
        aoResponder(respostaLimpa)
    }

    private func quando(_ data: Date) -> String {
        let minutos = Int(Date().timeIntervalSince(data) / 60)
        if minutos < 1 { return tr("agora", "now") }
        if minutos < 60 { return "\(minutos) min" }
        return "\(minutos / 60) h"
    }

    @ViewBuilder private func corpo(_ m: ModeloDeCartao) -> some View {
        let truncado = m.corpo != m.corpoCompleto
        let permissao = pendencia.tipo == .permissao
        if expandido && truncado {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    textoCompleto(m)
                        .font(permissao ? .system(size: 12, design: .monospaced) : .system(size: 13))
                        .foregroundStyle(Paleta.texto)
                        .textSelection(.enabled)
                    Text(m.dica).font(.caption2).foregroundStyle(Paleta.secundario).textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(permissao ? 8 : 0)
            }
            .frame(maxHeight: 140)
            .background(permissao ? Paleta.preto : .clear, in: RoundedRectangle(cornerRadius: 7))
        } else {
            // Sem `lineLimit`: o corte (240 caracteres, 6 linhas) é do núcleo, que então oferece "Ver tudo".
            // Linha longa que embrulha ocupa mais linhas na tela, mas nunca some sem aviso.
            Text(m.corpo)
                .font(permissao ? .system(size: 12, design: .monospaced) : .system(size: 13))
                .foregroundStyle(Paleta.texto)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(permissao ? 8 : 0)
                .background(permissao ? Paleta.preto : .clear, in: RoundedRectangle(cornerRadius: 7))
        }
        if truncado {
            Button(expandido ? tr("Ver menos", "Show less") : tr("Ver tudo", "Show all")) { expandido.toggle() }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Paleta.laranja)
        }
    }

    /// Sessão parada: o texto vem limpo do núcleo com markdown só inline (negrito, código, links web).
    private func textoCompleto(_ m: ModeloDeCartao) -> Text {
        guard pendencia.tipo == .sessaoParada,
            let formatado = try? AttributedString(
                markdown: m.corpoCompleto,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        else { return Text(m.corpoCompleto) }
        return Text(formatado)
    }

    private func perguntaView(_ pergunta: Pergunta) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(pergunta.texto).font(.system(size: 13)).foregroundStyle(Paleta.texto)
            ForEach(pergunta.opcoes, id: \.self) { opcao in
                let marcada = escolhas[pergunta.texto, default: []].contains(opcao)
                Button {
                    alternar(opcao, em: pergunta)
                } label: {
                    Label(opcao, systemImage: icone(marcada: marcada, multipla: pergunta.multipla))
                        .font(.system(size: 12))
                        .foregroundStyle(marcada ? Paleta.laranja : Paleta.texto)
                }
                .buttonStyle(.plain)
                .disabled(desfecho != nil)
                .accessibilityAddTraits(marcada ? .isSelected : [])
                .accessibilityHint(pergunta.multipla ? tr("Escolha uma ou mais", "Choose one or more") : tr("Escolha uma", "Choose one"))
            }
        }
    }

    private func icone(marcada: Bool, multipla: Bool) -> String {
        if multipla { return marcada ? "checkmark.square.fill" : "square" }
        return marcada ? "largecircle.fill.circle" : "circle"
    }

    private func alternar(_ opcao: String, em pergunta: Pergunta) {
        var atuais = escolhas[pergunta.texto, default: []]
        if pergunta.multipla {
            if let i = atuais.firstIndex(of: opcao) { atuais.remove(at: i) } else { atuais.append(opcao) }
        } else {
            atuais = [opcao]
        }
        escolhas[pergunta.texto] = atuais
    }

    private func respondivel(_ m: ModeloDeCartao) -> Bool {
        !m.perguntas.isEmpty && m.perguntas.allSatisfy { !escolhas[$0.texto, default: []].isEmpty }
    }

    /// De qual ferramenta veio o aviso (INA-F41).
    private func selo(_ produto: Produto) -> some View {
        Text(produto.nome).font(.system(size: 10, weight: .semibold)).foregroundStyle(Paleta.secundario)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .overlay(Capsule().stroke(Paleta.secundario.opacity(0.5), lineWidth: 0.5))
            .fixedSize()
    }

    private func rotulo(_ acao: Acao) -> String {
        switch acao {
        case .permitir: tr("Permitir", "Allow")
        case .permitirSempre: tr("Sempre permitir", "Always allow")
        case .negar: tr("Negar", "Deny")
        case .responder: tr("Responder", "Reply")
        case .abrirNoClaude: tr("Abrir no \(pendencia.produto.nome)", "Open in \(pendencia.produto.nome)")
        case .dispensar: pendencia.tipo == .sessaoTravada ? tr("Ignorar", "Ignore") : tr("Dispensar", "Dismiss")
        case .criarSessao: tr("Criar sessão", "Create session")
        case .fazerAqui: tr("Fazer aqui", "Do it here")
        case .descartarSugestao: tr("Descartar", "Discard")
        }
    }
}
