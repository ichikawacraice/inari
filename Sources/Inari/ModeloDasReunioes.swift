import AppKit
import EventKit
import Foundation
import InariNucleo
import Observation

/// Acesso do Inari ao Calendário do Mac.
enum AcessoAoCalendario: Sendable {
    case naoPedido, permitido, negado

    static var atual: AcessoAoCalendario {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .permitido
        case .notDetermined: .naoPedido
        default: .negado // restrito, negado ou só escrita
        }
    }
}

/// Ajustes do Sistema › Privacidade e Segurança › Calendários.
@MainActor func abrirAjustesDoCalendario() {
    guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") else { return }
    NSWorkspace.shared.open(url)
}

/// Ajustes do Sistema › Contas de Internet: a conta Google entra por lá e o Calendário do Mac a repassa.
@MainActor func abrirContasDeInternet() {
    guard let url = URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension") else { return }
    NSWorkspace.shared.open(url)
}

/// Reuniões do Calendário do Mac (que já recebe as contas Google): cartão 10 e 1 min antes e o evento em curso,
/// que liga o modo reunião. O acesso só é pedido quando o operador liga a função.
@MainActor @Observable
final class ModeloDasReunioes {
    /// Cartões na tela, um por evento; o de 1 min substitui o de 10.
    private(set) var avisos: [AvisoDeReuniao] = [] {
        didSet { if avisos != oldValue { mudouEm = Date() } }
    }
    /// Última mudança da lista: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast
    /// O evento acontecendo agora; `nil` fora de um ou com a função desligada.
    private(set) var emCurso: EventoDoCalendario?
    private(set) var acesso = AcessoAoCalendario.atual
    /// Os calendários de eventos do Mac, para escolher quais avisam; `conta` separa nomes repetidos ("Feriados").
    private(set) var calendarios: [(id: String, nome: String, conta: String)] = []
    /// Chamado quando entra um cartão novo.
    @ObservationIgnored var aoAvisar: () -> Void = {}
    /// `calendarIdentifier` dos calendários que não avisam.
    @ObservationIgnored var ignorados: Set<String> = []

    @ObservationIgnored private let loja = EKEventStore()
    @ObservationIgnored private var vigia = VigiaDeReunioes()
    @ObservationIgnored private var laco: Task<Void, Never>?
    @ObservationIgnored private var mudouNoCalendario: NSObjectProtocol?
    private static let passo: Duration = .seconds(15)
    /// Só para a prova manual: `INARI_REUNIAO_FALSA=<s>` cria uma reunião de 2 min, com link de Meet, que começa
    /// <s> segundos depois da abertura; dispensa o acesso ao Calendário.
    private static let falsa: EventoDoCalendario? = ProcessInfo.processInfo.environment["INARI_REUNIAO_FALSA"]
        .flatMap(TimeInterval.init).map { segundos in
            let inicio = Date().addingTimeInterval(segundos)
            return EventoDoCalendario(
                id: "falsa", titulo: tr("Reunião de teste", "Test meeting"), inicio: inicio, fim: inicio.addingTimeInterval(120),
                participantes: ["Ana", "Bia"], link: URL(string: "https://meet.google.com/abc-defg-hij"))
        }

    /// Liga ou desliga. Ligar pede o acesso na primeira vez; sem ele, fica parado e a tela de Ajustes explica.
    func ligar(_ ligado: Bool) async {
        parar()
        guard ligado else { return }
        if AcessoAoCalendario.atual == .naoPedido {
            // Pela versão com callback: a `async` manda a loja (não `Sendable`) para fora do MainActor.
            // `@Sendable`: o EventKit responde fora da thread principal; sem isso o app fecha ao permitir.
            await withCheckedContinuation { (fim: CheckedContinuation<Void, Never>) in
                loja.requestFullAccessToEvents { @Sendable _, _ in fim.resume() }
            }
        }
        acesso = AcessoAoCalendario.atual
        guard acesso == .permitido || Self.falsa != nil else { return }
        loja.reset() // a loja criada antes da permissão não enxerga os calendários
        lerCalendarios()
        mudouNoCalendario = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: loja, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.lerCalendarios() }
        }
        laco = Task { [weak self] in
            while !Task.isCancelled {
                self?.conferir(agora: Date())
                try? await Task.sleep(for: Self.passo)
            }
        }
    }

    func parar() {
        laco?.cancel()
        laco = nil
        if let mudouNoCalendario { NotificationCenter.default.removeObserver(mudouNoCalendario) }
        mudouNoCalendario = nil
        avisos = []
        emCurso = nil
    }

    /// Relê o acesso (o operador pode ter mudado nos Ajustes do Sistema).
    func relerAcesso() {
        acesso = AcessoAoCalendario.atual
    }

    /// Entrar: abre o link da chamada (Meet, Zoom, Teams) e tira o cartão.
    func entrar(_ aviso: AvisoDeReuniao) {
        if let link = aviso.evento.link, link.scheme == "https" { NSWorkspace.shared.open(link) }
        dispensar(aviso)
    }

    func dispensar(_ aviso: AvisoDeReuniao) {
        avisos.removeAll { $0.id == aviso.id }
    }

    /// Os eventos de um dia (meia-noite a meia-noite em São Paulo), já filtrados, na ordem do início.
    /// Vazio sem acesso. Para o Resumo da manhã reaproveitar.
    func eventos(do dia: Date) -> [EventoDoCalendario] {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fusoDeSaoPaulo
        let comeco = c.startOfDay(for: dia)
        guard let fim = c.date(byAdding: .day, value: 1, to: comeco) else { return [] }
        return eventos(de: comeco, ate: fim)
    }

    private func eventos(de inicio: Date, ate fim: Date) -> [EventoDoCalendario] {
        let falsa = Self.falsa.map { $0.inicio < fim && $0.fim > inicio ? [$0] : [] } ?? []
        guard AcessoAoCalendario.atual == .permitido else { return falsa }
        let escolhidos = loja.calendars(for: .event).filter { !ignorados.contains($0.calendarIdentifier) }
        guard !escolhidos.isEmpty else { return [] }
        let busca = loja.predicateForEvents(withStart: inicio, end: fim, calendars: escolhidos)
        return (falsa + loja.events(matching: busca).compactMap(Self.converter)).sorted { $0.inicio < $1.inicio }
    }

    /// Sem dia inteiro, sem os recusados e só os que parecem reunião (com participantes ou link).
    private static func converter(_ e: EKEvent) -> EventoDoCalendario? {
        guard !e.isAllDay, e.status != .canceled, let inicio = e.startDate, let fim = e.endDate else { return nil }
        let participantes = e.attendees ?? []
        if participantes.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) { return nil }
        let link = linkDeReuniao(em: [e.url?.absoluteString, e.notes, e.location])
        let nomes = participantes.filter { !$0.isCurrentUser }.map { $0.name ?? $0.url.absoluteString }
        guard !nomes.isEmpty || link != nil else { return nil }
        let id = "\(e.eventIdentifier ?? e.calendarItemIdentifier)@\(Int(inicio.timeIntervalSince1970))"
        return EventoDoCalendario(id: id, titulo: e.title ?? "", inicio: inicio, fim: fim, participantes: nomes, link: link)
    }

    private func lerCalendarios() {
        calendarios = loja.calendars(for: .event)
            .map { (id: $0.calendarIdentifier, nome: $0.title, conta: $0.source?.title ?? "") }
            .sorted { $0.nome.localizedCaseInsensitiveCompare($1.nome) == .orderedAscending }
    }

    /// Lê a janela de agora até depois do maior marco (inclui o que está em curso), vence os avisos e atualiza o em curso.
    private func conferir(agora: Date) {
        let maior = Double(VigiaDeReunioes.marcos.max() ?? 10) * 60
        let eventos = eventos(de: agora, ate: agora.addingTimeInterval(maior + 60))
        emCurso = eventoEmCurso(eventos, agora: agora)
        let ainda = Set(eventos.filter { agora < $0.fim }.map(\.id))
        var lista = avisos.filter { ainda.contains($0.id) } // some no fim do evento (ou se ele saiu do calendário)
        let novos = vigia.vencidos(eventos, agora: agora)
        for aviso in novos {
            lista.removeAll { $0.id == aviso.id }
            lista.append(aviso)
        }
        avisos = lista.sorted { $0.evento.inicio < $1.evento.inicio }
        if !novos.isEmpty { aoAvisar() }
    }
}
