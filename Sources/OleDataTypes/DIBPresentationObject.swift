//
//  DIBPresentationObject.swift
//
//
//  Created by Hugh Bellamy on 25/11/2020.
//

import DataStream
// WmfReader's types are structs of values but don't declare that they are Sendable.
@preconcurrency import WmfReader

/// [MS-OLEDS] 2.2.2.3 DIBPresentationObject
/// The DIBPresentationObject structure specifies a presentation data type that is used to display linked objects or embedded objects in container
/// applications. The presentation data is in the form of a DeviceIndependentBitmap object structure (as specified in [MS-WMF] section 2.2.2.9).
public struct DIBPresentationObject: Sendable {
    public let header: StandardPresentationObject
    public let presentationDataSize: UInt32
    public let dib: DeviceIndependentBitmap?
    
    public init(dataStream: inout DataStream, codePage: UInt32 = 1252) throws {
        /// Header (variable): This MUST be a StandardPresentationObject (section 2.2.2). The ClassName field of the contained
        /// PresentationObjectHeader (section 2.2.1) MUST be set to the case-sensitive value "DIB".
        try self.init(header: try StandardPresentationObject(dataStream: &dataStream, codePage: codePage), dataStream: &dataStream)
    }

    /// Reads what follows a header that has already been read.
    init(header: StandardPresentationObject, dataStream: inout DataStream) throws {
        self.header = header
        guard let className = self.header.header.className, className.string == "DIB" else {
            throw OleError.corrupted
        }
        
        /// PresentationDataSize (4 bytes): This MUST be an unsigned long integer set to the size, in bytes, of the DIB field. If this field has
        /// the value 0, the DIB field MUST NOT be present.
        self.presentationDataSize = try dataStream.read(endianess: .littleEndian)

        /// DIB (variable): This MUST be a DeviceIndependentBitmap Object structure as specified in [MSWMF] section 2.2.2.9.
        if self.presentationDataSize != 0 {
            guard let byteCount = Int(exactly: self.presentationDataSize) else {
                throw OleError.corrupted
            }
            var dibStream = try dataStream.readDataStream(count: byteCount)
            try DIBPresentationObject.checkHeader(dibStream)
            self.dib = try DeviceIndependentBitmap(dataStream: &dibStream)
            guard dibStream.remainingCount == 0 else {
                throw OleError.corrupted
            }
        } else {
            self.dib = nil
        }
    }

    /// Rejects the BitmapInfoHeader ([MS-WMF] 2.2.2.3) values that WmfReader 1.0.8 traps on, or reserves gigabytes of memory for, instead of
    /// throwing: an unknown compression above 16 bits, a color table larger than the data, and dimensions whose size in bytes overflows.
    private static func checkHeader(_ dibStream: DataStream) throws {
        var stream = dibStream
        guard try stream.read(endianess: .littleEndian) as UInt32 != 12 else {
            // A BitmapCoreHeader has 16-bit dimensions and no other sizes.
            return
        }
        let width = UInt64((try stream.read(endianess: .littleEndian) as Int32).magnitude)
        let height = UInt64((try stream.read(endianess: .littleEndian) as Int32).magnitude)
        try stream.skip(count: 2)
        let bitCount: UInt16 = try stream.read(endianess: .littleEndian)
        let compression: UInt32 = try stream.read(endianess: .littleEndian)
        try stream.skip(count: 12)
        let colorUsed: UInt32 = try stream.read(endianess: .littleEndian)

        // A pixel is at most 4 bytes and a row is padded to a multiple of 4.
        let (byteCount, overflow) = (width * 4 + 4).multipliedReportingOverflow(by: height)
        guard !overflow && byteCount <= UInt64(Int.max) && width * 32 + 31 <= UInt64(Int.max) && compression <= UInt32(UInt16.max) &&
                UInt64(colorUsed) <= UInt64(Int.max) && (bitCount > 8 || UInt64(colorUsed) * 4 <= UInt64(dibStream.count)) else {
            throw OleError.corrupted
        }
    }
}
