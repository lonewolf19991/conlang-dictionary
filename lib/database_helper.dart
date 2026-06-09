import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'dart:convert';

class DatabaseHelper {
  // 1. Create a private constructor to enforce a singleton pattern
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  // 2. Keep a reference to the active database instance
  static Database? _database;

  // 3. Provide a public getter that securely retrieves or initializes the DB
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    
    return _database!;
  }

  // 4. Open the connection to the system file path
  Future<Database> _initDatabase() async {
    // Get the standard database directory matching the target OS (Android/iOS)
    final dbPath = await getDatabasesPath();
    // Combine path strings into a single valid file location path
    final path = join(dbPath, 'app_database.db');

    // Open database and handle initial structure creation
    return await openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
    );
  }

  // 5. Define your initial SQL tables here
  Future<void> _onCreate(Database db, int version) async {
    // Legacy support blocks
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT,
        content TEXT
      )
    ''');
    
    await _createDictionaryEntriesTable(db);


  }

Future<int> insertDocument(String title, String contentJson) async {
  final db = await instance.database;
  return await db.insert(
    'documents',
    {
      'title': title,
      'content': contentJson,
    },
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}

Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await _createDictionaryEntriesTable(db);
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
        example_sentences TEXT
      )
    ''');
  }

 // --- DICTIONARY ENTRIES EXECUTION QUERIES ---

  // Check unique constraints across English or Undinian columns
  Future<Map<String, dynamic>?> checkDuplicateEntry(String english, String undinian) async {
    final db = await instance.database;
    final results = await db.query(
      'dictionary_entries',
      where: 'english = ? OR undinian = ?',
      whereArgs: [english, undinian],
      limit: 1,
    );
    return results.isNotEmpty ? results.first : null;
  }


// Pure data row insert wrapper execution
  Future<int> insertEntry(String eng, String und, String type, String notes, String examples) async {
    final db = await instance.database;
    return await db.insert(
      'dictionary_entries',
      {
        'english': eng,
        'undinian': und,
        'word_type': type,
        'notes': notes,
        'example_sentences': examples,
      },
    );
  }

  // Overwrites all properties matching a target ID row reference
  Future<int> updateEntry(int id, String eng, String und, String type, String notes, String examples) async {
    final db = await instance.database;
    return await db.update(
      'dictionary_entries',
      {
        'english': eng,
        'undinian': und,
        'word_type': type,
        'notes': notes,
        'example_sentences': examples,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Query engine filtered exclusively by the target language columns
  Future<List<Map<String, dynamic>>> getEntries({String searchVal = ''}) async {
    final db = await instance.database;
    if (searchVal.isEmpty) {
      return await db.query('dictionary_entries', orderBy: 'english ASC');
    }
    return await db.query(
      'dictionary_entries',
      where: 'english LIKE ? OR undinian LIKE ?',
      whereArgs: ['%$searchVal%', '%$searchVal%'],
      orderBy: 'english ASC',
    );
  }






Future<List<Map<String, dynamic>>> getAllDocuments() async {
  final db = await instance.database;
  return await db.query('documents', orderBy: 'id DESC');
}

// Add this inside your DatabaseHelper class
Future<int> deleteDocument(int id) async {
  final db = await instance.database;
  return await db.delete(
    'documents',
    where: 'id = ?',
    whereArgs: [id],
  );
}


Future<List<String>> getUniqueWordTypes() async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      "SELECT DISTINCT word_type FROM dictionary_entries WHERE word_type IS NOT NULL AND word_type != ''"
    );
    return List.generate(maps.length, (i) => maps[i]['word_type'] as String);
  }

// NEW METHOD: Erases a single dictionary row matching the target ID
  Future<int> deleteEntry(int id) async {
    final db = await instance.database;
    return await db.delete(
      'dictionary_entries',
      where: 'id = ?',
      whereArgs: [id],
    );
  }


// NEW METHOD: Scans for conflicts with any lists of words from a CSV
  Future<bool> doesWordExist(String english, String undinian) async {
    final db = await instance.database;
    final res = await db.query(
      'dictionary_entries',
      where: 'english = ? OR undinian = ?',
      whereArgs: [english, undinian],
      limit: 1,
    );
    return res.isNotEmpty;
  }




}
