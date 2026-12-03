import 'dart:async';

import 'package:flutter/material.dart';
import 'package:prompt_dialog/prompt_dialog.dart';
import 'package:quill_fb2/models/project.model.dart';
import 'package:quill_fb2/pages/ask_page.dart';
import 'package:quill_fb2/pages/help_page.dart';
import 'package:quill_fb2/pages/story_map_page.dart';
import 'package:quill_fb2/models/section.model.dart';
import 'package:quill_fb2/services/app.service.dart';
import 'package:quill_fb2/utils/color.utils.dart';
import 'package:quill_fb2/utils/common.dart';
import 'package:quill_fb2/utils/consts.dart';
import 'package:quill_fb2/widgets/forms/book_form.dart';
import 'package:quill_fb2/widgets/leave_dialog.dart';
import 'package:quill_fb2/widgets/find_replace_dialog.dart';
import 'package:quill_fb2/services/open_failure_text.dart';
import 'package:quill_fb2/widgets/save_export_sheet.dart';
import 'package:quill_fb2/widgets/section/list.dart';
import 'package:quill_fb2/ui/widgets.dart';

class BookPage extends StatefulWidget {
  final ProjectModel book;
  final AppService service;
  final StreamController<void>? triggerChange;

  /// A cover recovered after Android killed the app during the pick.
  final String? initialCover;
  BookPage(this.service, this.book, this.triggerChange, {this.initialCover});
  @override
  _BookPageState createState() => _BookPageState();
}

class _BookPageState extends State<BookPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey _scaffoldKey = GlobalKey();
  late TabController controller;
  late String onChangedString = '{}';

  /// The recovered cover goes to the first Info tab only: the tab is rebuilt
  /// each time it is shown, and must not bring the cover back after the user
  /// removed or replaced it.
  late String? _recoveredCover = widget.initialCover;
  String? _takeRecoveredCover() {
    final cover = _recoveredCover;
    _recoveredCover = null;
    return cover;
  }
  StreamController<void>? changeController;
  Map<String, Section> _toDelete = {};

  _markToDelete(Section section) {
    setState(() {
      if (_toDelete.containsKey(section.sectionId))
        _toDelete.remove(section.sectionId);
      else
        _toDelete[section.sectionId] = section;
    });
    return _toDelete.containsKey(section.sectionId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    changeController!.close();
    controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    Map settings = widget.service.getSettings();
    bool autoSave = stringToBool(settings["auto-save"]) ?? false;
    print('page.state = ${state.name} - autoSave=$autoSave');
    print(autoSave);
  }

  void setChangedString(String changedString) {
    print('setChangedString');
    setState(() {
      onChangedString = changedString;
    });
    changeController!.add({});
    // Future.delayed(Duration(seconds: 3), () => {widget.triggerChange!.add({})});
    /*
      final filePath =
          await widget.service.saveProject(widget.book);
      final snackBar = SnackBar(
          content:
              Text('${widget.book.bookTitle} Saved\n$filePath'));
      ScaffoldMessenger.of(context).showSnackBar(snackBar);
      changeController!.add({});
    */
  }

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    _toDelete = {};
    changeController = StreamController<void>.broadcast();
    controller = TabController(length: 2, vsync: this);
    super.initState();
  }

  /// Lets the forms put their values into the book before it is saved or exported.
  Future<void> _flushForms() async {
    changeController!.add({});
    await Future.delayed(Duration.zero);
  }

  Future<void> _export() async {
    final s = widget.service;
    await _flushForms();
    final filePath = await s.exportProject(widget.book);
    final message = exportedMessage(s, widget.book, filePath);
    if (message != null && mounted) {
      // drop the "saved" notice the flush raised so the export result shows now
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Appends the chapters of another book (.fb2, .epub, .zip or .txt) to this one.
  Future<void> _merge() async {
    final s = widget.service;
    await _flushForms();
    try {
      final info = await s.openFile({'fb2': true, 'epub': true, 'zip': true, 'txt': true});
      if (info == null) return; // cancelled
      final other = ProjectModel.fromJson(await s.convertXmlToJson(info.data));
      final added = widget.book.mergeFrom(other);
      if (!mounted) return;
      setChangedString('{}');
      // drop the "saved" notice the flush raised so this result shows now
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(s, 'Added $added sections from "${other.bookTitle}"',
              'Добавлено разделов: $added из «${other.bookTitle}»'))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(openFailureMessage(s, e))));
    }
  }

  /// Opens the story map; hand edits to it are saved with the book.
  Future<void> _storyMap() async {
    if (await openStoryMap(context, widget.service, widget.book) && mounted) setChangedString('{}');
  }

  Future<void> _findReplace() async {
    await _flushForms();
    if (!mounted) return;
    final changed = await showFindReplace(context, widget.service, widget.book);
    if (changed && mounted) setChangedString('{}');
  }

  Future<void> _exportEpub() async {
    final s = widget.service;
    await _flushForms();
    final path = await s.exportEpub(widget.book);
    if (path != null && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(tr(s, 'Saved: $path', 'Сохранено: $path'))));
    }
  }

  Future<void> _exportText() async {
    final s = widget.service;
    await _flushForms();
    final path = await s.exportText(widget.book);
    if (path != null && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(tr(s, 'Saved: $path', 'Сохранено: $path'))));
    }
  }

  /// Save and every export format in one place; a label on wide screens, an icon on narrow ones.
  Widget _saveExportButton(BuildContext context) {
    final s = widget.service;
    final label = tr(s, 'Save & export', 'Сохранить и экспорт');
    void open() => showSaveExportSheet(context, s, widget.book,
        onSave: () => setChangedString('{}'),
        onExportFb2: _export,
        onExportEpub: _exportEpub,
        onExportTxt: _exportText);
    if (MediaQuery.sizeOf(context).width < 520) {
      return IconButton(tooltip: label, icon: const Icon(Icons.save_outlined), onPressed: open);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilledButton.tonalIcon(
          icon: const Icon(Icons.save_outlined, size: 18), label: Text(label), onPressed: open),
    );
  }

  Future<void> _leave() async {
    await _flushForms();
    if (await confirmLeave(context, widget.service, widget.book) && mounted) {
      Navigator.of(context).pop();
    }
  }

  void resultsCallback(Map<String, String> results) {
    print(results);
  }

  _removeSelectedSections() {
    setState(() {
      widget.book.removeSelected(_toDelete);
      _toDelete = {};
    });
  }

  Future<void> _onFab() async {
    if (_toDelete.keys.length > 0) {
      return _removeSelectedSections();
    }
    String? title = await prompt(
      context,
      title: Text(widget.service.translate(LangTranslateItems.bookPagePromptEnterName)),
      textOK: Text(widget.service.translate(LangTranslateItems.buttonSave)),
      textCancel: Text(widget.service.translate(LangTranslateItems.buttonCancel)),
      autoFocus: true,
      obscureText: false,
      obscuringCharacter: '•',
      // like prompt_dialog 1.0.0: tapping outside or Back cancels
      barrierDismissible: true,
      canPop: true,
      textCapitalization: TextCapitalization.words,
    );
    if (title != null) {
      setState(() {
        widget.book.addSection(title);
      });
      setChangedString('{}');
      final snackBar = SnackBar(
          content: Text(
              '$title ${widget.service.translate(LangTranslateItems.messageCreated)}'));
      ScaffoldMessenger.of(context).showSnackBar(snackBar);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = widget.service;
    final book = widget.book;
    final autoSave = stringToBool(s.getSettings()["auto-save"]) ?? false;
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
      key: _scaffoldKey,
      appBar: appBarFor(
        context,
        title: Row(children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image(
                  image: s.base64Image(book.getImageBySectionId('cover'), true),
                  width: 28,
                  height: 40,
                  fit: BoxFit.cover)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(trimSpecialChar(book.bookTitle, ' '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleMedium),
              Text(book.getAuthor(), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.bodySmall),
            ]),
          ),
        ]),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 520)
            IconButton(
                tooltip: tr(s, 'Story map', 'Карта истории'),
                icon: const Icon(Icons.hub_outlined),
                onPressed: _storyMap),
          IconButton(
              tooltip: tr(s, 'Help', 'Справка'),
              icon: const Icon(Icons.help_outline),
              onPressed: () => openHelp(context, s)),
          IconButton(
              tooltip: tr(s, autoSave ? 'Auto-save: on' : 'Auto-save: off',
                  autoSave ? 'Автосохранение: вкл' : 'Автосохранение: выкл'),
              icon: Icon(Icons.auto_awesome, color: autoSave ? Colors.green : null),
              onPressed: () async {
                await s.setSettings({"auto-save": !autoSave});
                setChangedString('{}');
              }),
          _saveExportButton(context),
          PopupMenuButton<String>(
              tooltip: tr(s, 'More', 'Ещё'),
              onSelected: (v) => switch (v) {
                    'find' => _findReplace(),
                    'map' => _storyMap(),
                    'ask' => openAsk(context, widget.service, widget.book),
                    _ => _merge(),
                  },
              itemBuilder: (_) => [
                    if (MediaQuery.sizeOf(context).width < 520)
                      PopupMenuItem(
                          value: 'map', child: Text(tr(s, 'Story map', 'Карта истории'))),
                    PopupMenuItem(
                        value: 'ask',
                        child: Text(tr(s, 'Ask about the book', 'Вопрос о книге'))),
                    PopupMenuItem(
                        value: 'find',
                        child: Text(tr(s, 'Find and replace', 'Поиск и замена'))),
                    PopupMenuItem(
                        value: 'merge',
                        child: Text(tr(s, 'Add another book', 'Добавить другую книгу'))),
                  ]),
        ],
        bottom: TabBar(
          onTap: (_) => setChangedString('{}'),
          controller: controller,
          tabs: [
            Tab(text: s.translate(LangTranslateItems.bookPageInfo)),
            Tab(text: s.translate(LangTranslateItems.bookPageSection)),
          ],
        ),
      ),
      body: TabBarView(controller: controller, children: [
        BookComponent(s, book, changeController!.stream.asBroadcastStream(),
            onStoryMap: _storyMap, initialCover: _takeRecoveredCover()),
        SectionList(s, book, changeController!.stream.asBroadcastStream(), _markToDelete),
      ]),
      floatingActionButton: AnimatedBuilder(
        animation: controller,
        builder: (_, __) {
          if (controller.index != 1) return const SizedBox.shrink();
          final deleting = _toDelete.isNotEmpty;
          return FloatingActionButton.extended(
            heroTag: 'bookPage',
            backgroundColor: deleting ? t.colorScheme.error : null,
            foregroundColor: deleting ? t.colorScheme.onError : null,
            icon: Icon(deleting ? Icons.delete_outline : Icons.add),
            label: Text(deleting
                ? tr(s, 'Delete ${_toDelete.length}', 'Удалить ${_toDelete.length}')
                : tr(s, 'New section', 'Новый раздел')),
            onPressed: _onFab,
          );
        },
      ),
    ));
  }
}
