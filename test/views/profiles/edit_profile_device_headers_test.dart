import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/app_paths.dart';
import '../../helpers/test_profiles.dart';
import '../../widgets/edit_profile_focus_test.dart';

class _TestDeviceIdentity extends DeviceIdentity {
  @override
  Future<Map<String, String>> headers() async => const {
    hwidHeader: 'default-id',
    deviceOsHeader: 'Windows',
    deviceOsVersionHeader: '26H2',
    deviceModelHeader: 'Desktop',
  };
}

class _RecordingProfilesAction extends ProfilesAction {
  final updated = <Profile>[];
  final put = <Profile>[];

  @override
  Future<void> updateProfile(
    Profile profile, {
    bool showLoading = false,
  }) async {
    updated.add(profile);
  }

  @override
  void putProfile(Profile profile) {
    put.add(profile);
  }
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('edit_profile_device');
    await useAppPaths(tempDir);
  });

  tearDownAll(() {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Finder row() =>
      find.widgetWithText(FormRow, currentAppLocalizations.sendDeviceHeaders);

  bool switchedOn(WidgetTester tester) => tester
      .widget<Switch>(find.descendant(of: row(), matching: find.byType(Switch)))
      .value;

  testWidgets('a subscription shows the switch the way the profile has it', (
    tester,
  ) async {
    final profile = Profile.normal(
      label: 'test',
      url: 'https://example.com/sub',
      sendDeviceHeaders: false,
    );
    await pumpEditProfile(
      tester,
      profile: profile,
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
      ],
    );

    expect(row(), findsOneWidget);
    expect(switchedOn(tester), isFalse);
  });

  testWidgets('a local file has no device id to send', (tester) async {
    final profile = Profile.normal(label: 'local');
    await pumpEditProfile(
      tester,
      profile: profile,
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
      ],
    );

    expect(row(), findsNothing);
  });

  testWidgets('clearing an override is a draft until Edit is saved', (
    tester,
  ) async {
    final original = deviceIdentity;
    addTearDown(() => deviceIdentity = original);
    deviceIdentity = _TestDeviceIdentity();
    final profile =
        Profile.normal(label: 'test', url: 'https://example.com/sub').copyWith(
          profileIdentity: const ProfileIdentity(
            hwid: 'custom',
            deviceOs: 'Linux',
          ),
        );
    final action = _RecordingProfilesAction();
    await pumpEditProfile(
      tester,
      profile: profile,
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
        profilesActionProvider.overrideWith(() => action),
      ],
    );
    final entry = find.text(currentAppLocalizations.profileIdentity);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    Finder field(String title) => find.descendant(
      of: find.widgetWithText(FormRow, title),
      matching: find.byType(EditableText),
    );
    final l10n = currentAppLocalizations;
    final hwid = field(l10n.profileIdentityHwid);
    final version = field(l10n.profileIdentityOsVersion);
    expect(find.text(l10n.reset), findsNothing);
    expect(tester.widget<EditableText>(version).controller.text, '26H2');
    expect(tester.widget<EditableText>(hwid).controller.text, 'custom');
    await tester.enterText(hwid, '');
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(hwid).controller.text, isEmpty);
    expect(
      find.descendant(
        of: find.widgetWithText(FormRow, l10n.profileIdentityHwid),
        matching: find.text(l10n.optional),
      ),
      findsOneWidget,
    );
    await tester.tap(version);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(hwid).controller.text, 'default-id');
    await tester.enterText(hwid, 'temporary');
    await tester.enterText(hwid, '');
    await tester.tap(find.byTooltip(currentAppLocalizations.save));
    await tester.pumpAndSettle();
    expect(action.updated, isEmpty);
    expect(action.put, isEmpty);
    await tester.tap(find.byTooltip(currentAppLocalizations.save));
    await tester.pump(commonDuration);
    await tester.pumpAndSettle();
    expect(
      action.updated.single.profileIdentity,
      const ProfileIdentity(deviceOs: 'Linux'),
    );
  });

  testWidgets('turning it off saves the profile and fetches it again', (
    tester,
  ) async {
    final profile = Profile.normal(
      label: 'test',
      url: 'https://example.com/sub',
    );
    final action = _RecordingProfilesAction();
    await pumpEditProfile(
      tester,
      profile: profile,
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
        profilesActionProvider.overrideWith(() => action),
      ],
    );
    expect(switchedOn(tester), isTrue);

    await tester.tap(row());
    await tester.pump();
    expect(switchedOn(tester), isFalse);

    await tester.tap(find.byTooltip(currentAppLocalizations.save));
    await tester.pump(commonDuration);
    await tester.pumpAndSettle();

    expect(action.put, isEmpty);
    expect(action.updated, hasLength(1));
    expect(action.updated.single.sendDeviceHeaders, isFalse);
  });
}
