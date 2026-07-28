import CustomDump
import Foundation
import SPMLicensesCore
import Testing

@Suite struct PackageResolvedParserTests {
  @Test func parsesVersion1() throws {
    let pins = try PackageResolvedParser.parse(
      Data(
        """
        {
          "object": {
            "pins": [{
              "package": "Example",
              "repositoryURL": "https://github.com/example/repo.git",
              "state": {"revision": "abc123", "version": "1.0.0"}
            }]
          },
          "version": 1
        }
        """.utf8
      )
    )

    expectNoDifference(
      pins,
      [
        PackagePin(
          identity: "Example",
          location: "https://github.com/example/repo.git",
          revision: "abc123"
        )
      ]
    )
  }

  @Test(arguments: [2, 3])
  func parsesModernVersions(version: Int) throws {
    let pins = try PackageResolvedParser.parse(
      Data(
        """
        {
          "pins": [{
            "identity": "example",
            "kind": "remoteSourceControl",
            "location": "git@github.com:example/repo.git",
            "state": {"revision": "def456", "branch": "main"}
          }],
          "version": \(version)
        }
        """.utf8
      )
    )

    expectNoDifference(
      pins,
      [
        PackagePin(
          identity: "example",
          location: "git@github.com:example/repo.git",
          revision: "def456"
        )
      ]
    )
  }

  @Test func rejectsFutureSchema() {
    #expect(throws: SPMLicensesError.unsupportedSchema(4)) {
      try PackageResolvedParser.parse(Data(#"{"pins":[],"version":4}"#.utf8))
    }
  }

  @Test func rejectsMalformedPins() {
    #expect(throws: SPMLicensesError.self) {
      try PackageResolvedParser.parse(
        Data(#"{"pins":[{"identity":"missing-state"}],"version":3}"#.utf8)
      )
    }
  }
}
