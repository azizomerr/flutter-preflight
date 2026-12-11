import 'package:xml/xml.dart';

/// Parses Apple XML Property List files (`Info.plist`, `PrivacyInfo.xcprivacy`).
class PlistParser {
  PlistParser._();

  /// Parses [xmlContent] and returns the root `<dict>` as a Dart map.
  ///
  /// Throws [FormatException] if the XML is malformed or does not contain a
  /// root `<dict>` element.
  static Map<String, Object?> parseDict(String xmlContent) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse(xmlContent);
    } on XmlException catch (e) {
      throw FormatException('Invalid plist XML: ${e.message}');
    }

    final plistElements = document.findElements('plist');
    final XmlElement container =
        plistElements.isNotEmpty ? plistElements.first : document.rootElement;

    final rootDict =
        container.childElements.where((e) => e.name.local == 'dict');
    if (rootDict.isEmpty) {
      throw const FormatException(
          'Plist does not contain a root <dict> element.');
    }

    return _parseDictElement(rootDict.first);
  }

  /// Finds the 1-based line number of `<key>[keyName]</key>` in [xmlContent].
  static int? lineOfKey(String xmlContent, String keyName) {
    final pattern = RegExp('<key>\\s*${RegExp.escape(keyName)}\\s*</key>');
    final lines = xmlContent.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i])) {
        return i + 1;
      }
    }
    return null;
  }

  static Map<String, Object?> _parseDictElement(XmlElement dictElement) {
    final result = <String, Object?>{};
    final children = dictElement.childElements.toList(growable: false);

    var index = 0;
    while (index < children.length) {
      final element = children[index];
      if (element.name.local != 'key') {
        index++;
        continue;
      }

      final key = element.innerText.trim();
      if (index + 1 >= children.length) {
        result[key] = null;
        break;
      }

      final valueElement = children[index + 1];
      if (valueElement.name.local == 'key') {
        result[key] = null;
        index++;
        continue;
      }

      result[key] = _parseValueElement(valueElement);
      index += 2;
    }

    return result;
  }

  static Object? _parseValueElement(XmlElement element) {
    switch (element.name.local) {
      case 'dict':
        return _parseDictElement(element);
      case 'array':
        return element.childElements
            .map(_parseValueElement)
            .toList(growable: false);
      case 'string':
      case 'date':
      case 'data':
        return element.innerText;
      case 'integer':
        return int.tryParse(element.innerText.trim());
      case 'real':
        return double.tryParse(element.innerText.trim());
      case 'true':
        return true;
      case 'false':
        return false;
      default:
        return element.innerText;
    }
  }
}
