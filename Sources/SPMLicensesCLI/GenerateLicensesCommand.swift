import ArgumentParser
import SPMLicensesCore

public struct GenerateLicensesCommand: AsyncParsableCommand {
  public static let configuration = CommandConfiguration(
    commandName: "spm-licenses",
    abstract: "Generate Settings bundle acknowledgments from Package.resolved.",
    version: "0.1.0-beta.2"
  )

  @Option(
    name: .long,
    help: "Path to Package.resolved.",
    completion: .file(extensions: ["resolved"])
  )
  public var input: String

  @Option(
    name: .long,
    help: "Output directory containing the generated acknowledgments.",
    completion: .directory
  )
  public var output = "."

  @Flag(name: .long, help: "Fail without changing output if any package is skipped.")
  public var strict = false

  public init() {}

  public mutating func run() async throws {
    let report = try await LicenseGenerator().generate(
      inputPath: input,
      outputPath: output,
      strict: strict
    )
    for warning in report.warnings {
      print("warning: \(warning.identity): \(warning.reason)")
    }
    print("Generated \(report.generated); skipped \(report.skipped).")
    if strict && report.skipped > 0 {
      throw ExitCode.failure
    }
  }
}
