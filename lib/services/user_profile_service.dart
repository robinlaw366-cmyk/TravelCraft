import 'package:flutter/foundation.dart';
import '../models/user_profile.dart';
import '../utils/cloudbase_client.dart';
import 'auth_service.dart';

/// 用户配置服务
///
/// 处理用户头像、昵称等配置的云端存储
class UserProfileService {
  static const String _modelName = 'UserProfile';
  static const String _envType = 'prod';

  static final UserProfileService _instance = UserProfileService._internal();
  factory UserProfileService() => _instance;
  UserProfileService._internal();

  /// 获取当前用户配置
  Future<UserProfile?> getProfile() async {
    final userId = AuthService().userId;

    if (userId == null) {
      return null;
    }

    try {
      final result = await cloudbase.request(
        'POST',
        '/v1/model/$_envType/$_modelName/list',
        body: {
          'filter': {
            'where': {
              'userId': {'\$eq': userId},
            },
          },
          'pageSize': 1,
        },
      );

      if (result != null && result['data'] != null) {
        final records = result['data']['records'] ?? [];
        if (records.isNotEmpty) {
          return _mapToProfile(records.first);
        }
      }

      // 如果没有配置，创建一个默认的
      return await _createDefaultProfile(userId);
    } catch (e) {
      if (kDebugMode) debugPrint('获取用户配置失败: $e');
      return null;
    }
  }

  /// 创建默认配置
  Future<UserProfile?> _createDefaultProfile(String userId) async {
    try {
      final now = DateTime.now();
      final result = await cloudbase.request(
        'POST',
        '/v1/model/$_envType/$_modelName/create',
        body: {
          'data': {
            'userId': userId,
            'avatarPresetId': 'explorer', // 默认探险家头像
          },
        },
      );

      if (result != null &&
          result['data'] != null &&
          result['data']['id'] != null) {
        return UserProfile(
          objectId: result['data']['id'],
          userId: userId,
          avatarPresetId: 'explorer',
          createdAt: now,
          updatedAt: now,
        );
      }

      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('创建默认用户配置失败: $e');
      return null;
    }
  }

  /// 更新用户配置
  Future<UserProfile?> updateProfile(UserProfile profile) async {
    if (profile.objectId == null) {
      return null;
    }

    try {
      final now = DateTime.now();
      final result = await cloudbase.request(
        'PUT',
        '/v1/model/$_envType/$_modelName/update',
        body: {
          'data': {
            'nickname': profile.nickname,
            'avatarUrl': profile.avatarUrl,
            'avatarPresetId': profile.avatarPresetId,
            'updatedAt': now.millisecondsSinceEpoch,
          },
          'filter': {
            'where': {
              '_id': {'\$eq': profile.objectId},
            },
          },
        },
      );

      if (result != null) {
        return profile.copyWith(updatedAt: now);
      }

      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('更新用户配置失败: $e');
      return null;
    }
  }

  /// 更新头像
  Future<bool> updateAvatar({
    String? avatarUrl,
    String? avatarPresetId,
  }) async {
    final profile = await getProfile();
    if (profile == null) {
      return false;
    }

    final updated = await updateProfile(profile.copyWith(
      avatarUrl: avatarUrl,
      avatarPresetId: avatarPresetId,
    ));

    return updated != null;
  }

  /// 将数据库文档转换为 UserProfile 对象
  UserProfile _mapToProfile(Map<String, dynamic> data) {
    return UserProfile(
      objectId: data['_id'] as String?,
      userId: data['userId'] as String? ?? '',
      nickname: data['nickname'] as String?,
      avatarUrl: data['avatarUrl'] as String?,
      avatarPresetId: data['avatarPresetId'] as String?,
      createdAt:
          data['createdAt'] != null ? _parseDate(data['createdAt']) : null,
      updatedAt:
          data['updatedAt'] != null ? _parseDate(data['updatedAt']) : null,
    );
  }

  DateTime _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return DateTime.now();
      }
    }
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return DateTime.now();
  }
}
