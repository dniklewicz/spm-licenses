import Foundation

public struct PackagePin: Equatable, Sendable {
  public var identity: String
  public var location: String
  public var revision: String

  public init(identity: String, location: String, revision: String) {
    self.identity = identity
    self.location = location
    self.revision = revision
  }
}

public struct GenerationWarning: Equatable, Sendable {
  public var identity: String
  public var reason: String

  public init(identity: String, reason: String) {
    self.identity = identity
    self.reason = reason
  }
}

public struct GenerationReport: Equatable, Sendable {
  public var generated: Int
  public var warnings: [GenerationWarning]
  public var outputWritten: Bool

  public var skipped: Int { warnings.count }

  public init(generated: Int, warnings: [GenerationWarning], outputWritten: Bool) {
    self.generated = generated
    self.warnings = warnings
    self.outputWritten = outputWritten
  }
}

public enum SPMLicensesError: Error, Equatable, LocalizedError, Sendable {
  case unreadableInput(String)
  case malformedInput(String)
  case unsupportedSchema(Int)
  case outputFailure(String)

  public var errorDescription: String? {
    switch self {
    case .unreadableInput(let message):
      "Cannot read Package.resolved: \(message)"
    case .malformedInput(let message):
      "Malformed Package.resolved: \(message)"
    case .unsupportedSchema(let version):
      "Unsupported Package.resolved schema version \(version)"
    case .outputFailure(let message):
      "Cannot generate acknowledgments: \(message)"
    }
  }
}

struct LicenseDocument: Equatable, Sendable {
  var pin: PackagePin
  var fileName: String
  var text: String
}
