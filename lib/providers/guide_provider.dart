import 'package:flutter/foundation.dart';
import '../models/guide.dart';
import '../models/card_item.dart';
import '../services/guide_service.dart';
import '../services/card_service.dart';

class GuideProvider extends ChangeNotifier {
  final GuideService _guideService = GuideService();
  final CardService _cardService = CardService();

  List<Guide> _guides = [];
  Guide? _currentGuide;
  List<CardItem> _currentCards = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _currentPage = 0;
  String? _errorMessage;

  List<Guide> get guides => _guides;
  Guide? get currentGuide => _currentGuide;
  List<CardItem> get currentCards => _currentCards;
  bool get isLoading => _isLoading;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;

  Future<void> loadGuides({bool refresh = false}) async {
    if (_isLoading) return;

    if (refresh) {
      _currentPage = 0;
      _hasMore = true;
      _guides = [];
    }

    _isLoading = true;
    notifyListeners();

    final newGuides = await _guideService.getMyGuides(
      skip: _currentPage * 20,
    );

    if (newGuides.length < 20) {
      _hasMore = false;
    }

    _guides = [..._guides, ...newGuides];
    _currentPage++;

    _isLoading = false;
    notifyListeners();
  }

  /// 加载攻略详情 - 并行加载攻略和卡片
  Future<void> loadGuideDetail(String guideId) async {
    _isLoading = true;
    notifyListeners();

    // 并行加载攻略和卡片
    final results = await Future.wait([
      _guideService.getGuideById(guideId),
      _cardService.getCardsByGuideId(guideId),
    ]);

    _currentGuide = results[0] as Guide?;
    _currentCards = results[1] as List<CardItem>;

    _isLoading = false;
    notifyListeners();
  }

  Future<Guide?> createGuide(Guide guide) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final newGuide = await _guideService.createGuide(guide);

    _isLoading = false;

    if (newGuide != null) {
      _guides.insert(0, newGuide);
      _currentGuide = newGuide;
      notifyListeners();
      return newGuide;
    } else {
      _errorMessage = '保存失败，请重试';
      notifyListeners();
      return null;
    }
  }

  Future<bool> updateGuide(Guide guide) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final updatedGuide = await _guideService.updateGuide(guide);

    _isLoading = false;

    if (updatedGuide != null) {
      _currentGuide = updatedGuide;
      final index = _guides.indexWhere((g) => g.objectId == guide.objectId);
      if (index != -1) {
        _guides[index] = updatedGuide;
      }
      notifyListeners();
      return true;
    } else {
      _errorMessage = '保存失败，请重试';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteGuide(String guideId) async {
    final success = await _guideService.deleteGuide(guideId);

    if (success) {
      _guides.removeWhere((g) => g.objectId == guideId);
      await _cardService.deleteCardsByGuideId(guideId);
      notifyListeners();
      return true;
    }

    return false;
  }

  Future<bool> addCard(CardItem card) async {
    final newCard = await _cardService.createCard(card);

    if (newCard != null) {
      _currentCards.add(newCard);
      // 新增卡片后清理交通数据（可能需要清空最后一个节点的交通）
      await _cleanupTransportData();
      notifyListeners();
      return true;
    }

    return false;
  }

  Future<bool> updateCard(CardItem card) async {
    // 乐观更新：先更新本地数据
    final index = _currentCards.indexWhere((c) => c.objectId == card.objectId);
    CardItem? oldCard;
    if (index != -1) {
      oldCard = _currentCards[index];
      _currentCards[index] = card;
      notifyListeners();
    }

    // 同步到服务器
    final updatedCard = await _cardService.updateCard(card);

    if (updatedCard != null) {
      // 服务器更新成功，使用服务器返回的数据
      if (index != -1) {
        _currentCards[index] = updatedCard;
        // 如果日期或时间变化，可能影响排序，需要清理交通数据
        if (oldCard != null &&
            (oldCard.travelDate != card.travelDate || oldCard.time != card.time)) {
          await _cleanupTransportData();
        }
        notifyListeners();
      }
      return true;
    } else {
      // 服务器更新失败，回滚本地数据
      if (index != -1 && oldCard != null) {
        _currentCards[index] = oldCard;
        notifyListeners();
      }
      return false;
    }
  }

  Future<bool> deleteCard(String cardId) async {
    // 先找到要删除的卡片（用于后续交通清理）
    final deletedCard = _currentCards.firstWhere(
      (c) => c.objectId == cardId,
      orElse: () => _currentCards.first,
    );

    final success = await _cardService.deleteCard(cardId);

    if (success) {
      _currentCards.removeWhere((c) => c.objectId == cardId);
      // 删除卡片后清理交通数据
      await _cleanupTransportData();
      notifyListeners();
      return true;
    }

    return false;
  }

  /// 批量删除卡片
  Future<bool> deleteCards(List<String> cardIds) async {
    if (cardIds.isEmpty) return true;

    final success = await _cardService.deleteCards(cardIds);

    if (success) {
      _currentCards.removeWhere((c) => c.objectId != null && cardIds.contains(c.objectId));
      notifyListeners();
      return true;
    }

    return false;
  }

  /// 批量更新卡片
  Future<bool> updateCards(List<CardItem> cards) async {
    if (cards.isEmpty) return true;

    final success = await _cardService.updateCards(cards);

    if (success) {
      for (final updatedCard in cards) {
        final index = _currentCards.indexWhere((c) => c.objectId == updatedCard.objectId);
        if (index != -1) {
          _currentCards[index] = updatedCard;
        }
      }
      notifyListeners();
      return true;
    }

    return false;
  }

  /// 批量创建卡片
  Future<bool> createCards(List<CardItem> cards) async {
    if (cards.isEmpty) return true;

    final createdCards = await _cardService.createCards(cards);

    if (createdCards.isNotEmpty) {
      _currentCards.addAll(createdCards);
      notifyListeners();
      return true;
    }

    return false;
  }

  void clearCurrentGuide() {
    _currentGuide = null;
    _currentCards = [];
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// 处理节点移动时的交通数据
  /// 当卡片顺序变化时，需要检查并调整交通数据
  ///
  /// 规则：
  /// 1. 最后一个节点的 nextTransport 必须为 null
  /// 2. 当节点位置变化时，前一个节点的交通可能需要更新
  Future<void> _cleanupTransportData() async {
    if (_currentCards.isEmpty) return;

    // 按日期+时间排序
    final sortedCards = List<CardItem>.from(_currentCards)
      ..sort((a, b) {
        final dateCompare = a.travelDate.compareTo(b.travelDate);
        if (dateCompare != 0) return dateCompare;
        return (a.time ?? '').compareTo(b.time ?? '');
      });

    final cardsToUpdate = <CardItem>[];

    // 检查最后一个节点，如果它有交通数据则清空
    final lastCard = sortedCards.last;
    if (lastCard.nextTransport != null) {
      final updatedCard = lastCard.copyWith(clearNextTransport: true);
      cardsToUpdate.add(updatedCard);
      // 更新本地数据
      final index = _currentCards.indexWhere((c) => c.objectId == lastCard.objectId);
      if (index != -1) {
        _currentCards[index] = updatedCard;
      }
    }

    // 批量更新到服务器
    if (cardsToUpdate.isNotEmpty) {
      await _cardService.updateCards(cardsToUpdate);
      notifyListeners();
    }
  }
}