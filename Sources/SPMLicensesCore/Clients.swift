import Dependencies
import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct HTTPResponse: Equatable, Sendable {
  public var statusCode: Int
  public var data: Data

  public init(statusCode: Int, data: Data) {
    self.statusCode = statusCode
    self.data = data
  }
}

public struct HTTPClient: Sendable {
  public var send: @Sendable (URLRequest) async throws -> HTTPResponse

  public init(send: @escaping @Sendable (URLRequest) async throws -> HTTPResponse) {
    self.send = send
  }

  public static var live: Self {
    Self { request in
      let (data, response) = try await URLSession.shared.data(for: request)
      guard let response = response as? HTTPURLResponse else {
        throw URLError(.badServerResponse)
      }
      return HTTPResponse(statusCode: response.statusCode, data: data)
    }
  }
}

private enum HTTPClientKey: TestDependencyKey {
  static var testValue: HTTPClient {
    HTTPClient { _ in
      throw URLError(.notConnectedToInternet)
    }
  }
}

extension HTTPClientKey: DependencyKey {
  static var liveValue: HTTPClient { .live }
}

extension DependencyValues {
  public var httpClient: HTTPClient {
    get { self[HTTPClientKey.self] }
    set { self[HTTPClientKey.self] = newValue }
  }
}

public struct FileClient: Sendable {
  public var createDirectory: @Sendable (URL) throws -> Void
  public var exists: @Sendable (URL) -> Bool
  public var move: @Sendable (URL, URL) throws -> Void
  public var read: @Sendable (URL) throws -> Data
  public var remove: @Sendable (URL) throws -> Void
  public var write: @Sendable (Data, URL) throws -> Void
  public var currentDirectory: @Sendable () -> URL

  public init(
    createDirectory: @escaping @Sendable (URL) throws -> Void,
    exists: @escaping @Sendable (URL) -> Bool,
    move: @escaping @Sendable (URL, URL) throws -> Void,
    read: @escaping @Sendable (URL) throws -> Data,
    remove: @escaping @Sendable (URL) throws -> Void,
    write: @escaping @Sendable (Data, URL) throws -> Void,
    currentDirectory: @escaping @Sendable () -> URL
  ) {
    self.createDirectory = createDirectory
    self.exists = exists
    self.move = move
    self.read = read
    self.remove = remove
    self.write = write
    self.currentDirectory = currentDirectory
  }

  public static var live: Self {
    Self(
      createDirectory: {
        try FileManager.default.createDirectory(
          at: $0,
          withIntermediateDirectories: true
        )
      },
      exists: { FileManager.default.fileExists(atPath: $0.path) },
      move: { try FileManager.default.moveItem(at: $0, to: $1) },
      read: { try Data(contentsOf: $0) },
      remove: { try FileManager.default.removeItem(at: $0) },
      write: { try $0.write(to: $1, options: .atomic) },
      currentDirectory: {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
      }
    )
  }
}

private enum FileClientKey: TestDependencyKey {
  static var testValue: FileClient { .live }
}

extension FileClientKey: DependencyKey {
  static var liveValue: FileClient { .live }
}

extension DependencyValues {
  public var fileClient: FileClient {
    get { self[FileClientKey.self] }
    set { self[FileClientKey.self] = newValue }
  }
}
