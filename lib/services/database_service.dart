import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/password_entry.dart';

class DatabaseService {
  DatabaseService._privateConstructor();

  static final DatabaseService instance = DatabaseService._privateConstructor();

  static const String _databaseName = 'secure_password_vault.db';
  static const int _databaseVersion = 3;
  static const String _tablePasswords = 'passwords';

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, _databaseName);

    return openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tablePasswords (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_uid TEXT NOT NULL,
        website TEXT NOT NULL,
        encrypted_username TEXT NOT NULL,
        encrypted_password TEXT NOT NULL,
        encrypted_notes TEXT,
        icon_type TEXT NOT NULL DEFAULT 'website',
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE $_tablePasswords ADD COLUMN icon_type TEXT NOT NULL DEFAULT 'website'",
      );
    }

    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE $_tablePasswords ADD COLUMN owner_uid TEXT NOT NULL DEFAULT 'unknown_user'",
      );
    }
  }

  Future<int> addPasswordEntry(PasswordEntry entry) async {
    final db = await database;

    return db.insert(
      _tablePasswords,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updatePasswordEntry(PasswordEntry entry) async {
    if (entry.id == null) {
      throw ArgumentError('Entry id cannot be null when updating.');
    }

    final db = await database;

    return db.update(
      _tablePasswords,
      entry.toMap(),
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [entry.id, entry.ownerUid],
    );
  }

  Future<List<PasswordEntry>> getAllPasswordEntriesForUser(
    String ownerUid,
  ) async {
    final db = await database;

    final rows = await db.query(
      _tablePasswords,
      where: 'owner_uid = ?',
      whereArgs: [ownerUid],
      orderBy: 'id DESC',
    );

    return rows.map((row) => PasswordEntry.fromMap(row)).toList();
  }

  Future<PasswordEntry?> getPasswordEntryByIdForUser({
    required int id,
    required String ownerUid,
  }) async {
    final db = await database;

    final rows = await db.query(
      _tablePasswords,
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [id, ownerUid],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return PasswordEntry.fromMap(rows.first);
  }

  Future<int> deletePasswordEntryForUser({
    required int id,
    required String ownerUid,
  }) async {
    final db = await database;

    return db.delete(
      _tablePasswords,
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [id, ownerUid],
    );
  }

  Future<int> clearPasswordsForUser(String ownerUid) async {
    final db = await database;

    return db.delete(
      _tablePasswords,
      where: 'owner_uid = ?',
      whereArgs: [ownerUid],
    );
  }

  Future<int> clearAllPasswords() async {
    final db = await database;
    return db.delete(_tablePasswords);
  }

  Future<bool> containsPlainTextForUser({
    required String plainText,
    required String ownerUid,
  }) async {
    if (plainText.trim().isEmpty) {
      return false;
    }

    final db = await database;
    final searchValue = '%$plainText%';

    final rows = await db.query(
      _tablePasswords,
      where: '''
        owner_uid = ?
        AND (
          encrypted_username LIKE ?
          OR encrypted_password LIKE ?
          OR encrypted_notes LIKE ?
        )
      ''',
      whereArgs: [ownerUid, searchValue, searchValue, searchValue],
      limit: 1,
    );

    return rows.isNotEmpty;
  }
}