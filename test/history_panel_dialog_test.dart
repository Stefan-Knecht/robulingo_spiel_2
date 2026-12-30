import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:robulingo_flutter/data/resume_state_service.dart';
import 'package:robulingo_flutter/data/supervisor_dashboard_service.dart';
import 'package:robulingo_flutter/data/supervisor_link_service.dart';
import 'package:robulingo_flutter/logic/history_hint_loader.dart';
import 'package:robulingo_flutter/ui/history_panel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('History panel dialog safety', () {
    testWidgets('renders on narrow width without RenderFlex overflow',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(318, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildHostApp(hintLoader: _FakeHintLoader()));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('open_history')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'closing panel during async hint load does not trigger teardown errors',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(318, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _buildHostApp(
          hintLoader: _FakeHintLoader(delay: const Duration(milliseconds: 60)),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('open_history')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      final hintIcon = find.byWidgetPredicate((widget) {
        if (widget is! Image) return false;
        final image = widget.image;
        return image is AssetImage &&
            image.assetName == 'assets/icons/Magnifying_glass.webp';
      });
      expect(hintIcon, findsOneWidget);
      await tester.ensureVisible(hintIcon);
      await tester.pumpAndSettle();
      await tester.tap(hintIcon);
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}

Widget _buildHostApp({required HistoryHintLoader hintLoader}) {
  final mockHttp = MockClient((_) async => http.Response('{}', 200));
  final resumeService = ResumeStateService(
    workerHost: 'example.com',
    apiPrefix: '/api',
    client: mockHttp,
  );
  final supervisorService = SupervisorLinkService(
    workerHost: 'example.com',
    apiPrefix: '/api',
    client: mockHttp,
  );
  final supervisorDashboardService = SupervisorDashboardService(
    workerHost: 'example.com',
    apiPrefix: '/api',
    client: mockHttp,
  );

  return MaterialApp(
    home: Builder(
      builder: (context) {
        return Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open_history'),
              onPressed: () {
                unawaited(
                  showHistoryPanel(
                    context: context,
                    userId: 'u1',
                    targetLang: 'en',
                    nativeLang: null,
                    resumeState: null,
                    resumeStateService: resumeService,
                    supervisorDashboardService: supervisorDashboardService,
                    supervisorLinkService: supervisorService,
                    hintLoader: hintLoader,
                    onApplyUserId: (_, __) async {},
                    onRemoveUserId: () async {},
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        );
      },
    ),
  );
}

class _FakeHintLoader extends HistoryHintLoader {
  _FakeHintLoader({this.delay = Duration.zero});

  final Duration delay;

  @override
  Future<String> loadHint(String lang) async {
    if (delay > Duration.zero) {
      await Future.delayed(delay);
    }
    return 'Hint text';
  }
}
