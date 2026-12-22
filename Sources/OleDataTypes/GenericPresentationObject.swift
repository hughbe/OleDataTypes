//
//  GenericPresentationObject.swift
//
//
//  Created by Hugh Bellamy on 25/11/2020.
//

import DataStream

/// [MS-OLEDS] 2.2.3 GenericPresentationObject
/// A GenericPresentationObject structure contains a PresentationObjectHeader structure (section 2.2.1).
/// The ClassName field of the PresentationObjectHeader MUST NOT be set to "METAFILEPICT", "DIB", or "BITMAP".
/// There are two types of GenericPresentationObject: the StandardClipboardFormatPresentationObject (section 2.2.3.2) and the
/// RegisteredClipboardFormatPresentationObject (section 2.2.3.3).
public enum GenericPresentationObject: Hashable, Sendable {
    case standard(_: StandardClipboardFormatPresentationObject)
    case registered(_: RegisteredClipboardFormatPresentationObject)
    
    public init(dataStream: inout DataStream, codePage: UInt32 = 1252) throws {
        let header = try PresentationObjectHeader(dataStream: &dataStream, codePage: codePage)
        try self.init(header: header, dataStream: &dataStream, codePage: codePage)
    }

    /// Reads what follows a header that has already been read.
    init(header: PresentationObjectHeader, dataStream: inout DataStream, codePage: UInt32) throws {
        // This also checks that the class name isn't one of the standard ones.
        let header = try ClipboardFormatHeader(header: header, dataStream: &dataStream)
        if header.clipboardFormat == 0x00000000 {
            self = .registered(try RegisteredClipboardFormatPresentationObject(header: header, dataStream: &dataStream, codePage: codePage))
        } else {
            self = .standard(try StandardClipboardFormatPresentationObject(header: header, dataStream: &dataStream))
        }
    }
}
