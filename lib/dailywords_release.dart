import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'flavor_config.dart';
import 'release_bridge.dart';
import 'event_logger.dart';

const dailyBuild = String.fromEnvironment('DAILYWORDS_BUILD');
const dailyTime = String.fromEnvironment('DAILYWORDS_TIME');
bool get hasDailyRelease =>
    kIsWeb &&
    activeFlavor.id == 'dailywords' &&
    RegExp(r'^[0-9a-f]{12}$').hasMatch(dailyBuild) &&
    DateTime.tryParse(dailyTime) != null;

enum ReleaseState { checking, current, available, failed, later }

class DailyRelease with WidgetsBindingObserver {
  final state = ValueNotifier(ReleaseState.checking);
  DateTime? last;
  bool pending = false;
  bool applying = false;
  String notice = '';
  Future<void> apply(BuildContext context) async {
    if (pending ||
        applying ||
        state.value != ReleaseState.available ||
        target == null) {
      return;
    }
    applying = true;
    final id = target!;
    state.value = ReleaseState.checking;
    try {
      await EventLogger().flushPendingUploads();
      bool ready() =>
          context.mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          EventLogger().safeToRestart &&
          target == id;
      final result = ready() ? await applyRelease(id, ready) : 'blocked';
      if (result == 'starting') return;
      notice = result == 'failed'
          ? 'Aktualisierung fehlgeschlagen. Bitte erneut prüfen.'
          : 'Aktualisierung nach Abschluss möglich. Weitere Fenster schließen und Synchronisierung abwarten.';
      state.value = ReleaseState.available;
    } catch (_) {
      state.value = ReleaseState.failed;
    } finally {
      applying = false;
    }
  }

  String? deferred;
  String? target;

  void start() {
    if (!hasDailyRelease) return;
    final verification = verifyRelease(dailyBuild);
    if (verification == 'installed') notice = 'Aktualisierung abgeschlossen.';
    if (verification == 'stale') {
      notice =
          'Die erwartete Version wurde nicht geladen. Bitte erneut prüfen.';
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  Future<void> check({bool manual = false}) async {
    final now = DateTime.now();
    if (!hasDailyRelease ||
        pending ||
        applying ||
        (!manual &&
            last != null &&
            now.difference(last!) < const Duration(minutes: 5))) {
      return;
    }
    if (manual) notice = '';
    pending = true;
    last = now;
    state.value = ReleaseState.checking;
    try {
      final uri = Uri.base.resolve('/dailywords-release.json').replace(
          queryParameters: {'check': now.microsecondsSinceEpoch.toString()});
      final response = await http.get(uri, headers: {
        'Cache-Control': 'no-cache'
      }).timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final id = data['build'];
      if (response.statusCode != 200 ||
          data['app'] != 'dailywords' ||
          id is! String ||
          !RegExp(r'^[0-9a-f]{12}$').hasMatch(id) ||
          DateTime.tryParse(data['time'] as String) == null) {
        throw const FormatException();
      }
      target = id;
      state.value = id == dailyBuild
          ? ReleaseState.current
          : !manual && id == deferred
              ? ReleaseState.later
              : ReleaseState.available;
    } catch (_) {
      state.value = ReleaseState.failed;
    } finally {
      pending = false;
    }
  }
}

final dailyRelease = DailyRelease();

class DailyReleaseMenu extends StatelessWidget {
  final bool atHome;
  const DailyReleaseMenu({super.key, this.atHome = false});
  @override
  Widget build(BuildContext context) {
    if (!hasDailyRelease) return const SizedBox.shrink();
    return ValueListenableBuilder<ReleaseState>(
        valueListenable: dailyRelease.state,
        builder: (context, state, _) {
          final date = DateTime.parse(dailyTime).toLocal();
          String two(int value) => value.toString().padLeft(2, '0');
          final message = switch (state) {
            ReleaseState.checking => 'Aktualisierungen werden geprüft …',
            ReleaseState.current => 'DailyWords ist aktuell.',
            ReleaseState.available => atHome
                ? 'Eine neue Version ist verfügbar.'
                : 'Aktualisierung nach Abschluss möglich.',
            ReleaseState.failed => 'Aktualisierung derzeit nicht prüfbar.',
            ReleaseState.later => 'Eine neue Version ist verfügbar.',
          };
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                Text(
                    'Version ${dailyBuild.substring(0, 7)} · ${two(date.day)}.${two(date.month)}.${date.year}, ${two(date.hour)}:${two(date.minute)}'),
                TextButton(
                    onPressed: state == ReleaseState.checking
                        ? null
                        : () => dailyRelease.check(manual: true),
                    child: const Text('Auf Aktualisierungen prüfen')),
                Text(message),
                if (dailyRelease.notice.isNotEmpty) Text(dailyRelease.notice),
                if (atHome && state == ReleaseState.available)
                  TextButton(
                      onPressed: () => dailyRelease.apply(context),
                      child: const Text('Jetzt aktualisieren')),
                if (state == ReleaseState.available)
                  TextButton(
                      onPressed: () {
                        dailyRelease.deferred = dailyRelease.target;
                        dailyRelease.state.value = ReleaseState.later;
                      },
                      child: const Text('Später')),
              ]);
        });
  }
}
