extension String {
  /// Without the characters that a reader cannot see, or that turn the text beside them around, so
  /// that what is shown is what is sent (P128). Nor can an ID number hide behind one. An emoji of
  /// several parts comes apart into those that have a shape.
  ///
  /// Every line break is a line feed or a carriage return, a blank braille cell is a space and a
  /// full-width digit an ordinary one: those the redaction rules know (P161). Tabs, spaces of every
  /// kind and combining accents stay.
  var visible: String {
    guard unicodeScalars.contains(where: { $0.isUnseen || $0.known != $0 }) else { return self }
    var visible = UnicodeScalarView()
    for scalar in unicodeScalars where !scalar.isUnseen {
      visible.append(scalar.known)
    }
    return String(visible)
  }
}

extension Unicode.Scalar {
  /// The character that the redaction rules know in place of one that looks the same.
  fileprivate var known: Unicode.Scalar {
    switch value {
    case 0x0B, 0x0C, 0x85, 0x2028, 0x2029: "\n"
    case 0x2800: " "
    case 0xFF10...0xFF19: Unicode.Scalar(UInt8(value - 0xFF10 + 0x30))
    default: self
    }
  }

  fileprivate var isUnseen: Bool {
    switch value {
    // ASCII first: nearly all of a letter.
    case 0x20...0x7E: false
    // The marks of notes and the place of a picture; marks of Apple's fonts.
    case 0xFFF9...0xFFFC, 0xF850, 0xF85F...0xF86B, 0xF870...0xF87F: true
    default:
      // Zero width, direction, tags, variation selectors, soft hyphen; and control characters.
      properties.isDefaultIgnorableCodePoint
        || properties.generalCategory == .control && !properties.isWhitespace
    }
  }
}
