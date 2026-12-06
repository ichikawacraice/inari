import Foundation

public enum Caminhos {
    /// `~/Library/Application Support/Inari/`
    public static var pastaDeDados: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Inari", directoryHint: .isDirectory)
    }

    /// `~/Library/Application Support/Inari/inari.sock`
    public static var socket: URL {
        pastaDeDados.appending(path: "inari.sock", directoryHint: .notDirectory)
    }

    /// `~/.claude/settings.json`
    public static var ajustesDoClaude: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".claude/settings.json", directoryHint: .notDirectory)
    }

    /// `~/Library/Application Support/Inari/cofre/`: o `inari-cofre` instalado fora do app (INA-F31).
    public static var pastaDoCofre: URL {
        pastaDeDados.appending(path: "cofre", directoryHint: .isDirectory)
    }

    /// `~/Library/Application Support/Inari/cotas.json`
    public static var cacheDeCotas: URL {
        pastaDeDados.appending(path: "cotas.json", directoryHint: .notDirectory)
    }

    /// `~/Library/Application Support/Inari/raposinha.json`
    public static var raposinha: URL {
        pastaDeDados.appending(path: "raposinha.json", directoryHint: .notDirectory)
    }

    /// `~/Library/Application Support/Inari/paradas-por-cota.json`
    public static var paradasPorCota: URL {
        pastaDeDados.appending(path: "paradas-por-cota.json", directoryHint: .notDirectory)
    }

    /// `~/Library/Application Support/Inari/caixa/`
    public static var caixa: URL {
        pastaDeDados.appending(path: "caixa", directoryHint: .isDirectory)
    }

    /// `~/Library/Application Support/Inari/agenda.json`
    public static var agenda: URL {
        pastaDeDados.appending(path: "agenda.json", directoryHint: .notDirectory)
    }

    /// `~/Library/Application Support/Inari/avisos-das-donas.json`: o marcador das notificações (INA-F91).
    public static var avisosDasDonas: URL {
        pastaDeDados.appending(path: "avisos-das-donas.json", directoryHint: .notDirectory)
    }

    /// `~/Library/Application Support/Inari/lojinha.json`
    public static var lojinha: URL {
        pastaDeDados.appending(path: "lojinha.json", directoryHint: .notDirectory)
    }
}
