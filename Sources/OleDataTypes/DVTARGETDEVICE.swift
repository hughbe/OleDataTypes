//
//  DVTARGETDEVICE.swift
//  
//
//  Created by Hugh Bellamy on 25/11/2020.
//

import DataStream

/// [MS-OLEDS] 2.1.7 DVTARGETDEVICE
/// The DVTARGETDEVICE structure specifies information about a device (such as a display or printer device) that renders the presentation data.
public struct DVTARGETDEVICE: Hashable, Sendable {
    public let driverNameOffSet: UInt16
    public let deviceNameOffSet: UInt16
    public let portNameOffSet: UInt16
    public let extDevModeOffSet: UInt16
    public let driverName: String?
    public let deviceName: String?
    public let portName: String?
    public let extDevMode: DEVMODEA?
    
    public init(dataStream: inout DataStream, count: Int, codePage: UInt32 = 1252) throws {
        guard count >= 8 else {
            throw OleError.corrupted
        }
        var targetStream = try dataStream.readDataStream(count: count)
        
        /// DriverNameOffSet (2 bytes): This MUST be set to the offset, in bytes, from the beginning of the structure to the DriverName field.
        /// If this field is set to 0x0000, the DriverName field MUST NOT be present.
        self.driverNameOffSet = try targetStream.read(endianess: .littleEndian)
        
        /// DeviceNameOffSet (2 bytes): This MUST be set to the offset, in bytes, from the beginning of the structure to the DeviceName field.
        /// If this field is set to 0x0000, the DeviceName field MUST NOT be present.
        self.deviceNameOffSet = try targetStream.read(endianess: .littleEndian)
        
        /// PortNameOffSet (2 bytes): This MUST be set to the offset, in bytes, from the beginning of the structure to the PortName field.
        /// If this field is set to 0x0000, the PortName field MUST NOT be present.
        self.portNameOffSet = try targetStream.read(endianess: .littleEndian)
        
        /// ExtDevModeOffSet (2 bytes): This MUST be set to the offset, in bytes, from the beginning of the structure to the ExtDevMode field.
        /// If this field is set to 0x0000, the ExtDevMode field MUST NOT be present. Any gaps between the end of this field and the beginning
        /// of the next field MUST be ignored on processing.
        self.extDevModeOffSet = try targetStream.read(endianess: .littleEndian)

        func position(for offset: UInt16) throws -> Int? {
            guard offset != 0 else {
                return nil
            }
            guard offset >= 8 && Int(offset) < count else {
                throw OleError.corrupted
            }
            return Int(offset)
        }

        func readName(offset: UInt16) throws -> String? {
            guard let position = try position(for: offset) else {
                return nil
            }
            try targetStream.seek(to: position)
            return try readNullTerminatedAnsiString(dataStream: &targetStream, codePage: codePage)
        }
        
        /// DriverName (variable): This MUST be a null-terminated ANSI string that contains a hint on how to display or print presentation data.
        /// The creator of this data structure MUST NOT assume that it will be understood during processing. On processing, the hint MAY be
        /// ignored. Any gaps between the end of this field and the beginning of the next field MUST be ignored on processing.<3>
        self.driverName = try readName(offset: self.driverNameOffSet)
        
        /// DeviceName (variable): This MUST be a null-terminated ANSI string that contains a hint on how to display or print presentation data.
        /// The creator of this data structure MUST NOT assume that it will be understood during processing. On processing, the hint MAY be
        /// ignored. Any gaps between the end of this field and the beginning of the next field MUST be ignored on processing. This field is
        /// optional.<4>
        self.deviceName = try readName(offset: self.deviceNameOffSet)
        
        /// PortName (variable): This MUST be a null-terminated ANSI string that contains any arbitrary value and MUST be ignored on
        /// processing. Any gaps between the end of this field and the beginning of the next field MUST be ignored on processing. This field
        /// is optional.
        self.portName = try readName(offset: self.portNameOffSet)
        
        /// ExtDevMode (variable): This MUST contain a DEVMODEA structure (as specified in section 2.1.6). This field is optional.
        if let position = try position(for: self.extDevModeOffSet) {
            try targetStream.seek(to: position)
            self.extDevMode = try DEVMODEA(dataStream: &targetStream, codePage: codePage)
        } else {
            self.extDevMode = nil
        }
    }
}
