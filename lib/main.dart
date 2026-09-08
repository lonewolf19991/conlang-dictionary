import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'database_helper.dart';
import 'dictionary_view.dart';
import 'import_view.dart';
import 'statistics_view.dart';
import 'glossing_view.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';
import 'dart:convert';
import 'pdf_helper.dart';
import 'undinian_generator.dart';
import 'languagetool_helper.dart';
import 'generator_dialog_helper.dart'; 

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isLinux || Platform.isWindows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final dbHelper = DatabaseHelper.instance;
  await dbHelper.database;

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'IPAFont'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', 'US')],
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Main Menu')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.psychology_outlined),
              label: const Text('Generate Undinian Word'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueGrey.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () => _handleGeneratorDialog(context),
            ),

            const SizedBox(height: 24),

            // BUTTON 1: Open Text Editor Workspace
            ElevatedButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('Open Text Editor Workspace'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (c) => const QuillEditorPage()),
                );
              },
            ),

            const SizedBox(height: 24),

            // NEW BUTTON: Linguistic Glossing Tool
            ElevatedButton.icon(
              icon: const Icon(Icons.translate_outlined),
              label: const Text('Linguistic Glossing Tool'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (c) => const GlossingView()),
                );
              },
            ),

            const SizedBox(height: 24),

            // BUTTON 2: Open Standalone Dictionary Browser
            ElevatedButton.icon(
              icon: const Icon(Icons.menu_book),
              label: const Text('Open Dictionary Browser'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const DictionaryView(isSidebar: false),
                  ),
                );
              },
            ),

            const SizedBox(height: 24),

            // BUTTON 3: BULK CSV LOADER PIPELINE
            ElevatedButton.icon(
              icon: const Icon(Icons.file_upload_rounded),
              label: const Text('Bulk Import Vocabulary (CSV)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const ImportView(),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // BUTTON 4: DICTIONARY STATISTICS & REPORTS
            ElevatedButton.icon(
              icon: const Icon(Icons.bar_chart_rounded),
              label: const Text('Dictionary Statistics'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => const StatisticsView(),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // BUTTON 5: REMOTE RECOVERY AND FORCE RESTORATION FROM GITHUB
            ElevatedButton.icon(
              icon: const Icon(Icons.cloud_download_rounded),
              label: const Text('Restore Database from GitHub'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () => _handleDatabaseRestoration(context),
            ),
          ],
        ),
      ),
    );
  }

  // REFACTORED: Use GeneratorDialogHelper
  void _handleGeneratorDialog(BuildContext context) {
    GeneratorDialogHelper.showGeneratorDialog(
      context: context,
      onSave: (eng, und, type, notes, examples, protected) async {
        await DatabaseHelper.instance.insertEntry(
          eng,
          und,
          type,
          notes,
          examples,
          protected: protected,
        );

        if (context.mounted) {
          final protectedLabel = protected ? ' [PROTECTED]' : '';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Successfully added "$und" ($type)$protectedLabel!'),
            ),
          );
        }
      },
    );
  }

  /// Helper method to update a word entry with protection check
  /// If the word is protected, shows a confirmation dialog
  Future<bool> updateWordWithProtectionCheck({
    required BuildContext context,
    required int entryId,
    required String english,
    required String undinian,
    required String wordType,
    required String notes,
    required String examples,
  }) async {
    final isProtected = await DatabaseHelper.instance.isWordProtected(entryId);

    if (!context.mounted) return false;

    if (isProtected) {
      // Show confirmation dialog for protected word
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Protected Word'),
          content: const Text(
            'This word is protected, which means it was used in a text already. Are you sure you want to overwrite?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style:
                  ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Overwrite'),
            ),
          ],
        ),
      );

      if (!(confirmed ?? false)) return false;
    }

    await DatabaseHelper.instance.updateEntry(
      entryId,
      english,
      undinian,
      wordType,
      notes,
      examples,
    );

    return true;
  }

  void _handleDatabaseRestoration(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Restore Database from GitHub'),
          content: const Text(
            'This will restore the database from the remote GitHub repository. All local changes will be lost. Continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                Navigator.pop(ctx);

                // Show loading dialog while restoring
                if (!context.mounted) return;
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (dialogContext) {
                    return const AlertDialog(
                      content: SizedBox(
                        height: 100,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 16),
                              Text('Restoring database...'),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );

                try {
                  final result = await DatabaseHelper.instance.restoreDatabaseFromGitHub();
                  
                  if (!context.mounted) return;
                  Navigator.pop(context);

                  if (!context.mounted) return;
                  
                  if (result == 'Success') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Database restored successfully!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Restore failed: $result'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                } catch (e) {
                  if (!context.mounted) return;

                  Navigator.pop(context);

                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error restoring database: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Restore'),
            ),
          ],
        );
      },
    );
  }
}

class QuillEditorPage extends StatefulWidget {
  const QuillEditorPage({super.key});

  @override
  State<QuillEditorPage> createState() => _QuillEditorPageState();
}

class _QuillEditorPageState extends State<QuillEditorPage> {
  late QuillController _controller;
  late TextEditingController _titleController;
  bool _isSidebarOpen = true;

  @override
  void initState() {
    super.initState();
    _controller = QuillController.basic();
    _titleController = TextEditingController();
  }

  Future<void> _runGrammarCheck() async {
    final plainText = _controller.document.toPlainText().trim();
    if (plainText.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No text to check.'),
        ),
      );
      return;
    }

    // TODO: Implement grammar checking via LanguageToolHelper
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Grammar Check'),
        content: const SingleChildScrollView(
          child: Text(
            'Grammar checking functionality not yet implemented.',
            textAlign: TextAlign.left,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveDocument() async {
    final docTitle = _titleController.text.trim();
    final docContent = jsonEncode(_controller.document.toDelta().toJson());

    if (docTitle.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a document title.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    try {
      await DatabaseHelper.instance.insertDocument(docTitle, docContent);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Document "$docTitle" saved successfully!'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving document: $e'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showLoadDialog() async {
    final documents = await DatabaseHelper.instance.getAllDocuments();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Load Document'),
              content: documents.isEmpty
                  ? const Text('No saved documents found.')
                  : SizedBox(
                      width: double.maxFinite,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: documents.length,
                        itemBuilder: (context, index) {
                          final doc = documents[index];
                          final docId = doc['id'] as int;
                          final docTitle = doc['title'] ?? 'Untitled';

                          return ListTile(
                            leading: const Icon(
                              Icons.description,
                              color: Colors.blue,
                            ),
                            title: Text(docTitle),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () =>
                                  _showDeleteConfirmation(docId, docTitle, () {
                                setDialogState(() {
                                  documents.removeAt(index);
                                });
                              }),
                            ),
                            onTap: () {
                              final rawContent = doc['content'] as String;
                              setState(() {
                                // Keep the title field synchronized with the
                                // document selected from the database.
                                _titleController.text = docTitle;

                                try {
                                  final List<dynamic> jsonDelta = jsonDecode(
                                    rawContent,
                                  );
                                  _controller.document = Document.fromJson(
                                    jsonDelta,
                                  );
                                } catch (e) {
                                  _controller.document = Document()
                                    ..insert(0, rawContent);
                                }
                                _controller.updateSelection(
                                  const TextSelection.collapsed(offset: 0),
                                  ChangeSource.local,
                                );
                              });
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
                    ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteConfirmation(
    int id,
    String title,
    VoidCallback onDeleteSuccess,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Confirm Delete'),
          content: Text('Delete "$title" permanently?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final nav = Navigator.of(dialogContext);
                final messenger = ScaffoldMessenger.of(context);
                await DatabaseHelper.instance.deleteDocument(id);
                onDeleteSuccess();
                nav.pop();
                messenger.showSnackBar(
                  SnackBar(content: Text('"$title" deleted.')),
                );
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quill Editor Workspace'),
        actions: [
          // NEW BLUE ACTION ICON FOR GRAMMAR/SPELLING CHECKS
          IconButton(
            icon: const Icon(
              Icons.spellcheck_rounded,
              color: Colors.blueAccent,
            ),
            tooltip: 'Check English Grammar & Spelling',
            onPressed: _runGrammarCheck,
          ),
          IconButton(
            icon: const Icon(Icons.print_rounded),
            tooltip: 'Print Document to PDF',
            onPressed: () async {
              final plainText = _controller.document.toPlainText().trim();
              if (plainText.isEmpty) return;
              final docTitle = _titleController.text.trim();
              await PdfHelper.generateDocumentPdf(
                documentTitle: docTitle.isEmpty ? 'Translation' : docTitle,
                plainTextContent: plainText,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Load Document',
            onPressed: _showLoadDialog,
          ),
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Save Document',
            onPressed: _saveDocument,
          ),
          const VerticalDivider(
            width: 20,
            thickness: 1,
            indent: 12,
            endIndent: 12,
          ),
          IconButton(
            icon: Icon(
              _isSidebarOpen
                  ? Icons.grid_view_rounded
                  : Icons.view_sidebar_outlined,
            ),
            tooltip: 'Toggle Sidebar Dictionary',
            onPressed: () => setState(() => _isSidebarOpen = !_isSidebarOpen),
          ),
        ],
      ),
      body: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
                  child: TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Document Title',
                      hintText: 'Enter document title...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                QuillSimpleToolbar(
                  controller: _controller,
                  config: const QuillSimpleToolbarConfig(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: QuillEditor.basic(
                      controller: _controller,
                      config: const QuillEditorConfig(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _isSidebarOpen = !_isSidebarOpen),
            child: Container(
              width: 12,
              color: Colors.grey.withOpacity(0.1),
              child: Center(
                child: Icon(
                  _isSidebarOpen ? Icons.chevron_right : Icons.chevron_left,
                  size: 14,
                  color: Colors.grey,
                ),
              ),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            width: _isSidebarOpen ? 380 : 0,
            child: ClipRect(
              child: _isSidebarOpen
                  ? const DictionaryView(isSidebar: true)
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _titleController.dispose();
    super.dispose();
  }
}
