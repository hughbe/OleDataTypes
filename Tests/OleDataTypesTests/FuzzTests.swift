//
//  FuzzTests.swift
//
//
//  These types are read from files written by other programs, so any bytes can arrive. Reading must throw, never crash,
//  and so must using what was read.
//
//  Each run is the same. The default takes well under a second; set FUZZ_ITERATIONS for a long run, for example
//  FUZZ_ITERATIONS=1000000 swift test --filter FuzzTests.
//

import DataStream
import Foundation
import OleDataTypes
import XCTest

final class FuzzTests: XCTestCase {
    /// SplitMix64: the same sequence on every platform, so a failure can be reproduced.
    struct Generator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private static var iterations: Int {
        return ProcessInfo.processInfo.environment["FUZZ_ITERATIONS"].flatMap(Int.init) ?? 5_000
    }

    /// Every type that reads itself from a DataStream, and everything computed from it.
    private static let parsers: [(String, @Sendable (inout DataStream) throws -> Void)] = [
        ("LengthPrefixedAnsiString", { _ = try LengthPrefixedAnsiString(dataStream: &$0) }),
        ("LengthPrefixedUnicodeString", { _ = try LengthPrefixedUnicodeString(dataStream: &$0) }),
        ("ClipboardFormatOrAnsiString", { _ = try ClipboardFormatOrAnsiString(dataStream: &$0) }),
        ("ClipboardFormatOrUnicodeString", { _ = try ClipboardFormatOrUnicodeString(dataStream: &$0) }),
        ("PresentationObjectHeader", { _ = try PresentationObjectHeader(dataStream: &$0) }),
        ("ClipboardFormatHeader", { _ = try ClipboardFormatHeader(dataStream: &$0) }),
        ("GenericPresentationObject", { _ = try GenericPresentationObject(dataStream: &$0) }),
        ("PresentationObject", { _ = try PresentationObject(dataStream: &$0) }),
        ("ObjectHeader", { _ = try ObjectHeader(dataStream: &$0) }),
        ("EmbeddedObject", { _ = try EmbeddedObject(dataStream: &$0) }),
        ("LinkedObject", { _ = try LinkedObject(dataStream: &$0) }),
        ("DEVMODEA", { _ = try DEVMODEA(dataStream: &$0) }),
        ("OLEPresentationStream", { _ = try OLEPresentationStream(dataStream: &$0) }),
        ("TOCENTRY", { _ = try TOCENTRY(dataStream: &$0) }),
        ("CompObjHeader", { _ = try CompObjHeader(dataStream: &$0) }),
        ("OLEStream", { _ = try OLEStream(dataStream: &$0, count: $0.count) }),
        ("CompObjStream", { _ = try CompObjStream(dataStream: &$0, count: $0.count) }),
        ("OLENativeStream", { _ = try OLENativeStream(dataStream: &$0, count: $0.count) }),
        ("DVTARGETDEVICE", { _ = try DVTARGETDEVICE(dataStream: &$0, count: $0.count) }),
        ("MONIKERSTREAM", { _ = try MONIKERSTREAM(dataStream: &$0, count: $0.count) }),
    ]

    /// Valid structures with a few bytes changed or the end cut off: random bytes alone rarely get past the first length.
    private static func input(using g: inout Generator) -> [UInt8] {
        var bytes = Samples.all.randomElement(using: &g)!
        for _ in 0..<Int.random(in: 0...3, using: &g) {
            bytes[Int.random(in: 0..<bytes.count, using: &g)] = [0x00, 0x01, 0x05, 0x08, 0x7F, 0x80, 0xFE, 0xFF].randomElement(using: &g)!
        }
        if Int.random(in: 0..<4, using: &g) == 0 {
            bytes.removeLast(Int.random(in: 0...bytes.count, using: &g))
        }
        return bytes
    }

    func testDamagedInput() {
        for (index, (name, parse)) in Self.parsers.enumerated() {
            var g = Generator(state: 0x3D70 &+ UInt64(index))
            var parsed = 0
            for _ in 0..<Self.iterations {
                var stream = DataStream(Self.input(using: &g))
                if (try? parse(&stream)) != nil {
                    parsed += 1
                }
            }
            // Most inputs are long enough to read, so a parser that never succeeds isn't being tested.
            XCTAssertGreaterThan(parsed, 0, name)
        }
    }
}
