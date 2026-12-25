import Testing
@testable import Tacho

/// Erste Tests für reine Funktionen aus Route.swift.
struct ClimbTests {
    @Test func ersterWertSetztNurDenAnker() {
        let (ascent, anchor) = BRouter.climb(ascent: 0, anchor: nil, elevation: 100)
        #expect(ascent == 0)
        #expect(anchor == 100)
    }

    @Test func rauschenUnterDerSchwelleZaehltNicht() {
        let (ascent, anchor) = BRouter.climb(ascent: 0, anchor: 100, elevation: 102, threshold: 3)
        #expect(ascent == 0)
        #expect(anchor == 100)
    }

    @Test func anstiegUeberDerSchwelleZaehlt() {
        let (ascent, anchor) = BRouter.climb(ascent: 10, anchor: 100, elevation: 105, threshold: 3)
        #expect(ascent == 15)
        #expect(anchor == 105)
    }

    @Test func abstiegVerschiebtNurDenAnker() {
        let (ascent, anchor) = BRouter.climb(ascent: 10, anchor: 100, elevation: 90, threshold: 3)
        #expect(ascent == 10)
        #expect(anchor == 90)
    }
}

struct SurfaceTests {
    @Test(arguments: [
        ("highway=residential surface=asphalt", Surface.asphalt),
        ("highway=residential surface=sett", .cobbles),
        ("highway=track surface=gravel", .gravel),
        ("highway=path surface=dirt", .unpaved),
        ("highway=track tracktype=grade1", .asphalt),
        ("highway=track tracktype=grade2", .gravel),
        ("highway=track tracktype=grade4", .unpaved),
        ("highway=track", .unknown),
        ("highway=footway", .unknown),
        ("highway=cycleway", .asphalt),
    ])
    func wegangabenWerdenEingeordnet(tags: String, expected: Surface) {
        #expect(Surface.classify(wayTags: tags) == expected)
    }
}
