import LumaCore
import LumaProtocols
import Foundation
import XCTest

final class TextDecoderTests: XCTestCase {
    func testCP1252AllBytesRoundTrip() throws {
        let bytes = Data((UInt8.min...UInt8.max))
        let decoded = LumaTextDecoder.decode(bytes, encoding: .cp1252)

        XCTAssertEqual(try LumaTextDecoder.encode(decoded, encoding: .cp1252), bytes)
        XCTAssertEqual(decoded.unicodeScalars.dropFirst(0x80).first?.value, 0x20AC)
        XCTAssertEqual(Array(decoded.unicodeScalars)[0x81].value, 0x0081)
        XCTAssertEqual(Array(decoded.unicodeScalars)[0x9D].value, 0x009D)
    }

    func testCP437AllBytesRoundTrip() throws {
        let bytes = Data((UInt8.min...UInt8.max))
        let decoded = LumaTextDecoder.decode(bytes, encoding: .cp437)

        XCTAssertEqual(try LumaTextDecoder.encode(decoded, encoding: .cp437), bytes)
        XCTAssertEqual(Array(decoded.unicodeScalars)[0x80].value, 0x00C7)
        XCTAssertEqual(Array(decoded.unicodeScalars)[0xDB].value, 0x2588)
    }

    func testUTF8RoundTrip() throws {
        let text = "LumaMU — Καλημέρα 🐾"
        XCTAssertEqual(
            LumaTextDecoder.decode(try LumaTextDecoder.encode(text, encoding: .utf8), encoding: .utf8),
            text
        )
    }

    func testLegacyEncodingsRejectUnrepresentableText() {
        XCTAssertThrowsError(try LumaTextDecoder.encode("🐾", encoding: .cp1252))
        XCTAssertThrowsError(try LumaTextDecoder.encode("€", encoding: .cp437))
    }
}
