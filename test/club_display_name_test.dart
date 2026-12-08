import 'package:campus_activities/models/club.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('club display name replaces underscores and capitalizes each word', () {
    const club = ClubRecruitment(
      id: 'club-001',
      name: 'rOBOTICS_clUB',
      category: 'Technology',
      description: 'Build together.',
      advisor: 'Professor Lee',
      members: 12,
      capacity: 50,
      paletteIndex: 0,
    );

    expect(club.displayName, 'Robotics Club');
    expect(club.name, 'rOBOTICS_clUB');
  });

  test('club display name normalizes repeated spaces and underscores', () {
    const club = ClubRecruitment(
      id: 'club-002',
      name: '  international__student   society ',
      category: 'Culture',
      description: 'Connect students.',
      advisor: 'Professor Chen',
      members: 20,
      capacity: 60,
      paletteIndex: 1,
    );

    expect(club.displayName, 'International Student Society');
  });
}
