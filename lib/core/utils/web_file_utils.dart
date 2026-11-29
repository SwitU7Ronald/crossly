import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Browser file download and file-picker helpers using `package:web`.
abstract final class WebFileUtils {
  /// Triggers a browser download of binary [bytes] as [fileName].
  static void downloadBytes(Uint8List bytes, String fileName, String mimeType) {
    final web.Blob blob = web.Blob(
      <JSUint8Array>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    _triggerAnchorDownload(blob, fileName);
  }

  /// Triggers a browser download of UTF-8 text [content] as [fileName].
  static void downloadTextFile(
    String content,
    String fileName, {
    String mimeType = 'application/json',
  }) {
    final web.Blob blob = web.Blob(
      <JSString>[content.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    _triggerAnchorDownload(blob, fileName);
  }

  static void _triggerAnchorDownload(web.Blob blob, String fileName) {
    final String url = web.URL.createObjectURL(blob);
    final web.HTMLAnchorElement anchor =
        (web.document.createElement('a') as web.HTMLAnchorElement)
          ..href = url
          ..setAttribute('download', fileName)
          ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }

  /// Opens a browser file picker and reads the chosen file as text.
  static Future<({String name, String content})?> pickTextFile({
    String accept = '.json,.sws,.sws.json,application/json',
  }) {
    final Completer<({String name, String content})?> completer =
        Completer<({String name, String content})?>();

    final web.HTMLInputElement input =
        (web.document.createElement('input') as web.HTMLInputElement)
          ..type = 'file'
          ..accept = accept
          ..style.display = 'none';

    web.document.body?.appendChild(input);

    void onChange(web.Event _) {
      final web.FileList? files = input.files;
      if (files == null || files.length == 0) {
        input.remove();
        if (!completer.isCompleted) {
          completer.complete(null);
        }
        return;
      }

      final web.File? file = files.item(0);
      if (file == null) {
        input.remove();
        if (!completer.isCompleted) {
          completer.complete(null);
        }
        return;
      }

      final web.FileReader reader = web.FileReader();
      reader.onloadend = (web.ProgressEvent _) {
        input.remove();
        final JSAny? result = reader.result;
        if (result != null && result.isA<JSString>()) {
          if (!completer.isCompleted) {
            completer.complete((
              name: file.name,
              content: (result as JSString).toDart,
            ));
          }
        } else {
          if (!completer.isCompleted) {
            completer.completeError(
              const FormatException('Could not read file contents as text.'),
            );
          }
        }
      }.toJS;
      reader.onerror = (web.ProgressEvent _) {
        input.remove();
        if (!completer.isCompleted) {
          completer.completeError(
            const FormatException('Failed to read the selected file.'),
          );
        }
      }.toJS;
      reader.readAsText(file);
    }

    void onCancel(web.Event _) {
      input.remove();
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }

    input.onchange = onChange.toJS;
    input.addEventListener('cancel', onCancel.toJS);
    input.click();
    return completer.future;
  }
}
