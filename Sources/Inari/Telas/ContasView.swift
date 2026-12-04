import InariNucleo
import SwiftUI

struct ContasView: View {
    let modelo: ModeloDeContas
    var modo: ModoDaIlha = .normal

    private var medidas: MedidasDaIlha { .de(modo) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let aviso = modelo.aviso {
                Text(aviso).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            }
            if modelo.trocando {
                Text("Trocando… o Claude fecha e abre de novo (pode levar 1 a 2 min). Não abra o Claude até terminar.")
                    .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            } else if let mensagem = modelo.mensagem {
                Text(mensagem).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            }
            // Sem `ScrollView` própria: a ilha rola e mede o conteúdo inteiro.
            VStack(alignment: .leading, spacing: 0) {
                if modelo.linhas.isEmpty {
                    Text("Nenhuma conta encontrada")
                        .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                        .padding(14)
                }
                ForEach(Array(modelo.linhas.enumerated()), id: \.element.id) { indice, linha in
                    if indice > 0 { Rectangle().fill(Paleta.trilho).frame(height: 1) }
                    LinhaDeContaView(linha: linha, modelo: modelo, modo: modo, medidas: medidas)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
            botao
        }
        .onDisappear { modelo.cancelarTroca() }
    }

    @ViewBuilder private var botao: some View {
        if modelo.trocando {
            botaoPequeno(modelo.estadoDaChave == .pronta ? "Ler agora" : "Ler cotas", desligado: true) {}
        } else if modelo.lendo || modelo.estadoDaChave == .lendo {
            botaoPequeno(modelo.estadoDaChave == .pronta ? "Lendo…" : "Esperando o Keychain…", desligado: true) {}
        } else if modelo.estadoDaChave == .pronta {
            botaoPequeno("Ler agora", desligado: false) { modelo.lerCotas() }
        } else {
            botaoPequeno("Ler cotas", desligado: false) { modelo.lerCotas() }
        }
    }

    private func botaoPequeno(_ titulo: String, desligado: Bool, acao: @escaping () -> Void) -> some View {
        Button(titulo, action: acao)
            .buttonStyle(BotaoContorno(altura: 26))
            .disabled(desligado)
            .opacity(desligado ? 0.5 : 1)
    }
}

private struct LinhaDeContaView: View {
    let linha: LinhaDeConta
    let modelo: ModeloDeContas
    let modo: ModoDaIlha
    let medidas: MedidasDaIlha

    private var compacto: Bool { modo == .compacto }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Grid(alignment: .center, horizontalSpacing: 12) {
                GridRow {
                    Text(linha.nome)
                        .font(.system(size: 13, weight: linha.ativa ? .bold : .semibold))
                        .foregroundStyle(linha.semLeitura ? Paleta.laranja : Paleta.texto)
                        .lineLimit(1)
                        .gridColumnAlignment(.leading)
                        .frame(width: 82, alignment: .leading)
                    barra(
                        rotulo: compacto ? "5 h" : "5 h · \(linha.renovaCincoHoras ?? "—")",
                        uso: linha.usoCincoHoras,
                        cor: linha.cincoHorasNoLimite ? Paleta.vermelho : Paleta.laranja)
                    barra(
                        rotulo: compacto ? "sem" : "semana · \(linha.renovaSemana ?? "—")",
                        uso: linha.usoSemana, cor: Paleta.texto)
                    acao.frame(width: 70, alignment: .trailing)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: medidas.linhaDeConta)
            if let pedido = modelo.pedido, pedido.id == linha.id {
                caixa(pedido).padding(.horizontal, 14).padding(.bottom, 12)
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
        .accessibilityValue(uso.map { "\(Int($0.rounded())) por cento" } ?? "sem leitura")
    }

    @ViewBuilder private var acao: some View {
        if linha.ativa {
            Text("EM USO")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Paleta.sobreLaranja)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Paleta.laranja, in: Capsule())
        } else if linha.podeTrocar {
            Button("Trocar") { modelo.pedirTroca(linha.id) }
                .buttonStyle(BotaoContorno(altura: 26, borda: Paleta.laranja))
                .disabled(modelo.trocando || modelo.lendo || modelo.pedido != nil)
                .accessibilityLabel("Trocar para \(linha.nome)")
        }
    }

    private func caixa(_ pedido: ModeloDeContas.PedidoDeTroca) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(pedido.confirmacao?.texto ?? "Conferindo as conversas…")
                .font(.system(size: 12)).foregroundStyle(Paleta.texto)
            HStack {
                Button("Cancelar") { modelo.cancelarTroca() }
                    .buttonStyle(BotaoContorno(altura: 26))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Fechar o Claude e trocar") { modelo.confirmarTroca(agora: Date()) }
                    .buttonStyle(BotaoCheio(altura: 26, fundo: Paleta.vermelho))
                    .disabled(pedido.confirmacao == nil || modelo.lendo)
            }
        }
        .padding(10)
        .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
    }
}
