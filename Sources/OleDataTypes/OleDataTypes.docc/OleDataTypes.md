# ``OleDataTypes``

Swift types for the OLE linked and embedded object structures defined in [MS-OLEDS], read from binary data.

## Overview

Each type here reads itself from a `DataStream`, throwing instead of reading past the end of the data. [MS-OLEDS](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-oleds) defines the formats. Types that contain ANSI text take the code page to decode it with, which is Windows-1252 unless you pass another.

```swift
// The "\u{1}CompObj" stream of a compound file
var stream = DataStream(data)
let object = try CompObjStream(dataStream: &stream, count: stream.count)
print(object.ansiUserType.string)           // Microsoft Excel Worksheet
```

Every type is `Sendable`.

## Topics

### Compound file streams

- ``OLEStream``
- ``CompObjStream``
- ``OLENativeStream``
- ``OLEPresentationStream``

### OLE 1.0 objects

- ``EmbeddedObject``
- ``LinkedObject``
- ``PresentationObject``

### Target devices

- ``DVTARGETDEVICE``
- ``DEVMODEA``
