import Foundation
import InariNucleo
import Observation

/// O uso do computador (INA-F73): a amostra por grupo da aba Uso (`ps`, 5 s) e a leitura barata de CPU e
/// memória da pílula fechada (Mach, 2 s). Cada coleta só roda enquanto algo a mostra.
@MainActor @Observable
final class ModeloDeUso {
    private(set) var amostra: AmostraDeUso?
    private(set) var carga: CargaDoSistema?

    @ObservationIgnored private let coleta: ColetaDeUso
    @ObservationIgnored private var tarefaDaAba: Task<Void, Never>?
    @ObservationIgnored private var tarefaDaBarra: Task<Void, Never>?
    @ObservationIgnored private var abaLigada = false
    @ObservationIgnored private var barraLigada = false
    @ObservationIgnored private var parado = false
    private static let intervaloDaAba: Duration = .seconds(5)
    private static let intervaloDaBarra: Duration = .seconds(2)

    init(titulos: TitulosDasSessoes) {
        self.coleta = ColetaDeUso(lerTitulos: { titulos.valor })
    }

    /// Liga ou desliga cada coleta; só age quando o valor muda. Desligar a barra zera a leitura.
    func ajustar(aba: Bool, barra: Bool) {
        guard !parado else { return }
        if aba != abaLigada {
            abaLigada = aba
            tarefaDaAba?.cancel()
            tarefaDaAba = nil
            if aba { iniciarAba() }
        }
        if barra != barraLigada {
            barraLigada = barra
            tarefaDaBarra?.cancel()
            tarefaDaBarra = nil
            if barra { iniciarBarra() } else if carga != nil { carga = nil }
        }
    }

    func parar() {
        parado = true
        abaLigada = false
        barraLigada = false
        tarefaDaAba?.cancel()
        tarefaDaAba = nil
        tarefaDaBarra?.cancel()
        tarefaDaBarra = nil
    }

    private func iniciarAba() {
        let coleta = coleta
        tarefaDaAba = Task { [weak self] in
            while !Task.isCancelled {
                let nova = await coleta.amostra()
                guard !Task.isCancelled, let self else { return }
                if self.amostra != nova { self.amostra = nova }
                try? await Task.sleep(for: Self.intervaloDaAba)
            }
        }
    }

    private func iniciarBarra() {
        // Leitor novo a cada ligada: os ticks de uma leitura antiga dariam uma média de minutos.
        let leitor = LeitorDeCarga()
        tarefaDaBarra = Task { [weak self] in
            while !Task.isCancelled {
                let nova = leitor.ler()
                guard !Task.isCancelled, let self else { return }
                if self.carga != nova { self.carga = nova }
                try? await Task.sleep(for: Self.intervaloDaBarra)
            }
        }
    }
}
