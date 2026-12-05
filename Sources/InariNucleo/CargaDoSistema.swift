import Darwin
import Foundation

/// Ticks acumulados de CPU do sistema (usuário, sistema, nice e ocioso).
public struct TicksDeCPU: Sendable, Equatable {
    public var usuario: UInt64
    public var sistema: UInt64
    public var nice: UInt64
    public var ocioso: UInt64

    public init(usuario: UInt64, sistema: UInt64, nice: UInt64, ocioso: UInt64) {
        self.usuario = usuario
        self.sistema = sistema
        self.nice = nice
        self.ocioso = ocioso
    }
}

/// % de CPU ocupada entre duas leituras. `nil` se o total não cresceu ou se algum contador voltou.
public func porcentoDeCPU(antes: TicksDeCPU, depois: TicksDeCPU) -> Double? {
    guard depois.usuario >= antes.usuario, depois.sistema >= antes.sistema,
          depois.nice >= antes.nice, depois.ocioso >= antes.ocioso else { return nil }
    let ocupado = (depois.usuario - antes.usuario) + (depois.sistema - antes.sistema) + (depois.nice - antes.nice)
    let total = ocupado + (depois.ocioso - antes.ocioso)
    guard total > 0 else { return nil }
    return 100 * Double(ocupado) / Double(total)
}

/// "Memória usada" do Monitor de Atividade: (internas − purgáveis) + presas + comprimidas, em bytes.
public func memoriaUsada(internas: UInt64, purgaveis: UInt64, presas: UInt64, comprimidas: UInt64, tamanhoDaPagina: UInt64) -> Int64 {
    let paginas = (internas > purgaveis ? internas - purgaveis : 0) + presas + comprimidas
    return Int64(clamping: paginas &* tamanhoDaPagina)
}

/// Uma leitura da carga do sistema; `cpu` é `nil` sem amostra anterior utilizável.
public struct CargaDoSistema: Sendable, Equatable {
    public let cpu: Double?
    public let memoria: Int64
    public let memoriaTotal: Int64

    public init(cpu: Double?, memoria: Int64, memoriaTotal: Int64) {
        self.cpu = cpu
        self.memoria = memoria
        self.memoriaTotal = memoriaTotal
    }
}

/// Lê CPU e memória do sistema pelo Mach (microssegundos por leitura). Guarda os ticks da leitura anterior.
public final class LeitorDeCarga: @unchecked Sendable {
    private let trava = NSLock()
    private var anteriores: TicksDeCPU?
    /// Uma referência só: cada `mach_host_self()` soma um direito de porta que ninguém devolve.
    private static let host = mach_host_self()

    public init() {}

    public func ler() -> CargaDoSistema {
        let total = Int64(clamping: ProcessInfo.processInfo.physicalMemory)
        var cpu: Double?
        if let agora = Self.ticksAtuais() {
            trava.lock()
            if let antes = anteriores { cpu = porcentoDeCPU(antes: antes, depois: agora) }
            anteriores = agora
            trava.unlock()
        }
        return CargaDoSistema(cpu: cpu, memoria: Self.memoriaAtual(), memoriaTotal: total)
    }

    private static func ticksAtuais() -> TicksDeCPU? {
        var info = host_cpu_load_info()
        var contagem = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(contagem)) {
                host_statistics(Self.host, HOST_CPU_LOAD_INFO, $0, &contagem)
            }
        }
        guard r == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks
        return TicksDeCPU(
            usuario: UInt64(t.0), sistema: UInt64(t.1), nice: UInt64(t.3), ocioso: UInt64(t.2)
        )
    }

    private static func memoriaAtual() -> Int64 {
        var info = vm_statistics64()
        var contagem = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(contagem)) {
                host_statistics64(Self.host, HOST_VM_INFO64, $0, &contagem)
            }
        }
        guard r == KERN_SUCCESS else { return 0 }
        let pagina = UInt64(sysconf(_SC_PAGESIZE))
        return memoriaUsada(
            internas: UInt64(info.internal_page_count), purgaveis: UInt64(info.purgeable_count),
            presas: UInt64(info.wire_count), comprimidas: UInt64(info.compressor_page_count),
            tamanhoDaPagina: pagina
        )
    }
}

/// "CPU 12% · 18,3 GB"; sem CPU, "CPU – · 18,3 GB".
public func textoDaCargaNaBarra(_ c: CargaDoSistema) -> String {
    let cpu = c.cpu.map(textoDePorcento) ?? "–"
    return "CPU \(cpu) · \(textoDeBytes(c.memoria))"
}
