import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/iap_service.dart';
import 'common.dart';

const privacyPolicyUrl = 'https://chazric.github.io/Clinicbridge/privacy.html';
const termsOfUseUrl = 'https://chazric.github.io/Clinicbridge/terms.html';
const manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final iap = Services.of(context).iap;
      if (!iap.available && !iap.loading) {
        iap.initialize();
      }
    });
  }

  Future<void> _openPiccDiscount() async {
    final svc = Services.of(context);
    final plan = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose a ClinicBridge PICC plan'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'monthly'), child: const Text('Monthly')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'annual'), child: const Text('Annual')),
        ],
      ),
    );
    if (plan == null || !mounted) return;
    await guarded(context, () async {
      final active = await svc.iap.syncSubscription();
      final link = await svc.state.piccDiscountLink(plan: plan, transaction: active?.proof);
      await launchUrl(link, mode: LaunchMode.externalApplication);
    });
  }

  @override
  Widget build(BuildContext context) {
    final svc = Services.of(context);
    final s = svc.state;
    final iap = svc.iap;
    return ListenableBuilder(
      listenable: Listenable.merge([s, iap]),
      builder: (context, _) {
        final monthly = iap.productById(clinicBridgeProMonthlyId);
        final annual = iap.productById(clinicBridgeProAnnualId);
        final monthlyPrice = monthly?.price ?? r'$49.00';
        final annualPrice = annual?.price ?? r'$490.00';
        final hasKey = s.settings.licenceKey.isNotEmpty;

        return Scaffold(
          appBar: AppBar(title: const Text('ClinicBridge Pro')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: brandNavy,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ClinicBridge Pro',
                        style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Unlock real-patient encounters, 22-language on-device medical interpreter, '
                        'Clinical Truth Ledger, and safe SBAR / I-PASS handoffs.',
                        style: TextStyle(color: Colors.white70, fontSize: 13.5),
                      ),
                      if (s.licensed) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: brandTeal,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s.hasAppleSubscription
                                ? 'Active App Store Subscription (${s.settings.appleSubscriptionProductId == clinicBridgeProAnnualId ? 'Annual' : 'Monthly'})'
                                : 'Active Clinic Licence',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (iap.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Card(
                    color: Colors.red.shade50,
                    child: ListTile(
                      leading: Icon(Icons.error_outline, color: Colors.red.shade700),
                      title: Text(iap.errorMessage!, style: TextStyle(color: Colors.red.shade900, fontSize: 13)),
                    ),
                  ),
                ),
              if (iap.statusMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Card(
                    color: Colors.teal.shade50,
                    child: ListTile(
                      leading: const Icon(Icons.check_circle_outline, color: brandTeal),
                      title: Text(iap.statusMessage!, style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _PlanCard(
                title: 'Pro Monthly',
                priceLine: '$monthlyPrice / month',
                trialNote: '14-day free trial, then $monthlyPrice/month',
                active: s.settings.appleSubscriptionActive &&
                    s.settings.appleSubscriptionProductId == clinicBridgeProMonthlyId,
                busy: iap.purchasePending || iap.loading,
                onTap: () => iap.buy(clinicBridgeProMonthlyId),
              ),
              const SizedBox(height: 8),
              _PlanCard(
                title: 'Pro Annual',
                badge: 'SAVE 17%',
                priceLine: '$annualPrice / year',
                trialNote: '14-day free trial, then $annualPrice/year',
                active: s.settings.appleSubscriptionActive &&
                    s.settings.appleSubscriptionProductId == clinicBridgeProAnnualId,
                busy: iap.purchasePending || iap.loading,
                onTap: () => iap.buy(clinicBridgeProAnnualId),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: iap.purchasePending ? null : () => iap.restorePurchases(),
                    icon: const Icon(Icons.restore),
                    label: const Text('Restore Purchases'),
                  ),
                  if (s.hasAppleSubscription) ...[
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse(manageSubscriptionsUrl), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: const Text('Manage'),
                    ),
                  ],
                ],
              ),
              if (s.licensed && defaultTargetPlatform == TargetPlatform.iOS)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_offer_outlined, color: brandTeal),
                    title: const Text('Get ClinicBridge PICC for 30% off'),
                    subtitle: const Text('A separate app. We verify your subscription, then Apple applies the discount.'),
                    onTap: _openPiccDiscount,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Payment will be charged to your Apple Account at confirmation of purchase after the 14-day free trial. '
                'Subscriptions automatically renew unless canceled at least 24 hours before the end of the current period. '
                'Manage or cancel anytime in App Store Account Settings.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                children: [
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse(privacyPolicyUrl), mode: LaunchMode.externalApplication),
                    child: const Text('Privacy Policy'),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse(termsOfUseUrl), mode: LaunchMode.externalApplication),
                    child: const Text('Terms of Use (EULA)'),
                  ),
                ],
              ),
              const Divider(height: 32),
              Text(
                'Clinic / Enterprise Licence Key',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.key),
                title: Text(hasKey ? 'Change clinic licence key' : 'Enter clinic licence key'),
                subtitle: Text(
                  hasKey ? 'Key: ${s.settings.licenceKey}' : 'Provided by your clinic administrator (CB-XXXX-XXXX-XXXX-XXXX).',
                ),
                onTap: () async {
                  final key = await promptText(context, 'Clinic licence key', hint: 'CB-XXXX-XXXX-XXXX-XXXX');
                  if (key == null || !context.mounted) return;
                  await guarded(context, () => s.activateLicence(key), success: 'Licence activated on this device.');
                },
              ),
              if (hasKey) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.refresh),
                  title: const Text('Refresh clinic licence'),
                  onTap: () => guarded(context, () => s.refreshLicence(), success: 'Licence refreshed.'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.phonelink_erase),
                  title: const Text('Remove clinic licence from this device'),
                  onTap: () => guarded(context, () => s.removeLicence(), success: 'Licence removed.'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.priceLine,
    required this.trialNote,
    required this.active,
    required this.busy,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String priceLine;
  final String trialNote;
  final bool active;
  final bool busy;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: active ? brandTeal : Colors.grey.shade300, width: active ? 2 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                if (badge != null) ...[
                  const SizedBox(width: 8),
                  Pill(badge!, color: brandTeal),
                ],
                const Spacer(),
                Text(priceLine, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: brandNavy)),
              ],
            ),
            const SizedBox(height: 4),
            Text(trialNote, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: active || busy ? null : onTap,
                child: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(active ? 'Current Plan' : 'Start 14-Day Free Trial'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
