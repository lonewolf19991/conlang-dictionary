import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'database_helper.dart';
import 'dictionary_view.dart';
import 'import_view.dart'; // REQUIRED: Imports your custom bulk csv importer tool
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';
import 'dart:convert';
import 'pdf_helper.dart';
import 'undinian_generator.dart';
import 'languagetool_helper.dart';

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
              onPressed: () => _showGeneratorDialog(context),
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

            // BUTTON 3: FIXED AND ROUTED BULK CSV LOADER PIPELINE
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
                    builder: (c) =>
                        const ImportView(), // Safely opens file view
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

  void _showGeneratorDialog(BuildContext context) {
    final TextEditingController latinCtrl = TextEditingController();
    final TextEditingController engCtrl = TextEditingController();

    // Additional Form Controllers for Tweaking and Saving
    final TextEditingController undinianTweakCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    final TextEditingController examplesCtrl = TextEditingController();

    String typeChoice = 'Noun';
    String generatedResult = '';

    showDialog(
      context: context,
      barrierDismissible: false, // Prevents closing accidentally mid-form
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Deterministic Phoneme Generator'),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // --- STEP 1 FIELDS ---
                      TextField(
                        controller: latinCtrl,
                        enabled: generatedResult
                            .isEmpty, // Freeze inputs while editing
                        decoration: const InputDecoration(
                          labelText: 'Latin Root Term',
                          hintText: 'e.g., aqua, amica, currere',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: engCtrl,
                        enabled: generatedResult.isEmpty,
                        decoration: const InputDecoration(
                          labelText: 'English Meaning Context',
                          hintText: 'e.g., water, friend, run',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // --- FIXED: COMBOBOX REMANCE ENABLED AT ALL TIMES ---
                      DropdownButtonFormField<String>(
                        value: typeChoice,
                        items: const [
                          DropdownMenuItem(value: 'Noun', child: Text('Noun')),
                          DropdownMenuItem(value: 'Verb', child: Text('Verb')),
                          DropdownMenuItem(
                            value: 'Adjective',
                            child: Text('Adjective'),
                          ),
                          DropdownMenuItem(
                            value: 'Adverb',
                            child: Text('Adverb'),
                          ),
                          DropdownMenuItem(
                            value: 'Pronoun',
                            child: Text('Pronoun'),
                          ),
                          DropdownMenuItem(
                            value: 'Preposition',
                            child: Text('Preposition'),
                          ),
                        ],
                        onChanged: (v) {
                          setDialogState(() => typeChoice = v ?? 'Noun');
                        },
                        decoration: const InputDecoration(
                          labelText: 'Target Inflection Class',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      // --- STEP 2 FIELDS (Expands once word is generated) ---
                      if (generatedResult.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16.0),
                          child: Divider(
                            thickness: 2,
                            color: Colors.deepPurple,
                          ),
                        ),
                        const Text(
                          'Tweak & Add Metadata:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: undinianTweakCtrl,
                          style: const TextStyle(
                            fontFamily: 'IPAFont',
                            fontSize: 18,
                          ),
                          decoration: const InputDecoration(
                            labelText:
                                'Undinian Phonetic Word (Tweak if needed)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: notesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Grammar / Usage Notes',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: examplesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Example Sentences',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Close'),
                ),

                if (generatedResult.isEmpty)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final lat = latinCtrl.text.trim();
                      final eng = engCtrl.text.trim();
                      if (lat.isEmpty || eng.isEmpty) return;

                      // Run standard calculation pass using the active selection choice
                      final result = UndinianGenerator.convertToUndinian(
                        latin: lat,
                        english: eng,
                        wordType: typeChoice,
                      );

                      setDialogState(() {
                        generatedResult = result;
                        undinianTweakCtrl.text = result;
                      });
                    },
                    child: const Text('Generate Word'),
                  )
                else ...[
                  TextButton(
                    onPressed: () {
                      setDialogState(() {
                        latinCtrl.clear();
                        engCtrl.clear();
                        undinianTweakCtrl.clear();
                        notesCtrl.clear();
                        examplesCtrl.clear();
                        generatedResult = '';
                        typeChoice = 'Noun';
                      });
                    },
                    child: const Text('Start Fresh / New Root'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final eng = engCtrl.text.trim();
                      final tweakedUnd = undinianTweakCtrl.text.trim();
                      final notes = notesCtrl.text.trim();
                      final examples = examplesCtrl.text.trim();

                      if (eng.isEmpty || tweakedUnd.isEmpty) return;

                      // Write to the SQLite dictionary_entries database table
                      await DatabaseHelper.instance.insertEntry(
                        eng,
                        tweakedUnd,
                        typeChoice, // Saves whatever option you manipulated the combobox to
                        notes,
                        examples,
                      );

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Successfully added "$tweakedUnd" ($typeChoice)!',
                            ),
                          ),
                        );
                      }

                      setDialogState(() {
                        latinCtrl.clear();
                        engCtrl.clear();
                        undinianTweakCtrl.clear();
                        notesCtrl.clear();
                        examplesCtrl.clear();
                        generatedResult = '';
                        typeChoice = 'Noun';
                      });
                    },
                    child: const Text('Save to Dictionary'),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  void _handleDatabaseRestoration(BuildContext context) async {
    // 1. Trigger a quick modal loading spinner window to block accidental double taps
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            // <-- FIXED: Wrapped the column in a Padding widget
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Fetching repository assets and rebuilding tables...'),
              ],
            ),
          ),
        ),
      ),
    );

    // 2. Execute the background Git pull and SQLite re-serialization sequence
    final String result = await DatabaseHelper.instance
        .restoreDatabaseFromGitHub();

    // 3. Pop the loading dialog window off the layout stack safely
    if (context.mounted) Navigator.pop(context);

    // 4. Alert the user regarding execution status via snackbars
    if (context.mounted) {
      if (result == 'Success') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '🎉 Dictionary successfully restored and synchronized from GitHub!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        // Show explicit error notices if Git or parsing chokes
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text(
              'Restoration Failed',
              style: TextStyle(color: Colors.red),
            ),
            content: Text(result),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }
}

class QuillEditorPage extends StatefulWidget {
  const QuillEditorPage({super.key});

  @override
  QuillEditorPageState createState() => QuillEditorPageState();
}

class QuillEditorPageState extends State<QuillEditorPage> {
  final QuillController _controller = QuillController.basic();
  final TextEditingController _titleController = TextEditingController();
  bool _isSidebarOpen = true;

  // --- NEW METHOD: RUNS THE BACKGROUND ENGLISH SPELLCHECK SCANNER ---
  void _runGrammarCheck() async {
    final String plainText = _controller.document.toPlainText().trim();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Analyzing English text structures...'),
        duration: Duration(seconds: 1),
      ),
    );

    final List<LanguageToolMatch> errors =
        await LanguageToolHelper.checkEnglishText(plainText);

    if (!mounted) return;

    if (errors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No English spelling or grammar errors found!'),
          backgroundColor: Colors.green,
        ),
      );
      return;
    }

    // Opens a clean scrollable diagnostic panel sheet at the bottom
    
    showDialog(
  context: context,
  builder: (dialogCtx) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Container(
        padding: const EdgeInsets.all(16.0),
        constraints: const BoxConstraints(maxHeight: 500, maxWidth: 600),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'English Analysis Findings (${errors.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.deepPurple,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(dialogCtx),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: errors.length,
                itemBuilder: (context, index) {
                  final err = errors[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4.0),
                    color: Colors.red.shade50,
                    child: ListTile(
                      title: Text(
                        err.message,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            'Context: "...${err.contextText}..."',
                            style: const TextStyle(
                              fontStyle: FontStyle.italic,
                              fontSize: 12,
                            ),
                          ),
                          if (err.replacements.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6.0,
                              children: err.replacements.take(3).map((
                                suggestion,
                              ) {
                                return ActionChip(
                                  label: Text(
                                    suggestion,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                  ),
                                  backgroundColor: Colors.green.shade700,
                                  padding: EdgeInsets.zero,
                                  onPressed: () {
                                    setState(() {
                                      _controller.replaceText(
                                        err.offset,
                                        err.length,
                                        suggestion,
                                        TextSelection.collapsed(
                                          offset: err.offset + suggestion.length,
                                        ),
                                      );
                                    });
                                    Navigator.pop(dialogCtx);
                                    _runGrammarCheck();
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  },
);




  }

  void _showSaveDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Save Document'),
          content: TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              hintText: 'Enter file name...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = _titleController.text.trim();
                if (title.isEmpty) return;

                final deltaJsonString = jsonEncode(
                  _controller.document.toDelta().toJson(),
                );

                await DatabaseHelper.instance.insertDocument(
                  title,
                  deltaJsonString,
                );

                _titleController.clear();
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('"$title" saved!')));
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _showLoadDialog() async {
    final rawDocuments = await DatabaseHelper.instance.getAllDocuments();
    if (!mounted) return;

    final documents = List<Map<String, dynamic>>.from(rawDocuments);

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
  Widget
  build(BuildContext context) {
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
            onPressed: _showSaveDialog,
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
