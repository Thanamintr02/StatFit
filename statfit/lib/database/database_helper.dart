import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('statfit_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    // สร้างตารางเก็บประวัติแคลอรี่
    await db.execute('''
      CREATE TABLE calorie_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL, -- เก็บเป็น YYYY-MM-DD
        food_name TEXT NOT NULL,
        calories INTEGER NOT NULL,
        source TEXT NOT NULL -- เช่น 'AI_SCAN', 'MANUAL'
      )
    ''');
  }

  // ฟังก์ชันบันทึกแคลอรี่ (เรียกใช้ตอนสแกน AI เสร็จ)
  Future<void> insertCalorieLog(String foodName, int calories, String source) async {
    final db = await instance.database;
    final today = DateTime.now().toIso8601String().split('T')[0]; // เอาแค่ YYYY-MM-DD

    await db.insert('calorie_logs', {
      'log_date': today,
      'food_name': foodName,
      'calories': calories,
      'source': source,
    });
  }

  // ฟังก์ชันดึงข้อมูลสรุปรายสัปดาห์ (สำหรับหน้า Stat)
  Future<List<Map<String, dynamic>>> getWeeklyCalories() async {
    final db = await instance.database;
    // ดึงข้อมูล 7 วันย้อนหลัง จัดกลุ่มตามวัน
    return await db.rawQuery('''
      SELECT log_date, SUM(calories) as total_calories 
      FROM calorie_logs 
      WHERE log_date >= date('now', '-7 days')
      GROUP BY log_date
      ORDER BY log_date ASC
    ''');
  }
}