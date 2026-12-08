import 'package:flutter/material.dart';

import '../services/pos_store.dart';
import '../theme/app_theme.dart';

class SolewhatScreen extends StatefulWidget {
  final PosStore store;
  const SolewhatScreen({super.key, required this.store});

  @override
  State<SolewhatScreen> createState() => _SolewhatScreenState();
}

class _SolewhatScreenState extends State<SolewhatScreen> {
  late final TextEditingController _sessionCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _reviewCtrl;
  late final TextEditingController _testPhoneCtrl;
  late bool _waEnabled;
  bool _hideApiKey = true;
  bool _saving = false;
  bool _testing = false;
  String? _statusMsg;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    final sh = widget.store.shop;
    _sessionCtrl = TextEditingController(text: sh?.waSessionId ?? '');
    _keyCtrl = TextEditingController(text: sh?.waApiKey ?? '');
    _reviewCtrl = TextEditingController(text: sh?.googleReviewLink ?? '');
    _testPhoneCtrl = TextEditingController(text: sh?.phone ?? '');
    _waEnabled = sh?.waEnabled ?? false;
  }

  @override
  void dispose() {
    _sessionCtrl.dispose();
    _keyCtrl.dispose();
    _reviewCtrl.dispose();
    _testPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveOnly() async {
    setState(() {
      _saving = true;
      _statusMsg = null;
    });
    final err = await widget.store.saveSolewhatSettings(
      waEnabled: _waEnabled,
      sessionId: _sessionCtrl.text,
      apiKey: _keyCtrl.text,
      googleReviewLink: _reviewCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _statusOk = err == null;
      _statusMsg = err ?? 'Solewhat AI settings saved!';
    });
  }

  Future<void> _saveAndTest() async {
    setState(() {
      _testing = true;
      _statusMsg = null;
    });
    final saveErr = await widget.store.saveSolewhatSettings(
      waEnabled: _waEnabled,
      sessionId: _sessionCtrl.text,
      apiKey: _keyCtrl.text,
      googleReviewLink: _reviewCtrl.text,
    );
    if (saveErr != null) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusOk = false;
        _statusMsg = saveErr;
      });
      return;
    }

    final shopName = widget.store.shop?.name ?? 'Shop POS';
    final review = _reviewCtrl.text.trim();
    final testMsg =
        'Salam! ✅ $shopName Solewhat AI WhatsApp is now connected.'
        '${review.isNotEmpty ? "\n\nReview Link: $review" : ""}';

    final sendErr = await widget.store.sendWhatsAppMessage(
      to: _testPhoneCtrl.text,
      text: testMsg,
      overrideSessionId: _sessionCtrl.text,
      overrideApiKey: _keyCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _testing = false;
      _statusOk = sendErr == null;
      _statusMsg = sendErr ?? 'Connected! Test message sent to ${_testPhoneCtrl.text}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Solewhat AI · WhatsApp')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Solewhat AI WhatsApp Automation',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.onSecondaryContainer),
                ),
                SizedBox(height: 4),
                Text(
                  'Enter your own Session ID and API Key below. When enabled, confirmed delivery/menu orders automatically receive a WhatsApp confirmation & Google Review link.',
                  style: TextStyle(fontSize: 12, color: AppColors.onSecondaryContainer),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enable WhatsApp Auto-Message', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Auto-send confirmation + review link after order confirm'),
            value: _waEnabled,
            activeTrackColor: AppColors.primary,
            onChanged: (v) => setState(() => _waEnabled = v),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _sessionCtrl,
            decoration: const InputDecoration(
              labelText: 'Solewhat Session ID',
              hintText: 'Enter your session ID (e.g. gofhw)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _keyCtrl,
            obscureText: _hideApiKey,
            decoration: InputDecoration(
              labelText: 'Solewhat API Key (x-api-key)',
              hintText: 'Enter your x-api-key',
              suffixIcon: IconButton(
                icon: Icon(_hideApiKey ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hideApiKey = !_hideApiKey),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reviewCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Google Review Link (Food Review)',
              hintText: 'https://g.page/r/.../review',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _testPhoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Test WhatsApp Number (for connection test)',
              hintText: '923001234567 or 03001234567',
            ),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _statusOk ? AppColors.successContainer : AppColors.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _statusMsg!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _statusOk ? AppColors.onSuccessContainer : AppColors.onErrorContainer,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: (_saving || _testing) ? null : _saveOnly,
                  child: Text(_saving ? 'Saving...' : 'Save Settings'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: (_saving || _testing) ? null : _saveAndTest,
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: Text(_testing ? 'Sending...' : 'Save & Test Send'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
