import CustomDump
import Dependencies
import DependenciesTestSupport
import Foundation
import SPMLicensesCore
import Testing

@Suite(
  .serialized,
  .dependencies {
    $0.uuid = .incrementing
  }
)
struct LicenseGeneratorTests {
  @Test func generatesDeterministicEscapedPlistsAtAbsolutePaths() async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }
    let input = temporary.url.appendingPathComponent("Package.resolved")
    let output = temporary.url.appendingPathComponent("Absolute Settings.bundle")
    try modernLockfile(
      [
        ("Zeta / unsafe", "https://github.com/acme/zeta.git", "z1"),
        ("alpha", "git@github.com:acme/alpha.git", "a1"),
        ("alpha", "ssh://git@github.com/acme/alpha-copy.git", "a2"),
      ]
    ).write(to: input)

    let scenarios: [String: Scenario] = [
      "zeta": .license("NOTICE.md", "Zeta notice"),
      "alpha": .license("LiCeNsE", "A & <B> — Zażółć"),
      "alpha-copy": .license("LICENSE.txt", "Second alpha"),
    ]

    let report = try await withDependencies {
      $0.httpClient = mockHTTP(scenarios)
    } operation: {
      try await LicenseGenerator().generate(
        inputPath: input.path,
        outputPath: output.path
      )
    }

    expectNoDifference(
      report,
      GenerationReport(generated: 3, warnings: [], outputWritten: true)
    )

    let index = try plist(at: output.appendingPathComponent("Acknowledgments.plist"))
    let entries = try #require(index["PreferenceSpecifiers"] as? [[String: String]])
    expectNoDifference(
      entries,
      [
        [
          "File": "acknowledgments/0001-alpha",
          "Title": "alpha",
          "Type": "PSChildPaneSpecifier",
        ],
        [
          "File": "acknowledgments/0002-alpha",
          "Title": "alpha",
          "Type": "PSChildPaneSpecifier",
        ],
        [
          "File": "acknowledgments/0003-zeta-unsafe",
          "Title": "Zeta / unsafe",
          "Type": "PSChildPaneSpecifier",
        ],
      ]
    )

    let childURL = output.appendingPathComponent("acknowledgments/0001-alpha.plist")
    let child = try plist(at: childURL)
    let specifiers = try #require(child["PreferenceSpecifiers"] as? [[String: String]])
    expectNoDifference(
      specifiers,
      [
        [
          "FooterText": "A & <B> — Zażółć",
          "Title": "alpha",
          "Type": "PSGroupSpecifier",
        ]
      ]
    )
    let serialized = try String(contentsOf: childURL, encoding: .utf8)
    #expect(serialized.contains("A &amp; &lt;B&gt;"))
  }

  @Test func bestEffortReportsEverySkipCategoryAndStillWritesOutput() async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }
    let input = temporary.url.appendingPathComponent("Package.resolved")
    try modernLockfile(
      [
        ("good", "https://github.com/acme/good", "1"),
        ("forbidden", "https://github.com/acme/forbidden", "2"),
        ("missing", "https://github.com/acme/missing", "3"),
        ("rate-limited", "https://github.com/acme/rate", "4"),
        ("malformed", "https://github.com/acme/malformed", "5"),
        ("invalid-utf8", "https://github.com/acme/utf8", "6"),
        ("private-host", "https://gitlab.com/acme/private", "7"),
      ]
    ).write(to: input)

    let report = try await withDependencies {
      $0.httpClient = mockHTTP([
        "good": .license("LICENSE", "MIT"),
        "forbidden": .listingStatus(403),
        "missing": .license("README.md", "ignored"),
        "rate": .listingStatus(429),
        "malformed": .malformedListing,
        "utf8": .invalidUTF8,
      ])
    } operation: {
      try await LicenseGenerator().generate(
        inputPath: input.path,
        outputPath: temporary.url.appendingPathComponent("out").path
      )
    }

    #expect(report.generated == 1)
    #expect(report.skipped == 6)
    #expect(report.outputWritten)
    #expect(report.warnings.contains { $0.reason.contains("HTTP 403") })
    #expect(report.warnings.contains { $0.reason.contains("HTTP 429") })
    #expect(report.warnings.contains { $0.reason.contains("malformed") })
    #expect(report.warnings.contains { $0.reason.contains("valid UTF-8") })
    #expect(report.warnings.contains { $0.reason.contains("no supported root") })
    #expect(report.warnings.contains { $0.reason.contains("only public GitHub") })
  }

  @Test(arguments: [403, 404, 429])
  func neverTreatsErrorResponseBodiesAsLicenses(status: Int) async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }
    let input = temporary.url.appendingPathComponent("Package.resolved")
    try modernLockfile([
      ("example", "https://github.com/acme/example", "abc")
    ]).write(to: input)

    let report = try await withDependencies {
      $0.httpClient = mockHTTP(["example": .rawStatus(status, "LICENSE")])
    } operation: {
      try await LicenseGenerator().generate(
        inputPath: input.path,
        outputPath: temporary.url.appendingPathComponent("out").path
      )
    }

    #expect(report.generated == 0)
    #expect(report.warnings.first?.reason.contains("HTTP \(status)") == true)
  }

  @Test func strictModeLeavesExistingOutputUntouched() async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }
    let input = temporary.url.appendingPathComponent("Package.resolved")
    let output = temporary.url.appendingPathComponent("Settings.bundle")
    let acknowledgments = output.appendingPathComponent("acknowledgments")
    try FileManager.default.createDirectory(at: acknowledgments, withIntermediateDirectories: true)
    let oldIndex = Data("old index".utf8)
    let oldChild = Data("old child".utf8)
    try oldIndex.write(to: output.appendingPathComponent("Acknowledgments.plist"))
    try oldChild.write(to: acknowledgments.appendingPathComponent("old.plist"))
    try modernLockfile([
      ("good", "https://github.com/acme/good", "1"),
      ("bad", "https://github.com/acme/bad", "2"),
    ]).write(to: input)

    let report = try await withDependencies {
      $0.httpClient = mockHTTP([
        "good": .license("LICENSE", "MIT"),
        "bad": .listingStatus(404),
      ])
    } operation: {
      try await LicenseGenerator().generate(
        inputPath: input.path,
        outputPath: output.path,
        strict: true
      )
    }

    #expect(report.generated == 1)
    #expect(report.skipped == 1)
    #expect(!report.outputWritten)
    let generatedIndex = output.appendingPathComponent("Acknowledgments.plist")
    let generatedOldChild = acknowledgments.appendingPathComponent("old.plist")
    #expect(try Data(contentsOf: generatedIndex) == oldIndex)
    #expect(try Data(contentsOf: generatedOldChild) == oldChild)
  }

  @Test func replacesStaleManagedOutputButPreservesUnrelatedFiles() async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }
    let input = temporary.url.appendingPathComponent("Package.resolved")
    let output = temporary.url.appendingPathComponent("Settings.bundle")
    let acknowledgments = output.appendingPathComponent("acknowledgments")
    try FileManager.default.createDirectory(at: acknowledgments, withIntermediateDirectories: true)
    try Data("stale".utf8).write(to: acknowledgments.appendingPathComponent("stale.plist"))
    let unrelated = output.appendingPathComponent("Root.plist")
    try Data("keep".utf8).write(to: unrelated)
    try modernLockfile([
      ("example", "https://github.com/acme/example", "abc")
    ]).write(to: input)

    _ = try await withDependencies {
      $0.httpClient = mockHTTP(["example": .license("LICENSE", "MIT")])
    } operation: {
      try await LicenseGenerator().generate(inputPath: input.path, outputPath: output.path)
    }

    let staleChild = acknowledgments.appendingPathComponent("stale.plist")
    #expect(!FileManager.default.fileExists(atPath: staleChild.path))
    #expect(try Data(contentsOf: unrelated) == Data("keep".utf8))
  }

  @Test func restoresPreviousOutputAfterFilesystemFailure() async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }
    let input = temporary.url.appendingPathComponent("Package.resolved")
    let output = temporary.url.appendingPathComponent("Settings.bundle")
    let acknowledgments = output.appendingPathComponent("acknowledgments")
    try FileManager.default.createDirectory(at: acknowledgments, withIntermediateDirectories: true)
    let oldIndex = Data("old index".utf8)
    let oldChild = Data("old child".utf8)
    try oldIndex.write(to: output.appendingPathComponent("Acknowledgments.plist"))
    try oldChild.write(to: acknowledgments.appendingPathComponent("old.plist"))
    try modernLockfile([
      ("example", "https://github.com/acme/example", "abc")
    ]).write(to: input)

    var failingFiles = FileClient.live
    let move = failingFiles.move
    failingFiles.move = { source, destination in
      if source.path.contains(".staging")
        && destination.lastPathComponent == "acknowledgments"
      {
        throw TestFailure.synthetic
      }
      try move(source, destination)
    }

    await #expect(throws: SPMLicensesError.self) {
      try await withDependencies {
        $0.fileClient = failingFiles
        $0.httpClient = mockHTTP(["example": .license("LICENSE", "MIT")])
      } operation: {
        try await LicenseGenerator().generate(inputPath: input.path, outputPath: output.path)
      }
    }
    let generatedIndex = output.appendingPathComponent("Acknowledgments.plist")
    let generatedOldChild = acknowledgments.appendingPathComponent("old.plist")
    #expect(try Data(contentsOf: generatedIndex) == oldIndex)
    #expect(try Data(contentsOf: generatedOldChild) == oldChild)
  }

  @Test func inputErrorsAreFatal() async throws {
    let temporary = try TemporaryDirectory()
    defer { temporary.remove() }

    await #expect(throws: SPMLicensesError.self) {
      try await LicenseGenerator().generate(
        inputPath: temporary.url.appendingPathComponent("missing.resolved").path,
        outputPath: temporary.url.path
      )
    }
  }
}

private enum Scenario: Sendable {
  case license(String, String)
  case listingStatus(Int)
  case malformedListing
  case rawStatus(Int, String)
  case invalidUTF8
}

private enum TestFailure: Error {
  case synthetic
}

private func mockHTTP(_ scenarios: [String: Scenario]) -> HTTPClient {
  HTTPClient { request in
    guard let url = request.url else { throw TestFailure.synthetic }
    let components = url.pathComponents.filter { $0 != "/" }

    if url.host == "api.github.com" {
      guard
        let repositoriesIndex = components.firstIndex(of: "repos"),
        components.count > repositoriesIndex + 2
      else {
        throw TestFailure.synthetic
      }
      let repository = components[repositoriesIndex + 2]
      guard let scenario = scenarios[repository] else { throw TestFailure.synthetic }
      switch scenario {
      case .license(let name, _), .rawStatus(_, let name):
        return HTTPResponse(
          statusCode: 200,
          data: try JSONEncoder().encode([MockContent(name: name, type: "file")])
        )
      case .invalidUTF8:
        return HTTPResponse(
          statusCode: 200,
          data: try JSONEncoder().encode([MockContent(name: "LICENSE", type: "file")])
        )
      case .listingStatus(let status):
        return HTTPResponse(statusCode: status, data: Data("not a license".utf8))
      case .malformedListing:
        return HTTPResponse(statusCode: 200, data: Data(#"{"message":"unexpected"}"#.utf8))
      }
    }

    guard url.host == "raw.githubusercontent.com", components.count >= 4 else {
      throw TestFailure.synthetic
    }
    let repository = components[1]
    guard let scenario = scenarios[repository] else { throw TestFailure.synthetic }
    switch scenario {
    case .license(_, let text):
      return HTTPResponse(statusCode: 200, data: Data(text.utf8))
    case .rawStatus(let status, _):
      return HTTPResponse(statusCode: status, data: Data("404: Not Found".utf8))
    case .invalidUTF8:
      return HTTPResponse(statusCode: 200, data: Data([0xFF, 0xFE]))
    case .listingStatus, .malformedListing:
      throw TestFailure.synthetic
    }
  }
}

private struct MockContent: Encodable {
  var name: String
  var type: String
}

private func modernLockfile(_ pins: [(String, String, String)]) -> Data {
  let values = pins.map { identity, location, revision in
    """
    {
      "identity": "\(identity)",
      "kind": "remoteSourceControl",
      "location": "\(location)",
      "state": {"revision": "\(revision)"}
    }
    """
  }
  return Data(
    """
    {
      "pins": [\(values.joined(separator: ","))],
      "version": 3
    }
    """.utf8
  )
}

private func plist(at url: URL) throws -> [String: Any] {
  let data = try Data(contentsOf: url)
  return try #require(
    PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
  )
}

private struct TemporaryDirectory {
  var url: URL

  init() throws {
    url = FileManager.default.temporaryDirectory
      .appendingPathComponent("spm-licenses-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  }

  func remove() {
    try? FileManager.default.removeItem(at: url)
  }
}
