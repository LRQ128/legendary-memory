import 'package:sqflite/sqflite.dart' hide Transaction;
import 'package:path/path.dart';
import 'transaction.dart';
import 'book.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'daily_accounting.db');
    return await openDatabase(
      path,
      version: 14,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        note TEXT DEFAULT '',
        date TEXT NOT NULL,
        account TEXT DEFAULT '默认',
        payer TEXT DEFAULT '',
        bookId INTEGER DEFAULT 1,
        toAccount TEXT DEFAULT NULL,
        tags TEXT DEFAULT '',
        flag TEXT DEFAULT '',
        createdAt TEXT NOT NULL,
        images TEXT DEFAULT '',
        remoteId TEXT DEFAULT NULL,
        updatedAt TEXT DEFAULT NULL,
        syncStatus INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE accounts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT DEFAULT 'wallet',
        balance REAL DEFAULT 0.0,
        type TEXT DEFAULT 'asset'
      )
    ''');
    await db.execute('''
      CREATE TABLE budgets(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        month TEXT NOT NULL UNIQUE
      )
    ''');
    await db.execute('''
      CREATE TABLE deleted_remote_ids(
        remoteId TEXT PRIMARY KEY,
        deletedAt TEXT NOT NULL
      )
    ''');
    await db.insert('accounts', {
      'name': '默认',
      'icon': 'wallet',
      'balance': 0.0,
      'type': 'asset',
    });

    // 账本表
    await db.execute('''
      CREATE TABLE IF NOT EXISTS books(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT DEFAULT 'menu_book',
        createdAt TEXT NOT NULL,
        remoteId TEXT DEFAULT NULL,
        syncStatus INTEGER DEFAULT 0
      )
    ''');
    await db.execute("INSERT INTO books(name, icon, createdAt) VALUES('日常账本', 'menu_book', ?)",
      [DateTime.now().toIso8601String()]);

    // 分类预算表
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category_budgets(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        month TEXT NOT NULL,
        UNIQUE(category, month)
      )
    ''');

    // 唯一索引：防止同一条云端数据重复插入
    await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_remoteId ON transactions(remoteId) WHERE remoteId IS NOT NULL AND remoteId != ""');

    // 自定义分类表
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT DEFAULT 'more_horiz',
        type TEXT NOT NULL,
        sortOrder INTEGER DEFAULT 0,
        remoteId TEXT DEFAULT NULL,
        syncStatus INTEGER DEFAULT 0,
        UNIQUE(name, type)
      )
    ''');
    // 分类删除跟踪表
    await db.execute('''
      CREATE TABLE IF NOT EXISTS deleted_category_ids(
        remoteId TEXT PRIMARY KEY,
        deletedAt TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 9) {
      // 自定义分类表（已有则跳过，补充新列）
      await db.execute('''
        CREATE TABLE IF NOT EXISTS categories(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          icon TEXT DEFAULT 'more_horiz',
          type TEXT NOT NULL,
          sortOrder INTEGER DEFAULT 0,
          UNIQUE(name, type)
        )
      ''');
      // 为旧版已存在的 categories 表补充 remoteId 和 syncStatus 列
      final catTableInfo = await db.rawQuery('PRAGMA table_info(categories)');
      final catColumns = catTableInfo.map((r) => r['name'] as String).toSet();
      if (!catColumns.contains('remoteId')) {
        try { await db.execute('ALTER TABLE categories ADD COLUMN remoteId TEXT DEFAULT NULL'); } catch (_) {}
      }
      if (!catColumns.contains('syncStatus')) {
        try { await db.execute('ALTER TABLE categories ADD COLUMN syncStatus INTEGER DEFAULT 0'); } catch (_) {}
      }
      await db.execute('''
        CREATE TABLE IF NOT EXISTS deleted_category_ids(
          remoteId TEXT PRIMARY KEY,
          deletedAt TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS budgets(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          amount REAL NOT NULL,
          month TEXT NOT NULL UNIQUE
        )
      ''');
    }
    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE transactions ADD COLUMN images TEXT DEFAULT \'\'');
      } catch (_) {}
    }
    if (oldVersion < 4) {
      try {
        await db.execute('ALTER TABLE transactions ADD COLUMN remoteId TEXT DEFAULT NULL');
        await db.execute('ALTER TABLE transactions ADD COLUMN updatedAt TEXT DEFAULT NULL');
        await db.execute('ALTER TABLE transactions ADD COLUMN syncStatus INTEGER DEFAULT 0');
      } catch (_) {}
    }
    if (oldVersion < 5) {
      try {
        await db.execute('ALTER TABLE transactions ADD COLUMN remoteId TEXT DEFAULT NULL');
        await db.execute('ALTER TABLE transactions ADD COLUMN updatedAt TEXT DEFAULT NULL');
        await db.execute('ALTER TABLE transactions ADD COLUMN syncStatus INTEGER DEFAULT 0');
      } catch (_) {}
    }
    if (oldVersion < 6) {
      final tableInfo = await db.rawQuery('PRAGMA table_info(transactions)');
      final columns = tableInfo.map((r) => r['name'] as String).toSet();
      if (!columns.contains('remoteId')) {
        await db.execute('ALTER TABLE transactions ADD COLUMN remoteId TEXT DEFAULT NULL');
      }
      if (!columns.contains('updatedAt')) {
        await db.execute('ALTER TABLE transactions ADD COLUMN updatedAt TEXT DEFAULT NULL');
      }
      if (!columns.contains('syncStatus')) {
        await db.execute('ALTER TABLE transactions ADD COLUMN syncStatus INTEGER DEFAULT 0');
      }
    }
    if (oldVersion < 7) {
      await db.execute('CREATE TABLE IF NOT EXISTS deleted_remote_ids(remoteId TEXT PRIMARY KEY, deletedAt TEXT NOT NULL)');
    }
    if (oldVersion < 8) {
      // 清除已有的重复数据：按 remoteId 分组，只保留 id 最小的一条
      await db.execute('''
        DELETE FROM transactions WHERE id NOT IN (
          SELECT MIN(id) FROM transactions WHERE remoteId IS NOT NULL AND remoteId != "" GROUP BY remoteId
        ) AND remoteId IS NOT NULL AND remoteId != ""
      ''');
      // 创建唯一索引——仅对非空 remoteId 生效，本地未同步的数据不受影响
      await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_remoteId ON transactions(remoteId) WHERE remoteId IS NOT NULL AND remoteId != ""');
    }
    if (oldVersion < 10) {
      // 情侣记账：付款人字段
      final info = await db.rawQuery('PRAGMA table_info(transactions)');
      final cols = info.map((r) => r['name'] as String).toSet();
      if (!cols.contains('payer')) {
        await db.execute("ALTER TABLE transactions ADD COLUMN payer TEXT DEFAULT ''");
      }
    }
  }

  // === Transaction CRUD ===
  Future<int> insertTransaction(Transaction tx) async {
    final db = await database;
    return await db.insert('transactions', tx.toMap());
  }

  /// 安全插入：如果有 remoteId 冲突则跳过（防止重复）
  Future<int> insertTransactionOrIgnore(Transaction tx) async {
    final db = await database;
    if (tx.remoteId != null && tx.remoteId!.isNotEmpty) {
      try {
        return await db.insert('transactions', tx.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore);
      } catch (_) {
        return 0;
      }
    }
    return await db.insert('transactions', tx.toMap());
  }

  Future<List<Transaction>> getTransactions(
      {String? month, String? payer, int? bookId, int? limit, int? offset}) async {
    final db = await database;
    final conds = <String>[];
    final args = <String>[];
    if (month != null) {
      conds.add("date LIKE ?");
      args.add('$month%');
    }
    if (payer != null && payer.isNotEmpty) {
      conds.add("payer = ?");
      args.add(payer);
    }
    if (bookId != null) {
      conds.add("bookId = ?");
      args.add(bookId.toString());
    }
    final maps = await db.query(
      'transactions',
      where: conds.isEmpty ? null : conds.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'date DESC',
      limit: limit,
      offset: offset,
    );
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  /// 按月统计每位付款人的收入/支出
  Future<Map<String, Map<String, double>>> getPayerSummary(String month,
      {int? bookId}) async {
    final db = await database;
    var where = "date LIKE ?";
    final args = ['$month%'];
    if (bookId != null) { where += " AND bookId = ?"; args.add(bookId.toString()); }
    final maps = await db.query('transactions', where: where, whereArgs: args);
    final result = <String, Map<String, double>>{};
    for (var m in maps) {
      final payer = (m['payer'] as String?) ?? '';
      final key = payer.isEmpty ? '未指定' : payer;
      final e = result.putIfAbsent(key, () => {'income': 0.0, 'expense': 0.0});
      final amt = (m['amount'] as num).toDouble();
      if (m['type'] == 'income') {
        e['income'] = e['income']! + amt;
      } else {
        e['expense'] = e['expense']! + amt;
      }
    }
    return result;
  }

  /// 每位付款人的总记账条数
  Future<Map<String, int>> getPayerCounts({int? bookId}) async {
    final db = await database;
    final rows = bookId != null
        ? await db.rawQuery(
            "SELECT payer, COUNT(*) AS c FROM transactions WHERE bookId = ? GROUP BY payer",
            [bookId])
        : await db.rawQuery(
            "SELECT payer, COUNT(*) AS c FROM transactions GROUP BY payer");
    final result = <String, int>{};
    for (var r in rows) {
      final payer = (r['payer'] as String?) ?? '';
      final key = payer.isEmpty ? '未指定' : payer;
      result[key] = (r['c'] as int?) ?? 0;
    }
    return result;
  }

  /// 按天统计每位付款人的当日净额（收入为正、支出为负）
  Future<Map<String, Map<String, double>>> getDailyPayerTotals(String month,
      {int? bookId}) async {
    final db = await database;
    var where = "date LIKE ?";
    final args = ['$month%'];
    if (bookId != null) { where += " AND bookId = ?"; args.add(bookId.toString()); }
    final maps = await db.query('transactions', where: where, whereArgs: args);
    final result = <String, Map<String, double>>{};
    for (var m in maps) {
      final day = (m['date'] as String).substring(0, 10);
      final payer = (m['payer'] as String?) ?? '';
      final key = payer.isEmpty ? '未指定' : payer;
      final e = result.putIfAbsent(day, () => <String, double>{});
      final amt = (m['amount'] as num).toDouble();
      final signed = m['type'] == 'income' ? amt : -amt;
      e[key] = (e[key] ?? 0) + signed;
    }
    return result;
  }

  Future<List<Transaction>> getTransactionsByDate(DateTime date,
      {int? bookId}) async {
    final db = await database;
    final dateStr = date.toIso8601String().substring(0, 10);
    String where = "date LIKE ?";
    final args = <String>['$dateStr%'];
    if (bookId != null) { where += " AND bookId = ?"; args.add(bookId.toString()); }
    final maps = await db.query(
      'transactions',
      where: where,
      whereArgs: args,
      orderBy: 'createdAt DESC',
    );
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  /// 按本地 ID 查单条交易
  Future<Transaction?> getTransactionById(int id) async {
    final db = await database;
    final maps = await db.query('transactions',
        where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isEmpty) return null;
    return Transaction.fromMap(maps.first);
  }

  /// 调整账户余额（delta 正负均可）
  /// 按全部交易重算所有账户余额（用于同步后重建）
  Future<void> recalculateBalances() async {
    final db = await database;
    final accounts = await db.query('accounts');
    for (final a in accounts) {
      final name = a['name'] as String;
      final rows = await db.rawQuery(
          'SELECT type, amount FROM transactions WHERE account = ?', [name]);
      double bal = 0;
      for (final r in rows) {
        final amt = (r['amount'] as num).toDouble();
        if (r['type'] == 'income') {
          bal += amt;
        } else if (r['type'] == 'transfer') {
          bal -= amt; // 转出账户
        } else {
          bal -= amt;
        }
      }
      // 若是转出账户，加上作为转入的金额
      final inRows = await db.rawQuery(
          'SELECT toAccount, amount FROM transactions WHERE toAccount = ?', [name]);
      for (final r in inRows) {
        bal += (r['amount'] as num).toDouble();
      }
      await db.update('accounts', {'balance': bal},
          where: 'name = ?', whereArgs: [name]);
    }
  }

  Future<void> adjustAccountBalance(String accountName, double delta) async {
    if (delta == 0) return;
    final db = await database;
    final name = accountName.isEmpty ? '默认' : accountName;
    final rows = await db.query('accounts',
        columns: ['id'], where: 'name = ?', whereArgs: [name], limit: 1);
    if (rows.isEmpty) {
      // 账户不存在则创建
      await db.insert('accounts', {
        'name': name,
        'icon': 'wallet',
        'balance': delta,
        'type': 'asset',
      });
    } else {
      await db.rawUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE name = ?',
          [delta, name]);
    }
  }

  Future<int> updateTransaction(Transaction tx) async {
    final db = await database;
    return await db.update('transactions', tx.toMap(),
        where: 'id = ?', whereArgs: [tx.id]);
  }

  Future<int> deleteTransaction(int id) async {
    final db = await database;
    // 先查 remoteId，如果有的话记录到已删表
    final maps = await db.query('transactions',
        columns: ['remoteId'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isNotEmpty && maps.first['remoteId'] != null) {
      final remoteId = maps.first['remoteId'] as String;
      if (remoteId.isNotEmpty) {
        try {
          await db.insert('deleted_remote_ids', {
            'remoteId': remoteId,
            'deletedAt': DateTime.now().toIso8601String(),
          });
        } catch (_) {}
      }
    }
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, double>> getMonthSummary(String month, {int? bookId}) async {
    final db = await database;
    var where = "date LIKE ?";
    final args = ['$month%'];
    if (bookId != null) { where += " AND bookId = ?"; args.add(bookId.toString()); }
    final maps = await db.query('transactions', where: where, whereArgs: args);
    double income = 0.0, expense = 0.0;
    for (var m in maps) {
      if (m['type'] == 'income') income += m['amount'] as double;
      else expense += m['amount'] as double;
    }
    return {'income': income, 'expense': expense, 'balance': income - expense};
  }

  Future<Map<String, double>> getCategoryExpense(String month, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'expense' AND bookId = ?
      GROUP BY category
      ORDER BY total DESC
    ''', ['$month%', bookId])
        : await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'expense'
      GROUP BY category
      ORDER BY total DESC
    ''', ['$month%']);
    Map<String, double> result = {};
    for (var m in maps) {
      result[m['category'] as String] = (m['total'] as num).toDouble();
    }
    return result;
  }

  Future<Map<String, double>> getCategoryIncome(String month, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'income' AND bookId = ?
      GROUP BY category
      ORDER BY total DESC
    ''', ['$month%', bookId])
        : await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'income'
      GROUP BY category
      ORDER BY total DESC
    ''', ['$month%']);
    Map<String, double> result = {};
    for (var m in maps) {
      result[m['category'] as String] = (m['total'] as num).toDouble();
    }
    return result;
  }

  /// Year summary
  Future<Map<String, double>> getYearSummary(String year, {int? bookId}) async {
    final db = await database;
    var where = "date LIKE ?";
    final args = ['$year%'];
    if (bookId != null) { where += " AND bookId = ?"; args.add(bookId.toString()); }
    final maps = await db.query('transactions', where: where, whereArgs: args);
    double income = 0.0, expense = 0.0;
    for (var m in maps) {
      if (m['type'] == 'income') income += m['amount'] as double;
      else expense += m['amount'] as double;
    }
    return {'income': income, 'expense': expense, 'balance': income - expense};
  }

  Future<Map<String, double>> getYearCategoryExpense(String year, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'expense' AND bookId = ?
      GROUP BY category
      ORDER BY total DESC
    ''', ['$year%', bookId])
        : await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'expense'
      GROUP BY category
      ORDER BY total DESC
    ''', ['$year%']);
    Map<String, double> result = {};
    for (var m in maps) {
      result[m['category'] as String] = (m['total'] as num).toDouble();
    }
    return result;
  }

  Future<Map<String, double>> getYearCategoryIncome(String year, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'income' AND bookId = ?
      GROUP BY category
      ORDER BY total DESC
    ''', ['$year%', bookId])
        : await db.rawQuery('''
      SELECT category, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'income'
      GROUP BY category
      ORDER BY total DESC
    ''', ['$year%']);
    Map<String, double> result = {};
    for (var m in maps) {
      result[m['category'] as String] = (m['total'] as num).toDouble();
    }
    return result;
  }

  /// Monthly expense list for year bar chart
  Future<Map<int, double>> getMonthlyExpense(String year, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery('''
      SELECT substr(date, 6, 2) as month, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'expense' AND bookId = ?
      GROUP BY month
      ORDER BY month
    ''', ['$year%', bookId])
        : await db.rawQuery('''
      SELECT substr(date, 6, 2) as month, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'expense'
      GROUP BY month
      ORDER BY month
    ''', ['$year%']);
    Map<int, double> result = {};
    for (int m = 1; m <= 12; m++) result[m] = 0;
    for (var m in maps) {
      final mon = int.tryParse(m['month'] as String) ?? 0;
      if (mon > 0) result[mon] = (m['total'] as num).toDouble();
    }
    return result;
  }

  Future<Map<int, double>> getMonthlyIncome(String year, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery('''
      SELECT substr(date, 6, 2) as month, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'income' AND bookId = ?
      GROUP BY month
      ORDER BY month
    ''', ['$year%', bookId])
        : await db.rawQuery('''
      SELECT substr(date, 6, 2) as month, SUM(amount) as total
      FROM transactions
      WHERE date LIKE ? AND type = 'income'
      GROUP BY month
      ORDER BY month
    ''', ['$year%']);
    Map<int, double> result = {};
    for (int m = 1; m <= 12; m++) result[m] = 0;
    for (var m in maps) {
      final mon = int.tryParse(m['month'] as String) ?? 0;
      if (mon > 0) result[mon] = (m['total'] as num).toDouble();
    }
    return result;
  }

  Future<List<Transaction>> searchTransactions(String keyword, {int? bookId}) async {
    final db = await database;
    String where = 'category LIKE ? OR note LIKE ?';
    final args = <String>['%$keyword%', '%$keyword%'];
    if (bookId != null) { where += ' AND bookId = ?'; args.add(bookId.toString()); }
    final maps = await db.query('transactions',
        where: where,
        whereArgs: args,
        orderBy: 'date DESC');
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  /// 日期区间搜索：支持关键词 + 起止日期筛选
  /// [startDate]/[endDate] 为 null 时表示不限制该边界
  Future<List<Transaction>> searchTransactionsByDateRange({
    String keyword = '',
    DateTime? startDate,
    DateTime? endDate,
    int? bookId,
  }) async {
    final db = await database;
    final conditions = <String>[];
    final args = <String>[];
    if (bookId != null) {
      conditions.add('bookId = ?');
      args.add(bookId.toString());
    }

    if (keyword.isNotEmpty) {
      conditions.add('(category LIKE ? OR note LIKE ?)');
      args.addAll(['%$keyword%', '%$keyword%']);
    }

    if (startDate != null) {
      conditions.add('date >= ?');
      args.add(startDate.toIso8601String().substring(0, 10));
    }

    if (endDate != null) {
      conditions.add('date <= ?');
      args.add(endDate.toIso8601String().substring(0, 10));
    }

    final where = conditions.isNotEmpty ? conditions.join(' AND ') : null;
    final whereArgs = args.isNotEmpty ? args : null;

    final maps = await db.query(
      'transactions',
      where: where,
      whereArgs: whereArgs,
      orderBy: 'date DESC, createdAt DESC',
    );
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  Future<int> getTransactionCount({int? bookId}) async {
    final db = await database;
    final result = bookId != null
        ? await db.rawQuery('SELECT COUNT(*) as cnt FROM transactions WHERE bookId = ?', [bookId])
        : await db.rawQuery('SELECT COUNT(*) as cnt FROM transactions');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<Transaction>> getAllTransactionsWithoutLimit({int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.query('transactions', where: 'bookId = ?', whereArgs: [bookId], orderBy: 'date DESC, createdAt DESC')
        : await db.query('transactions', orderBy: 'date DESC, createdAt DESC');
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  // === 分类预算 ===
  Future<List<Map<String, dynamic>>> getCategoryBudgets(String month) async {
    final db = await database;
    return await db.query('category_budgets',
        where: 'month = ?', whereArgs: [month]);
  }

  Future<void> setCategoryBudget(String category, double amount, String month) async {
    final db = await database;
    await db.insert('category_budgets', {
      'category': category,
      'amount': amount,
      'month': month,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCategoryBudget(String category, String month) async {
    final db = await database;
    await db.delete('category_budgets',
        where: 'category = ? AND month = ?', whereArgs: [category, month]);
  }

  /// 当月某分类的实际支出
  Future<double> getCategoryExpenseAmount(String category, String month, {int? bookId}) async {
    final db = await database;
    final maps = bookId != null
        ? await db.rawQuery(
            'SELECT SUM(amount) as total FROM transactions WHERE category = ? AND date LIKE ? AND type = ? AND bookId = ?',
            [category, '$month%', 'expense', bookId])
        : await db.rawQuery(
            'SELECT SUM(amount) as total FROM transactions WHERE category = ? AND date LIKE ? AND type = ?',
            [category, '$month%', 'expense']);
    if (maps.isEmpty || maps.first['total'] == null) return 0.0;
    return (maps.first['total'] as num).toDouble();
  }

  Future<List<Budget>> getAllBudgets() async {
    final db = await database;
    final maps = await db.query('budgets', orderBy: 'month ASC');
    return maps.map((m) => Budget.fromMap(m)).toList();
  }

  // === Budget CRUD ===
  Future<int> setBudget(Budget budget) async {
    final db = await database;
    final existing =
        await db.query('budgets', where: 'month = ?', whereArgs: [budget.month]);
    if (existing.isNotEmpty) {
      return await db.update('budgets', budget.toMap(),
          where: 'month = ?', whereArgs: [budget.month]);
    }
    return await db.insert('budgets', budget.toMap());
  }

  Future<Budget?> getBudget(String month) async {
    final db = await database;
    final maps =
        await db.query('budgets', where: 'month = ?', whereArgs: [month]);
    if (maps.isEmpty) return null;
    return Budget.fromMap(maps.first);
  }

  // === Account CRUD ===
  // === 还款提醒 ===
  Future<List<Map<String, dynamic>>> getRepaymentReminders() async {
    final db = await database;
    return await db.query('repayment_reminders', orderBy: 'dueDate ASC');
  }

  Future<int> addRepaymentReminder(
      String accountName, double amount, String dueDate, String note) async {
    final db = await database;
    return await db.insert('repayment_reminders', {
      'accountName': accountName,
      'amount': amount,
      'dueDate': dueDate,
      'note': note,
      'syncStatus': 0,
    });
  }

  Future<void> deleteRepaymentReminder(int id) async {
    final db = await database;
    await db.delete('repayment_reminders', where: 'id = ?', whereArgs: [id]);
  }

  // === Book CRUD（多账本）===
  Future<List<Book>> getBooks() async {
    final db = await database;
    final maps = await db.query('books', orderBy: 'id ASC');
    return maps.map((m) => Book.fromMap(m)).toList();
  }

  Future<int> createBook(String name, {String icon = 'menu_book'}) async {
    final db = await database;
    return await db.insert('books', {
      'name': name,
      'icon': icon,
      'createdAt': DateTime.now().toIso8601String(),
      'syncStatus': 0,
    });
  }

  Future<void> updateBookName(int id, String name) async {
    final db = await database;
    await db.update('books', {'name': name}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteBook(int id) async {
    final db = await database;
    await db.delete('transactions', where: 'bookId = ?', whereArgs: [id]);
    await db.delete('books', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<AccountModel>> getAccounts() async {
    final db = await database;
    final maps = await db.query('accounts');
    return maps.map((m) => AccountModel.fromMap(m)).toList();
  }

  // === 同步相关 ===

  /// 获取未同步或待上传的交易
  Future<List<Transaction>> getUnsyncedTransactions({int? bookId}) async {
    final db = await database;
    final maps = await db.query('transactions',
        where: 'syncStatus IS NULL OR syncStatus < 1',
        orderBy: 'updatedAt ASC');
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  /// 通过 remoteId 获取交易
  Future<Transaction?> getTransactionByRemoteId(String remoteId) async {
    final db = await database;
    final maps = await db.query('transactions',
        where: 'remoteId = ?', whereArgs: [remoteId], limit: 1);
    if (maps.isEmpty) return null;
    return Transaction.fromMap(maps.first);
  }

  /// 更新 remoteId 和同步状态
  Future<void> updateRemoteId(int localId, String remoteId, int syncStatus) async {
    final db = await database;
    await db.update('transactions',
        {'remoteId': remoteId, 'syncStatus': syncStatus, 'updatedAt': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [localId]);
  }

  /// 标记为已同步
  Future<void> markSynced(int? localId, int syncStatus) async {
    if (localId == null) return;
    final db = await database;
    await db.update('transactions',
        {'syncStatus': syncStatus},
        where: 'id = ?',
        whereArgs: [localId]);
  }

  /// 获取已删除的 remoteId 列表
  Future<Set<String>> getDeletedRemoteIds() async {
    final db = await database;
    final maps = await db.query('deleted_remote_ids');
    return maps.map((m) => m['remoteId'] as String).toSet();
  }

  /// 获取待同步删除的 remoteId
  Future<List<String>> getPendingDeleteRemoteIds() async {
    final db = await database;
    final maps = await db.query('deleted_remote_ids');
    return maps.map((m) => m['remoteId'] as String).toList();
  }

  /// 删除成功后清理本地记录
  Future<void> removeDeletedRemoteId(String remoteId) async {
    final db = await database;
    await db.delete('deleted_remote_ids',
        where: 'remoteId = ?', whereArgs: [remoteId]);
  }

  /// 获取所有已有 remoteId 的列表（用于去重）
  Future<Set<String>> getSyncedRemoteIds() async {
    final db = await database;
    final maps = await db.query('transactions',
        columns: ['remoteId'],
        where: 'remoteId IS NOT NULL AND remoteId != ""');
    return maps.where((m) => m['remoteId'] != null).map((m) => m['remoteId'] as String).toSet();
  }

  // ── 自定义分类 ──

  /// 获取所有自定义分类（不限类型）
  Future<List<Map<String, dynamic>>> getAllCustomCategories() async {
    final db = await database;
    return await db.query('categories', orderBy: 'type ASC, sortOrder ASC, id ASC');
  }

  Future<List<Map<String, dynamic>>> getCustomCategories(String type) async {
    final db = await database;
    return await db.query('categories',
        where: 'type = ?',
        whereArgs: [type],
        orderBy: 'sortOrder ASC, id ASC');
  }

  /// 同步新增：插入自定义分类（仅数据库操作，同步由 SyncService 管理）
  Future<int> addCustomCategory(String name, String icon, String type) async {
    final db = await database;
    return await db.insert('categories', {
      'name': name,
      'icon': icon,
      'type': type,
      'sortOrder': 0,
      'syncStatus': 0,
    });
  }

  /// 同步删除：记录已删 remoteId，由 SyncService 推送到云端
  Future<int> deleteCustomCategory(int id) async {
    final db = await database;
    // 记录已删的 remoteId（如果有）
    final maps = await db.query('categories',
        columns: ['remoteId'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (maps.isNotEmpty && maps.first['remoteId'] != null) {
      final remoteId = maps.first['remoteId'] as String;
      if (remoteId.isNotEmpty) {
        try {
          await db.insert('deleted_category_ids', {
            'remoteId': remoteId,
            'deletedAt': DateTime.now().toIso8601String(),
          });
        } catch (_) {}
      }
    }
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  /// 分类同步相关
  Future<List<Map<String, dynamic>>> getUnsyncedCategories() async {
    final db = await database;
    return await db.query('categories',
        where: 'syncStatus IS NULL OR syncStatus < 1',
        orderBy: 'type ASC, id ASC');
  }

  Future<void> updateCategoryRemoteId(int localId, String remoteId) async {
    final db = await database;
    await db.update('categories',
        {'remoteId': remoteId, 'syncStatus': 1},
        where: 'id = ?', whereArgs: [localId]);
  }

  Future<Set<String>> getSyncedCategoryRemoteIds() async {
    final db = await database;
    final maps = await db.query('categories',
        columns: ['remoteId'],
        where: 'remoteId IS NOT NULL AND remoteId != ""');
    return maps.map((m) => m['remoteId'] as String).toSet();
  }

  Future<List<String>> getPendingDeleteCategoryRemoteIds() async {
    final db = await database;
    final maps = await db.query('deleted_category_ids');
    return maps.map((m) => m['remoteId'] as String).toList();
  }

  Future<Set<String>> getDeletedCategoryRemoteIds() async {
    final db = await database;
    final maps = await db.query('deleted_category_ids');
    return maps.map((m) => m['remoteId'] as String).toSet();
  }

  Future<void> removeDeletedCategoryRemoteId(String remoteId) async {
    final db = await database;
    await db.delete('deleted_category_ids',
        where: 'remoteId = ?', whereArgs: [remoteId]);
  }

  /// 安全插入云端分类（按 remoteId 去重）
  Future<void> insertCategoryFromCloud(Map<String, dynamic> cat) async {
    final db = await database;
    final remoteId = cat['id'] as String?;
    if (remoteId != null && remoteId.isNotEmpty) {
      try {
        // 检查 remoteId 是否已存在
        final existing = await db.query('categories',
            where: 'remoteId = ?', whereArgs: [remoteId], limit: 1);
        if (existing.isNotEmpty) return;
      } catch (_) {}
    }
    if (remoteId == null || remoteId.isEmpty) {
      final existing = await db.query('categories',
          where: 'name = ? AND type = ?',
          whereArgs: [cat['name'], cat['type']], limit: 1);
      if (existing.isNotEmpty) return;
    }
    await db.insert('categories', {
      'name': cat['name'],
      'icon': cat['icon'] ?? 'more_horiz',
      'type': cat['type'],
      'sortOrder': cat['sort_order'] ?? 0,
      'remoteId': remoteId ?? '',
      'syncStatus': 1,
    });
  }

}
