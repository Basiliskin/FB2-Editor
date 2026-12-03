import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:quill_fb2/services/app.service.dart';
import 'package:quill_fb2/services/cover_recovery.dart';

/// Keeps settings in memory instead of writing the workspace file.
class _Service extends AppService {
  @override
  setSettings(settings) async {
    final current = Map.of(getSettings());
    current.addAll(settings as Map);
    workspace['workspaceSettings'] = current;
  }
}

void main() {
  late _Service s;
  late Directory dir;

  setUp(() {
    s = _Service();
    s.workspace['history'] = [
      {'projectId': 'book-1', 'path': '/books/book-1.fb2'},
    ];
    dir = Directory.systemTemp.createTempSync('cover_recovery_test');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  String writePng(int width) {
    final file = File('${dir.path}/pic.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: width, height: width)));
    return file.path;
  }

  test('mark and clear record which book is picking a cover', () async {
    await markCoverPick(s, 'book-1');
    expect(s.getSettings()[pendingCoverKey], 'book-1');
    await clearCoverPick(s);
    expect(s.getSettings()[pendingCoverKey], '');
  });

  test('with no pick pending it does not ask the picker', () async {
    var asked = false;
    final lost = await recoverLostCover(s, load: () async {
      asked = true;
      return writePng(4);
    });
    expect(lost, isNull);
    expect(asked, isFalse);
  });

  test('a pending pick with nothing lost is cleared', () async {
    await markCoverPick(s, 'book-1');
    expect(await recoverLostCover(s, load: () async => null), isNull);
    expect(s.getSettings()[pendingCoverKey], '');
  });

  test('a lost pick comes back resized, with its book', () async {
    await s.setSettings({'image-width': '10', 'image-quality': '50'});
    await markCoverPick(s, 'book-1');
    final path = writePng(40);
    final lost = await recoverLostCover(s, load: () async => path);
    expect(lost!.project['projectId'], 'book-1');
    expect(img.decodeJpg(base64Decode(lost.cover))!.width, 10);
    expect(s.getSettings()[pendingCoverKey], '');
  });

  test('a lost pick for a book no longer in the library is dropped', () async {
    await markCoverPick(s, 'gone');
    final path = writePng(4);
    expect(await recoverLostCover(s, load: () async => path), isNull);
    expect(s.getSettings()[pendingCoverKey], '');
  });

  test('an unreadable lost file is dropped', () async {
    await markCoverPick(s, 'book-1');
    expect(
        await recoverLostCover(s, load: () async => '${dir.path}/missing.png'),
        isNull);
  });
}
