import XCTest
import OleDataTypes

/// Compiles only while `T` is `Sendable`.
private func requireSendable<T: Sendable>(_: T.Type) {}

final class SendableTests: XCTestCase {
    /// If a type below stops being `Sendable`, this file stops compiling.
    func testPublicTypesAreSendable() {
        requireSendable(BitmapPresentationObject.self)
        requireSendable(ClipboardFormatHeader.self)
        requireSendable(ClipboardFormatOrAnsiString.self)
        requireSendable(ClipboardFormatOrUnicodeString.self)
        requireSendable(CompObjHeader.self)
        requireSendable(CompObjStream.self)
        requireSendable(DEVMODEA.self)
        requireSendable(DEVMODEA.Fields.self)
        requireSendable(DIBPresentationObject.self)
        requireSendable(DVTARGETDEVICE.self)
        requireSendable(EmbeddedObject.self)
        requireSendable(GenericPresentationObject.self)
        requireSendable(LengthPrefixedAnsiString.self)
        requireSendable(LengthPrefixedUnicodeString.self)
        requireSendable(LinkedObject.self)
        requireSendable(MONIKERSTREAM.self)
        requireSendable(MetaFilePresentationObject.self)
        requireSendable(OLENativeStream.self)
        requireSendable(OLEPresentationStream.self)
        requireSendable(OLEStream.self)
        requireSendable(OLEStream.Flags.self)
        requireSendable(ObjectHeader.self)
        requireSendable(OleError.self)
        requireSendable(PresentationObject.self)
        requireSendable(PresentationObjectHeader.self)
        requireSendable(RegisteredClipboardFormatPresentationObject.self)
        requireSendable(StandardClipboardFormatPresentationObject.self)
        requireSendable(StandardPresentationObject.self)
        requireSendable(TOCENTRY.self)
    }
}
