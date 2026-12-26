import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/sync/state/sync_controller.dart';
import 'package:streak/services/s3/s3_config.dart';

Future<void> showS3ConfigSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _S3ConfigSheet(),
  );
}

class _S3ConfigSheet extends StatefulWidget {
  const _S3ConfigSheet();

  @override
  State<_S3ConfigSheet> createState() => _S3ConfigSheetState();
}

class _S3ConfigSheetState extends State<_S3ConfigSheet> {
  static const _cosRegions = [
    ('ap-shanghai', '上海'),
    ('ap-guangzhou', '广州'),
    ('ap-beijing', '北京'),
    ('ap-chengdu', '成都'),
    ('ap-hongkong', '香港'),
  ];
  static const _periodicOptions = [
    (0, '关闭'),
    (15, '15 分钟'),
    (30, '30 分钟'),
    (60, '60 分钟'),
  ];

  late final TextEditingController _bucket;
  late final TextEditingController _region;
  late final TextEditingController _endpoint;
  late final TextEditingController _accessKey;
  late final TextEditingController _secretKey;
  late final TextEditingController _prefix;

  late bool _isTencentPreset;
  late bool _pathStyle;
  late bool _syncOnStart;
  late bool _autoSyncOnChange;
  late int _periodicMinutes;
  bool _obscureSecret = true;
  bool _testing = false;
  bool? _testResult;

  @override
  void initState() {
    super.initState();
    final current = context.read<SyncController>().config;
    _bucket = TextEditingController(text: current.bucket);
    _region = TextEditingController(
      text: current.region.isEmpty ? 'ap-shanghai' : current.region,
    );
    _endpoint = TextEditingController(text: current.endpoint);
    _accessKey = TextEditingController(text: current.accessKeyId);
    _secretKey = TextEditingController(text: current.secretAccessKey);
    _prefix = TextEditingController(
      text: current.prefix.isEmpty ? 'dailyhub' : current.prefix,
    );
    _pathStyle = current.pathStyle;
    _syncOnStart = current.syncOnStart;
    _autoSyncOnChange = current.autoSyncOnChange;
    _periodicMinutes = current.periodicMinutes;
    _isTencentPreset = current.endpoint.isEmpty ||
        current.endpoint.contains('.myqcloud.com');
  }

  @override
  void dispose() {
    _bucket.dispose();
    _region.dispose();
    _endpoint.dispose();
    _accessKey.dispose();
    _secretKey.dispose();
    _prefix.dispose();
    super.dispose();
  }

  void _syncTencentEndpoint() {
    if (!_isTencentPreset) return;
    final b = _bucket.text.trim();
    final r = _region.text.trim().isEmpty ? 'ap-shanghai' : _region.text.trim();
    if (b.isEmpty) {
      _endpoint.text = '';
      return;
    }
    _endpoint.text = S3Config.tencentCosEndpoint(bucket: b, region: r);
  }

  S3Config _buildCandidate() {
    final bucket = _bucket.text.trim();
    final region = _region.text.trim().isEmpty ? 'ap-shanghai' : _region.text.trim();
    var endpoint = _endpoint.text.trim();
    if (_isTencentPreset && endpoint.isEmpty && bucket.isNotEmpty) {
      endpoint = S3Config.tencentCosEndpoint(bucket: bucket, region: region);
    }
    return S3Config(
      endpoint: endpoint,
      bucket: bucket,
      region: region,
      accessKeyId: _accessKey.text.trim(),
      secretAccessKey: _secretKey.text.trim(),
      prefix: _prefix.text.trim().isEmpty ? 'dailyhub' : _prefix.text.trim(),
      pathStyle: _isTencentPreset ? false : _pathStyle,
      syncOnStart: _syncOnStart,
      periodicMinutes: _periodicMinutes,
      autoSyncOnChange: _autoSyncOnChange,
    );
  }

  Future<void> _onTest() async {
    final candidate = _buildCandidate();
    if (!candidate.isConfigured) {
      AppSnackbar.warning(context, '请先完整填写 Bucket、Endpoint 和密钥');
      return;
    }
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final ok = await context.read<SyncController>().testConnection(candidate);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = ok;
    });
    if (ok) {
      AppSnackbar.success(context, '连接成功，S3 鉴权与读写正常');
    } else {
      AppSnackbar.error(context, '连接失败，请检查密钥、地域或 Bucket 名称');
    }
  }

  Future<void> _onSave() async {
    final candidate = _buildCandidate();
    if (!candidate.isConfigured) {
      AppSnackbar.warning(context, '请完整填写 Bucket、Endpoint、SecretId 与 SecretKey');
      return;
    }
    final sync = context.read<SyncController>();
    await sync.saveConfig(candidate);
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(context, '已保存 S3 同步配置');
  }

  Future<void> _onClear() async {
    await context.read<SyncController>().clearConfig();
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.info(context, '已清除 S3 同步配置');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final hadConfig = context.read<SyncController>().isConfigured;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetTitle(
              'S3 云端同步',
              subtitle: '优先适配腾讯云 COS，也兼容 R2 / OSS / MinIO',
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _PresetChip(
                    label: '腾讯云 COS',
                    selected: _isTencentPreset,
                    onTap: () {
                      setState(() {
                        _isTencentPreset = true;
                        _pathStyle = false;
                        _syncTencentEndpoint();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PresetChip(
                    label: '自定义 S3 / R2 / OSS',
                    selected: !_isTencentPreset,
                    onTap: () => setState(() => _isTencentPreset = false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _Field(
              controller: _bucket,
              label: _isTencentPreset ? '存储桶名称 (含 APPID)' : 'Bucket 名称',
              hint: _isTencentPreset ? '例如 dailyhub-1250000000' : 'my-bucket',
              onChanged: (_) => _syncTencentEndpoint(),
            ),
            const SizedBox(height: 10),
            _Field(
              controller: _region,
              label: '地域 (Region)',
              hint: 'ap-shanghai',
              onChanged: (_) => _syncTencentEndpoint(),
            ),
            if (_isTencentPreset) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (code, label) in _cosRegions)
                    ChoiceChip(
                      label: Text('$label ($code)', style: const TextStyle(fontSize: 12)),
                      selected: _region.text.trim() == code,
                      onSelected: (_) {
                        setState(() {
                          _region.text = code;
                          _syncTencentEndpoint();
                        });
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            _Field(
              controller: _endpoint,
              label: '访问域名 (Endpoint)',
              hint: 'https://<bucket>.cos.<region>.myqcloud.com',
            ),
            const SizedBox(height: 10),
            _Field(
              controller: _accessKey,
              label: _isTencentPreset ? 'SecretId' : 'Access Key ID',
              hint: 'AKID...',
            ),
            const SizedBox(height: 10),
            _Field(
              controller: _secretKey,
              label: _isTencentPreset ? 'SecretKey' : 'Secret Access Key',
              hint: '输入密钥（仅保存在本机）',
              obscure: _obscureSecret,
              suffix: IconButton(
                icon: Icon(
                  _obscureSecret ? LucideIcons.eyeOff : LucideIcons.eye,
                  size: 18,
                  color: muted,
                ),
                onPressed: () => setState(() => _obscureSecret = !_obscureSecret),
              ),
            ),
            const SizedBox(height: 10),
            _Field(
              controller: _prefix,
              label: '云端目录前缀',
              hint: 'dailyhub',
            ),
            if (!_isTencentPreset) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Path-Style 路径模式', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text('MinIO 或自建服务通常需要开启', style: TextStyle(fontSize: 12, color: muted)),
                value: _pathStyle,
                onChanged: (v) => setState(() => _pathStyle = v),
              ),
            ],
            const Divider(height: 24),
            Text('同步策略', style: sheetLabelStyle(context)),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('启动时自动同步', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              value: _syncOnStart,
              onChanged: (v) => setState(() => _syncOnStart = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('本地改动自动同步', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text('修改数据后 5 秒防抖自动上传，防止频繁请求', style: TextStyle(fontSize: 12, color: muted)),
              value: _autoSyncOnChange,
              onChanged: (v) => setState(() => _autoSyncOnChange = v),
            ),
            const SizedBox(height: 6),
            Text('定时自动同步', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onSurface)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (mins, label) in _periodicOptions)
                  ChoiceChip(
                    label: Text(label, style: const TextStyle(fontSize: 12.5)),
                    selected: _periodicMinutes == mins,
                    onSelected: (_) => setState(() => _periodicMinutes = mins),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.shieldCheck, size: 16, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '同步范围：习惯、身体数据、饮食热量与照片（按 SHA-256 去重）、物品保修/临期。本地 Markdown 待办不同步；密钥仅存本机，不会写入云端或本地备份。',
                      style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _testing ? null : _onTest,
                    icon: _testing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _testResult == true
                                ? LucideIcons.circleCheck
                                : LucideIcons.wifi,
                            size: 16,
                          ),
                    label: Text(_testing ? '测试中...' : '测试连接'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _onSave,
                    icon: const Icon(LucideIcons.check, size: 16),
                    label: const Text('保存配置'),
                  ),
                ),
              ],
            ),
            if (hadConfig) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _onClear,
                  child: Text(
                    '清除同步配置',
                    style: TextStyle(color: context.tokens.danger, fontSize: 13),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.14)
          : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : Colors.transparent,
              width: 1.4,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    this.obscure = false,
    this.suffix,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool obscure;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      onChanged: onChanged,
      autocorrect: false,
      enableSuggestions: false,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
