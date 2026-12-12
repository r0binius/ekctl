import ArgumentParser
import Foundation

package struct JSONFlag: ParsableArguments {
    @Flag(help: "Print JSON instead of text.") package var json = false
    package init() {}
}

/// `pretty: false` keeps it on one line, for streams read line by line.
package func printJSON(_ value: some Encodable, pretty: Bool = true) throws {
    let enc = JSONEncoder()
    enc.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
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

/// JSON: one flat array. Text: a line per item, under a heading whenever `heading` changes (nil: no headings).
package func printList<T: Encodable>(_ items: [T], json: Bool, none: String, heading: ((T) -> String)?, line: (T) -> String) throws {
    if json { return try printJSON(items) }
    if items.isEmpty { return print(none) }
    var last: String?
    for item in items {
        if let h = heading?(item), h != last {
            if last != nil { print() }
            print(h)
            last = h
        }
        print(line(item))
    }
}
