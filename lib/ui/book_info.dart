// Layout of the book Info tab: cover banner on top, flat form sections below.
import 'package:flutter/material.dart';
import 'package:quill_fb2/models/project.model.dart';
import 'package:quill_fb2/services/app.service.dart';
import 'package:quill_fb2/utils/common.dart';
import 'package:quill_fb2/utils/consts.dart';
import 'package:quill_fb2/ui/widgets.dart';
import 'package:quill_fb2/widgets/forms/image.dart';

/// Real form fields, handed to the layout so it only decides placement.
class InfoKit {
  final AppService s;
  final ProjectModel book;
  final Widget Function(LangTranslateItems, String,
      {TextStyle? style, int maxLines, bool flat}) text;
  final Widget Function(double width) cover;
  final Widget Function(String name, String hint, List<String> items) labels;
  final Widget Function() annotation;
  final VoidCallback? onStoryMap;

  /// When given, the layout shows the remove-cover button itself.
  final ImageController? coverController;

  /// When given, a Save button sits on the cover banner.
  final VoidCallback? onSave;
  InfoKit(this.s, this.book,
      {required this.text,
      required this.cover,
      required this.labels,
      required this.annotation,
      this.onStoryMap,
      this.coverController,
      this.onSave});

  String get title => trimSpecialChar(book.bookTitle, ' ');
  Widget caption(BuildContext c, String t) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(t.toUpperCase(),
          style: Theme.of(c).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: Theme.of(c).colorScheme.primary)));
}

class BookInfoLayout extends StatelessWidget {
  final InfoKit k;
  const BookInfoLayout(this.k, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final img = k.book.getImageBySectionId('cover');
    final has = img is String && img.isNotEmpty;
    Widget sec(String title, List<Widget> kids) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          k.caption(context, title),
          ...kids,
        ]));
    Widget two(Widget a, Widget b) => Row(children: [
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: b),
        ]);
    return PageBody(
        child: ListView(padding: const EdgeInsets.only(bottom: 120), children: [
      Stack(alignment: Alignment.center, children: [
        Positioned.fill(
            child: Container(
                decoration: BoxDecoration(
                    color: t.colorScheme.primaryContainer,
                    image: has
                        ? DecorationImage(
                            fit: BoxFit.cover,
                            colorFilter: ColorFilter.mode(
                                Colors.black.withValues(alpha: .45),
                                BlendMode.darken),
                            image: MemoryImage(decode64Image(img)))
                        : null))),
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: DecoratedBox(
                decoration: BoxDecoration(
                    color: t.colorScheme.surface.withValues(alpha: .9),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(blurRadius: 14, color: Colors.black38)
                    ]),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: k.cover(132)))),
        // Save sits on the right edge between Story map (top) and Remove
        // (bottom), clear of the centred cover and its Change button.
        if (k.onSave != null)
          Positioned.fill(
              child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: FloatingActionButton.small(
                          key: const Key('save-cover-button'),
                          heroTag: 'save-cover-fab',
                          tooltip: tr(k.s, 'Save', 'Сохранить'),
                          onPressed: k.onSave,
                          child: const Icon(Icons.save_outlined))))),
        if (k.coverController != null)
          Positioned(
              bottom: 12,
              right: 12,
              child: ValueListenableBuilder<String?>(
                  valueListenable: k.coverController!,
                  builder: (_, v, __) => (v ?? '').isEmpty
                      ? const SizedBox.shrink()
                      : FloatingActionButton.small(
                          heroTag: 'remove-cover-fab',
                          tooltip: tr(k.s, 'Remove cover', 'Удалить обложку'),
                          onPressed: k.coverController!.remove,
                          child: const Icon(Icons.delete_outline)))),
        if (k.onStoryMap != null)
          Positioned(
              top: 12,
              right: 12,
              child: FloatingActionButton.small(
                  heroTag: 'story-map-fab',
                  tooltip: tr(k.s, 'Open the story map', 'Открыть карту сюжета'),
                  onPressed: k.onStoryMap,
                  child: const Icon(Icons.hub_outlined))),
      ]),
      sec(tr(k.s, 'Title', 'Название'), [
        k.text(LangTranslateItems.bookTitle, k.title,
            style:
                t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            maxLines: 3,
            flat: true),
      ]),
      const Divider(height: 28),
      sec(tr(k.s, 'Author', 'Автор'), [
        two(
            k.text(LangTranslateItems.authorFirst, k.book.author.firstName,
                flat: true),
            k.text(LangTranslateItems.authorLast, k.book.author.lastName,
                flat: true)),
        two(
            k.text(LangTranslateItems.authorMid, k.book.author.middleName,
                flat: true),
            k.text(LangTranslateItems.authorHomePage, k.book.author.homePage,
                flat: true)),
        k.text(LangTranslateItems.authorEmail, k.book.author.email, flat: true),
      ]),
      const Divider(height: 28),
      sec(tr(k.s, 'Genre', 'Жанр'), [
        k.labels(
            'genre', k.s.translate(LangTranslateItems.bookGenre), k.book.genre),
      ]),
      sec(tr(k.s, 'Series', 'Серия'), [
        k.labels('sequence', k.s.translate(LangTranslateItems.bookSequence),
            k.book.sequence),
      ]),
      const Divider(height: 28),
      sec(tr(k.s, 'Annotation', 'Аннотация'), [k.annotation()]),
      const Divider(height: 28),
      sec(tr(k.s, 'Book details', 'О книге'), [
        two(k.text(LangTranslateItems.bookLang, k.book.lang, flat: true),
            k.text(LangTranslateItems.bookDate, k.book.date, flat: true)),
        k.text(LangTranslateItems.bookKeywords, k.book.keywords,
            maxLines: 2, flat: true),
      ]),
      const Divider(height: 28),
      sec(tr(k.s, 'File info', 'О файле'), [
        two(k.text(LangTranslateItems.bookVersion, k.book.version, flat: true),
            k.text(LangTranslateItems.bookId, k.book.id, flat: true)),
      ]),
    ]));
  }
}
