import AppKit
import InariNucleo
import SwiftUI

/// Aba Ajustes da ilha: só as configurações mais usadas; o resto fica na janela de configurações.
struct AjustesView: View {
    @Bindable var modelo: ModeloDoApp
    var modo: ModoDaIlha = .normal

    private var medidas: MedidasDaIlha { .de(modo) }

    init(modelo: ModeloDoApp, modo: ModoDaIlha) {
        self.modelo = modelo
        self.modo = modo
    }

    var body: some View {
        // Sem `ScrollView` própria: a ilha rola e mede o conteúdo inteiro.
        VStack(spacing: 8) {
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow(alignment: .top) {
                    cartaoDeLembretes
                    cartaoDaIlha
                }
            }
            Button("Todas as configurações") { modelo.abrirConfiguracoes() }
                .buttonStyle(BotaoContorno(altura: medidas.botao, borda: Paleta.laranja))
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cartaoDeLembretes: some View {
        let lembretes = modelo.ajustes.lembretes
        return cartao("Lembretes") {
            linha("Beber água · \(lembretes.minutos(.agua)) min") {
                Chave(ligada: $modelo.ajustes.lembretes.agua, rotulo: "Lembrar de beber água")
            }
            linha("Levantar e alongar · \(lembretes.minutos(.alongar)) min") {
                Chave(ligada: $modelo.ajustes.lembretes.alongar, rotulo: "Lembrar de levantar e alongar")
            }
            Text(lembretes.resumoDoHorario)
                .font(.system(size: 12))
                .foregroundStyle(Paleta.secundario)
                .frame(minHeight: medidas.linhaDeAjuste, alignment: .leading)
        }
    }

    private var cartaoDaIlha: some View {
        cartao("Ilha") {
            linha("Tamanho") { seletorDeTamanho }
            linha("Tela") { SeletorDeTela(tela: $modelo.ajustes.tela) }
            linha("Abrir sozinha com aviso") {
                Chave(ligada: $modelo.ajustes.abrirSozinha, rotulo: "Abrir a ilha sozinha quando chegar aviso")
            }
            linha("Mostrar cota na barra") {
                Chave(ligada: $modelo.ajustes.mostrarCota, rotulo: "Mostrar a cota da conta em uso na barra")
            }
            if LeitorDeReuniao.disponivel {
                linha("Discreta ao compartilhar a tela") {
                    Chave(ligada: $modelo.ajustes.reuniaoAutomatica, rotulo: "Ficar discreta ao compartilhar a tela")
                }
            } else {
                linha("Discreta ao compartilhar a tela") {
                    Text("indisponível nesta versão do macOS")
                        .font(.system(size: 12))
                        .foregroundStyle(Paleta.secundario)
                }
            }
            linha("Música tocando") {
                Chave(ligada: $modelo.ajustes.musica, rotulo: "Mostrar a música tocando na ilha")
            }
        }
    }

    private var seletorDeTamanho: some View {
        HStack(spacing: 2) {
            ForEach(ModoDaIlha.allCases, id: \.self) { opcao in
                let ativo = modelo.ajustes.modo == opcao
                Button(opcao == .compacto ? "Compacto" : "Normal") { modelo.ajustes.modo = opcao }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ativo ? Paleta.sobreLaranja : Paleta.texto)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(ativo ? Paleta.laranja : Color.clear, in: Capsule())
                    .accessibilityLabel(opcao == .compacto ? "Tamanho compacto" : "Tamanho normal")
                    .accessibilityAddTraits(ativo ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Paleta.preto, in: Capsule())
    }

    private func cartao<Conteudo: View>(_ titulo: String, @ViewBuilder _ conteudo: () -> Conteudo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(titulo.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Paleta.laranja)
                .padding(.bottom, 4)
            conteudo()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 14))
    }

    private func linha<Controle: View>(_ texto: String, @ViewBuilder _ controle: () -> Controle) -> some View {
        HStack(spacing: 8) {
            Text(texto)
                .font(.system(size: 13))
                .foregroundStyle(Paleta.texto)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            controle()
        }
        .frame(minHeight: medidas.linhaDeAjuste)
    }
}

/// Chave laranja (ligada) ou cinza (desligada), 36 × 20, com área de toque de 44 × 30.
private struct Chave: View {
    @Binding var ligada: Bool
    let rotulo: String

    var body: some View {
        Button { ligada.toggle() } label: {
            ZStack(alignment: ligada ? .trailing : .leading) {
                Capsule().fill(ligada ? Paleta.laranja : Paleta.contorno)
                Circle().fill(ligada ? Paleta.sobreLaranja : Paleta.texto)
                    .padding(2)
            }
            .frame(width: 36, height: 20)
            .frame(width: 44, height: 30)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.15), value: ligada)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rotulo)
        .accessibilityValue(ligada ? "ligado" : "desligado")
        .accessibilityAddTraits(.isToggle)
    }
}

/// Lista de telas para a ilha. A janela de configurações usa a mesma.
struct SeletorDeTela: View {
    @Binding var tela: PreferenciaDeTela

    private var nomesLigados: [String] {
        NSScreen.screens.filter { $0.safeAreaInsets.top <= 0 }.map(\.localizedName)
    }

    var body: some View {
        Picker("Tela", selection: $tela) {
            Text("MacBook (com notch)").tag(PreferenciaDeTela.comNotch)
            ForEach(opcoesPorNome, id: \.self) { nome in
                Text(rotulo(do: nome)).tag(PreferenciaDeTela.nome(nome))
            }
            Text("A tela onde está o mouse").tag(PreferenciaDeTela.mouse)
            Text("A tela principal").tag(PreferenciaDeTela.principal)
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel("Tela da ilha")
    }

    /// Telas sem notch; a preferência por uma tela desligada continua na lista.
    private var opcoesPorNome: [String] {
        var nomes = nomesLigados
        if case .nome(let guardado) = tela, !NSScreen.screens.map(\.localizedName).contains(guardado) {
            nomes.append(guardado)
        }
        return nomes
    }

    private func rotulo(do nome: String) -> String {
        NSScreen.screens.map(\.localizedName).contains(nome) ? nome : nome + " (desligada)"
    }
}
