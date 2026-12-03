import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:quill_fb2/services/app.service.dart';
import 'package:quill_fb2/utils/common.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quill_fb2/widgets/easy_form_kit/easy_form_kit.dart';

const defaultCoverWidth = 600;
const defaultCoverQuality = 75;

/// The picked file at [path] as the base64 cover the book stores, resized to
/// [width] at JPEG [quality] (100 keeps the original bytes).
Future<String> pickedImageToBase64(String path, int? width, int? quality) async {
  final imageBytes = await readFileByte(path);
  final resized = await resizeImageBytes(
      imageBytes, width ?? defaultCoverWidth, quality ?? defaultCoverQuality);
  return resized is String ? resized : base64Encode(resized);
}

class ImageController extends EasyFormFieldController<String> {
  ImageController(String value) : super(value);

  /// Set by the field this controls, so a removal made from outside it still marks the form changed.
  ValueChanged<String?>? onUserChange;

  void remove() {
    value = '';
    onUserChange?.call('');
  }
}

class ImageField extends EasyFormGenericField<String> {
  final picker = ImagePicker();
  int? _width = defaultCoverWidth;
  int? _quality = defaultCoverQuality;
  final double coverWidth;

  /// Run before the gallery opens and after it returns, so a pick lost when
  /// Android kills the app meanwhile can be recovered (see cover_recovery.dart).
  final Future<void> Function()? onPickStart;
  final Future<void> Function()? onPickEnd;

  /// False when the layout offers its own remove button (see [ImageController.remove]).
  final bool showRemove;
  ImageField(
      {Key? key,
      @required ImageController? controller,
      ValueChanged<String?>? onChange,
      int? width,
      int? quality,
      this.showRemove = true,
      this.coverWidth = 110,
      this.onPickStart,
      this.onPickEnd})
      : super(
          key: key,
          controller: controller!,
          onChange: onChange,
        ) {
    this._width = width ?? _width;
    this._quality = quality ?? _quality;
  }

  /// The recovery hooks are a safety net: a failure in one (say, the disk is
  /// full) must not stop the user from picking a cover.
  static Future<void> _runHook(Future<void> Function()? hook) async {
    try {
      await hook?.call();
    } catch (e) {
      print(e);
    }
  }

  _change() async {
    print("Before ${value!.length}");
    await _runHook(onPickStart);
    XFile? pickedFile;
    try {
      pickedFile = await picker.pickImage(source: ImageSource.gallery);
    } finally {
      await _runHook(onPickEnd);
    }
    if (pickedFile != null) {
      print(pickedFile.path);
      value = await pickedImageToBase64(pickedFile.path, _width, _quality);
    } else {
      print('No image selected.');
    }
    print("After ${value!.length}");
  }

  base64Image(base64, provider) {
    if (base64 != "")
      try {
        Uint8List _image = decode64Image(base64);
        final img = provider
            ? MemoryImage(_image)
            : Image.memory(_image,
                gaplessPlayback: true); // assign it value here
        return img;
      } catch (e) {
        print(e);
      }
    return provider ? AssetImage(DEFAULT_IMAGE) : Image.asset(DEFAULT_IMAGE);
  }

  _buildBody(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(children: [
      Stack(children: [
        GestureDetector(
            onTap: _change,
            child: Container(
              width: coverWidth,
              height: coverWidth * 1.45,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: c.surfaceContainerHighest,
                  border: Border.all(color: c.outlineVariant),
                  image: DecorationImage(
                      fit: BoxFit.contain, image: base64Image(value, true))),
            )),
        if (showRemove)
        Positioned(
            right: 4,
            top: 4,
            child: IconButton.filledTonal(
                tooltip: 'Remove cover',
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => value = '')),
      ]),
      TextButton.icon(
          onPressed: _change,
          icon: const Icon(Icons.image_outlined, size: 16),
          label: const Text('Change')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return _buildBody(context);
  }
}

class ImageFormField extends EasyCustomFormField<String?, ImageController> {
  ImageFormField(
      {Key? key,
      @required String? name,
      ImageController? controller,
      String? initialValue,
      int? width,
      int? quality,
      bool showRemove = true,
      double coverWidth = 110,
      Future<void> Function()? onPickStart,
      Future<void> Function()? onPickEnd})
      : super(
          key: key,
          name: (name as String),
          controller: controller,
          initialValue: controller == null ? (initialValue ?? '') : null,
          controllerBuilder: (value) => ImageController(value!),
          builder: (state, onChangedHandler) {
            (state.controller as ImageController).onUserChange = onChangedHandler;
            return ImageField(
              showRemove: showRemove,
              controller: (state.controller as ImageController),
              onChange: onChangedHandler,
              width: width,
              quality: quality,
              coverWidth: coverWidth,
              onPickStart: onPickStart,
              onPickEnd: onPickEnd,
            );
          },
        );
}
