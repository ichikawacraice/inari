import AppKit
import Foundation
import InariNucleo
import Observation

/// A música tocando agora (INA-F53): lê pelo processo do MediaRemote e, se ele desistir, pelas
/// notificações do Music e do Spotify. Reavalia o detector a cada leitura e a cada segundo.
@MainActor @Observable
final class ModeloDaMusica {
    private(set) var situacao: SituacaoDaMusica = .nada
    /// Chamado só quando `dancando` muda.
    @ObservationIgnored var aoMudarDanca: (Bool) -> Void = { _ in }

    /// Capa da faixa; `nil` sem capa. Decodificada uma vez por capa nova.
    var capa: NSImage? {
        guard let dados = situacao.faixa?.capa else { return nil }
        if dados != capaDecodificada?.dados { capaDecodificada = (dados, NSImage(data: dados)) }
        return capaDecodificada?.imagem
    }
    @ObservationIgnored private var capaDecodificada: (dados: Data, imagem: NSImage?)?
    /// O app que toca; `nil` sem pid.
    var app: NSRunningApplication? {
        guard let pid = situacao.faixa?.pid, pid > 0 else { return nil }
        return NSRunningApplication(processIdentifier: pid)
    }

    @ObservationIgnored private var ligado = false
    @ObservationIgnored private var detector = DetectorDeMusica()
    @ObservationIgnored private var ultimaFaixa: FaixaTocando?
    @ObservationIgnored private var processo: ProcessoDaMidia?
    @ObservationIgnored private var leitura: Task<Void, Never>?
    @ObservationIgnored private var relogio: Task<Void, Never>?
    @ObservationIgnored private var observadores: [NSObjectProtocol] = []
    /// O stream do processo terminou (ele desistiu ou não há dylib): vale a reserva.
    @ObservationIgnored private var reservaAtiva = false

    private static let nomeDaDylib = "libInariMidia.dylib"
    private static let notificacoes = ["com.apple.Music.playerInfo", "com.spotify.client.PlaybackStateChanged"]
    /// Os apps da reserva: se um fecha (ou cai) tocando, nenhuma notificação diz que parou.
    nonisolated private static let appsDaReserva: Set<String> = ["com.apple.Music", "com.spotify.client"]
    @ObservationIgnored private var observadorDeFechamento: NSObjectProtocol?

    func ligar(_ sim: Bool) {
        guard sim != ligado else { return }
        ligado = sim
        if sim { subir() } else { descer() }
    }

    func tocarPausar() { enviar(.tocarPausar) }
    func proxima() { enviar(.proxima) }
    func anterior() { enviar(.anterior) }

    private func enviar(_ comando: ComandoDeMidia) {
        if !comando.enviar() { NSLog("Inari: o comando de mídia %u não foi aceito", comando.rawValue) }
    }

    private func subir() {
        detector = DetectorDeMusica()
        ultimaFaixa = nil
        observarNotificacoes()
        if let dylib = Self.acharDylib() {
            reservaAtiva = false
            let processo = ProcessoDaMidia(dylib: dylib)
            self.processo = processo
            leitura = Task { [weak self] in
                for await faixa in processo.faixas() {
                    guard let self, self.ligado, self.processo === processo else { return }
                    self.receber(faixa)
                }
                guard let self, self.ligado, self.processo === processo else { return }
                self.reservaAtiva = true
                self.receber(nil)
            }
        } else {
            reservaAtiva = true
        }
        relogio = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, self.ligado else { return }
                if self.situacao != .nada { self.reavaliar() }
            }
        }
    }

    private func descer() {
        processo?.parar()
        processo = nil
        leitura?.cancel()
        leitura = nil
        relogio?.cancel()
        relogio = nil
        for o in observadores { DistributedNotificationCenter.default().removeObserver(o) }
        observadores = []
        if let o = observadorDeFechamento { NSWorkspace.shared.notificationCenter.removeObserver(o) }
        observadorDeFechamento = nil
        reservaAtiva = false
        ultimaFaixa = nil
        aplicar(.nada)
    }

    private func observarNotificacoes() {
        let centro = DistributedNotificationCenter.default()
        observadores = Self.notificacoes.map { nome in
            centro.addObserver(forName: Notification.Name(nome), object: nil, queue: .main) { [weak self] n in
                let faixa = LeituraDaMidia.deNotificacao(n.userInfo ?? [:])
                MainActor.assumeIsolated { self?.receberDaReserva(faixa) }
            }
        }
        observadorDeFechamento = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let bundle = app?.bundleIdentifier, Self.appsDaReserva.contains(bundle) else { return }
            MainActor.assumeIsolated { self?.receberDaReserva(nil) }
        }
    }

    private func receberDaReserva(_ faixa: FaixaTocando?) {
        guard ligado, reservaAtiva else { return }
        receber(faixa)
    }

    private func receber(_ faixa: FaixaTocando?) {
        ultimaFaixa = faixa
        reavaliar()
    }

    private func reavaliar() {
        aplicar(detector.avaliar(ultimaFaixa, ligado: ligado, em: Date()))
    }

    private func aplicar(_ nova: SituacaoDaMusica) {
        let dancava = situacao.dancando
        if nova != situacao { situacao = nova }
        if nova.dancando != dancava { aoMudarDanca(nova.dancando) }
    }

    /// Caminho absoluto da dylib: dentro do .app, ou ao lado do executável (`swift run`).
    private static func acharDylib() -> URL? {
        var candidatas = [Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/\(nomeDaDylib)")]
        if let exe = Bundle.main.executableURL {
            candidatas.append(exe.deletingLastPathComponent().appendingPathComponent(nomeDaDylib))
        }
        return candidatas.map { $0.resolvingSymlinksInPath().standardizedFileURL }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }
}
