import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct GitHubRepository: Equatable, Sendable {
  public var owner: String
  public var name: String

  public init(owner: String, name: String) {
    self.owner = owner
    self.name = name
  }

  public static func parse(_ location: String) -> Self? {
    if location.hasPrefix("git@github.com:") {
      return parsePath(String(location.dropFirst("git@github.com:".count)))
    }

    guard
      let components = URLComponents(string: location),
      components.host?.lowercased() == "github.com",
      components.scheme?.lowercased() == "https"
        || components.scheme?.lowercased() == "ssh"
    else {
      return nil
    }
    return parsePath(components.path)
  }

  private static func parsePath(_ rawPath: String) -> Self? {
    var path = rawPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    if path.lowercased().hasSuffix(".git") {
      path.removeLast(4)
    }
    let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    guard
      parts.count == 2,
      parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
    else {
      return nil
    }
    return Self(owner: parts[0], name: parts[1])
  }

  func contentsRequest(revision: String) -> URLRequest? {
    guard
      var components = URLComponents(
        string: "https://api.github.com/repos/\(owner)/\(name)/contents"
      )
    else {
      return nil
    }
    components.queryItems = [URLQueryItem(name: "ref", value: revision)]
    guard let url = components.url else { return nil }
    var request = URLRequest(url: url)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    request.setValue("spm-licenses/0.1.0", forHTTPHeaderField: "User-Agent")
    request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
    return request
  }

  func rawRequest(fileName: String, revision: String) -> URLRequest? {
    guard let base = URL(string: "https://raw.githubusercontent.com") else { return nil }
    let url =
      base
      .appendingPathComponent(owner)
      .appendingPathComponent(name)
      .appendingPathComponent(revision)
      .appendingPathComponent(fileName)
    var request = URLRequest(url: url)
    request.setValue("spm-licenses/0.1.0", forHTTPHeaderField: "User-Agent")
    return request
  }
}

struct GitHubContent: Decodable, Equatable, Sendable {
  var name: String
  var type: String
}

public enum LicenseFileSelector {
  public static func select<S: Sequence>(from names: S) -> String? where S.Element == String {
    names
      .compactMap { name -> (priority: Int, folded: String, original: String)? in
        guard let priority = priority(for: name) else { return nil }
        return (priority, name.lowercased(), name)
      }
      .sorted {
        ($0.priority, $0.folded, $0.original)
          < ($1.priority, $1.folded, $1.original)
      }
      .first?
      .original
  }

  private static func priority(for name: String) -> Int? {
    let folded = name.lowercased()
    let roots = ["license", "licence", "copying"]
    if roots.contains(folded) { return 0 }
    if roots.contains(where: { folded == "\($0).txt" }) { return 1 }
    if roots.contains(where: { folded == "\($0).md" }) { return 2 }
    if roots.contains(where: { folded.hasPrefix("\($0)-") }) { return 3 }
    if folded.hasPrefix("copyright") { return 4 }
    if folded.hasPrefix("notice") { return 5 }
    return nil
  }
}
