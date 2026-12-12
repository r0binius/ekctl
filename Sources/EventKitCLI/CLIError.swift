/// A failure with a message for the user; ArgumentParser prints the description and exits non-zero.
package struct CLIError: Error, CustomStringConvertible {
    package let description: String
    package init(_ description: String) { self.description = description }
}
