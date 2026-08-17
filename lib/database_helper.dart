import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    // FIXED: Instead of system cache folders, point directly to your project directory
    final path = join(Directory.current.path, 'app_database.db');
    
    final bool dbFileExists = await File(path).existsSync();

    final Database db = await openDatabase(
      path,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );

    // RESTORE ENGINE: If the binary .db is lost/wiped, auto-rebuild it from your Git JSON tracking file
    if (!dbFileExists) {
      final File backupFile = File('dictionary_backup.json');
      if (await backupFile.existsSync()) {
        final String contents = await backupFile.readAsString();
        final List<dynamic> jsonList = jsonDecode(contents);
        
        await db.transaction((txn) async {
          for (var item in jsonList) {
            await txn.insert(
              'dictionary_entries',
              {
                'english': item['english'],
                'undinian': item['undinian'],
                'word_type': item['word_type'],
                'notes': item['notes'],
                'example_sentences': item['example_sentences'],
              },
            );
          }
        });
      }
    }

    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT,
        content TEXT
      )
    ''');
    await _createDictionaryEntriesTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await _createDictionaryEntriesTable(db);
    }
    if (oldVersion < 4) {
      // Add protected column to existing dictionary_entries table
      await db.execute(
        'ALTER TABLE dictionary_entries ADD COLUMN protected INTEGER DEFAULT 0'
      );
    }
  }

  Future<void> _createDictionaryEntriesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS dictionary_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        english TEXT UNIQUE,
        undinian TEXT UNIQUE,
        word_type TEXT,
        notes TEXT,
        example_sentences TEXT,
        protected INTEGER DEFAULT 0
      )
    ''');
  }

  // --- BACKGROUND TEXT SERIALIZATION & AUTOMATED GIT PUSH ---
  Future<void> triggerGitBackup() async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> records = 
          await db.query('dictionary_entries', orderBy: 'id ASC');

      // 1. Generate beautifully formatted JSON that Git can track perfectly line-by-line
      final String jsonOutput = const JsonEncoder.withIndent('  ').convert(records);
      final File backupFile = File('dictionary_backup.json');
      await backupFile.writeAsString(jsonOutput);

      // 2. Execute your sync shell script in the background asynchronously
      // Using Process.start runs it unlinked so it won't freeze your UI while pushing to GitHub
      final File scriptFile = File('./sync_lexicon.sh');
      if (await scriptFile.existsSync()) {
        await Process.start('sh', ['./sync_lexicon.sh'], mode: ProcessStartMode.detached);
      }
    } catch (e) {
      stdout.writeln('Background sync warning: $e');
    }
  }

  // --- EXISTING QUILL DOCUMENT METHODS ---
  Future<int> insertDocument(String title, String contentJson) async {
    final db = await instance.database;
    return await db.insert(
      'documents',
      {'title': title, 'content': contentJson},
    );
  }

  Future<Map<String, dynamic>?> getDocumentByTitle(String title) async {
    final db = await instance.database;
    final results = await db.query(
      'documents',
      where: 'title = ?',
      whereArgs: [title],
      limit: 1,
    );

    return results.isNotEmpty ? results.first : null;
  }

  Future<int> updateDocument(
    int id,
    String title,
    String contentJson,
  ) async {
    final db = await instance.database;
    return await db.update(
      'documents',
      {'title': title, 'content': contentJson},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, dynamic>>> getAllDocuments() async {
    final db = await instance.database;
    return await db.query('documents', orderBy: 'id DESC');
  }

  Future<int> deleteDocument(int id) async {
    final db = await instance.database;
    return await db.delete('documents', where: 'id = ?', whereArgs: [id]);
  }

  // --- DICTIONARY METHODS CONNECTED TO SYNC ENGINE ---
  Future<Map<String, dynamic>?> checkDuplicateEntry(String english, String undinian) async {
    final db = await instance.database;
    final results = await db.query('dictionary_entries',
      where: 'english = ? OR undinian = ?', whereArgs: [english, undinian], limit: 1);
    return results.isNotEmpty ? results.first : null;
  }

  Future<bool> doesWordExist(String english, String undinian) async {
    final db = await instance.database;
    final res = await db.query('dictionary_entries',
      where: 'english = ? OR undinian = ?', whereArgs: [english, undinian], limit: 1);
    return res.isNotEmpty;
  }

  Future<int> insertEntry(String eng, String und, String type, String notes, String examples, {bool protected = false}) async {
    final db = await instance.database;
    final id = await db.insert('dictionary_entries', {
      'english': eng, 'undinian': und, 'word_type': type, 'notes': notes, 'example_sentences': examples, 'protected': protected ? 1 : 0
    });
    await triggerGitBackup(); // Synchronizes JSON and fires bash push script
    return id;
  }

  Future<int> updateEntry(int id, String eng, String und, String type, String notes, String examples, {bool? protected}) async {
    final db = await instance.database;
    final updateData = <String, dynamic>{
      'english': eng, 'undinian': und, 'word_type': type, 'notes': notes, 'example_sentences': examples
    };
    if (protected != null) {
      updateData['protected'] = protected ? 1 : 0;
    }
    final count = await db.update('dictionary_entries', updateData, where: 'id = ?', whereArgs: [id]);
    await triggerGitBackup(); // Synchronizes JSON and fires bash push script
    return count;
  }

  Future<int> deleteEntry(int id) async {
    final db = await instance.database;
    final count = await db.delete('dictionary_entries', where: 'id = ?', whereArgs: [id]);
    await triggerGitBackup(); // Synchronizes JSON and fires bash push script
    return count;
  }

  Future<List<Map<String, dynamic>>> getEntries({String searchVal = ''}) async {
    final db = await instance.database;
    if (searchVal.isEmpty) {
      return await db.query('dictionary_entries', orderBy: 'english ASC');
    }
    return await db.query('dictionary_entries',
      where: 'english LIKE ? OR undinian LIKE ?', whereArgs: ['%$searchVal%', '%$searchVal%'], orderBy: 'english ASC');
  }

  Future<List<String>> getUniqueWordTypes() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      "SELECT DISTINCT word_type FROM dictionary_entries WHERE word_type IS NOT NULL AND word_type != ''"
    );
    return List.generate(maps.length, (i) => maps[i]['word_type'] as String);
  }

  /// Check if a word is protected by its ID
  Future<bool> isWordProtected(int id) async {
    final db = await instance.database;
    final results = await db.query(
      'dictionary_entries',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (results.isEmpty) return false;
    return (results.first['protected'] as int?) == 1;
  }

  /// Toggle protection status of a word
  Future<int> toggleProtection(int id) async {
    final db = await instance.database;
    final isCurrentlyProtected = await isWordProtected(id);
    final count = await db.update(
      'dictionary_entries',
      {'protected': isCurrentlyProtected ? 0 : 1},
      where: 'id = ?',
      whereArgs: [id],
    );
    await triggerGitBackup();
    return count;
  }

  /// Set protection status of a word
  Future<int> setProtection(int id, bool protect) async {
    final db = await instance.database;
    final count = await db.update(
      'dictionary_entries',
      {'protected': protect ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await triggerGitBackup();
    return count;
  }

 Future<String> restoreDatabaseFromGitHub() async {
    try {
      // 1. Run git pull to download the latest json from your remote repository
      final ProcessResult pullResult = await Process.run('git', ['pull', 'origin', 'master']);
      
      if (pullResult.exitCode != 0) {
        return 'Git Pull Failed:\n${pullResult.stderr}';
      }

      // 2. Locate the freshly pulled backup file
      final File backupFile = File('dictionary_backup.json');
      if (!await backupFile.existsSync()) {
        return 'Restore Cancelled: "dictionary_backup.json" was not found in your repository root.';
      }

      // 3. Read and decode the text definitions array
      final String contents = await backupFile.readAsString();
      final List<dynamic> jsonList = jsonDecode(contents);

      if (jsonList.isEmpty) {
        return 'Restore Cancelled: The backup file is empty.';
      }

      final db = await database;

      // 4. Perform transaction: Clear out old rows and inject the fresh backup dataset
      await db.transaction((txn) async {
        // Clear old rows to prevent unique constraint conflicts on merge
        await txn.delete('dictionary_entries'); 

        for (var item in jsonList) {
          await txn.insert(
            'dictionary_entries',
            {
              'english': item['english'],
              'undinian': item['undinian'],
              'word_type': item['word_type'],
              'notes': item['notes'],
              'example_sentences': item['example_sentences'],
              'protected': item['protected'] ?? 0,
            },
          );
        }
      });

      return 'Success'; // Signals UI compilation loops completed perfectly
    } catch (e) {
      return 'Restoration Error: ${e.toString()}';
    }
  }




}