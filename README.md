# OleDataTypes

Swift definitions for structures, enumerations and functions defined in [MS-OLEDS](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-oleds/).

ANSI strings are decoded as Windows-1252 by default. Pass the `codePage` parameter when the containing document specifies another Windows code page. Registered clipboard format names preserve their original representation as `StringFormatData.ansi` or `StringFormatData.unicode`.
