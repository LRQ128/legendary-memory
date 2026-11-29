import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// 情侣绑定服务（双账号共享记账）
///
/// 依赖云端表 couples + RPC join_couple（见 情侣同步_云端SQL.sql）
/// 绑定成功后，双方各自记账，另一端同步时能拉到对方的数据。
class CoupleService extends ChangeNotifier {
  final String _supabaseUrl;
  final String _anonKey;
  String? _userId;
  String? _accessToken;
  String? _email;

  Map<String, dynamic>? _couple; // 当前绑定关系
  bool _loading = false;
  String? _error;

  CoupleService(this._supabaseUrl, this._anonKey);

  Map<String, dynamic>? get couple => _couple;
  bool get loading => _loading;
  String? get error => _error;
  bool get isBound => _couple != null && _couple!['partner_id'] != null;

  /// 伴侣的 user_id（未绑定为 null）
  String? get partnerId {
    final c = _couple;
    if (c == null) return null;
    return c['partner_id'] as String?;
  }

  /// 伴侣邮箱/昵称展示
  String? get partnerLabel {
    final p = partnerId;
    if (p == null) return null;
    final c = _couple;
    if (c == null) return null;
    final isOwner = c['owner_id'] == _userId;
    final email = isOwner ? c['partner_email'] : c['owner_email'];
    return (email as String?)?.split('@').first;
  }

  void setAuth(String userId, String token, String? email) {
    _userId = userId;
    _accessToken = token;
    _email = email;
    _couple = null;
  }

  Map<String, String> get _headers => {
        'apikey': _anonKey,
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };

  /// 查询我的绑定关系
  Future<void> loadCouple() async {
    if (_userId == null) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await http.get(
        Uri.parse(
            '$_supabaseUrl/rest/v1/couples?or=(owner_id.eq.$_userId,partner_id.eq.$_userId)&select=*&limit=1'),
        headers: _headers,
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List;
        _couple = list.isEmpty ? null : list.first as Map<String, dynamic>;
      } else {
        _error = '查询绑定状态失败(${res.statusCode})';
      }
    } catch (e) {
      _error = '网络异常，请稍后重试';
    }
    _loading = false;
    notifyListeners();
  }

  /// 生成邀请码（创建绑定，等待对方加入）
  Future<String?> createInvite() async {
    if (_userId == null) return null;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      // 已有绑定则先返回已有邀请码
      if (_couple != null && _couple!['invite_code'] != null) {
        _loading = false;
        notifyListeners();
        return _couple!['invite_code'] as String;
      }
      final code = _randomCode();
      final res = await http.post(
        Uri.parse('$_supabaseUrl/rest/v1/couples'),
        headers: {..._headers, 'Prefer': 'return=representation'},
        body: jsonEncode({
          'invite_code': code,
          'owner_id': _userId,
          'owner_email': _email ?? '',
        }),
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 201) {
        final list = jsonDecode(res.body) as List;
        _couple = list.first as Map<String, dynamic>;
        _loading = false;
        notifyListeners();
        return code;
      }
      _error = res.statusCode == 404
          ? '云端还没建 couples 表，请先执行情侣同步 SQL'
          : '生成邀请码失败(${res.statusCode})';
    } catch (e) {
      _error = '网络异常，请稍后重试';
    }
    _loading = false;
    notifyListeners();
    return null;
  }

  /// 输入邀请码加入
  Future<bool> join(String code) async {
    if (_userId == null) return false;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await http.post(
        Uri.parse('$_supabaseUrl/rest/v1/rpc/join_couple'),
        headers: _headers,
        body: jsonEncode({
          'code': code.trim().toUpperCase(),
          'my_email': _email ?? '',
        }),
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final ok = data is Map && data['ok'] == true;
        if (ok) {
          await loadCouple();
          _loading = false;
          notifyListeners();
          return true;
        }
        _error = (data is Map ? data['msg'] : null)?.toString() ?? '邀请码无效';
      } else if (res.statusCode == 404) {
        _error = '云端还没建 join_couple 函数，请先执行情侣同步 SQL';
      } else {
        _error = '绑定失败(${res.statusCode})';
      }
    } catch (e) {
      _error = '网络异常，请稍后重试';
    }
    _loading = false;
    notifyListeners();
    return false;
  }

  /// 解除绑定（只有发起方 owner 可删）
  Future<bool> unbind() async {
    if (_userId == null || _couple == null) return false;
    _loading = true;
    notifyListeners();
    try {
      final id = _couple!['id'];
      final res = await http.delete(
        Uri.parse('$_supabaseUrl/rest/v1/couples?id=eq.$id'),
        headers: _headers,
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 204 || res.statusCode == 200) {
        _couple = null;
        _loading = false;
        notifyListeners();
        return true;
      }
      _error = '解除失败(${res.statusCode})';
    } catch (e) {
      _error = '网络异常，请稍后重试';
    }
    _loading = false;
    notifyListeners();
    return false;
  }

  String _randomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
