import ArgumentParser
import Foundation

package struct JSONFlag: ParsableArguments {
    @Flag(help: "Print JSON instead of text.") package var json = false
    package init() {}
}

package func printJSON(_ value: some Encodable) throws {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    print(String(decoding: try enc.encode(value), as: UTF8.self))
}

/// Asks a y/N question on the terminal; anything but y/yes is a no.
package func confirm(_ question: String) -> Bool {
    print("\(question) [y/N] ", terminator: "")
    guard let answer = readLine(), ["y", "yes"].contains(answer.lowercased()) else {
        print("Nothing deleted.")
        return false
    }
    return true
}
