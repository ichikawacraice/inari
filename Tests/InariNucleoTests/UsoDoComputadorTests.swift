import Foundation
import Testing

@testable import InariNucleo

@Suite struct UsoDoComputadorTests {
    @Test func leLinhaDoPS() {
        let linhas = lerTabelaDoPS("  412     1  12,5  20480  1-02:03:04 /usr/bin/node x\nlixo sem formato\n")
        #expect(linhas.count == 1)
        #expect(linhas[0].pid == 412)
        #expect(linhas[0].ppid == 1)
        #expect(linhas[0].cpu == 12.5)
        #expect(linhas[0].rssKb == 20480)
        #expect(linhas[0].segundos == 93784)
        #expect(linhas[0].args == "/usr/bin/node x")
    }

    @Test func argsSaemCortadosEm400() {
        let longo = String(repeating: "a", count: 1000)
        let linhas = lerTabelaDoPS("1 0 0.0 10 00:01 \(longo)")
        #expect(linhas[0].args.count == 400)
    }

    @Test func etimeEmTodosOsFormatos() {
        #expect(segundosDoEtime("00:05") == 5)
        #expect(segundosDoEtime("02:03:04") == 7384)
        #expect(segundosDoEtime("1-02:03:04") == 93784)
        #expect(segundosDoEtime("abc") == 0)
    }

    @Test func soOIdDaSessaoSaiDoAmbiente() {
        let saida = """
              77 /bin/zsh TOKEN=abc CLAUDE_CODE_HOST_SESSION_ID=local_0123abcd-ef SECRET=z
              78 /bin/zsh TOKEN=outro SECRET=y
            """
        let mapa = lerSessoesDoAmbiente(saida)
        #expect(mapa == [77: "local_0123abcd-ef"])
        #expect(!mapa.values.contains { $0.contains("abc") && $0 != "local_0123abcd-ef" })
        #expect(!mapa.values.contains { $0.contains("z") })
    }

    @Test func agrupaPorSessaoDockerSistemaEApp() {
        let tabela = """
              100     1   1.0  1000 10:00 /Applications/Claude.app/Contents/MacOS/Claude
              200   100   2.0  2000 10:00 /bin/zsh -l
              300   200  40.0  3000 01:00 swift test --filter X
              400     1  10.0  4000 05:00 /Applications/Docker.app/Contents/MacOS/com.docker.backend
              500     1   5.0   500 05:00 /usr/libexec/x
              600     1   3.0   600 05:00 /Applications/Safari.app/Contents/MacOS/Safari
            """
        let id = "local_aaaa1111-bb"
        let amostra = agruparUso(
            lerTabelaDoPS(tabela), ambiente: [200: id], titulos: [id: "INA-F60 · Aba Sessões"],
            nucleos: 2, memoriaTotal: 1 << 30, pidProprio: nil, em: Date(timeIntervalSince1970: 0))
        let chaves = amostra.grupos.map(\.id)
        #expect(chaves.first == "sessao:\(id)")
        #expect(Set(chaves) == ["sessao:\(id)", "docker", "sistema", "app:Safari", "app:Claude"])
        let sessao = amostra.grupos[0]
        #expect(sessao.tipo == .sessao)
        #expect(sessao.nome == "INA-F60 · Aba Sessões")
        #expect(sessao.codigo == "INA-F60")
        #expect(sessao.cpu == 21.0)
        #expect(sessao.processos == 2)
        #expect(sessao.trabalhos.map(\.tipo).contains("teste"))
        #expect(amostra.grupos.first { $0.id == "docker" }?.cpu == 5.0)
        #expect(amostra.cpu == 30.5)
        #expect(amostra.memoriaTotal == 1 << 30)
        #expect(amostra.grupos.map(\.cpu) == amostra.grupos.map(\.cpu).sorted(by: >))
    }

    @Test func inariContaComoInari() {
        let tabela = """
              900     1   2.0  900 10:00 /Applications/Inari.app/Contents/MacOS/Inari
              901   900   9.0  100 00:01 /bin/ps -A -o pid=,ppid=,pcpu=,rss=,etime=,args=
              902   900   4.0  200 00:30 /usr/bin/something
            """
        let amostra = agruparUso(
            lerTabelaDoPS(tabela), ambiente: [:], titulos: [:], nucleos: 1, memoriaTotal: 0,
            pidProprio: 900, em: Date(timeIntervalSince1970: 0))
        #expect(amostra.grupos.count == 1)
        #expect(amostra.grupos[0].tipo == .inari)
        #expect(amostra.grupos[0].nome == "Inari")
        #expect(amostra.grupos[0].processos == 2)
        #expect(amostra.cpu == 6.0)
    }

    @Test func raizesParaLerPulaAppsEDaemons() {
        let tabela = """
              100     1   1.0  1000 10:00 /Applications/Claude.app/Contents/MacOS/Claude
              200   100   2.0  2000 10:00 /bin/zsh -l
              300     1   5.0   500 05:00 /usr/libexec/x
              600     1   3.0   600 05:00 /Applications/Safari.app/Contents/MacOS/Safari
              700     1   3.0   600 05:00 /bin/zsh
            """
        #expect(Set(raizesParaLer(lerTabelaDoPS(tabela), pidProprio: nil)) == [200, 700])
    }

    @Test func formataBytesEPorcento() {
        #expect(textoDeBytes(Int64(21.3 * 1024 * 1024 * 1024)) == "21,3 GB")
        #expect(textoDeBytes(512 * 1024 * 1024) == "512 MB")
        #expect(textoDePorcento(4.2) == "4,2%")
        #expect(textoDePorcento(34.4) == "34%")
    }
}
