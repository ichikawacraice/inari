import Foundation
import Observation
import Synchronization

/// Os idiomas em que o Inari fala. Decisão: docs/adr/2026-12-05-idioma-por-catalogo-em-codigo.md.
public enum Idioma: String, Sendable, CaseIterable {
    case portugues, ingles

    public var locale: Locale {
        switch self {
        case .portugues: Locale(identifier: "pt_BR")
        case .ingles:
            // 24 h, como no português: a hora do app não muda de formato com a língua.
            Locale(components: { var c = Locale.Components(identifier: "en_US"); c.hourCycle = .zeroToTwentyThree; return c }())
        }
    }

    /// O código que vai em `AppleLanguages`, para os textos do próprio macOS seguirem o app.
    public var codigo: String {
        switch self {
        case .portugues: "pt-BR"
        case .ingles: "en"
        }
    }

    /// A primeira língua preferida do macOS que o app fala; nenhuma → inglês.
    public static func doSistema(_ preferidos: [String] = Locale.preferredLanguages) -> Idioma {
        for preferido in preferidos {
            let lingua = preferido.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? ""
            if lingua == "pt" { return .portugues }
            if lingua == "en" { return .ingles }
        }
        return .ingles
    }
}

/// A escolha nos Ajustes: o idioma do sistema ou um fixo, que vence o sistema.
public enum PreferenciaDeIdioma: String, Codable, Sendable, CaseIterable {
    case automatico, portugues, ingles

    public func efetivo(preferidos: [String] = Locale.preferredLanguages) -> Idioma {
        switch self {
        case .automatico: Idioma.doSistema(preferidos)
        case .portugues: .portugues
        case .ingles: .ingles
        }
    }

    /// Os nomes das línguas ficam na própria língua, para quem não lê a outra achar a sua.
    public var rotulo: String {
        switch self {
        case .automatico: tr("Automático (do sistema)", "Automatic (system)")
        case .portugues: "Português"
        case .ingles: "English"
        }
    }
}

/// O idioma em uso. `@Observable`: a tela que leu um `tr(...)` se redesenha quando ele muda.
/// Começa em português até o app aplicar os ajustes, para os testes de texto serem estáveis.
@Observable
public final class IdiomaDoApp: @unchecked Sendable {
    public static let atual = IdiomaDoApp()

    /// Troca o idioma só dentro de uma tarefa (testes paralelos).
    @TaskLocal public static var forcado: Idioma?

    /// O idioma que vale aqui: o forçado da tarefa, senão o do app.
    public static var vigente: Idioma { forcado ?? atual.idioma }

    @ObservationIgnored private let guardado = Mutex(Idioma.portugues)

    public var idioma: Idioma {
        get {
            access(keyPath: \.idioma)
            return guardado.withLock { $0 }
        }
        set {
            withMutation(keyPath: \.idioma) {
                guardado.withLock { $0 = newValue }
            }
        }
    }

    init() {}
}

/// O texto no idioma vigente: o português primeiro, o inglês depois.
public func tr(_ portugues: String, _ ingles: String) -> String {
    switch IdiomaDoApp.vigente {
    case .portugues: portugues
    case .ingles: ingles
    }
}
