import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/services/employee_card_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

final employeeCardViewModel = Provider((ref) {
  final model = EmployeeCardViewModel();
  ref.onDispose(model.dispose);
  return model;
});

class EmployeeCardViewModel {
  bool _disposed = false;
  final BehaviorSubject<List<EmployeeCard>?> employeeCard =
      BehaviorSubject.seeded(null);

  /// When the shown response left TUMonline, also for cached responses.
  final BehaviorSubject<DateTime?> lastFetched = BehaviorSubject.seeded(null);
  final BehaviorSubject<bool> isLoading = BehaviorSubject.seeded(false);

  void dispose() {
    _disposed = true;
    employeeCard.close();
    lastFetched.close();
    isLoading.close();
  }

  Future<void> fetch(bool forcedRefresh) async {
    if (_disposed) return;
    isLoading.add(true);
    try {
      final response = await EmployeeCardService.fetchEmployeeCard(
        forcedRefresh,
      );
      if (_disposed) return;
      // The fetch time first: listeners of the card read it.
      lastFetched.add(response.$1);
      employeeCard.add(response.$2);
    } catch (error, stack) {
      if (_disposed) return;
      employeeCard.addError(error, stack);
    }
    isLoading.add(false);
  }
}
