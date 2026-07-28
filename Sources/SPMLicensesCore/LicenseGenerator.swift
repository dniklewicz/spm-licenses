import Dependencies
import Foundation

public struct LicenseGenerator: Sendable {
  @Dependency(\.fileClient) private var fileClient
  @Dependency(\.httpClient) private var httpClient
  @Dependency(\.uuid) private var uuid

  public init() {}

  public func generate(
    inputPath: String,
    outputPath: String = ".",
    strict: Bool = false
  ) async throws -> GenerationReport {
    let currentDirectory = fileClient.currentDirectory().standardizedFileURL
    let inputURL = resolve(path: inputPath, relativeTo: currentDirectory, isDirectory: false)
    let outputURL = resolve(path: outputPath, relativeTo: currentDirectory, isDirectory: true)

    let data: Data
    do {
      data = try fileClient.read(inputURL)
    } catch {
      throw SPMLicensesError.unreadableInput(error.localizedDescription)
    }

    let pins = try PackageResolvedParser.parse(data).sorted(by: packageOrder)
    var documents: [LicenseDocument] = []
    var warnings: [GenerationWarning] = []

    for pin in pins {
      switch await fetchLicense(for: pin) {
      case .success(let document):
        documents.append(document)
      case .failure(let reason):
        warnings.append(GenerationWarning(identity: pin.identity, reason: reason.description))
      }
    }

    if strict && !warnings.isEmpty {
      return GenerationReport(
        generated: documents.count,
        warnings: warnings,
        outputWritten: false
      )
    }

    do {
      try write(documents: documents, to: outputURL)
    } catch let error as SPMLicensesError {
      throw error
    } catch {
      throw SPMLicensesError.outputFailure(error.localizedDescription)
    }
    return GenerationReport(
      generated: documents.count,
      warnings: warnings,
      outputWritten: true
    )
  }

  private func fetchLicense(for pin: PackagePin) async -> Result<LicenseDocument, SkipReason> {
    guard let repository = GitHubRepository.parse(pin.location) else {
      return .failure(.unsupportedLocation)
    }
    guard let contentsRequest = repository.contentsRequest(revision: pin.revision) else {
      return .failure(.invalidRepository)
    }

    let contentsResponse: HTTPResponse
    do {
      contentsResponse = try await httpClient.send(contentsRequest)
    } catch {
      return .failure(.network(error.localizedDescription))
    }
    guard (200..<300).contains(contentsResponse.statusCode) else {
      return .failure(.http(contentsResponse.statusCode))
    }

    let contents: [GitHubContent]
    do {
      contents = try JSONDecoder().decode([GitHubContent].self, from: contentsResponse.data)
    } catch {
      return .failure(.malformedGitHubResponse)
    }
    guard
      let fileName = LicenseFileSelector.select(
        from: contents.lazy.filter { $0.type == "file" }.map(\.name)
      )
    else {
      return .failure(.missingLicense)
    }
    guard let rawRequest = repository.rawRequest(fileName: fileName, revision: pin.revision) else {
      return .failure(.invalidRepository)
    }

    let rawResponse: HTTPResponse
    do {
      rawResponse = try await httpClient.send(rawRequest)
    } catch {
      return .failure(.network(error.localizedDescription))
    }
    guard (200..<300).contains(rawResponse.statusCode) else {
      return .failure(.http(rawResponse.statusCode))
    }
    guard let text = String(data: rawResponse.data, encoding: .utf8) else {
      return .failure(.invalidUTF8)
    }
    return .success(LicenseDocument(pin: pin, fileName: fileName, text: text))
  }

  private func write(documents: [LicenseDocument], to outputURL: URL) throws {
    try fileClient.createDirectory(outputURL)

    let nonce = uuid().uuidString.lowercased()
    let stagingURL = outputURL.appendingPathComponent(".spm-licenses-\(nonce).staging")
    let backupURL = outputURL.appendingPathComponent(".spm-licenses-\(nonce).backup")
    let stagedAcknowledgments = stagingURL.appendingPathComponent(
      "acknowledgments",
      isDirectory: true
    )
    let stagedIndex = stagingURL.appendingPathComponent("Acknowledgments.plist")
    let outputAcknowledgments = outputURL.appendingPathComponent(
      "acknowledgments",
      isDirectory: true
    )
    let outputIndex = outputURL.appendingPathComponent("Acknowledgments.plist")
    let backupAcknowledgments = backupURL.appendingPathComponent(
      "acknowledgments",
      isDirectory: true
    )
    let backupIndex = backupURL.appendingPathComponent("Acknowledgments.plist")

    try removeIfPresent(stagingURL)
    try removeIfPresent(backupURL)
    do {
      try fileClient.createDirectory(stagedAcknowledgments)

      var childEntries: [[String: Any]] = []
      for (offset, document) in documents.enumerated() {
        let stem = String(format: "%04d-%@", offset + 1, sanitize(document.pin.identity))
        let childURL = stagedAcknowledgments.appendingPathComponent("\(stem).plist")
        let child: [String: Any] = [
          "StringsTable": "Root",
          "PreferenceSpecifiers": [
            [
              "Type": "PSGroupSpecifier",
              "Title": document.pin.identity,
              "FooterText": document.text,
            ]
          ],
        ]
        try fileClient.write(try plistData(child), childURL)
        childEntries.append([
          "Type": "PSChildPaneSpecifier",
          "Title": document.pin.identity,
          "File": "acknowledgments/\(stem)",
        ])
      }

      let index: [String: Any] = [
        "StringsTable": "Root",
        "PreferenceSpecifiers": childEntries,
      ]
      try fileClient.write(try plistData(index), stagedIndex)
      try fileClient.createDirectory(backupURL)
    } catch {
      try? removeIfPresent(stagingURL)
      try? removeIfPresent(backupURL)
      throw SPMLicensesError.outputFailure(error.localizedDescription)
    }

    var backedUpIndex = false
    var backedUpAcknowledgments = false
    var installedIndex = false
    var installedAcknowledgments = false

    do {
      if fileClient.exists(outputIndex) {
        try fileClient.move(outputIndex, backupIndex)
        backedUpIndex = true
      }
      if fileClient.exists(outputAcknowledgments) {
        try fileClient.move(outputAcknowledgments, backupAcknowledgments)
        backedUpAcknowledgments = true
      }

      try fileClient.move(stagedIndex, outputIndex)
      installedIndex = true
      try fileClient.move(stagedAcknowledgments, outputAcknowledgments)
      installedAcknowledgments = true

      try removeIfPresent(stagingURL)
      try removeIfPresent(backupURL)
    } catch {
      if installedAcknowledgments { try? fileClient.remove(outputAcknowledgments) }
      if installedIndex { try? fileClient.remove(outputIndex) }
      if backedUpAcknowledgments {
        try? fileClient.move(backupAcknowledgments, outputAcknowledgments)
      }
      if backedUpIndex { try? fileClient.move(backupIndex, outputIndex) }
      try? removeIfPresent(stagingURL)
      try? removeIfPresent(backupURL)
      throw SPMLicensesError.outputFailure(error.localizedDescription)
    }
  }

  private func plistData(_ value: Any) throws -> Data {
    try PropertyListSerialization.data(fromPropertyList: value, format: .xml, options: 0)
  }

  private func removeIfPresent(_ url: URL) throws {
    if fileClient.exists(url) {
      try fileClient.remove(url)
    }
  }

  private func resolve(path: String, relativeTo directory: URL, isDirectory: Bool) -> URL {
    if NSString(string: path).isAbsolutePath {
      return URL(fileURLWithPath: path, isDirectory: isDirectory).standardizedFileURL
    }
    return URL(
      fileURLWithPath: path,
      isDirectory: isDirectory,
      relativeTo: directory
    ).standardizedFileURL
  }

  private func sanitize(_ identity: String) -> String {
    var result = ""
    var previousWasSeparator = false
    for scalar in identity.lowercased().unicodeScalars {
      if CharacterSet.alphanumerics.contains(scalar), scalar.isASCII {
        result.unicodeScalars.append(scalar)
        previousWasSeparator = false
      } else if !previousWasSeparator && !result.isEmpty {
        result.append("-")
        previousWasSeparator = true
      }
    }
    while result.last == "-" {
      result.removeLast()
    }
    return result.isEmpty ? "package" : result
  }

  private func packageOrder(_ lhs: PackagePin, _ rhs: PackagePin) -> Bool {
    (lhs.identity.lowercased(), lhs.location.lowercased(), lhs.revision, lhs.identity)
      < (rhs.identity.lowercased(), rhs.location.lowercased(), rhs.revision, rhs.identity)
  }
}

private enum SkipReason: Error, Equatable, Sendable {
  case unsupportedLocation
  case invalidRepository
  case network(String)
  case http(Int)
  case malformedGitHubResponse
  case missingLicense
  case invalidUTF8

  var description: String {
    switch self {
    case .unsupportedLocation:
      "unsupported repository location (only public GitHub repositories are supported)"
    case .invalidRepository:
      "invalid GitHub repository or pinned revision"
    case .network(let message):
      "network request failed: \(message)"
    case .http(let status):
      "GitHub request failed with HTTP \(status)"
    case .malformedGitHubResponse:
      "GitHub returned a malformed repository listing"
    case .missingLicense:
      "no supported root license, copyright, or notice file was found"
    case .invalidUTF8:
      "license file is not valid UTF-8"
    }
  }
}
