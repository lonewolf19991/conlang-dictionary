import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'database_helper.dart'; // Import your helper file
import 'package:sqflite/sqflite.dart'; // Core library
import 'package:sqflite_common_ffi/sqflite_ffi.dart'; // FFI library
import 'dart:io';
import 'dart:convert';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isLinux || Platform.isWindows) {
    sqfliteFfiInit(); // Boot up FFI bindings
    databaseFactory = databaseFactoryFfi; // Re-route standard sqlite calls
  }

  // Trigger the database helper to open/create the database file before building UI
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

      theme: ThemeData(
        fontFamily:
            'Charis', // Must match the family name in pubspec.yaml
      ),

      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,

        // This line fixes the error:
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', 'US'), // Add languages your app supports
      ],

      home: HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Flutter Quill Demo')),
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            // This context now correctly sits inside the MaterialApp tree!
            Navigator.push(
              context,
              MaterialPageRoute(builder: (c) => const QuillEditorPage()),
            );
          },
          child: const Text('Go to Another View'),
        ),
      ),
    );
  }
}

class QuillEditorPage extends StatefulWidget {
  const QuillEditorPage({super.key});

  @override
  QuillEditorPageState createState() => QuillEditorPageState();
}

class QuillEditorPageState extends State<QuillEditorPage> {
  QuillController _controller = QuillController.basic();
  final TextEditingController _titleController = TextEditingController();

  // This function brings up the input pop-up window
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
              onPressed: () => Navigator.pop(context), // Close window
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = _titleController.text.trim();

                if (title.isEmpty) {
                  return; // Don't save empty titles
                }

                // FIX: Save Rich Text formatting changes instead of raw stripped plaintext
                final deltaJsonString = jsonEncode(
                  _controller.document.toDelta().toJson(),
                );

                await DatabaseHelper.instance.insertDocument(
                  title,
                  deltaJsonString,
                );

                // Clean up and close popups
                _titleController.clear();
                if (mounted) {
                  Navigator.pop(context); // Close dialog
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('"$title" saved successfully!')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  // DIALOG 2: LOAD DOCUMENT SELECTOR LOGIC
  void _showLoadDialog() async {
    // 1. Fetch raw rows from SQLite
    final rawDocuments = await DatabaseHelper.instance.getAllDocuments();

    if (!mounted) return;

    // 2. FIX: Convert the read-only DB list into a standard, modifiable Dart List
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
                              onPressed: () => _showDeleteConfirmation(
                                docId,
                                docTitle,
                                () {
                                  // This will now execute perfectly without crashing!
                                  setDialogState(() {
                                    documents.removeAt(index);
                                  });
                                },
                              ),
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
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Loaded "$docTitle"')),
                              );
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
        // Changed to 'dialogContext' to prevent context mixing
        return AlertDialog(
          title: const Text('Confirm Delete'),
          content: Text(
            'Are you sure you want to permanently delete "$title"?',
          ),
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
                // 1. Capture the navigator instance BEFORE running the async database call
                final navigator = Navigator.of(dialogContext);
                final scaffoldMessenger = ScaffoldMessenger.of(context);

                // 2. Perform the database deletion operation
                await DatabaseHelper.instance.deleteDocument(id);

                // 3. Update the file list array using your callback function
                onDeleteSuccess();

                // 4. Safely close the window using your pre-captured navigator instance
                navigator.pop();

                // 5. Show confirmation message safely
                scaffoldMessenger.showSnackBar(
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
        title: const Text('Quill Editor'),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Load Document',
            onPressed: _showLoadDialog,
          ),

          // The new Save button right on the top bar
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Save Document',
            onPressed: _showSaveDialog,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            QuillSimpleToolbar(
              controller: _controller,
              config: const QuillSimpleToolbarConfig(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: QuillEditor.basic(
                  controller: _controller,
                  config: const QuillEditorConfig(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
