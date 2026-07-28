import Foundation

public enum PackageResolvedParser {
  public static func parse(_ data: Data) throws -> [PackagePin] {
    let object: Any
    do {
      object = try JSONSerialization.jsonObject(with: data)
    } catch {
      throw SPMLicensesError.malformedInput(error.localizedDescription)
    }

    guard let root = object as? [String: Any] else {
      throw SPMLicensesError.malformedInput("the top-level value must be an object")
    }
    guard let version = integer(root["version"]) else {
      throw SPMLicensesError.malformedInput("missing integer schema version")
    }
    guard (1...3).contains(version) else {
      throw SPMLicensesError.unsupportedSchema(version)
    }

    let pinValues: [Any]
    if version == 1 {
      guard
        let legacyObject = root["object"] as? [String: Any],
        let pins = legacyObject["pins"] as? [Any]
      else {
        throw SPMLicensesError.malformedInput("schema v1 is missing object.pins")
      }
      pinValues = pins
    } else {
      guard let pins = root["pins"] as? [Any] else {
        throw SPMLicensesError.malformedInput("schema v\(version) is missing pins")
      }
      pinValues = pins
    }

    return try pinValues.enumerated().map { index, value in
      guard let pin = value as? [String: Any] else {
        throw SPMLicensesError.malformedInput("pin \(index) must be an object")
      }
      let identityKey = version == 1 ? "package" : "identity"
      let locationKey = version == 1 ? "repositoryURL" : "location"
      guard let identity = nonemptyString(pin[identityKey]) else {
        throw SPMLicensesError.malformedInput("pin \(index) is missing \(identityKey)")
      }
      guard let location = nonemptyString(pin[locationKey]) else {
        throw SPMLicensesError.malformedInput("pin \(index) is missing \(locationKey)")
      }
      guard
        let state = pin["state"] as? [String: Any],
        let revision = nonemptyString(state["revision"])
      else {
        throw SPMLicensesError.malformedInput("pin \(index) is missing state.revision")
      }
      return PackagePin(identity: identity, location: location, revision: revision)
    }
  }

  private static func integer(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber else { return nil }
    let result = number.intValue
    return number.doubleValue == Double(result) ? result : nil
  }

  private static func nonemptyString(_ value: Any?) -> String? {
    guard let value = value as? String, !value.isEmpty else { return nil }
    return value
  }
}
