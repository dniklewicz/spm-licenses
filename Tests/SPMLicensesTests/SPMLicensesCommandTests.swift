import ArgumentParser
import CustomDump
import Foundation
import SPMLicensesCLI
import Testing

@Suite struct SPMLicensesCommandTests {
  @Test func hasExpectedNameAndVersion() {
    #expect(SPMLicensesCommand.configuration.commandName == "spm-licenses")
    #expect(SPMLicensesCommand.configuration.version == "0.1.0-beta.1")
  }

  @Test func parsesPublicOptionsAndDefaults() throws {
    let command = try SPMLicensesCommand.parse([
      "--input", "/tmp/Package.resolved",
      "--strict",
    ])
    #expect(command.input == "/tmp/Package.resolved")
    #expect(command.output == ".")
    #expect(command.strict)
  }

  @Test func requiresInput() {
    do {
      _ = try SPMLicensesCommand.parse([])
      Issue.record("Expected a missing --input error")
    } catch {
      #expect(SPMLicensesCommand.exitCode(for: error) != .success)
    }
  }

  @Test func rendersHelp() {
    let help = SPMLicensesCommand.helpMessage()
    #expect(help.contains("USAGE: spm-licenses --input"))
    #expect(help.contains("--strict"))
  }

  @Test func versionUsesSuccessExitCode() {
    do {
      _ = try SPMLicensesCommand.parseAsRoot(["--version"])
      Issue.record("Expected --version to request a clean exit")
    } catch {
      expectNoDifference(
        SPMLicensesCommand.exitCode(for: error),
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

    var command = SPMLicensesCommand()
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
