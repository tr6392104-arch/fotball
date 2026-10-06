import 'package:flutter_test/flutter_test.dart';
import 'package:footbal/football_api.dart';

void main() {
  test('Goal preserves scorer, side, stoppage time and penalty', () {
    final goal = MatchGoal.fromJson({
      'goalGetterName': 'Player',
      'matchMinute': 90,
      'extraMinute': 4,
      'isHome': true,
      'isPenalty': true,
    });
    expect(goal.scorer, 'Player');
    expect(goal.clock, '90+4′');
    expect(goal.home, isTrue);
    expect(goal.penalty, isTrue);
  });
  test('Missing scorer and minute remain explicitly unknown', () {
    final goal = MatchGoal.fromJson({'goalGetterName': '', 'isOwnGoal': true});
    expect(goal.scorer, 'Unknown scorer');
    expect(goal.clock, '—');
    expect(goal.ownGoal, isTrue);
  });
}
