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
      version: 1,
      onCreate: _onCreate,
    );
  }

  // 5. Define your initial SQL tables here
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT,
        content TEXT
      )
    ''');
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



}
