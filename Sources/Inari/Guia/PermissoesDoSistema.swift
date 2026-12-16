import AppKit
import InariNucleo
import Observation
import UserNotifications

enum EstadoDaPermissao: Sendable {
    case naoPedida, permitida, negada
}

/// As permissões do macOS que o Inari usa, com o estado relido sob demanda (INA-F95).
/// Notificações: avisos das donas (INA-F91). Acessibilidade: apertar os botões do app do Claude.
/// Calendário: reuniões (pedido pelo `ModeloDasReunioes` quando o operador liga a função).
@MainActor @Observable
final class PermissoesDoSistema {
    private(set) var notificacoes: EstadoDaPermissao
    private(set) var acessibilidade: Bool
    private(set) var calendario: AcessoAoCalendario
    /// Estado fixo (capturas do guia): `reler` não muda nada.
    private let fixas: Bool

    init() {
        notificacoes = .naoPedida
        acessibilidade = ApertadorDoClaude.temPermissao
        calendario = .atual
        fixas = false
    }

    init(fixasEm notificacoes: EstadoDaPermissao, acessibilidade: Bool) {
        self.notificacoes = notificacoes
        self.acessibilidade = acessibilidade
        calendario = .naoPedido
        fixas = true
    }

    /// Fora de um `.app` (`swift run`) o centro de notificações não existe.
    var notificacoesDisponiveis: Bool { Bundle.main.bundleIdentifier != nil }


    func reler() async {
        guard !fixas else { return }
        acessibilidade = ApertadorDoClaude.temPermissao
        calendario = .atual
        guard notificacoesDisponiveis else { return }
        notificacoes = switch await Self.estadoDasNotificacoes() {
        case .authorized, .provisional, .ephemeral: .permitida
        case .denied: .negada
        default: .naoPedida
        }
    }

    /// O macOS mostra o pedido só enquanto não houve resposta; depois, só o painel do Sistema muda.
    func pedirNotificacoes() async {
        guard !fixas, notificacoesDisponiveis else { return }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await reler()
    }

    func abrirAjustesDeNotificacoes() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Mostra o pedido do macOS, que leva a Ajustes do Sistema › Privacidade › Acessibilidade.
    func pedirAcessibilidade() {
        guard !fixas else { return }
        ApertadorDoClaude.pedirPermissao()
    }

    nonisolated private static func estadoDasNotificacoes() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}
