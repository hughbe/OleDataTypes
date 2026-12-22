import CodePages
import DataStream

func readAnsiString(dataStream: inout DataStream, byteCount: Int, codePage: UInt32) throws -> String {
    let bytes = try dataStream.readBytes(count: byteCount)
    return try decodeAnsiString(bytes: bytes, codePage: codePage)
}

/// Reads an ANSI string that ends at a zero byte.
func readNullTerminatedAnsiString(dataStream: inout DataStream, codePage: UInt32) throws -> String {
    let count = try dataStream.peekUnsafeBytes(count: dataStream.remainingCount) { $0.firstIndex(of: 0) }
    guard let count = count else {
        throw OleError.corrupted
    }
    return try readAnsiString(dataStream: &dataStream, length: count + 1, codePage: codePage)
}

/// Reads an ANSI string of `length` bytes, the last of which is its only zero byte. The length is in bytes, not decoded characters: a
/// character in a double-byte code page such as 932 takes up to two bytes.
func readAnsiString(dataStream: inout DataStream, length: Int, codePage: UInt32) throws -> String {
    return try dataStream.readUnsafeBytes(count: length) { bytes in
        guard bytes.firstIndex(of: 0) == length - 1 else {
            throw OleError.corrupted
        }
        return try decodeAnsiString(bytes: bytes.prefix(length - 1), codePage: codePage)
    }
}

func decodeAnsiString<Bytes: Collection>(bytes: Bytes, codePage: UInt32) throws -> String where Bytes.Element == UInt8 {
    guard let value = CodePages.decode(bytes, codePage: codePage) else {
        throw OleError.corrupted
    }
    return value
}

func readUTF16LEString(dataStream: inout DataStream, byteCount: Int) throws -> String {
    let bytes = try dataStream.readBytes(count: byteCount)
    return try decodeUTF16LEString(bytes: bytes)
}

func decodeUTF16LEString(bytes: [UInt8]) throws -> String {
    guard let value = CodePages.decode(bytes, codePage: 1200) else {
        throw OleError.corrupted
    }
    return value
}
