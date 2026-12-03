// Android may kill the app while the gallery is open to pick a cover (common on
// Xiaomi). The app then restarts on the library and the picked image would be
// lost. We note which book was picking before the gallery opens; on the next
// start the picked file is fetched with ImagePicker.retrieveLostData and the
// book is reopened with that cover.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quill_fb2/services/app.service.dart';
import 'package:quill_fb2/utils/common.dart';
import 'package:quill_fb2/widgets/forms/image.dart';

/// Workspace setting holding the projectId of the book whose cover is being picked.
const pendingCoverKey = 'pending-cover-pick';

/// Path of an image picked before the app was killed, or null.
typedef LostImageLoader = Future<String?> Function();

// coverage:ignore-start
/// Asks the Android image picker for a pick it could not deliver.
Future<String?> retrieveLostImage() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  final response = await ImagePicker().retrieveLostData();
  if (response.isEmpty) return null;
  return response.file?.path;
}
// coverage:ignore-end

Future<void> markCoverPick(AppService s, String projectId) =>
    s.setSettings({pendingCoverKey: projectId});

Future<void> clearCoverPick(AppService s) => s.setSettings({pendingCoverKey: ''});

class LostCover {
  /// The book's entry in the library history.
  final Map project;

  /// The picked image, resized like a normal pick.
  final String cover;
  LostCover(this.project, this.cover);
}

/// The cover picked just before the app was killed, with the book it was for;
/// null when there is none or the book is no longer in the library.
Future<LostCover?> recoverLostCover(AppService s,
    {LostImageLoader load = retrieveLostImage}) async {
  final settings = s.getSettings();
  final id = (settings[pendingCoverKey] ?? '').toString();
  if (id.isEmpty) return null;
  await clearCoverPick(s);
  final path = await load();
  if (path == null) return null;
  final history = List<Map>.from(s.workspace['history'] ?? const []);
  final project = history.where((p) => p['projectId'] == id).firstOrNull;
  if (project == null) return null;
  try {
    final cover = await pickedImageToBase64(path,
        stringToInt(settings['image-width']), stringToInt(settings['image-quality']));
    return LostCover(project, cover);
  } catch (e) {
    print(e);
    return null;
  }
}
