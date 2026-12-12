import EventKitCLI
import Testing

@Test func colorsParseAndDescribeBack() throws {
    let c = try #require(HexColor(argument: "#1BADF8"))
    #expect(c.red == 0x1B && c.green == 0xAD && c.blue == 0xF8)
    #expect(HexColor(argument: "1badf8") == c)
    for hex in ["#1BADF8", "#000000", "#FFFFFF", "#FF2968"] {
        #expect(HexColor.describe(try #require(HexColor(argument: hex)).cgColor) == hex)
    }
    #expect(HexColor.describe(nil) == nil)
}

@Test(arguments: ["", "#12345", "#1234567", "red", "#GGGGGG", "##123456"])
func colorRejects(_ text: String) {
    #expect(HexColor(argument: text) == nil)
}
