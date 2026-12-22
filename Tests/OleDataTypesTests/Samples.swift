/// Valid structures, for tests that change them.
enum Samples {
    /// A DEVMODEA laid out as in wingdi.h, with a dmSize of `size`.
    static func devMode(size: UInt16) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 156)
        func put(_ value: [UInt8], at offset: Int) {
            bytes.replaceSubrange(offset..<offset + value.count, with: value)
        }
        put(Array("HP".utf8), at: 0)
        put(le(UInt16(0x0401)), at: 32)
        put(le(size), at: 36)
        put(le(UInt32(0x01018003)), at: 40)
        put(le(UInt16(2)) + le(UInt16(9)), at: 44)
        put(le(UInt16(3)), at: 54)
        put(le(UInt16(1)), at: 68)
        put(Array("A4".utf8), at: 70)
        put(le(UInt32(1)) + le(UInt32(2)), at: 124)
        put(le(UInt32(0x11223344)), at: 152)
        return bytes
    }

    static func string(_ value: String) -> [UInt8] {
        return join(le(UInt32(value.utf8.count + 1)), Array(value.utf8), [0])
    }

    static let targetDevice: [UInt8] = join(le(UInt16(8)), le(UInt16(11)), le(UInt16(0)), le(UInt16(14)), Array("HP\u{0}HP\u{0}".utf8), devMode(size: 156))

    static let all: [[UInt8]] = {
        let zeros = { (count: Int) in [UInt8](repeating: 0, count: count) }
        let presentation = le(UInt32(0x501)) + le(UInt32(5))
        let metafile = join(presentation, string("METAFILEPICT"), le(Int32(10)), le(Int32(-10)), le(UInt32(9)), zeros(9))
        let bitmap = join(presentation, string("BITMAP"), zeros(8), le(UInt32(12)), zeros(12))
        let dib = join(presentation, string("DIB"), zeros(8), le(UInt32(44)), le(UInt32(40)), le(Int32(1)), le(Int32(1)), le(UInt16(1)), le(UInt16(24)), zeros(28))
        let standard = join(presentation, string("Other"), le(UInt32(1)), le(UInt32(2)), [1, 2])
        let registered = join(presentation, string("Other"), le(UInt32(0)), le(UInt32(6)), string("X"), le(UInt32(0)))
        let header = join(string("Package"), le(UInt32(0)), le(UInt32(0)))
        let format = le(UInt32.max) + le(UInt32(3))
        let entry = join(format, le(UInt32(targetDevice.count)), zeros(32), targetDevice)
        return [
            metafile, bitmap, dib, standard, registered, devMode(size: 156), targetDevice, entry,
            string("Text"), le(UInt32(4)) + [0x58, 0, 0, 0], le(UInt32(2)) + [0x58, 0, 0, 0], format,
            join(le(UInt32(0x501)), le(UInt32(2)), header, le(UInt32(1)), [7], metafile),
            join(le(UInt32(0x501)), le(UInt32(1)), header, le(UInt32(0)), zeros(8), dib),
            join(format, le(UInt32(targetDevice.count + 4)), targetDevice, zeros(24), le(UInt32(2)), [1, 2], zeros(18), le(UInt32(0x494E414E)), le(UInt32(1)), entry),
            join(le(UInt32(0x02000001)), le(UInt32(9)), zeros(16), le(UInt32(20)), zeros(16), le(Int32(-1)), zeros(48)),
            join(zeros(28), string("Type"), format, string("Prog.ID"), le(UInt32(0x71B239F4)), zeros(12)),
            le(UInt32(3)) + [1, 2, 3], zeros(24),
        ]
    }()
}

func le<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
    return withUnsafeBytes(of: value.littleEndian) { Array($0) }
}

/// Joins byte arrays. A long chain of `+` takes Swift 5.9 too long to type-check.
func join(_ parts: [UInt8]...) -> [UInt8] {
    return Array(parts.joined())
}
