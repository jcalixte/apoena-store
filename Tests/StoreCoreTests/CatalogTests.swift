import Foundation
import Testing

@testable import StoreCore

struct CatalogTests {
    func realCatalog() throws -> Catalog {
        let tap = try BrewTapInfo.decode(Fixture.data("tap-info.json"))
        let casks = try BrewInfo.decode(Fixture.data("casks.json")).casks
        let formulas = try BrewInfo.decode(Fixture.data("formulas.json")).formulae
        return Catalog.build(tapInfo: tap, casks: casks, formulas: formulas)
    }

    @Test("tap-info lists the tap's casks and formulas by full name, and where it lives")
    func tapInfo() throws {
        let tap = try #require(try BrewTapInfo.decode(Fixture.data("tap-info.json")))
        #expect(tap.name == "jcalixte/tap")
        #expect(tap.caskTokens?.sorted() == ["jcalixte/tap/cran", "jcalixte/tap/starkit"])
        #expect(tap.formulaNames?.sorted() == ["jcalixte/tap/printboard", "jcalixte/tap/tinyimg"])
        #expect(tap.path?.hasSuffix("Taps/jcalixte/homebrew-tap") == true)
    }

    @Test("real brew JSON: Cran and Starkit are apps, tinyimg and printboard are tools")
    func sections() throws {
        let catalog = try realCatalog()
        #expect(catalog.apps.map(\.token) == ["cran", "starkit"])
        #expect(catalog.tools.map(\.token) == ["printboard", "tinyimg"])
        #expect(catalog.updates.isEmpty)
    }

    @Test("a cask carries its versions, app bundle, needs and caveats")
    func cask() throws {
        let cran = try #require(try realCatalog().item(id: "jcalixte/tap/cran"))
        #expect(cran.kind == .app)
        #expect(cran.name == "Cran")
        #expect(cran.latestVersion == "1.2.0")
        #expect(cran.installedVersion == "1.2.0")
        #expect(cran.appBundleName == "Cran.app")
        #expect(cran.formulaDependencies == ["pngquant", "oxipng"])
        #expect(cran.minimumMacOS == "14")
        #expect(cran.minimumMacOSName == "macOS 14 Sonoma")
        #expect(cran.caveats?.hasPrefix("Cran answers") == true)
        #expect(cran.gitHubRepo == GitHubRepo(owner: "jcalixte", name: "cran"))
        #expect(cran.desc != nil)
    }

    @Test("a formula carries its versions and dependencies, and its repo from the homepage")
    func formula() throws {
        let catalog = try realCatalog()
        let tinyimg = try #require(catalog.item(id: "jcalixte/tap/tinyimg"))
        #expect(tinyimg.kind == .tool)
        #expect(tinyimg.latestVersion == "1.3.1")
        #expect(tinyimg.installedVersion == "1.3.1")
        #expect(tinyimg.formulaDependencies.contains("oxipng"))
        #expect(tinyimg.appBundleName == nil)

        let printboard = try #require(catalog.item(id: "jcalixte/tap/printboard"))
        #expect(printboard.latestVersion == "1.8.0")
        #expect(printboard.caveats?.contains("printboard setup") == true)
        #expect(printboard.gitHubRepo == GitHubRepo(owner: "jcalixte", name: "board-setup"))
    }

    @Test("an installed item older than the tap is an update even when brew does not say so")
    func staleOutdated() {
        let old = CatalogItem(
            kind: .app, token: "cran", fullToken: "jcalixte/tap/cran", name: "Cran",
            latestVersion: "1.2.0", installedVersion: "1.0.1")
        let current = CatalogItem(
            kind: .app, token: "starkit", fullToken: "jcalixte/tap/starkit", name: "Starkit",
            latestVersion: "0.4.0", installedVersion: "0.4.0")
        let absent = CatalogItem(
            kind: .tool, token: "tinyimg", fullToken: "jcalixte/tap/tinyimg", name: "tinyimg",
            latestVersion: "1.3.1")
        let catalog = Catalog(items: [current, absent, old])
        #expect(catalog.updates.map(\.token) == ["cran"])
        #expect(catalog.apps.map(\.token) == ["cran", "starkit"])
        #expect(!absent.isOutdated)
    }

    @Test("unknown and missing fields do not fail the decode")
    func lenient() throws {
        let json = """
            {"casks": [{"token": "x", "artifacts": [{"uninstall": [{"quit": "a"}]}, \
            {"app": [{"target": "y"}, "X.app"]}], "depends_on": {}, "new_field": 1}]}
            """
        let info = try BrewInfo.decode(Data(json.utf8))
        let item = CatalogItem(cask: try #require(info.casks.first))
        #expect(item.name == "x")
        #expect(item.fullToken == "x")
        #expect(item.appBundleName == "X.app")
        #expect(info.formulae.isEmpty)
    }
}
