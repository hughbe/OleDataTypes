import DataStream
import XCTest
@testable import OleDataTypes

final class SpecificationTests: XCTestCase {
    func testAnsiStringsUseSelectedCodePage() throws {
        var windows1252 = DataStream(le(UInt32(2)) + [0x80, 0x00])
        XCTAssertEqual("€", try LengthPrefixedAnsiString(dataStream: &windows1252).string)
        XCTAssertEqual(0, windows1252.remainingCount)

        var windows1251 = DataStream(le(UInt32(2)) + [0xC0, 0x00])
        XCTAssertEqual("А", try LengthPrefixedAnsiString(dataStream: &windows1251, codePage: 1251).string)

        var clipboard = DataStream(le(UInt32(2)) + [0x80, 0x00])
        guard case .registered(let name) = try ClipboardFormatOrAnsiString(dataStream: &clipboard).formatOrAnsiString else {
            return XCTFail("Expected registered clipboard format")
        }
        XCTAssertEqual("€", name)
    }

    func testAnsiStringLengthMustMatchCharacterCount() throws {
        var stream = DataStream(le(UInt32(3)) + [0x41, 0x00])
        assertCorrupted(try LengthPrefixedAnsiString(dataStream: &stream))
    }

    func testUnicodeStringsUseByteAndCharacterLengthsCorrectly() throws {
        let unicodeText: [UInt8] = [0x41, 0x00, 0x3D, 0xD8, 0x00, 0xDE]
        var lengthPrefixed = DataStream(le(UInt32(8)) + unicodeText + [0x00, 0x00])
        XCTAssertEqual("A😀", try LengthPrefixedUnicodeString(dataStream: &lengthPrefixed).string)
        XCTAssertEqual(0, lengthPrefixed.remainingCount)

        var clipboard = DataStream(le(UInt32(2)) + [0x41, 0x00, 0x00, 0x00])
        guard case .registered(let name) = try ClipboardFormatOrUnicodeString(dataStream: &clipboard).formatOrUnicodeString else {
            return XCTFail("Expected registered clipboard format")
        }
        XCTAssertEqual("A", name)
        XCTAssertEqual(0, clipboard.remainingCount)

        var emptyClipboard = DataStream(le(UInt32(1)) + [0x00, 0x00])
        guard case .registered(let emptyName) = try ClipboardFormatOrUnicodeString(dataStream: &emptyClipboard).formatOrUnicodeString else {
            return XCTFail("Expected registered clipboard format")
        }
        XCTAssertEqual("", emptyName)
    }

    func testInvalidUnicodeThrowsOnEveryPlatform() throws {
        var lengthPrefixed = DataStream(le(UInt32(4)) + [0x00, 0xD8, 0x00, 0x00])
        assertCorrupted(try LengthPrefixedUnicodeString(dataStream: &lengthPrefixed))

        var clipboard = DataStream(le(UInt32(2)) + [0x00, 0xDC, 0x00, 0x00])
        assertCorrupted(try ClipboardFormatOrUnicodeString(dataStream: &clipboard))
    }

    func testDevModeReadsFixedLayoutAndUsesCollateFlag() throws {
        var bytes = [UInt8](repeating: 0xA5, count: 156)
        bytes.replaceSubrange(0..<2, with: [0x41, 0x00])
        bytes.replaceSubrange(32..<34, with: [0x42, 0x00])
        bytes.replaceSubrange(68..<70, with: le(UInt16(156)))
        bytes.replaceSubrange(72..<76, with: le(DEVMODEA.Fields.collate.rawValue))
        bytes.replaceSubrange(98..<100, with: le(UInt16(7)))
        bytes.replaceSubrange(100..<102, with: le(UInt16(9)))
        bytes.replaceSubrange(152..<156, with: le(UInt32(0x11223344)))

        var stream = DataStream(bytes)
        let devMode = try DEVMODEA(dataStream: &stream)
        XCTAssertEqual("A", devMode.dmDeviceName)
        XCTAssertEqual("B", devMode.dmFormName)
        XCTAssertNil(devMode.dmTTOption)
        XCTAssertEqual(9, devMode.dmCollate)
        XCTAssertEqual(0x11223344, devMode.reserved8)
        XCTAssertEqual(156, stream.position)
    }

    func testTargetDeviceAllowsImmediateFieldsAndTrailingGaps() throws {
        let bytes = le(UInt16(8)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + [0x41, 0x00, 0xFF, 0xFF]
        var stream = DataStream(bytes)
        let device = try DVTARGETDEVICE(dataStream: &stream, count: bytes.count)
        XCTAssertEqual("A", device.driverName)
        XCTAssertNil(device.deviceName)
        XCTAssertEqual(bytes.count, stream.position)
    }

    func testDIBPresentationAcceptsDIBClassName() throws {
        var bytes = presentationHeader(className: "DIB")
        bytes += le(UInt32(0)) + le(UInt32(0)) + le(UInt32(0))
        var stream = DataStream(bytes)
        let object = try DIBPresentationObject(dataStream: &stream)
        XCTAssertNil(object.dib)
        XCTAssertEqual(0, stream.remainingCount)
    }

    func testPresentationObjectDispatchesClipboardFormatsCorrectly() throws {
        var standard = DataStream(standardClipboardPresentation())
        guard case .standardClipboardFormat(let standardObject) = try PresentationObject(dataStream: &standard) else {
            return XCTFail("Expected standard clipboard presentation")
        }
        XCTAssertEqual(1, standardObject.header.clipboardFormat)
        XCTAssertEqual([], standardObject.presentationData)

        var registered = DataStream(registeredClipboardPresentation())
        guard case .registeredClipboardFormat(let registeredObject) = try PresentationObject(dataStream: &registered) else {
            return XCTFail("Expected registered clipboard presentation")
        }
        XCTAssertEqual(0, registeredObject.header.clipboardFormat)
        XCTAssertEqual("", registeredObject.stringFormatData?.string)

        var generic = DataStream(registeredClipboardPresentation())
        guard case .registered = try GenericPresentationObject(dataStream: &generic) else {
            return XCTFail("Expected generic registered clipboard presentation")
        }
    }

    func testRegisteredClipboardPresentationSupportsUnicodeAndAbsentNames() throws {
        var bytes = presentationHeader(className: "Other") + le(UInt32(0))
        bytes += le(UInt32(8)) + le(UInt32(4)) + [0x58, 0x00, 0x00, 0x00] + le(UInt32(0))
        var stream = DataStream(bytes)
        let object = try RegisteredClipboardFormatPresentationObject(dataStream: &stream)
        XCTAssertEqual("X", object.stringFormatData?.string)
        guard case .unicode(let unicode)? = object.stringFormatData else {
            return XCTFail("Expected Unicode format data")
        }
        XCTAssertEqual("X", unicode.string)
        XCTAssertEqual(0, stream.remainingCount)

        var emptyBytes = presentationHeader(className: "Other") + le(UInt32(0))
        emptyBytes += le(UInt32(0)) + le(UInt32(0))
        var emptyStream = DataStream(emptyBytes)
        let emptyObject = try RegisteredClipboardFormatPresentationObject(dataStream: &emptyStream)
        XCTAssertNil(emptyObject.stringFormatData)
        XCTAssertEqual(0, emptyStream.remainingCount)
    }

    func testClipboardHeaderRequiresClassName() throws {
        let bytes = le(UInt32(0)) + le(UInt32(0)) + le(UInt32(1))
        var stream = DataStream(bytes)
        assertCorrupted(try ClipboardFormatHeader(dataStream: &stream))
    }

    func testLinkedObjectReadsReservedFieldBeforeLinkUpdateOption() throws {
        var bytes = le(UInt32(0)) + le(UInt32(1))
        bytes += le(UInt32(0)) + le(UInt32(0)) + le(UInt32(0))
        bytes += le(UInt32(0))
        bytes += le(UInt32(0))
        bytes += le(UInt32(0x12345678))
        bytes += standardClipboardPresentation()

        var stream = DataStream(bytes)
        let object = try LinkedObject(dataStream: &stream)
        XCTAssertEqual(0x12345678, object.linkUpdateOption)
        XCTAssertEqual(0, stream.remainingCount)
    }

    func testOLEStreamValidatesMonikerSizesAndLinkedFields() throws {
        var smallReserved = DataStream(le(UInt32(0x02000001)) + le(UInt32(1)) + le(UInt32(0)) + le(UInt32(0)) + le(UInt32(1)))
        assertCorrupted(try OLEStream(dataStream: &smallReserved, count: 20))

        var truncatedLinked = DataStream(le(UInt32(0x02000001)) + le(UInt32(1)) + le(UInt32(0)) + le(UInt32(0)) + le(UInt32(0)))
        assertCorrupted(try OLEStream(dataStream: &truncatedLinked, count: 20))

        var bytes = le(UInt32(0x02000001)) + le(UInt32(1)) + le(UInt32(0)) + le(UInt32(0)) + le(UInt32(0))
        bytes += le(UInt32(0)) + le(UInt32(0))
        bytes += le(Int32(-1)) + [UInt8](repeating: 0, count: 16)
        bytes += le(UInt32(0)) + le(UInt32(0)) + [UInt8](repeating: 0, count: 24)
        var zeroAbsolute = DataStream(bytes)
        assertCorrupted(try OLEStream(dataStream: &zeroAbsolute, count: bytes.count))
    }

    func testCompObjStreamRejectsOversizedClipboardNames() throws {
        let header = [UInt8](repeating: 0, count: 28)
        var ansi = DataStream(header + le(UInt32(0)) + le(UInt32(0x191)))
        assertCorrupted(try CompObjStream(dataStream: &ansi, count: 36))

        var bytes = header + le(UInt32(0)) + le(UInt32(0))
        bytes += le(UInt32(1)) + [0x00]
        bytes += le(UInt32(0x71B239F4)) + le(UInt32(0)) + le(UInt32(0x191))
        var unicode = DataStream(bytes)
        assertCorrupted(try CompObjStream(dataStream: &unicode, count: bytes.count))
    }

    func testCompObjStreamConsumesIgnoredRemainingFields() throws {
        let bytes = [UInt8](repeating: 0, count: 44)
        var stream = DataStream(bytes)
        _ = try CompObjStream(dataStream: &stream, count: bytes.count)
        XCTAssertEqual(bytes.count, stream.position)
    }

    func testPresentationStreamRejectsOversizedClipboardName() throws {
        var bytes = le(UInt32(0x202)) + [UInt8](repeating: 0x41, count: 513) + [0x00]
        bytes += le(UInt32(4))
        bytes += [UInt8](repeating: 0, count: 28)
        bytes += le(UInt32(0)) + le(UInt32(0))
        var stream = DataStream(bytes)
        assertCorrupted(try OLEPresentationStream(dataStream: &stream))
    }

    private func presentationHeader(className: String) -> [UInt8] {
        let name = Array(className.utf8) + [0]
        return le(UInt32(0)) + le(UInt32(5)) + le(UInt32(name.count)) + name
    }

    private func standardClipboardPresentation() -> [UInt8] {
        return presentationHeader(className: "Other") + le(UInt32(1)) + le(UInt32(0))
    }

    private func registeredClipboardPresentation() -> [UInt8] {
        var bytes = presentationHeader(className: "Other") + le(UInt32(0)) + le(UInt32(5))
        bytes += le(UInt32(1)) + [0]
        bytes += le(UInt32(0))
        return bytes
    }

    private func assertCorrupted<T>(_ expression: @autoclosure () throws -> T, file: StaticString = #filePath, line: UInt = #line) {
        do {
            _ = try expression()
            XCTFail("Expected corrupted data error", file: file, line: line)
        } catch OleError.corrupted {
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }
}

private func le<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
    var value = value.littleEndian
    return withUnsafeBytes(of: &value) { Array($0) }
}
