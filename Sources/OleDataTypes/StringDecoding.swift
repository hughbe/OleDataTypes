import CodePages
import DataStream

func readAnsiString(dataStream: inout DataStream, byteCount: Int, codePage: UInt32) throws -> String {
    let bytes = try dataStream.readBytes(count: byteCount)
    return try decodeAnsiString(bytes: bytes, codePage: codePage)
}

func readNullTerminatedAnsiString(dataStream: inout DataStream, codePage: UInt32) throws -> String {
    var bytes: [UInt8] = []
    while true {
        let byte: UInt8 = try dataStream.read()
        if byte == 0 {
            return try decodeAnsiString(bytes: bytes, codePage: codePage)
        }
        bytes.append(byte)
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
