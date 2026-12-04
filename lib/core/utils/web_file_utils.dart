import 'dart:async';
import 'dart:convert';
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
    String mimeType = 'application/json;charset=utf-8',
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
    // Defer revoking the object URL so Safari/WebKit and slower browsers can
    // complete the download stream cleanly.
    Timer(const Duration(seconds: 15), () => web.URL.revokeObjectURL(url));
  }

  /// Opens a browser file picker and reads the chosen file as text.
  ///
  /// Uses both the standard `cancel` event and a window `focus` fallback timer
  /// so Safari and older WebKit browsers resolve cleanly without leaking DOM nodes.
  static Future<({String name, String content})?> pickTextFile({
    String accept = '.crossly',
  }) async {
    final ({String name, Uint8List bytes})? picked = await pickBinaryFile(
      accept: accept,
    );
    if (picked == null) return null;
    return (name: picked.name, content: utf8.decode(picked.bytes));
  }

  /// Opens a browser file picker and reads the chosen file as raw bytes.
  static Future<({String name, Uint8List bytes})?> pickBinaryFile({
    String accept = 'image/png,image/jpeg,image/webp',
  }) {
    final Completer<({String name, Uint8List bytes})?> completer =
        Completer<({String name, Uint8List bytes})?>();

    final web.HTMLInputElement input =
        (web.document.createElement('input') as web.HTMLInputElement)
          ..type = 'file'
          ..accept = accept
          ..style.display = 'none';

    web.document.body?.appendChild(input);

    Timer? focusCancelTimer;
    late final JSFunction jsOnCancel;
    late final JSFunction jsOnWindowFocus;

    void cleanup() {
      focusCancelTimer?.cancel();
      focusCancelTimer = null;
      input.onchange = null;
      input.removeEventListener('cancel', jsOnCancel);
      web.window.removeEventListener('focus', jsOnWindowFocus);
      input.remove();
    }

    void completeWithNull() {
      cleanup();
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }

    void onChange(web.Event _) {
      focusCancelTimer?.cancel();
      focusCancelTimer = null;
      input.removeEventListener('cancel', jsOnCancel);
      web.window.removeEventListener('focus', jsOnWindowFocus);

      final web.FileList? files = input.files;
      if (files == null || files.length == 0) {
        completeWithNull();
        return;
      }

      final web.File? file = files.item(0);
      if (file == null) {
        completeWithNull();
        return;
      }

      const int maxImportBytes = 25 * 1024 * 1024;
      if (file.size > maxImportBytes) {
        cleanup();
        if (!completer.isCompleted) {
          completer.completeError(
            const FormatException(
              'Selected file exceeds the 25 MB maximum size.',
            ),
          );
        }
        return;
      }

      final web.FileReader reader = web.FileReader();
      reader.onloadend = (web.ProgressEvent _) {
        cleanup();
        final JSAny? result = reader.result;
        if (result != null && result.isA<JSArrayBuffer>()) {
          if (!completer.isCompleted) {
            completer.complete((
              name: file.name,
              bytes: (result as JSArrayBuffer).toDart.asUint8List(),
            ));
          }
        } else {
          if (!completer.isCompleted) {
            completer.completeError(
              const FormatException('Could not read file contents.'),
            );
          }
        }
      }.toJS;
      reader.onerror = (web.ProgressEvent _) {
        cleanup();
        if (!completer.isCompleted) {
          completer.completeError(
            const FormatException('Failed to read the selected file.'),
          );
        }
      }.toJS;
      reader.onabort = (web.ProgressEvent _) {
        completeWithNull();
      }.toJS;
      reader.readAsArrayBuffer(file);
    }

    void onCancel(web.Event _) {
      completeWithNull();
    }

    void onWindowFocus(web.Event _) {
      focusCancelTimer?.cancel();
      focusCancelTimer = Timer(const Duration(milliseconds: 750), () {
        final web.FileList? files = input.files;
        if ((files == null || files.length == 0) && !completer.isCompleted) {
          completeWithNull();
        }
      });
    }

    jsOnCancel = onCancel.toJS;
    jsOnWindowFocus = onWindowFocus.toJS;

    input.onchange = onChange.toJS;
    input.addEventListener('cancel', jsOnCancel);
    web.window.addEventListener('focus', jsOnWindowFocus);
    input.click();
    return completer.future;
  }
}
