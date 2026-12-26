import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/overlay/domain/overlay_settings.dart';
import 'billing_client.dart';
import 'billing_controller.dart';
import 'billing_models.dart';
import 'premium_config.dart';

const businessProducts = {
  'surveycam_business_5',
  'surveycam_business_10',
  'surveycam_business_25',
  'surveycam_business_50'
};
List<BillingProduct> businessCatalog(List<BillingProduct> products) {
  final available = products
      .where((p) => p.offerToken?.isNotEmpty == true && !p.hasFreeTrial);
  final plans = <BillingProduct>[];
  for (final id in businessProducts) {
    final team = available.where((p) => p.id == id);
    for (final annual in [false, true]) {
      final period = team.where((p) =>
          p.basePlanId == (annual ? 'annual' : 'monthly') &&
          p.renewalPeriod == (annual ? 'P1Y' : 'P1M'));
      final base = period.where((p) => p.offerId == null).firstOrNull;
      if (base == null) continue;
      final promo = annual
          ? period
              .where((p) =>
                  p.offerId == 'business-first-year' &&
                  p.currencyCode == base.currencyCode &&
                  p.renewalPrice == base.renewalPrice &&
                  p.singleIntroPrice != null &&
                  p.singleIntroPrice != base.renewalPrice &&
                  (p.introDiscountPercent ?? 0) > 0 &&
                  p.introDiscountPercent! < 100)
              .firstOrNull
          : null;
      plans.add(promo ?? base);
    }
  }
  return plans;
}

typedef TeamData = Map<String, dynamic>;
final businessProvider = ChangeNotifierProvider<BusinessController>((ref) =>
    BusinessController(PremiumConfig.freeLaunchMode
        ? null
        : ref.watch(billingClientProvider)));

OverlaySettings teamSettings(
        OverlaySettings personal, TeamData team, String logo) =>
    personal.copyWith(
        template: StudioTemplate.parse(team['template']),
        studioCompany: true,
        studioTitle: team['company'],
        studioLogoPath: logo,
        teamLine: [team['project'], team['label']]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(' · '));

class BusinessController extends ChangeNotifier with WidgetsBindingObserver {
  BusinessController(this.store) {
    if (!configured) return;
    WidgetsBinding.instance.addObserver(this);
    _events = store!.purchaseStream.listen(_updates, onError: (Object _) {
      _endCheckout();
      message = 'Could not read Play purchases. Try Restore & refresh.';
      _notify();
    });
    unawaited(refresh());
  }
  String? _checkingOut;
  bool get checkoutOpen => _checkingOut != null;
  Timer? _checkoutTimer;

  void _endCheckout() {
    _checkingOut = null;
    _checkoutTimer?.cancel();
  }

  void _updates(List<StorePurchase> items) {
    final completed = items.any((p) =>
        businessProducts.contains(p.productId) &&
        (p.status == StorePurchaseStatus.purchased ||
            p.status == StorePurchaseStatus.restored));
    if (completed) {
      _endCheckout();
      unawaited(refresh(catalog: true));
      return;
    }
    if (!checkoutOpen) return;
    for (final item in items) {
      if (item.productId != _checkingOut && item.productId.isNotEmpty) continue;
      if (item.status == StorePurchaseStatus.pending &&
          item.productId == _checkingOut) {
        _checkoutTimer?.cancel();
        message =
            'Payment pending in Google Play. Check status before trying again.';
      } else if (item.status == StorePurchaseStatus.canceled ||
          item.status == StorePurchaseStatus.error) {
        _endCheckout();
        message = item.status == StorePurchaseStatus.canceled
            ? 'Purchase cancelled.'
            : 'Payment did not complete. Please try again.';
      }
      _notify();
    }
  }

  final BillingClient? store;
  bool get configured =>
      store?.isSupported == true &&
      !PremiumConfig.freeLaunchMode &&
      Uri.tryParse(PremiumConfig.verificationUrl)?.scheme == 'https';
  StreamSubscription<List<StorePurchase>>? _events;
  Timer? _expiry, _poll;
  StorePurchase? _receipt;
  TeamData? team;
  String? logo, message, invite;
  bool busy = false, _closed = false, _retry = false, linked = false;
  List<BillingProduct> plans = [];
  bool get active =>
      team != null &&
      DateTime.now().millisecondsSinceEpoch < (team!['expires'] as int);
  bool get assigned => linked && active && logo != null;
  void _notify() {
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _endCheckout();
    _events?.cancel();
    _expiry?.cancel();
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (linked || team != null || checkoutOpen) &&
        !busy) {
      if (checkoutOpen && _checkoutTimer?.isActive == true) return;
      unawaited(refresh(catalog: checkoutOpen));
    }
  }

  Future<File> get _session async {
    final root = await getApplicationSupportDirectory();
    final dir = await Directory('${root.parent.path}/no_backup')
        .create(recursive: true);
    return File('${dir.path}/surveycam_team');
  }

  Future<TeamData> _post(String action, TeamData data) async {
    final uri = Uri.parse(PremiumConfig.verificationUrl)
        .resolve('/v1/business/$action');
    if (!configured || !uri.isScheme('https')) throw StateError('Unavailable');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.postUrl(uri);
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(data));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final result = jsonDecode(await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 8))) as TeamData;
      if (res.statusCode != 200) {
        if (action == 'me' && res.statusCode == 403) await _forget();
        if ((action == 'me' || action == 'status') &&
            [403, 409].contains(res.statusCode)) {
          team = null;
          logo = null;
          _receipt = null;
        }
        throw StateError(result['error'] ?? 'Request failed');
      }
      return result;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _forget() async {
    final f = await _session;
    if (await f.exists()) await f.delete();
    linked = false;
    team = null;
    logo = null;
    _poll?.cancel();
    _expiry?.cancel();
  }

  Future<void> _accept(TeamData data) async {
    String? path;
    if (data['session'] != null) {
      final f = await _session;
      if (!await f.exists()) {
        await f.writeAsString(data['session'], flush: true);
      }
      linked = true;
      final bytes = base64Decode(data['logo']);
      path = '${f.parent.path}/team_${sha256.convert(bytes)}.png';
      final image = File(path);
      if (!await image.exists()) await image.writeAsBytes(bytes, flush: true);
    }
    if (_closed) return;
    logo = path;
    team = data;
    invite = data.remove('code') ?? invite;
    plans = [];
    _expiry?.cancel();
    _poll?.cancel();
    final remaining = DateTime.fromMillisecondsSinceEpoch(data['expires'])
        .difference(DateTime.now());
    if (remaining.isNegative) throw StateError('Check device date and time.');
    _expiry = Timer(remaining, () {
      _notify();
      if (!busy) unawaited(refresh());
    });
    if (linked) {
      _poll = Timer.periodic(const Duration(minutes: 10), (_) {
        if (!busy &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          unawaited(refresh());
        }
      });
    }
  }

  Future<void> _owner(StorePurchase p,
      [String action = 'status', TeamData args = const {}]) async {
    final data = await _post(action, {
      ...args,
      'purchaseToken': p.serverVerificationData,
      'productId': p.productId
    });
    if (p.pendingCompletePurchase && !identical(_receipt, p)) {
      await store!.completePurchase(p);
    }
    _receipt = p;
    await (await SharedPreferences.getInstance())
        .setBool('business_owner', true);
    await _accept(data);
  }

  Future<void> run(Future<void> Function() fn) async {
    if (busy || !configured) return;
    busy = true;
    message = null;
    _notify();
    try {
      await fn();
    } on StateError catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Could not connect. Try Restore when online.';
    } finally {
      busy = false;
      _notify();
      if (_retry && !_closed) {
        _retry = false;
        unawaited(refresh(catalog: true));
      }
    }
  }

  Future<void> refresh({bool catalog = false}) async {
    if (busy) {
      _retry |= catalog;
      return;
    }
    await run(() async {
      final f = await _session;
      linked = await f.exists();
      if (linked) {
        await _accept(await _post('me', {'session': await f.readAsString()}));
        return;
      }
      if (!catalog &&
          !(await SharedPreferences.getInstance())
              .containsKey('business_owner')) {
        return;
      }
      final receipts = await store!.restorePurchases();
      final p = receipts
          .where((p) => businessProducts.contains(p.productId))
          .firstOrNull;
      if (p != null) {
        if (p.status == StorePurchaseStatus.pending) {
          _checkingOut = p.productId;
          _checkoutTimer?.cancel();
          throw StateError(
              'Payment pending in Google Play. Check status before trying again.');
        }
        _endCheckout();
        if (p.status != StorePurchaseStatus.restored &&
            p.status != StorePurchaseStatus.purchased) {
          throw StateError('Payment pending in Google Play.');
        }
        await _owner(p);
        return;
      }
      if (checkoutOpen) {
        _endCheckout();
        message = 'No completed purchase found. Try again or restore.';
      }
      team = null;
      _receipt = null;
      if (catalog) {
        plans = businessCatalog(await store!.queryProducts(businessProducts));
        if (plans.isEmpty) {
          message =
              'Business plans are currently unavailable on this Play account.';
        }
      }
    });
  }

  Future<void> buy(BillingProduct plan) => run(() async {
        if (!plans.contains(plan) || active || linked || checkoutOpen) return;
        if ((await store!.restorePurchases())
            .any((p) => businessProducts.contains(p.productId))) {
          throw StateError('Restore your existing Business plan first.');
        }
        _checkingOut = plan.id;
        message = 'Opening Google Play checkout…';
        _checkoutTimer = Timer(const Duration(seconds: 90), () {
          if (!_closed && checkoutOpen) unawaited(refresh(catalog: true));
        });
        try {
          if (!await store!.purchase(plan)) {
            throw StateError('Checkout unavailable.');
          }
        } catch (_) {
          _endCheckout();
          rethrow;
        }
      });
  Future<void> admin(String action, TeamData data) => run(() async {
        invite = null;
        await _owner(_receipt!, action, data);
      });
  // Only advertise server-backed tools in builds targeting a migrated Worker.
  bool get advertiseReviews =>
      reviewTools || const bool.fromEnvironment('SURVEYCAM_TEAM_REVIEWS');
  bool get reviewTools => active && team?['reviewTools'] == 1;

  Future<TeamData> reviewRequest(String action,
      [TeamData args = const {}]) async {
    if (!reviewTools || busy) {
      throw StateError('Refresh your Business plan first.');
    }
    if (linked && (action == 'mine' || action == 'submit')) {
      final f = await _session;
      return _post(action, {...args, 'session': await f.readAsString()});
    }
    final receipt = _receipt;
    if (!linked &&
        receipt != null &&
        (action == 'inbox' || action == 'review')) {
      return _post(action, {
        ...args,
        'purchaseToken': receipt.serverVerificationData,
        'productId': receipt.productId
      });
    }
    throw StateError('Refresh your team access.');
  }

  Future<void> join(String code) => run(() async {
        if (active || linked || checkoutOpen) return;
        await _accept(await _post('join', {'code': code.trim()}));
      });
  Future<void> leave() => run(() async {
        final f = await _session;
        if (await f.exists()) {
          await _post('leave', {'session': await f.readAsString()});
        }
        await _forget();
      });
}
