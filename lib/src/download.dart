import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'api.dart';

/// Saves a file the gateway sends (GET [path], with the query in it) on the phone, through the system's
/// save dialog, streamed (big files never sit in memory where the platform can stream). Null: cancelled.
Future<Uri?> saveFromGateway(Gateway gw, String path, String fileName) async {
  await gw.get('/api/v1/me'); // a fresh token for the raw request
  final HttpClientResponse res;
  try {
    final req = await gw.client.getUrl(Uri.parse('${gw.kf.serverUrl}$path'));
    req.headers.set('Authorization', 'Bearer ${gw.access}');
    res = await req.close();
  } on SocketException catch (e) {
    throw ApiError(0, 'Download failed: ${e.message}');
  }
  if (res.statusCode != 200) {
    await res.drain<void>();
    throw ApiError(res.statusCode, 'The server did not send it (${res.statusCode})');
  }
  final data = res.map((c) => c is Uint8List ? c : Uint8List.fromList(c));
  if (FilePicker.supportsSaveFileFromStream) return FilePicker.saveFileFromStream(fileName: fileName, data: data);
  final b = BytesBuilder(copy: false);
  await for (final c in data) {
    b.add(c);
  }
  return FilePicker.saveFile(fileName: fileName, bytes: b.takeBytes());
}
