import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_sheet.dart';
import 'package:daily_hub/features/settings/state/sync_controller.dart';
import 'package:daily_hub/services/s3/s3_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> showS3ConfigSheet(BuildContext context) {
  return showHubSheet<void>(
    context: context,
    title: '配置 S3 云端同步',
    child: const _S3ConfigSheetBody(),
  );
}

class _S3ConfigSheetBody extends StatefulWidget {
  const _S3ConfigSheetBody();

  @override
  State<_S3ConfigSheetBody> createState() => _S3ConfigSheetBodyState();
}

class _S3ConfigSheetBodyState extends State<_S3ConfigSheetBody> {
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _regionCtrl;
  late final TextEditingController _bucketCtrl;
  late final TextEditingController _accessKeyCtrl;
  late final TextEditingController _secretKeyCtrl;
  late final TextEditingController _prefixCtrl;
  late bool _autoSyncOnStart;
  late int _intervalMinutes;
  bool _testing = false;
  String? _statusMsg;
  bool _statusError = false;

  static const _intervalOptions = [
    (0, '关闭'),
    (15, '15 分钟'),
    (30, '30 分钟'),
    (60, '1 小时'),
    (360, '6 小时'),
  ];

  @override
  void initState() {
    super.initState();
    final cfg = context.read<SyncController>().config;
    _endpointCtrl = TextEditingController(text: cfg.endpoint);
    _regionCtrl = TextEditingController(text: cfg.region);
    _bucketCtrl = TextEditingController(text: cfg.bucket);
    _accessKeyCtrl = TextEditingController(text: cfg.accessKeyId);
    _secretKeyCtrl = TextEditingController(text: cfg.secretAccessKey);
    _prefixCtrl = TextEditingController(text: cfg.prefix);
    _autoSyncOnStart = cfg.autoSyncOnStart;
    _intervalMinutes = cfg.syncIntervalMinutes;
  }

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _regionCtrl.dispose();
    _bucketCtrl.dispose();
    _accessKeyCtrl.dispose();
    _secretKeyCtrl.dispose();
    _prefixCtrl.dispose();
    super.dispose();
  }

  S3Config _buildCandidate() => S3Config(
        endpoint: _endpointCtrl.text.trim(),
        region: _regionCtrl.text.trim().isEmpty ? 'auto' : _regionCtrl.text.trim(),
        bucket: _bucketCtrl.text.trim(),
        accessKeyId: _accessKeyCtrl.text.trim(),
        secretAccessKey: _secretKeyCtrl.text.trim(),
        prefix: _prefixCtrl.text.trim().isEmpty ? 'daily_hub/' : _prefixCtrl.text.trim(),
        autoSyncOnStart: _autoSyncOnStart,
        syncIntervalMinutes: _intervalMinutes,
      );

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _statusMsg = null;
    });
    final err = await context.read<SyncController>().testConnection(_buildCandidate());
    if (!mounted) return;
    setState(() {
      _testing = false;
      _statusError = err != null;
      _statusMsg = err ?? '连接成功！可以保存配置并同步';
    });
  }

  Future<void> _save() async {
    final candidate = _buildCandidate();
    final anyFilled = candidate.endpoint.isNotEmpty ||
        candidate.bucket.isNotEmpty ||
        candidate.accessKeyId.isNotEmpty ||
        candidate.secretAccessKey.isNotEmpty;
    if (anyFilled && !candidate.hasValidEndpoint) {
      setState(() {
        _statusError = true;
        _statusMsg = 'Endpoint 必须以 http:// 或 https:// 开头';
      });
      return;
    }
    if (anyFilled && !candidate.isConfigured) {
      setState(() {
        _statusError = true;
        _statusMsg = '请完整填写 Endpoint、Bucket、Access Key 与 Secret Key';
      });
      return;
    }
    await context.read<SyncController>().saveConfig(candidate);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _endpointCtrl,
          decoration: const InputDecoration(
            labelText: 'Endpoint URL',
            hintText: 'https://<account>.r2.cloudflarestorage.com',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _bucketCtrl,
                decoration: const InputDecoration(labelText: 'Bucket'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _regionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Region',
                  hintText: 'auto / us-east-1',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _accessKeyCtrl,
          decoration: const InputDecoration(labelText: 'Access Key ID'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _secretKeyCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Secret Access Key'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _prefixCtrl,
          decoration: const InputDecoration(
            labelText: '路径前缀',
            hintText: 'daily_hub/',
          ),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('启动时自动同步一次', style: TextStyle(fontSize: 14)),
          value: _autoSyncOnStart,
          onChanged: (v) => setState(() => _autoSyncOnStart = v),
        ),
        const SizedBox(height: 6),
        Text(
          '定时自动同步间隔',
          style: TextStyle(fontSize: 12.5, color: tokens.muted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (mins, label) in _intervalOptions)
              ChoiceChip(
                label: Text(label),
                selected: _intervalMinutes == mins,
                onSelected: (_) => setState(() => _intervalMinutes = mins),
              ),
          ],
        ),
        if (_statusMsg != null) ...[
          const SizedBox(height: 12),
          Text(
            _statusMsg!,
            style: TextStyle(
              fontSize: 12.5,
              color: _statusError ? tokens.danger : tokens.success,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: HubButton(
                label: _testing ? '测试中…' : '测试连接',
                secondary: true,
                onPressed: _testing ? null : _test,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HubButton(label: '保存配置', onPressed: _save),
            ),
          ],
        ),
      ],
    );
  }
}
