import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:streak/features/personal_info/state/personal_info_controller.dart';

Future<void> showPersonalInfoSheet(
  BuildContext context, {
  PersonalInfoEntry? editing,
  PersonalInfoGroup initialGroup = PersonalInfoGroup.address,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PersonalInfoSheet(
      editing: editing,
      initialGroup: initialGroup,
    ),
  );
}

class _SpecRowState {
  _SpecRowState({String label = '', String value = ''})
      : labelCtrl = TextEditingController(text: label),
        valueCtrl = TextEditingController(text: value);

  final TextEditingController labelCtrl;
  final TextEditingController valueCtrl;

  void dispose() {
    labelCtrl.dispose();
    valueCtrl.dispose();
  }
}

class _PersonalInfoSheet extends StatefulWidget {
  const _PersonalInfoSheet({
    this.editing,
    required this.initialGroup,
  });

  final PersonalInfoEntry? editing;
  final PersonalInfoGroup initialGroup;

  @override
  State<_PersonalInfoSheet> createState() => _PersonalInfoSheetState();
}

class _PersonalInfoSheetState extends State<_PersonalInfoSheet> {
  static const _addressPresets = ['家', '公司', '驿站', '父母家'];
  static const _sizeTags = ['上衣', '裤子', '鞋子', '外套', '配饰', '其他'];
  static const _specQuickLabels = [
    '尺码',
    '肩宽',
    '胸围',
    '衣长',
    '袖长',
    '腰围',
    '臀围',
    '裤长',
    'EU',
    'US',
    '脚长',
  ];

  late PersonalInfoGroup _group;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subTagCtrl;
  late final TextEditingController _recipientCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _detailCtrl;
  late final TextEditingController _noteCtrl;
  late bool _sensitive;
  final List<_SpecRowState> _specRows = [];
  final List<_SpecRowState> _retiredRows = [];
  String? _titleError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _group = e?.group ?? widget.initialGroup;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _subTagCtrl = TextEditingController(
      text: e?.subTag ?? (_group == PersonalInfoGroup.size ? '上衣' : ''),
    );
    _recipientCtrl = TextEditingController(text: e?.recipient ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _detailCtrl = TextEditingController(text: e?.detail ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _sensitive = e?.sensitive ?? false;

    if (e != null && e.specs.isNotEmpty) {
      for (final s in e.specs) {
        _specRows.add(_SpecRowState(label: s.label, value: s.value));
      }
    } else if (_group == PersonalInfoGroup.size) {
      _specRows.add(_SpecRowState(label: '尺码'));
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subTagCtrl.dispose();
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _detailCtrl.dispose();
    _noteCtrl.dispose();
    for (final row in _specRows) {
      row.dispose();
    }
    for (final row in _retiredRows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addSpecRow([String label = '']) {
    setState(() {
      _specRows.add(_SpecRowState(label: label));
    });
  }

  void _removeSpecRow(int index) {
    setState(() {
      final removed = _specRows.removeAt(index);
      _retiredRows.add(removed);
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = '请输入标题或标签');
      return;
    }
    final specs = [
      for (final r in _specRows)
        if (r.labelCtrl.text.trim().isNotEmpty ||
            r.valueCtrl.text.trim().isNotEmpty)
          InfoSpecField(
            label: r.labelCtrl.text.trim(),
            value: r.valueCtrl.text.trim(),
          ),
    ];

    final ctrl = context.read<PersonalInfoController>();
    final editing = widget.editing;
    if (editing == null) {
      await ctrl.addEntry(
        group: _group,
        title: title,
        subTag: _group == PersonalInfoGroup.size ? _subTagCtrl.text : '',
        recipient: _group == PersonalInfoGroup.address ? _recipientCtrl.text : '',
        phone: _group == PersonalInfoGroup.address ? _phoneCtrl.text : '',
        detail: _group == PersonalInfoGroup.size ? '' : _detailCtrl.text,
        specs: _group == PersonalInfoGroup.address ? const [] : specs,
        note: _noteCtrl.text,
        sensitive: _sensitive,
      );
    } else {
      await ctrl.updateEntry(
        editing.copyWith(
          group: _group,
          title: title,
          subTag: _group == PersonalInfoGroup.size ? _subTagCtrl.text : '',
          recipient:
              _group == PersonalInfoGroup.address ? _recipientCtrl.text : '',
          phone: _group == PersonalInfoGroup.address ? _phoneCtrl.text : '',
          detail: _group == PersonalInfoGroup.size ? '' : _detailCtrl.text,
          specs: _group == PersonalInfoGroup.address ? const [] : specs,
          note: _noteCtrl.text,
          sensitive: _sensitive,
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(context, editing == null ? '已添加常用信息' : '已更新常用信息');
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.tokens.muted;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              widget.editing == null ? '新建个人常用信息' : '编辑${_group.label}',
              subtitle: '支持快递地址、自由规格尺码档案与常用速查卡，自动随 S3 同步',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final g in PersonalInfoGroup.values)
                  ChoiceChip(
                    label: Text(g.label, style: const TextStyle(fontSize: 12.5)),
                    selected: _group == g,
                    onSelected: (_) => setState(() {
                      _group = g;
                      if (g == PersonalInfoGroup.size) {
                        if (_subTagCtrl.text.isEmpty) _subTagCtrl.text = '上衣';
                        if (_specRows.isEmpty) {
                          _specRows.add(_SpecRowState(label: '尺码'));
                        }
                      }
                    }),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),

            if (_group == PersonalInfoGroup.address) ...[
              Wrap(
                spacing: 6,
                children: [
                  for (final tag in _addressPresets)
                    ChoiceChip(
                      label: Text(tag, style: const TextStyle(fontSize: 12)),
                      selected: _titleCtrl.text.trim() == tag,
                      onSelected: (_) => setState(() {
                        _titleCtrl.text = tag;
                        _titleError = null;
                      }),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],

            TextField(
              controller: _titleCtrl,
              autofocus: widget.editing == null,
              decoration: InputDecoration(
                labelText: switch (_group) {
                  PersonalInfoGroup.address => '地址标签',
                  PersonalInfoGroup.size => '服饰 / 品牌名称',
                  PersonalInfoGroup.custom => '信息标题',
                },
                hintText: switch (_group) {
                  PersonalInfoGroup.address => '例如 家里、公司、学校菜鸟驿站',
                  PersonalInfoGroup.size => '例如 优衣库 T恤、Nike 跑鞋、秋冬牛仔裤',
                  PersonalInfoGroup.custom => '例如 公司开票抬头、车牌号、宽带账号',
                },
                errorText: _titleError,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
            ),
            const SizedBox(height: 10),

            if (_group == PersonalInfoGroup.address) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _recipientCtrl,
                      decoration: InputDecoration(
                        labelText: '收件人',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: '手机号',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _detailCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: '详细地址',
                  hintText: '省 / 市 / 区 / 街道门牌号',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],

            if (_group == PersonalInfoGroup.size) ...[
              Text('品类标签', style: sheetLabelStyle(context)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in _sizeTags)
                    ChoiceChip(
                      label: Text(tag, style: const TextStyle(fontSize: 12)),
                      selected: _subTagCtrl.text.trim() == tag,
                      onSelected: (_) => setState(() => _subTagCtrl.text = tag),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text('自定义规格参数', style: sheetLabelStyle(context)),
                  ),
                  TextButton.icon(
                    onPressed: () => _addSpecRow(),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('新增规格'),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final quick in _specQuickLabels)
                    ActionChip(
                      label: Text('+ $quick', style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => _addSpecRow(quick),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < _specRows.length; i++) ...[
                Row(
                  key: ObjectKey(_specRows[i]),
                  children: [
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: _specRows[i].labelCtrl,
                        decoration: InputDecoration(
                          labelText: '规格名',
                          hintText: '如 腰围',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _specRows[i].valueCtrl,
                        decoration: InputDecoration(
                          labelText: '数值',
                          hintText: '如 78cm / 42.5 / L',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(LucideIcons.x, size: 17, color: muted),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _removeSpecRow(i),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],

            if (_group == PersonalInfoGroup.custom) ...[
              TextField(
                controller: _detailCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: '主要内容（支持一键复制）',
                  hintText: '直接输入税号、车牌号、证件号或任意备忘文本…',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text('附加自定义字段（可选）', style: sheetLabelStyle(context)),
                  ),
                  TextButton.icon(
                    onPressed: () => _addSpecRow(),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('新增字段'),
                  ),
                ],
              ),
              for (var i = 0; i < _specRows.length; i++) ...[
                Row(
                  key: ObjectKey(_specRows[i]),
                  children: [
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: _specRows[i].labelCtrl,
                        decoration: InputDecoration(
                          labelText: '字段名',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _specRows[i].valueCtrl,
                        decoration: InputDecoration(
                          labelText: '内容',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(LucideIcons.x, size: 17, color: muted),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _removeSpecRow(i),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],

            const SizedBox(height: 6),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: '备注（可选）',
                hintText: _group == PersonalInfoGroup.size
                    ? '例如 偏大一码、修身版型、适合秋冬'
                    : '补充说明…',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                '敏感信息默认遮罩显示',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '列表中隐藏明文，点击眼睛查看；一键复制仍直接复制原文',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              value: _sensitive,
              onChanged: (v) => setState(() => _sensitive = v),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(widget.editing == null ? '保存常用信息' : '保存修改'),
            ),
          ],
        ),
      ),
    );
  }
}
