import InariNucleo
import SwiftUI

struct ContasView: View {
    let modelo: ModeloDeContas
    var modo: ModoDaIlha = .normal
    /// A janela de configurações é mais larga que a ilha: cabe mais do e-mail.
    var larguraDoNome: CGFloat = 96

    private var medidas: MedidasDaIlha { .de(modo) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let aviso = modelo.aviso {
                Text(aviso).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            }
            if let fase = modelo.faseDoAdicionar {
                HStack(alignment: .top, spacing: 8) {
                    Text(textoDaFaseDoAdicionar(fase, voltarPara: modelo.voltarPara))
                        .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if case .esperando = fase {
                        Button(tr("Cancelar", "Cancel")) { modelo.cancelarAdicionar() }
                            .buttonStyle(BotaoContorno(altura: 26))
                    }
                }
            } else if modelo.trocando {
                Text(modelo.produtoDaTroca == .codex
                    ? tr("Trocando a conta do Codex…", "Switching the Codex account…")
                    : tr("Trocando… o Claude fecha e abre de novo (pode levar 1 a 2 min). Não abra o Claude até terminar.", "Switching… Claude closes and reopens (this can take 1 to 2 min). Don't open Claude until it finishes."))
                    .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            } else if let mensagem = modelo.mensagem {
                Text(mensagem).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            } else if modelo.precisaPermitir {
                Text(tr("As cotas não estão sendo lidas. Clique em Permitir leitura e escolha Permitir no aviso do macOS.", "Quotas are not being read. Click Allow reading and choose Allow in the macOS prompt."))
                    .font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            }
            // Sem `ScrollView` própria: a ilha rola e mede o conteúdo inteiro.
            tituloDoBloco(.claude)
            cartao(.claude, vazio: tr("Nenhuma conta encontrada", "No accounts found"))
            if modelo.conferindoAdicionar || modelo.pedidoDeAdicionar != nil {
                caixaDeAdicionar
            }
            HStack(spacing: 8) {
                botao
                Button(tr("Adicionar conta", "Add account")) { modelo.pedirAdicionar() }
                    .buttonStyle(BotaoContorno(altura: 26))
                    .disabled(modelo.ocupado || modelo.pedido != nil || modelo.pedidoDeAdicionar != nil
                        || modelo.conferindoAdicionar || modelo.pedidoDeAdicionarCodex != nil)
            }
            tituloDoBloco(.codex).padding(.top, 4)
            cartao(.codex, vazio: tr("Nenhuma conta do Codex. Entre no Codex ou adicione uma.", "No Codex account. Sign in to Codex or add one."))
            blocoDeAdicionarDoCodex
        }
        .onAppear { modelo.telasAbertas += 1 }
        .onDisappear {
            modelo.telasAbertas -= 1
            // A ilha fechando não cancela o que está aberto na janela de configurações, e vice-versa.
            guard modelo.telasAbertas == 0 else { return }
            modelo.cancelarTroca()
            modelo.cancelarPedidoDeAdicionar()
            modelo.cancelarPedidoDeAdicionarCodex()
            modelo.cancelarNome()
        }
    }

    private func tituloDoBloco(_ produto: Produto) -> some View {
        Text(produto.nome).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
    }

    private func cartao(_ produto: Produto, vazio: String) -> some View {
        let doProduto = modelo.linhas.filter { $0.produto == produto }
        return VStack(alignment: .leading, spacing: 0) {
            if doProduto.isEmpty {
                Text(vazio)
                    .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                    .padding(14)
            }
            ForEach(Array(doProduto.enumerated()), id: \.element.id) { indice, linha in
                if indice > 0 { Rectangle().fill(Paleta.trilho).frame(height: 1) }
                LinhaDeContaView(linha: linha, modelo: modelo, modo: modo, medidas: medidas, larguraDoNome: larguraDoNome)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private static var horaDoPrazo: DateFormatter {
        let f = DateFormatter()
        f.locale = IdiomaDoApp.atual.idioma.locale
        f.dateFormat = "HH:mm"
        return f
    }

    @ViewBuilder private var blocoDeAdicionarDoCodex: some View {
        if let fase = modelo.faseDoCodex {
            HStack(alignment: .top, spacing: 8) {
                switch fase {
                case .abrindo:
                    Text(tr("Abrindo o login do Codex…", "Opening the Codex sign-in…"))
                        .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .esperando(let prazo, let endereco):
                    Text(tr("Entre com a outra conta no navegador até \(Self.horaDoPrazo.string(from: prazo)).", "Sign in with the other account in the browser by \(Self.horaDoPrazo.string(from: prazo))."))
                        .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let endereco {
                        Button(tr("Abrir de novo", "Open again")) { NSWorkspace.shared.open(endereco) }
                            .buttonStyle(BotaoContorno(altura: 26))
                    }
                }
                Button(tr("Cancelar", "Cancel")) { modelo.cancelarAdicionarCodex() }
                    .buttonStyle(BotaoContorno(altura: 26))
            }
        } else if modelo.pedidoDeAdicionarCodex != nil {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("O Inari abre o navegador para entrar na OpenAI. Entre com a outra conta (saia da atual no navegador, se preciso) em até 10 min. A conta em uso no Codex não muda.", "Inari opens the browser to sign in to OpenAI. Sign in with the other account (sign out of the current one in the browser if needed) within 10 min. The account in use in Codex does not change."))
                    .font(.system(size: 12)).foregroundStyle(Paleta.texto)
                HStack {
                    Button(tr("Cancelar", "Cancel")) { modelo.cancelarPedidoDeAdicionarCodex() }
                        .buttonStyle(BotaoContorno(altura: 26))
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    Button(tr("Abrir o navegador", "Open the browser")) { modelo.confirmarAdicionarCodex(agora: Date()) }
                        .buttonStyle(BotaoCheio(altura: 26))
                        .disabled(modelo.ocupado)
                }
            }
            .padding(10)
            .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
        } else {
            Button(tr("Adicionar conta do Codex", "Add Codex account")) { modelo.pedirAdicionarCodex() }
                .buttonStyle(BotaoContorno(altura: 26))
                .disabled(modelo.ocupado || modelo.pedido != nil || modelo.pedidoDeAdicionar != nil
                    || modelo.conferindoAdicionar)
        }
    }

    private var caixaDeAdicionar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(modelo.pedidoDeAdicionar?.texto ?? tr("Conferindo as conversas…", "Checking the conversations…"))
                .font(.system(size: 12)).foregroundStyle(Paleta.texto)
            HStack {
                Button(tr("Cancelar", "Cancel")) { modelo.cancelarPedidoDeAdicionar() }
                    .buttonStyle(BotaoContorno(altura: 26))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(tr("Fechar o Claude e adicionar", "Close Claude and add")) { modelo.confirmarAdicionar(agora: Date()) }
                    .buttonStyle(BotaoCheio(altura: 26, fundo: Paleta.vermelho))
                    .disabled(modelo.pedidoDeAdicionar == nil || modelo.ocupado)
            }
        }
        .padding(10)
        .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder private var botao: some View {
        if modelo.trocando || modelo.faseDoAdicionar != nil || modelo.faseDoCodex != nil {
            botaoPequeno(modelo.estadoDaChave == .pronta ? tr("Ler agora", "Read now") : tr("Ler cotas", "Read quotas"), desligado: true) {}
        } else if modelo.lendo || modelo.estadoDaChave == .lendo {
            botaoPequeno(modelo.estadoDaChave == .pronta ? tr("Lendo…", "Reading…") : tr("Esperando o Keychain…", "Waiting for the Keychain…"), desligado: true) {}
        } else if modelo.estadoDaChave == .pronta {
            botaoPequeno(tr("Ler agora", "Read now"), desligado: false) { modelo.lerCotas() }
        } else {
            botaoPequeno(modelo.precisaPermitir ? tr("Permitir leitura", "Allow reading") : tr("Ler cotas", "Read quotas"), desligado: false) { modelo.lerCotas() }
        }
    }

    private func botaoPequeno(_ titulo: String, desligado: Bool, acao: @escaping () -> Void) -> some View {
        Button(titulo, action: acao)
            .buttonStyle(BotaoContorno(altura: 26))
            .disabled(desligado)
    }
}

private struct LinhaDeContaView: View {
    let linha: LinhaDeConta
    let modelo: ModeloDeContas
    let modo: ModoDaIlha
    let medidas: MedidasDaIlha
    let larguraDoNome: CGFloat

    private var compacto: Bool { modo == .compacto }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Grid(alignment: .center, horizontalSpacing: 12) {
                GridRow {
                    Button { modelo.editarNome(linha.id) } label: {
                        HStack(spacing: 4) {
                            Text(linha.nome)
                                .font(.system(size: 13, weight: linha.ativa ? .bold : .semibold))
                                .foregroundStyle(linha.semLeitura ? Paleta.laranja : Paleta.texto)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Image(systemName: "pencil").font(.system(size: 10)).foregroundStyle(Paleta.secundario)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(modelo.ocupado)
                    .help(linha.ativa ? tr("Dar nome", "Rename") : tr("Dar nome ou remover", "Rename or remove"))
                    .contextMenu {
                        Button(tr("Dar nome", "Rename")) { modelo.editarNome(linha.id) }.disabled(modelo.ocupado)
                        if !linha.ativa {
                            Button(tr("Remover…", "Remove…")) { modelo.editarNome(linha.id) }.disabled(modelo.ocupado)
                        }
                    }
                    .accessibilityLabel(tr("Dar nome à conta \(linha.nome)", "Rename account \(linha.nome)"))
                    .gridColumnAlignment(.leading)
                    .frame(width: larguraDoNome, alignment: .leading)
                    barra(
                        rotulo: compacto ? "5 h" : "5 h · \(linha.renovaCincoHoras ?? "—")",
                        uso: linha.usoCincoHoras,
                        cor: linha.cincoHorasNoLimite ? Paleta.vermelho : Paleta.laranja)
                    barra(
                        rotulo: compacto ? tr("sem", "wk") : tr("semana · \(linha.renovaSemana ?? "—")", "week · \(linha.renovaSemana ?? "—")"),
                        uso: linha.usoSemana, cor: Paleta.texto)
                    acao.frame(width: 70, alignment: .trailing)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: medidas.linhaDeConta)
            if let previsao = linha.previsaoDeFim {
                Text(previsao)
                    .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    .padding(.horizontal, 14).padding(.bottom, 6)
            }
            if let pedido = modelo.pedido, pedido.id == linha.id {
                caixa(pedido).padding(.horizontal, 14).padding(.bottom, 12)
            }
            if modelo.editandoNome == linha.id {
                CaixaDeNome(nomeAtual: linha.nome, podeRemover: !linha.ativa, modelo: modelo)
                    .padding(.horizontal, 14).padding(.bottom, 12)
            }
        }
        .help(linha.leitura)
    }

    private func barra(rotulo: String, uso: Double?, cor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(rotulo).foregroundStyle(Paleta.secundario)
                Spacer(minLength: 0)
                Text(uso.map { "\(Int($0.rounded()))%" } ?? "—").foregroundStyle(Paleta.texto)
            }
            .font(.system(size: 11))
            .lineLimit(1)
            GeometryReader { geometria in
                ZStack(alignment: .leading) {
                    Capsule().fill(Paleta.trilho)
                    Capsule().fill(cor)
                        .frame(width: geometria.size.width * min(max((uso ?? 0) / 100, 0), 1))
                }
            }
            .frame(height: 5)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(rotulo)
        .accessibilityValue(uso.map { tr("\(Int($0.rounded())) por cento", "\(Int($0.rounded())) percent") } ?? tr("sem leitura", "no reading"))
    }

    @ViewBuilder private var acao: some View {
        if linha.ativa {
            Text(tr("EM USO", "IN USE"))
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Paleta.sobreLaranja)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Paleta.laranja, in: Capsule())
        } else if linha.podeTrocar {
            Button(tr("Trocar", "Switch")) { modelo.pedirTroca(linha.id) }
                .buttonStyle(BotaoContorno(altura: 26, borda: Paleta.laranja))
                .disabled(modelo.ocupado || modelo.pedido != nil)
                .accessibilityLabel(tr("Trocar para \(linha.nome)", "Switch to \(linha.nome)"))
        }
    }

    private func caixa(_ pedido: ModeloDeContas.PedidoDeTroca) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(pedido.produto == .codex
                ? (pedido.confirmacaoDoCodex ?? tr("Conferindo os processos do Codex…", "Checking the Codex processes…"))
                : (pedido.confirmacao?.texto ?? tr("Conferindo as conversas…", "Checking the conversations…")))
                .font(.system(size: 12)).foregroundStyle(Paleta.texto)
            HStack {
                Button(tr("Cancelar", "Cancel")) { modelo.cancelarTroca() }
                    .buttonStyle(BotaoContorno(altura: 26))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(pedido.produto == .codex ? tr("Trocar a conta do Codex", "Switch the Codex account") : tr("Fechar o Claude e trocar", "Close Claude and switch")) {
                    modelo.confirmarTroca(agora: Date())
                }
                .buttonStyle(BotaoCheio(altura: 26, fundo: pedido.produto == .codex ? Paleta.laranja : Paleta.vermelho))
                .disabled(!pedido.pronto || modelo.lendo)
            }
        }
        .padding(10)
        .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// "Dar nome": campo com o nome atual, Cancelar e Salvar (Enter salva).
private struct CaixaDeNome: View {
    let nomeAtual: String
    let podeRemover: Bool
    let modelo: ModeloDeContas
    @State private var nome = ""
    /// O primeiro clique em "Remover" só pede confirmação.
    @State private var confirmandoRemocao = false
    @FocusState private var focado: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(tr("Nome da conta", "Account name"), text: $nome)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .focused($focado)
                .onSubmit { modelo.salvarNome(nome) }
            if let erro = modelo.erroDoNome {
                Text(erro).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            }
            HStack {
                Button(tr("Cancelar", "Cancel")) { modelo.cancelarNome() }
                    .buttonStyle(BotaoContorno(altura: 26))
                    .keyboardShortcut(.cancelAction)
                if podeRemover {
                    Button(confirmandoRemocao ? tr("Confirmar remoção", "Confirm removal") : tr("Remover", "Remove")) {
                        if confirmandoRemocao { modelo.removerConta() } else { confirmandoRemocao = true }
                    }
                    .buttonStyle(BotaoContorno(altura: 26, borda: Paleta.vermelho))
                    .disabled(modelo.ocupado)
                    .help(tr("Tira a conta da lista. O login fica guardado em removidas/.", "Removes the account from the list. The login is kept in removidas/."))
                }
                Spacer()
                Button(tr("Salvar", "Save")) { modelo.salvarNome(nome) }
                    .buttonStyle(BotaoCheio(altura: 26))
                    .disabled(nome.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || modelo.ocupado)
            }
        }
        .padding(10)
        .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
        .onAppear {
            nome = nomeAtual
            focado = true
        }
    }
}
