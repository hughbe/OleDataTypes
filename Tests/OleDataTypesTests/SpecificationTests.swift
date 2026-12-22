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

    func testAnsiStringLengthIsInBytes() throws {
        // "日本" is two bytes a character in code page 932.
        let japanese: [UInt8] = le(UInt32(5)) + [0x93, 0xFA, 0x96, 0x7B, 0x00]
        var stream = DataStream(japanese)
        XCTAssertEqual("日本", try LengthPrefixedAnsiString(dataStream: &stream, codePage: 932).string)
        XCTAssertEqual(0, stream.remainingCount)

        var clipboard = DataStream(japanese)
        guard case .registered("日本") = try ClipboardFormatOrAnsiString(dataStream: &clipboard, codePage: 932).formatOrAnsiString else {
            return XCTFail("Expected registered clipboard format")
        }

        // The zero byte must be the last one, and only the last one.
        for bytes: [UInt8] in [[0x41, 0x00, 0x42], [0x41, 0x42, 0x43], [0x41, 0x00, 0x00]] {
            var invalid = DataStream(le(UInt32(3)) + bytes)
            assertCorrupted(try LengthPrefixedAnsiString(dataStream: &invalid))
        }
    }

    func testOLEStreamKeepsUnlistedFlags() throws {
        // Flags in files written by Office, on embedded objects.
        for flags: UInt32 in [0x4, 0x8] {
            var stream = DataStream(join(le(UInt32(0x02000001)), le(flags), [UInt8](repeating: 0, count: 12)))
            XCTAssertEqual(flags, try OLEStream(dataStream: &stream, count: 20).flags.rawValue)
        }

        // 0x9 on a linked object.
        var bytes = join(le(UInt32(0x02000001)), le(UInt32(0x9)), [UInt8](repeating: 0, count: 16))
        bytes += le(UInt32(20)) + [UInt8](repeating: 0, count: 16)
        bytes += le(Int32(-1)) + [UInt8](repeating: 0, count: 48)
        var linked = DataStream(bytes)
        let stream = try OLEStream(dataStream: &linked, count: bytes.count)
        XCTAssertTrue(stream.flags.contains(.linkedObject))
        XCTAssertNotNil(stream.absoluteSourceMonikerStream)
    }

    func testObjectsWithoutPresentation() throws {
        let noPresentation = le(UInt32(0x501)) + le(UInt32(0))
        var embedded = DataStream(join(le(UInt32(0x501)), le(UInt32(2)), le(UInt32(0)), le(UInt32(0)), le(UInt32(0)), le(UInt32(1)), [7], noPresentation))
        let object = try EmbeddedObject(dataStream: &embedded)
        XCTAssertEqual([7], object.nativeData)
        XCTAssertNil(object.presentation)
        XCTAssertEqual(0, embedded.remainingCount)

        var linked = DataStream(join(le(UInt32(0x501)), le(UInt32(1)), [UInt8](repeating: 0, count: 24), noPresentation))
        XCTAssertNil(try LinkedObject(dataStream: &linked).presentation)
        XCTAssertEqual(0, linked.remainingCount)
    }

    func testPresentationSizesAreSigned() throws {
        let bytes = join(presentationHeader(className: "DIB"), le(Int32(100)), le(Int32(-200)), le(UInt32(0)))
        var stream = DataStream(bytes)
        let object = try DIBPresentationObject(dataStream: &stream)
        XCTAssertEqual(100, object.header.width)
        XCTAssertEqual(-200, object.header.height)
    }

    func testPresentationStreamIgnoresEntriesWithoutSignature() throws {
        var bytes = join(le(UInt32.max), le(UInt32(8)), le(UInt32(4)), [UInt8](repeating: 0, count: 28))
        bytes += le(UInt32(0)) + le(UInt32(5))
        var stream = DataStream(bytes)
        let presentation = try OLEPresentationStream(dataStream: &stream)
        XCTAssertEqual(5, presentation.tocCount)
        XCTAssertEqual([], presentation.tocEntry)
    }

    func testUnicodeStringsUseByteAndCharacterLengthsCorrectly() throws {
        let unicodeText: [UInt8] = [0x41, 0x00, 0x3D, 0xD8, 0x00, 0xDE]
        var lengthPrefixed = DataStream(join(le(UInt32(8)), unicodeText, [0x00, 0x00]))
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

    /// The layout and flags of wingdi.h, as in the records Excel saves.
    func testDevModeMatchesWindows() throws {
        let bytes = Samples.devMode(size: 156)
        var stream = DataStream(bytes)
        let devMode = try DEVMODEA(dataStream: &stream)
        XCTAssertEqual("HP", devMode.dmDeviceName)
        XCTAssertEqual("A4", devMode.dmFormName)
        XCTAssertEqual(0x0401, devMode.dmSpecVersion)
        XCTAssertEqual(156, devMode.dmSize)
        XCTAssertEqual(0x01018003, devMode.dmFields.rawValue)
        XCTAssertEqual([.orientation, .paperSize, .collate, .formName, .icmIntent], devMode.dmFields)
        XCTAssertEqual(DEVMODEA.Orientation.landscape.rawValue, devMode.dmOrientation)
        XCTAssertEqual(DEVMODEA.PaperSize.a4.rawValue, devMode.dmPaperSize)
        XCTAssertEqual(1, devMode.dmCollate)
        XCTAssertEqual(2, devMode.dmICMIntent)
        XCTAssertEqual(0x11223344, devMode.reserved8)
        // These have values but their flags aren't set.
        XCTAssertNil(devMode.dmCopies)
        XCTAssertNil(devMode.dmICMMethod)
        XCTAssertEqual(156, stream.position)
        XCTAssertEqual(0x7F81FF5F, DEVMODEA.Fields.all.rawValue | 0x78000000)
    }

    func testDevModeCanBeTruncated() throws {
        // Without the last two reserved fields, as Windows 95 writes it, then without anything after dmPaperSize.
        var windows95 = DataStream(Array(Samples.devMode(size: 148).prefix(148)))
        XCTAssertEqual(0, try DEVMODEA(dataStream: &windows95).reserved8)
        XCTAssertEqual(0, windows95.remainingCount)

        var short = DataStream(Array(Samples.devMode(size: 48).prefix(48)) + [0xEE])
        let devMode = try DEVMODEA(dataStream: &short)
        XCTAssertEqual(DEVMODEA.PaperSize.a4.rawValue, devMode.dmPaperSize)
        XCTAssertNil(devMode.dmCollate)
        XCTAssertEqual("", devMode.dmFormName)
        XCTAssertEqual(1, short.remainingCount)

        var invalid = DataStream(Samples.devMode(size: 43))
        assertCorrupted(try DEVMODEA(dataStream: &invalid))
    }

    func testTargetDeviceAllowsImmediateFieldsAndTrailingGaps() throws {
        let bytes = join(le(UInt16(8)), le(UInt16(0)), le(UInt16(0)), le(UInt16(0)), [0x41, 0x00, 0xFF, 0xFF])
        var stream = DataStream(bytes)
        let device = try DVTARGETDEVICE(dataStream: &stream, count: bytes.count)
        XCTAssertEqual("A", device.driverName)
        XCTAssertNil(device.deviceName)
        XCTAssertEqual(bytes.count, stream.position)
    }

    func testDIBPresentationAcceptsDIBClassName() throws {
        var bytes = presentationHeader(className: "DIB")
        bytes += join(le(UInt32(0)), le(UInt32(0)), le(UInt32(0)))
        var stream = DataStream(bytes)
        let object = try DIBPresentationObject(dataStream: &stream)
        XCTAssertNil(object.dib)
        XCTAssertEqual(0, stream.remainingCount)
    }

    func testDIBWithImpossibleHeaderThrows() throws {
        func dib(width: Int32 = 1, height: Int32 = 1, bitCount: UInt16 = 8, compression: UInt32 = 0, colorUsed: UInt32 = 0) -> [UInt8] {
            let header = join(le(UInt32(40)), le(width), le(height), le(UInt16(1)), le(bitCount), le(compression))
            return join(presentationHeader(className: "DIB"), le(UInt32(0)), le(UInt32(0)), le(UInt32(40)), header, [UInt8](repeating: 0, count: 12), le(colorUsed), le(UInt32(0)))
        }
        for bytes in [dib(compression: 0x10000), dib(colorUsed: .max), dib(width: .max, height: .min, bitCount: 32)] {
            var stream = DataStream(bytes)
            // The error comes from WmfReader, so only check that there is one.
            XCTAssertThrowsError(try DIBPresentationObject(dataStream: &stream))
        }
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
        bytes += join(le(UInt32(8)), le(UInt32(4)), [0x58, 0x00, 0x00, 0x00], le(UInt32(0)))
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
        let bytes = join(le(UInt32(0)), le(UInt32(0)), le(UInt32(1)))
        var stream = DataStream(bytes)
        assertCorrupted(try ClipboardFormatHeader(dataStream: &stream))
    }

    func testLinkedObjectReadsReservedFieldBeforeLinkUpdateOption() throws {
        var bytes = le(UInt32(0)) + le(UInt32(1))
        bytes += join(le(UInt32(0)), le(UInt32(0)), le(UInt32(0)))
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
        var smallReserved = DataStream(join(le(UInt32(0x02000001)), le(UInt32(1)), le(UInt32(0)), le(UInt32(0)), le(UInt32(1))))
        assertCorrupted(try OLEStream(dataStream: &smallReserved, count: 20))

        var truncatedLinked = DataStream(join(le(UInt32(0x02000001)), le(UInt32(1)), le(UInt32(0)), le(UInt32(0)), le(UInt32(0))))
        assertCorrupted(try OLEStream(dataStream: &truncatedLinked, count: 20))

        var bytes = join(le(UInt32(0x02000001)), le(UInt32(1)), le(UInt32(0)), le(UInt32(0)), le(UInt32(0)))
        bytes += le(UInt32(0)) + le(UInt32(0))
        bytes += le(Int32(-1)) + [UInt8](repeating: 0, count: 16)
        bytes += join(le(UInt32(0)), le(UInt32(0)), [UInt8](repeating: 0, count: 24))
        var zeroAbsolute = DataStream(bytes)
        assertCorrupted(try OLEStream(dataStream: &zeroAbsolute, count: bytes.count))
    }

    func testCompObjStreamRejectsOversizedClipboardNames() throws {
        let header = [UInt8](repeating: 0, count: 28)
        var ansi = DataStream(join(header, le(UInt32(0)), le(UInt32(0x191))))
        assertCorrupted(try CompObjStream(dataStream: &ansi, count: 36))

        var bytes = join(header, le(UInt32(0)), le(UInt32(0)))
        bytes += le(UInt32(1)) + [0x00]
        bytes += join(le(UInt32(0x71B239F4)), le(UInt32(0)), le(UInt32(0x191)))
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
        var bytes = join(le(UInt32(0x202)), [UInt8](repeating: 0x41, count: 513), [0x00])
        bytes += le(UInt32(4))
        bytes += [UInt8](repeating: 0, count: 28)
        bytes += le(UInt32(0)) + le(UInt32(0))
        var stream = DataStream(bytes)
        assertCorrupted(try OLEPresentationStream(dataStream: &stream))
    }

    private func presentationHeader(className: String) -> [UInt8] {
        let name = Array(className.utf8) + [0]
        return join(le(UInt32(0)), le(UInt32(5)), le(UInt32(name.count)), name)
    }

    private func standardClipboardPresentation() -> [UInt8] {
        return join(presentationHeader(className: "Other"), le(UInt32(1)), le(UInt32(0)))
    }

    private func registeredClipboardPresentation() -> [UInt8] {
        var bytes = join(presentationHeader(className: "Other"), le(UInt32(0)), le(UInt32(5)))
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
