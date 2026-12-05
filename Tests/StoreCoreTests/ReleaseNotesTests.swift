import Foundation
import Testing

@testable import StoreCore

struct VersionTests {
    @Test("a leading v, a missing patch, a revision or a build suffix still parse")
    func parsing() {
        #expect(Version("v1.2.0")?.components == [1, 2, 0])
        #expect(Version("1.2")?.components == [1, 2, 0])
        #expect(Version("1.3.1_1")?.components == [1, 3, 1])
        #expect(Version("1.2.0,45")?.components == [1, 2, 0])
        #expect(Version("latest") == nil)
        #expect(Version("") == nil)
    }

    @Test("compared number by number, not as text")
    func ordering() {
        #expect(Version("1.10.0")! > Version("1.9.9")!)
        #expect(Version("v1.2")! == Version("1.2.0")!)
        #expect(Version("0.4.0")! < Version("1.0.0")!)
        #expect(!(Version("1.2.0")! < Version("1.2.0")!))
    }
}

struct GitHubRepoTests {
    @Test("owner and repo from a homepage, a download URL or a .git URL")
    func repo() {
        let cran = GitHubRepo(owner: "jcalixte", name: "cran")
        #expect(GitHubRepo(url: "https://github.com/jcalixte/cran") == cran)
        #expect(
            GitHubRepo(
                url: "https://github.com/jcalixte/cran/releases/download/v1.2.0/Cran-1.2.0.zip")
                == cran)
        #expect(GitHubRepo(url: "https://github.com/jcalixte/cran.git") == cran)
        #expect(GitHubRepo(url: "https://apoena.dev/cran") == nil)
        #expect(GitHubRepo(url: "https://github.com/jcalixte") == nil)
    }
}

struct NotesBetweenTests {
    func cranReleases() throws -> [Release] {
        try Release.decodeList(Fixture.data("cran-releases.json"))
    }

    @Test("from 1.0.1 to 1.2.0: the 1.2.0 and 1.1.0 notes, newest first")
    func range() throws {
        let notes = notesBetween(
            installed: Version("1.0.1")!, latest: Version("1.2.0")!, releases: try cranReleases())
        #expect(notes.map(\.tagName) == ["v1.2.0", "v1.1.0"])
        #expect(notes.first?.publishedAt != nil)
        #expect(notes.first?.body?.contains("## What changed") == true)
    }

    @Test("nothing between equal versions; latest caps releases not yet in the tap")
    func edges() throws {
        let releases = try cranReleases()
        #expect(
            notesBetween(
                installed: Version("1.2.0")!, latest: Version("1.2.0")!, releases: releases
            )
            .isEmpty)
        #expect(
            notesBetween(
                installed: Version("0.1.0")!, latest: Version("1.0.1")!, releases: releases
            )
            .map(\.tagName) == ["v1.0.1", "v1.0.0"])
    }

    @Test("drafts, prereleases and tags that are not versions are left out")
    func skipped() {
        let releases = [
            Release(tagName: "v2.0.0", draft: true),
            Release(tagName: "v1.9.0", prerelease: true),
            Release(tagName: "nightly"),
            Release(tagName: "v1.5.0"),
        ]
        #expect(
            notesBetween(
                installed: Version("1.0.0")!, latest: Version("2.0.0")!, releases: releases
            )
            .map(\.tagName) == ["v1.5.0"])
    }
}

struct MarkdownTests {
    @Test("the notes publish.sh writes: a heading, bullets, paragraphs with inline Markdown")
    func publishNotes() throws {
        let body = try #require(
            try Release.decodeList(Fixture.data("cran-releases.json")).first?.body)
        #expect(
            parse(markdown: body) == [
                .heading(level: 2, text: "What changed"),
                .bullet(text: "say \"them\" when macOS still holds both chords"),
                .bullet(text: "drop em dashes from the Start at Login messages"),
                .bullet(text: "follow the pointer to another screen"),
                .paragraph(text: "Signed with a Developer ID, notarized and stapled."),
                .paragraph(
                    text:
                        "**Full Changelog**: https://github.com/jcalixte/cran/compare/v1.1.0...v1.2.0"
                ),
            ])
    }

    @Test("heading levels, * bullets, continuation lines and wrapped paragraphs")
    func shapes() {
        let text = """
            # One
            ### Three ###
            #### Four
            #not a heading

            * star
              continued
            - dash
            after
            line two\r
            """
        #expect(
            parse(markdown: text) == [
                .heading(level: 1, text: "One"),
                .heading(level: 3, text: "Three"),
                .heading(level: 3, text: "Four"),
                .paragraph(text: "#not a heading"),
                .bullet(text: "star continued"),
                .bullet(text: "dash"),
                .paragraph(text: "after line two"),
            ])
    }
}
