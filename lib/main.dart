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
                final deltaJsonString = jsonEncode(_controller.document.toDelta().toJson());

                await DatabaseHelper.instance.insertDocument(title, deltaJsonString);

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
    // 1. Fetch current rows from SQLite
    final documents = await DatabaseHelper.instance.getAllDocuments();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) {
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
                      return ListTile(
                        leading: const Icon(Icons.description, color: Colors.blue),
                        title: Text(doc['title'] ?? 'Untitled'),
                        onTap: () {
                          // 2. Decode the database string back into Delta records
                          final rawContent = doc['content'] as String;
                          
                          try {
                            final List<dynamic> jsonDelta = jsonDecode(rawContent);
                            
                            // 3. Rebuild controller document layer to inject the rich text
                            setState(() {
                              _controller = QuillController(
                                document: Document.fromJson(jsonDelta),
                                selection: const TextSelection.collapsed(offset: 0),
                              );
                            });
                          } catch (e) {
                            // Fallback if the database row was old plain text instead of JSON
                            setState(() {
                              _controller = QuillController(
                                document: Document()..insert(0, rawContent),
                                selection: const TextSelection.collapsed(offset: 0),
                              );
                            });
                          }

                          Navigator.pop(context); // Close dialog window
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Loaded "${doc['title']}"')),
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
