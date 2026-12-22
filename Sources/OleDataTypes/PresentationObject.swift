//
//  PresentationObject.swift
//  
//
//  Created by Hugh Bellamy on 26/11/2020.
//

import DataStream

/// The presentation data of an OLE 1.0 linked or embedded object: a StandardPresentationObject ([MS-OLEDS] 2.2.2) or a
/// GenericPresentationObject ([MS-OLEDS] 2.2.3).
public enum PresentationObject: Hashable, Sendable {
    case metafile(_: MetaFilePresentationObject)
    case bitmap(_: BitmapPresentationObject)
    case dib(_: DIBPresentationObject)
    case standardClipboardFormat(_: StandardClipboardFormatPresentationObject)
    case registeredClipboardFormat(_: RegisteredClipboardFormatPresentationObject)
    
    public init(dataStream: inout DataStream, codePage: UInt32 = 1252) throws {
        let header = try PresentationObjectHeader(dataStream: &dataStream, codePage: codePage)
        try self.init(header: header, dataStream: &dataStream, codePage: codePage)
    }

    /// Reads what follows a header that has already been read.
    init(header: PresentationObjectHeader, dataStream: inout DataStream, codePage: UInt32) throws {
        switch header.className?.string {
        case "METAFILEPICT":
            let header = try StandardPresentationObject(header: header, dataStream: &dataStream)
            self = .metafile(try MetaFilePresentationObject(header: header, dataStream: &dataStream))
        case "BITMAP":
            let header = try StandardPresentationObject(header: header, dataStream: &dataStream)
            self = .bitmap(try BitmapPresentationObject(header: header, dataStream: &dataStream))
        case "DIB":
            let header = try StandardPresentationObject(header: header, dataStream: &dataStream)
            self = .dib(try DIBPresentationObject(header: header, dataStream: &dataStream))
        default:
            switch try GenericPresentationObject(header: header, dataStream: &dataStream, codePage: codePage) {
            case .standard(let object):
                self = .standardClipboardFormat(object)
            case .registered(let object):
                self = .registeredClipboardFormat(object)
            }
        }
    }

    /// Reads the presentation of a linked or embedded object. An object without one has a header whose FormatID is 0 and nothing after it.
    static func readIfPresent(dataStream: inout DataStream, codePage: UInt32) throws -> PresentationObject? {
        let header = try PresentationObjectHeader(dataStream: &dataStream, codePage: codePage)
        guard header.formatID != .classNameNotPresent else {
            return nil
        }
        return try PresentationObject(header: header, dataStream: &dataStream, codePage: codePage)
    }
}
