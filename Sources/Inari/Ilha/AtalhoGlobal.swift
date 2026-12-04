import Carbon.HIToolbox
import Foundation
import InariNucleo

/// Atalho de teclado global pelo Carbon (`RegisterEventHotKey`): funciona com qualquer app na frente
/// e não pede a permissão de Acessibilidade, ao contrário de um monitor global de teclas.
@MainActor
final class AtalhoGlobal {
    /// 'INRI' em OSType.
    private static let assinatura: OSType = 0x494E_5249
    private static let identificador: UInt32 = 1

    private let aoDisparar: @MainActor () -> Void
    private var registro: EventHotKeyRef?
    private var tratador: EventHandlerRef?

    init(aoDisparar: @escaping @MainActor () -> Void) {
        self.aoDisparar = aoDisparar
        instalarTratador()
    }

    /// Troca o atalho registrado; `desligado` só desfaz o anterior.
    func registrar(_ atalho: AtalhoDaIlha) {
        desfazer()
        guard let codigo = atalho.codigoDaTecla else { return }
        let id = EventHotKeyID(signature: Self.assinatura, id: Self.identificador)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(codigo, atalho.modificadores, id, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            NSLog("Inari: não consegui registrar o atalho \(atalho.rotulo) (status \(status)); outro app pode estar usando.")
            return
        }
        registro = ref
    }

    func desfazer() {
        if let registro { UnregisterEventHotKey(registro) }
        registro = nil
    }

    private func instalarTratador() {
        var tipo = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let contexto = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, evento, contexto in
                guard let evento, let contexto else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                let lido = GetEventParameter(
                    evento, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard lido == noErr, id.signature == AtalhoGlobal.assinatura else {
                    return OSStatus(eventNotHandledErr)
                }
                // O Carbon entrega na thread principal (alvo do app).
                MainActor.assumeIsolated {
                    Unmanaged<AtalhoGlobal>.fromOpaque(contexto).takeUnretainedValue().aoDisparar()
                }
                return noErr
            }, 1, &tipo, contexto, &tratador)
        if status != noErr { NSLog("Inari: não consegui instalar o tratador do atalho (status \(status)).") }
    }
}
