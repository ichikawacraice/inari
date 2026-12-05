import Foundation

/// O script do `perl -e` que carrega a `libInariMidia.dylib` e roda o laço dela.
/// O MediaRemote só responde a binário da Apple; o `perl` do sistema serve de hospedeiro.
public enum ScriptDaMidia {
    public static let perl = "/usr/bin/perl"
    public static let codigo =
        #"use DynaLoader; my $l = DynaLoader::dl_load_file($ARGV[0], 0) or die; "#
        + #"my $s = DynaLoader::dl_find_symbol($l, "inari_midia_rodar") or die; "#
        + #"DynaLoader::dl_install_xsub("main::rodar", $s); rodar();"#
}

/// Sobe o `perl` com a dylib, lê uma linha JSON por mudança e reinicia o processo se ele sair.
public final class ProcessoDaMidia: @unchecked Sendable {
    /// Espera entre o perl sair e subir de novo.
    static let esperaParaReiniciar: TimeInterval = 5
    /// Saídas seguidas sem nenhuma linha válida até desistir.
    static let saidasSeguidasMaximas = 3

    private let dylib: URL
    private let trava = NSLock()
    private var processo: Process?
    private var entrada: Pipe?
    private var encerrado = false
    private let acordar = DispatchSemaphore(value: 0)

    public init(dylib: URL) {
        self.dylib = dylib
    }

    /// PID do perl vivo, se houver.
    var pidAtual: Int32? {
        trava.lock()
        defer { trava.unlock() }
        guard let processo, processo.isRunning else { return nil }
        return processo.processIdentifier
    }

    /// Cada linha decodificada (`nil` = nada tocando). Termina em `parar()` ou quando o perl desiste de subir.
    public func faixas() -> AsyncStream<FaixaTocando?> {
        AsyncStream { continuacao in
            let fio = Thread { [self] in
                supervisionar(continuacao)
                continuacao.finish()
            }
            fio.name = "inari.midia"
            fio.start()
            continuacao.onTermination = { [self] _ in parar() }
        }
    }

    /// Encerra o perl, fecha o stdin dele e termina o stream.
    public func parar() {
        trava.lock()
        encerrado = true
        let p = processo
        let e = entrada
        trava.unlock()
        p?.terminate()
        try? e?.fileHandleForWriting.close()
        acordar.signal()
    }

    private var parado: Bool {
        trava.lock()
        defer { trava.unlock() }
        return encerrado
    }

    private func supervisionar(_ continuacao: AsyncStream<FaixaTocando?>.Continuation) {
        var semLinha = 0
        var anterior: FaixaTocando?
        while !parado {
            var recebeuLinha = false
            rodar { linha in
                let decodificada: FaixaTocando?
                do {
                    decodificada = try LeituraDaMidia.decodificar(linha)
                } catch {
                    return  // linha inválida: ignora
                }
                recebeuLinha = true
                guard var nova = decodificada else {
                    anterior = nil
                    continuacao.yield(nil)
                    return
                }
                if nova.capa == nil, let anterior, anterior.id == nova.id { nova.capa = anterior.capa }
                anterior = nova
                continuacao.yield(nova)
            }
            if parado { return }
            semLinha = recebeuLinha ? 0 : semLinha + 1
            if semLinha >= Self.saidasSeguidasMaximas { return }
            _ = acordar.wait(timeout: .now() + Self.esperaParaReiniciar)
        }
    }

    /// Sobe um perl e entrega cada linha até ele sair.
    private func rodar(_ aoReceber: (Data) -> Void) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: ScriptDaMidia.perl)
        p.arguments = ["-e", ScriptDaMidia.codigo, dylib.path]
        let entrada = Pipe()
        let saida = Pipe()
        p.standardInput = entrada
        p.standardOutput = saida
        p.standardError = FileHandle.nullDevice

        trava.lock()
        if encerrado {
            trava.unlock()
            return
        }
        do {
            try p.run()
        } catch {
            trava.unlock()
            return
        }
        processo = p
        self.entrada = entrada
        trava.unlock()
        try? saida.fileHandleForWriting.close()

        var resto = Data()
        let leitura = saida.fileHandleForReading
        while true {
            let pedaco = leitura.availableData
            if pedaco.isEmpty { break }
            resto.append(pedaco)
            while let fim = resto.firstIndex(of: 0x0A) {
                let linha = resto[resto.startIndex..<fim]
                resto = Data(resto[(fim + 1)...])
                if !linha.isEmpty { aoReceber(Data(linha)) }
            }
        }
        p.waitUntilExit()
        try? entrada.fileHandleForWriting.close()
        trava.lock()
        processo = nil
        self.entrada = nil
        trava.unlock()
    }
}

/// Comandos de reprodução enviados ao tocador que o sistema considera o atual.
public enum ComandoDeMidia: UInt32, Sendable {
    case tocarPausar = 2
    case proxima = 4
    case anterior = 5

    private typealias Envio = @convention(c) (UInt32, CFDictionary?) -> Bool

    private static let enviarComando: Envio? = {
        guard let h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW),
              let s = dlsym(h, "MRMediaRemoteSendCommand") else { return nil }
        return unsafeBitCast(s, to: Envio.self)
    }()

    /// `false` se o MediaRemote não carregou ou recusou o comando.
    @discardableResult
    public func enviar() -> Bool {
        guard let envio = Self.enviarComando else { return false }
        return envio(rawValue, nil)
    }
}
