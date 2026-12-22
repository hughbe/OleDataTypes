//
//  RegisteredClipboardFormatPresentationObject.swift
//
//
//  Created by Hugh Bellamy on 26/11/2020.
//

import DataStream

/// [MS-OLEDS] 2.2.3.3 RegisteredClipboardFormatPresentationObject
/// The RegisteredClipboardFormatPresentationObject structure specifies a presentation data type that is used to display linked objects or
/// embedded objects in container applications. The presentation data is identified using a registered Clipboard Format (section 1.7.1).
public struct RegisteredClipboardFormatPresentationObject: Hashable, Sendable {
    public let header: ClipboardFormatHeader
    public let stringFormatDataSize: UInt32
    public let stringFormatData: StringFormatData?
    public let presentationDataSize: UInt32
    public let presentationData: [UInt8]

    public enum StringFormatData: Hashable, Sendable {
        case ansi(LengthPrefixedAnsiString)
        case unicode(LengthPrefixedUnicodeString)

        public var string: String {
            switch self {
            case .ansi(let value):
                return value.string
            case .unicode(let value):
                return value.string
            }
        }
    }
    
    public init(dataStream: inout DataStream, codePage: UInt32 = 1252) throws {
        /// Header (variable): This MUST be a ClipboardFormatHeader (see section 2.2.3.1). The ClipboardFormat field MUST be set
        /// to 0x00000000.
        try self.init(
            header: try ClipboardFormatHeader(dataStream: &dataStream, codePage: codePage), dataStream: &dataStream, codePage: codePage)
    }

    /// Reads what follows a header that has already been read.
    init(header: ClipboardFormatHeader, dataStream: inout DataStream, codePage: UInt32) throws {
        self.header = header
        guard self.header.clipboardFormat == 0x00000000 else {
            throw OleError.corrupted
        }
        
        /// StringFormatDataSize (4 bytes): This MUST be set to the size, in bytes, of the StringFormatData field.
        self.stringFormatDataSize = try dataStream.read(endianess: .littleEndian)
        
        guard let formatByteCount = Int(exactly: self.stringFormatDataSize) else {
            throw OleError.corrupted
        }
        var formatStream = try dataStream.readDataStream(count: formatByteCount)
        
        /// StringFormatData (variable): This MUST be a LengthPrefixedAnsiString (section 2.1.4) or a LengthPrefixedUnicodeString (section 2.1.5),
        /// either of which contain a registered clipboard format name (section 1.7.1).
        if formatByteCount == 0 {
            self.stringFormatData = nil
        } else {
            do {
                let ansi = try LengthPrefixedAnsiString(dataStream: &formatStream, codePage: codePage)
                guard formatStream.remainingCount == 0 else {
                    throw OleError.corrupted
                }
                self.stringFormatData = .ansi(ansi)
            } catch {
                try formatStream.seek(to: 0)
                let unicode = try LengthPrefixedUnicodeString(dataStream: &formatStream)
                guard formatStream.remainingCount == 0 else {
                    throw OleError.corrupted
                }
                self.stringFormatData = .unicode(unicode)
            }
        }
        
        /// PresentationDataSize (4 bytes): This MUST be set to the size in, bytes, of the PresentationData field.
        self.presentationDataSize = try dataStream.read(endianess: .littleEndian)
        
        let startPosition2 = dataStream.position

        /// PresentationData (variable): This MUST be an array of bytes that contains the presentation data that is supplied by an application
        /// or a higher-level protocol.
        guard let byteCount = Int(exactly: self.presentationDataSize) else {
            throw OleError.corrupted
        }
        self.presentationData = try dataStream.readBytes(count: byteCount)
        
        guard dataStream.position - startPosition2 == self.presentationDataSize else {
            throw OleError.corrupted
        }
    }
}
