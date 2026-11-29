class Transaction {
  final int? id;
  final String type; // 'income' or 'expense'
  final double amount;
  final String category;
  final String note;
  final DateTime date;
  final String account;
  final String payer; // 付款人：瑞泉 / 京京，空字符串表示未指定
  final int? bookId; // 所属账本
  final String? toAccount; // 转账时的转入账户
  final String tags; // 标签（逗号分隔）
  final String flag; // 报销/退款 标记
  final DateTime createdAt;
  final List<String> images;

  // 同步相关字段
  final String? remoteId; // Supabase 中的记录ID
  final DateTime updatedAt; // 最后修改时间
  final int syncStatus; // 0=未同步, 1=已同步, 2=待上传

  Transaction({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.note = '',
    required this.date,
    this.account = '默认',
    this.payer = '',
    this.bookId,
    this.toAccount,
    this.tags = '',
    this.flag = '',
    DateTime? createdAt,
    List<String>? images,
    this.remoteId,
    DateTime? updatedAt,
    this.syncStatus = 0,
  })  : createdAt = createdAt ?? DateTime.now(),
        images = images ?? [],
        updatedAt = updatedAt ?? DateTime.now();

  /// 转成 SQLite Map
  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'amount': amount,
        'category': category,
        'note': note,
        'date': date.toIso8601String(),
        'account': account,
        'payer': payer,
        'bookId': bookId,
        'toAccount': toAccount,
        'tags': tags,
        'flag': flag,
        'createdAt': createdAt.toIso8601String(),
        'images': images.join('|'),
        'remoteId': remoteId,
        'updatedAt': updatedAt.toIso8601String(),
        'syncStatus': syncStatus,
      };

  /// 从 SQLite Map 恢复
  factory Transaction.fromMap(Map<String, dynamic> map) {
    final imagesStr = map['images'] as String?;
    return Transaction(
      id: map['id'] is int ? map['id'] : null,
      type: map['type'],
      amount: (map['amount'] is int) ? (map['amount'] as int).toDouble() : map['amount'],
      category: map['category'],
      note: map['note'] ?? '',
      date: DateTime.parse(map['date']),
      account: map['account'] ?? '默认',
      payer: map['payer'] ?? '',
      bookId: map['bookId'] as int?,
      toAccount: map['toAccount'] as String?,
      tags: map['tags'] ?? '',
      flag: map['flag'] ?? '',
      createdAt: DateTime.parse(map['createdAt'] ?? map['date']),
      images: (imagesStr != null && imagesStr.isNotEmpty)
          ? imagesStr.split('|').where((s) => s.isNotEmpty).toList()
          : [],
      remoteId: map['remoteId'] as String?,
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'])
          : DateTime.parse(map['date']),
      syncStatus: map['syncStatus'] ?? 0,
    );
  }

  /// 转成 Supabase JSON（用于上传）
  Map<String, dynamic> toRemoteJson(String userId) => {
        if (remoteId != null) 'id': remoteId,
        'user_id': userId,
        'type': type,
        'amount': amount,
        'category': category,
        'note': note,
        'date': date.toIso8601String(),
        'account': account,
        'payer': payer,
        'book_id': bookId,
        'to_account': toAccount,
        'tags': tags,
        'flag': flag,
        'created_at': createdAt.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };

  /// 从 Supabase JSON 恢复
  factory Transaction.fromRemoteJson(Map<String, dynamic> json) {
    final imagesStr = json['images'] as String?;
    return Transaction(
      remoteId: json['id'] as String,
      type: json['type'],
      amount: (json['amount'] as num).toDouble(),
      category: json['category'],
      note: json['note'] ?? '',
      date: DateTime.parse(json['date']),
      account: json['account'] ?? '默认',
      payer: json['payer'] ?? '',
      bookId: (json['book_id'] as num?)?.toInt() ?? 1,
      toAccount: json['to_account'] as String?,
      tags: json['tags'] ?? '',
      flag: json['flag'] ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.parse(json['date']),
      images: (imagesStr != null && imagesStr.isNotEmpty)
          ? imagesStr.split('|').where((s) => s.isNotEmpty).toList()
          : [],
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : DateTime.now(),
      syncStatus: 1,
    );
  }

  Transaction copyWith({
    int? id,
    String? type,
    double? amount,
    String? category,
    String? note,
    DateTime? date,
    String? account,
    String? payer,
    int? bookId,
    String? toAccount,
    String? tags,
    String? flag,
    List<String>? images,
    String? remoteId,
    DateTime? updatedAt,
    int? syncStatus,
  }) =>
      Transaction(
        id: id ?? this.id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        note: note ?? this.note,
        date: date ?? this.date,
        account: account ?? this.account,
        payer: payer ?? this.payer,
        bookId: bookId ?? this.bookId,
        toAccount: toAccount ?? this.toAccount,
        tags: tags ?? this.tags,
        flag: flag ?? this.flag,
        createdAt: createdAt,
        images: images ?? this.images,
        remoteId: remoteId ?? this.remoteId,
        updatedAt: updatedAt ?? this.updatedAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );
}

class AccountModel {
  final int? id;
  final String name;
  final String icon;
  final double balance;
  final String type;

  AccountModel({
    this.id,
    required this.name,
    this.icon = 'wallet',
    this.balance = 0.0,
    this.type = 'asset',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'balance': balance,
        'type': type,
      };

  factory AccountModel.fromMap(Map<String, dynamic> map) => AccountModel(
        id: map['id'],
        name: map['name'],
        icon: map['icon'] ?? 'wallet',
        balance: (map['balance'] ?? 0.0).toDouble(),
        type: map['type'] ?? 'asset',
      );
}

class Budget {
  final int? id;
  final double amount;
  final String month;

  Budget({this.id, required this.amount, required this.month});

  Map<String, dynamic> toMap() => {
        'id': id,
        'amount': amount,
        'month': month,
      };

  factory Budget.fromMap(Map<String, dynamic> map) => Budget(
        id: map['id'],
        amount: (map['amount'] ?? 0.0).toDouble(),
        month: map['month'],
      );
}
