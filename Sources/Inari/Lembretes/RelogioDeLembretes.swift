import AppKit
import InariNucleo
import Observation

/// Acorda no próximo lembrete e entrega ao modelo. A conta de quando vence é da `AgendaDeLembretes`.
@MainActor
final class RelogioDeLembretes {
    private weak var modelo: ModeloDoApp?
    private var agenda: AgendaDeLembretes
    private var configAtual: ConfigDeLembretes
    private var laco: Task<Void, Never>?
    private var despertou: NSObjectProtocol?

    init(modelo: ModeloDoApp) {
        self.modelo = modelo
        configAtual = modelo.ajustes.lembretes
        // Só para a prova manual: substitui os dois intervalos e ignora horário e dias.
        let segundos = ProcessInfo.processInfo.environment["INARI_LEMBRETE_SEGUNDOS"].flatMap(TimeInterval.init)
        agenda = AgendaDeLembretes(agora: Date(), config: configAtual, segundos: segundos)
    }

    func iniciar() {
        despertou = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rearmar() }
        }
        observarConfig()
        rearmar()
    }

    func parar() {
        laco?.cancel()
        if let despertou { NSWorkspace.shared.notificationCenter.removeObserver(despertou) }
        despertou = nil
    }

    func confirmar(_ tipo: TipoDeLembrete) {
        agenda.confirmar(tipo, agora: Date())
        rearmar()
    }

    func adiar(_ tipo: TipoDeLembrete) {
        agenda.adiar(tipo, agora: Date())
        rearmar()
    }

    /// Reage à mudança da configuração dos lembretes e se rearma.
    private func observarConfig() {
        let config = withObservationTracking {
            modelo?.ajustes.lembretes
        } onChange: { [weak self] in
            Task { @MainActor in self?.observarConfig() }
        }
        guard let config, config != configAtual else { return }
        configAtual = config
        agenda.mudar(config) // só aqui: refaz os vencimentos a partir da base
        rearmar()
    }

    /// Recomeça o laço (acordar do Mac, confirmar, adiar) sem mexer nos vencimentos.
    private func rearmar() {
        laco?.cancel()
        laco = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let agora = Date()
                entregar(agenda.vencidos(agora: agora))
                let espera = agenda.proximoDespertar().map { max($0.timeIntervalSince(agora), 0) } ?? 60
                try? await Task.sleep(for: .seconds(espera))
            }
        }
    }

    private func entregar(_ tipos: [TipoDeLembrete]) {
        guard let modelo, !tipos.isEmpty else { return }
        modelo.lembretes.append(contentsOf: tipos)
        for tipo in tipos { modelo.humor.lembreteChegou(tipo) }
        modelo.pedirParaAbrir()
    }
}
