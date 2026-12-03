import SPMLicensesCLI

@main
struct SPMLicenses {
  static func main() async {
    await GenerateLicensesCommand.main()
  }
}
