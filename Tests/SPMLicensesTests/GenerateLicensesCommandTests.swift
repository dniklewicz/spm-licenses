import ArgumentParser
import CustomDump
import Foundation
import SPMLicensesCLI
import Testing

@Suite struct GenerateLicensesCommandTests {
  @Test func hasExpectedNameAndVersion() {
    #expect(GenerateLicensesCommand.configuration.commandName == "spm-licenses")
    #expect(GenerateLicensesCommand.configuration.version == "0.1.0-beta.2")
  }

  @Test func parsesPublicOptionsAndDefaults() throws {
    let command = try GenerateLicensesCommand.parse([
      "--input", "/tmp/Package.resolved",
      "--strict",
    ])
    #expect(command.input == "/tmp/Package.resolved")
    #expect(command.output == ".")
    #expect(command.strict)
  }

  @Test func requiresInput() {
    do {
      _ = try GenerateLicensesCommand.parse([])
      Issue.record("Expected a missing --input error")
    } catch {
      #expect(GenerateLicensesCommand.exitCode(for: error) != .success)
    }
  }

  @Test func rendersHelp() {
    let help = GenerateLicensesCommand.helpMessage()
    #expect(help.contains("USAGE: spm-licenses --input"))
    #expect(help.contains("--strict"))
  }

  @Test func versionUsesSuccessExitCode() {
    do {
      _ = try GenerateLicensesCommand.parseAsRoot(["--version"])
      Issue.record("Expected --version to request a clean exit")
    } catch {
      expectNoDifference(
        GenerateLicensesCommand.exitCode(for: error),
        ExitCode.success
      )
    }
  }

  @Test func strictSkipUsesFailureExitCodeWithoutWriting() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "spm-licenses-cli-\(UUID().uuidString)",
      isDirectory: true
    )
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let input = directory.appendingPathComponent("Package.resolved")
    try Data(
      """
      {
        "pins": [{
          "identity": "unsupported",
          "location": "https://gitlab.com/example/unsupported",
          "state": {"revision": "abc"}
        }],
        "version": 3
      }
      """.utf8
    ).write(to: input)

    var command = GenerateLicensesCommand()
    command.input = input.path
    command.output = directory.appendingPathComponent("output").path
    command.strict = true

    do {
      try await command.run()
      Issue.record("Expected strict mode to fail")
    } catch {
      expectNoDifference(error as? ExitCode, ExitCode.failure)
    }
    #expect(!FileManager.default.fileExists(atPath: command.output))
  }
}
