import CustomDump
import SPMLicensesCore
import Testing

@Suite struct GitHubTests {
  @Test(
    arguments: [
      "https://github.com/owner/repository",
      "https://github.com/owner/repository.git",
      "git@github.com:owner/repository.git",
      "ssh://git@github.com/owner/repository.git",
    ]
  )
  func parsesSupportedLocations(location: String) {
    expectNoDifference(
      GitHubRepository.parse(location),
      GitHubRepository(owner: "owner", name: "repository")
    )
  }

  @Test(
    arguments: [
      "http://github.com/owner/repository",
      "https://gitlab.com/owner/repository",
      "https://github.com/owner",
      "file:///tmp/repository",
      "../repository",
    ]
  )
  func rejectsUnsupportedLocations(location: String) {
    #expect(GitHubRepository.parse(location) == nil)
  }

  @Test func prioritizesRootFilesCaseInsensitively() {
    #expect(
      LicenseFileSelector.select(
        from: [
          "NOTICE",
          "copyright.txt",
          "LICENSE-ZLIB",
          "licence.MD",
          "copying.TXT",
          "LiCeNsE",
        ]
      ) == "LiCeNsE"
    )
  }

  @Test func prioritizesExtensionAndPrefixGroups() {
    #expect(
      LicenseFileSelector.select(from: ["NOTICE", "LICENSE-ZLIB", "LICENSE.md"])
        == "LICENSE.md"
    )
    #expect(
      LicenseFileSelector.select(from: ["NOTICE", "COPYRIGHT", "LICENSE-ZLIB"])
        == "LICENSE-ZLIB"
    )
  }

  @Test func sortsLexicographicallyWithinPriority() {
    #expect(
      LicenseFileSelector.select(from: ["license-Zlib", "LICENSE-Apache"])
        == "LICENSE-Apache"
    )
  }

  @Test func ignoresUnrelatedFiles() {
    #expect(LicenseFileSelector.select(from: ["README.md", "Sources", "Package.swift"]) == nil)
  }
}
