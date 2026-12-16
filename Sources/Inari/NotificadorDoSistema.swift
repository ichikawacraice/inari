import Foundation
import InariNucleo
import UserNotifications

/// Notificações do macOS para as entregas, paradas e perguntas das donas (INA-F91).
/// O clique abre a ilha na aba do aviso.
@MainActor
final class NotificadorDoSistema: NSObject, UNUserNotificationCenterDelegate {
    nonisolated private static let chaveDoDestino = "destino"
    private static let categoria = "inari.donas"

    var aoClicar: (DestinoDoAviso) -> Void = { _ in }
    private var pediu = false

    /// Só funciona dentro do `.app` assinado: sem bundle (`swift run`), o centro não existe e nada sai.
    private var centro: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
    }

    func iniciar() {
        centro?.delegate = self
    }

    /// O macOS mostra o pedido uma vez; depois a escolha mora em Ajustes do Sistema › Notificações.
    func pedirPermissao() {
        guard !pediu, let centro else { return }
        pediu = true
        Task {
            _ = try? await centro.requestAuthorization(options: [.alert, .sound])
        }
    }

    func mostrar(_ avisos: [AvisoDeDona]) {
        guard !avisos.isEmpty, let centro else { return }
        pedirPermissao()
        for aviso in avisos {
            let conteudo = UNMutableNotificationContent()
            conteudo.title = aviso.titulo
            conteudo.body = aviso.corpo
            conteudo.sound = .default
            conteudo.categoryIdentifier = Self.categoria
            conteudo.threadIdentifier = Self.categoria
            conteudo.userInfo = [Self.chaveDoDestino: aviso.destino.rawValue]
            let pedido = UNNotificationRequest(identifier: aviso.id, content: conteudo, trigger: nil)
            // `@Sendable`: o UserNotifications chama a conclusão na fila dele, fora da main. Sem isso o fechamento
            // herda o `@MainActor` da classe e o Swift 6 derruba o app na checagem de isolamento (INA-F94).
            centro.add(pedido) { @Sendable erro in
                if let erro { NSLog("Inari: notificação recusada pelo macOS: \(erro.localizedDescription)") }
            }
        }
    }

    /// Uma notificação por pergunta nova das sessões do Orca; o clique abre a ilha.
    func mostrar(perguntas cartoes: [CartaoDaCaixa]) {
        guard !cartoes.isEmpty, let centro else { return }
        pedirPermissao()
        for cartao in cartoes {
            let conteudo = UNMutableNotificationContent()
            conteudo.title = cartao.projeto.map { "\($0) · \(cartao.titulo)" } ?? cartao.titulo
            conteudo.body = cartao.corpo
            conteudo.sound = .default
            conteudo.categoryIdentifier = Self.categoria
            conteudo.threadIdentifier = Self.categoria
            conteudo.userInfo = [Self.chaveDoDestino: DestinoDoAviso.caixa.rawValue]
            centro.add(UNNotificationRequest(identifier: cartao.id, content: conteudo, trigger: nil)) { @Sendable erro in
                if let erro { NSLog("Inari: notificação recusada pelo macOS: \(erro.localizedDescription)") }
            }
        }
    }

    /// Lembretes rápidos que venceram; só sai se o operador já permitiu (não pede permissão por isso).
    func mostrar(lembretes: [LembreteRapido]) {
        guard !lembretes.isEmpty, let centro else { return }
        let (categoria, chave, titulo) = (Self.categoria, Self.chaveDoDestino, tr("Lembrete", "Reminder"))
        // `@Sendable`: as conclusões chegam fora da main (ver INA-F94 acima).
        centro.getNotificationSettings { @Sendable ajustes in
            guard ajustes.authorizationStatus == .authorized else { return }
            for l in lembretes {
                let conteudo = UNMutableNotificationContent()
                conteudo.title = titulo
                conteudo.body = l.texto
                conteudo.sound = .default
                conteudo.categoryIdentifier = categoria
                conteudo.userInfo = [chave: DestinoDoAviso.caixa.rawValue]
                UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: l.id.uuidString, content: conteudo, trigger: nil)) { @Sendable erro in
                    if let erro { NSLog("Inari: notificação recusada pelo macOS: \(erro.localizedDescription)") }
                }
            }
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Com o Inari em primeiro plano o macOS esconde a notificação por padrão: aqui ela aparece igual.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let bruto = response.notification.request.content.userInfo[Self.chaveDoDestino] as? String
        let destino = bruto.flatMap(DestinoDoAviso.init(rawValue:)) ?? .entregues
        await clicou(destino)
    }

    private func clicou(_ destino: DestinoDoAviso) {
        aoClicar(destino)
    }
}
