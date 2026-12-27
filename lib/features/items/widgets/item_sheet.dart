import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/icons/habit_glyph.dart';
import 'package:streak/core/utils/app_dirs.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/utils/biometric_guard.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/app_date_picker.dart';
import 'package:streak/core/widgets/photo_viewer.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/habits/widgets/color_picker.dart';
import 'package:streak/features/items/data/item_group_category.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/items/widgets/item_group_category_sheet.dart';
import 'package:streak/features/items/widgets/item_icon_picker.dart';

Future<void> showItemSheet(
  BuildContext context, {
  TrackedItem? editing,
  ItemCategory initialCategory = ItemCategory.medicine,
  bool biometricVerified = false,
}) async {
  if (editing != null && editing.hasDocumentNumber && !biometricVerified) {
    final ok = await BiometricGuard.verify('验证指纹以查看或修改证件信息');
    if (!ok || !context.mounted) return;
  }
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _ItemSheet(
      editing: editing,
      initialCategory: initialCategory,
    ),
  );
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({
    this.editing,
    required this.initialCategory,
  });

  final TrackedItem? editing;
  final ItemCategory initialCategory;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  static const _cyclePresets = [30, 60, 90, 180, 365];
  static const _paoPresets = [30, 60, 90, 180];
  static const _intervalPresets = [(1, '每月'), (3, '每季(3月)'), (6, '半年(6月)')];

  late ItemCategory _category;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _tagCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _paoCtrl;
  late final TextEditingController _channelCtrl;
  late final TextEditingController _cycleCtrl;
  late final TextEditingController _intervalCtrl;
  late final TextEditingController _remindCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _docNumberCtrl;
  bool _showDocNumber = false;

  late DateTime _expiryDate;
  late int _remindDays;
  DateTime? _openedDate;
  DateTime? _purchaseDate;
  DateTime? _lastRenewedDate;
  late SubscriptionBillingMode _billingMode;
  late int _billingIntervalMonths;
  late bool _autoRenew;
  late String _currency;
  late String _iconKey;
  int? _colorValue;
  bool _showColorPicker = false;
  late String _photoPath;
  late String _photoHash;
  String? _nameError;
  String? _cycleError;
  String? _intervalError;
  String? _paoError;
  String? _remindError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _category = e?.category ?? widget.initialCategory;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _tagCtrl = TextEditingController(text: e?.tag ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _locationCtrl = TextEditingController(text: e?.storageLocation ?? '');
    _paoCtrl = TextEditingController(
      text: e?.paoDays != null ? '${e!.paoDays}' : '',
    );
    _channelCtrl = TextEditingController(text: e?.channel ?? '');
    _cycleCtrl = TextEditingController(
      text: '${e?.cycleDays ?? 90}',
    );
    _billingIntervalMonths = e?.billingIntervalMonths ?? 1;
    _intervalCtrl = TextEditingController(text: '$_billingIntervalMonths');
    _remindDays = e?.remindDaysBefore ?? _category.defaultRemindDays;
    _remindCtrl = TextEditingController(text: '$_remindDays');
    _priceCtrl = TextEditingController(
      text: e?.price != null ? _fmtNum(e!.price!) : '',
    );
    _currency = e?.currency ?? 'CNY';
    _rateCtrl = TextEditingController(
      text: _fmtRate(
        e?.exchangeRate ?? CurrencyPreset.of(_currency).defaultRateToCny,
      ),
    );
    _docNumberCtrl = TextEditingController(text: e?.documentNumber ?? '');
    _billingMode = e?.billingMode ?? SubscriptionBillingMode.monthly;
    _autoRenew = e?.autoRenew ?? false;
    _iconKey = e?.iconKey ?? '';
    _colorValue = e?.colorValue;
    _photoPath = e?.photoPath ?? '';
    _photoHash = e?.photoHash ?? '';
    _openedDate = e?.openedDate;
    _purchaseDate = e?.purchaseDate;
    _lastRenewedDate = e?.lastRenewedDate ??
        (_category == ItemCategory.consumable ? today : null);
    _expiryDate = e?.expiryDate ?? _defaultExpiryFor(_category, today);
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  static String _fmtRate(double v) {
    if (!v.isFinite || v <= 0) return '1';
    final s = v.toStringAsFixed(6);
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static DateTime _defaultExpiryFor(ItemCategory cat, DateTime today) =>
      switch (cat) {
        ItemCategory.consumable =>
          DateTime(today.year, today.month, today.day + 90),
        ItemCategory.subscription => TrackedItem.addMonthsClamped(today, 1),
        ItemCategory.document => TrackedItem.addMonthsClamped(today, 60),
        _ => TrackedItem.addMonthsClamped(today, 12),
      };

  List<int> get _leadPresets => switch (_category) {
        ItemCategory.document => const [30, 90, 180, 365],
        ItemCategory.subscription => const [3, 7, 14, 30],
        ItemCategory.consumable => const [3, 7, 14, 30],
        _ => const [7, 14, 30, 60],
      };

  @override
  void dispose() {
    _nameCtrl.dispose();
    _tagCtrl.dispose();
    _noteCtrl.dispose();
    _locationCtrl.dispose();
    _paoCtrl.dispose();
    _channelCtrl.dispose();
    _cycleCtrl.dispose();
    _intervalCtrl.dispose();
    _remindCtrl.dispose();
    _priceCtrl.dispose();
    _rateCtrl.dispose();
    _docNumberCtrl.dispose();
    super.dispose();
  }

  void _selectCategory(ItemCategory next) {
    if (_category == next) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _category = next;
      _tagCtrl.clear();
      if (widget.editing == null) {
        _remindDays = next.defaultRemindDays;
        _remindCtrl.text = '$_remindDays';
        _expiryDate = _defaultExpiryFor(next, today);
        if (next == ItemCategory.consumable && _lastRenewedDate == null) {
          _lastRenewedDate = today;
        }
      }
    });
  }

  Future<DateTime?> _pickDate(DateTime initial) => showAppDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2080),
      );

  void _applyWarrantyYears(int years) {
    final base = _purchaseDate ?? DateTime.now();
    final clean = DateTime(base.year, base.month, base.day);
    setState(() {
      _purchaseDate = clean;
      _expiryDate = TrackedItem.addMonthsClamped(clean, years * 12);
    });
  }

  void _applyConsumableCycle(int days) {
    final base = _lastRenewedDate ?? DateTime.now();
    final cleanBase = DateTime(base.year, base.month, base.day);
    setState(() {
      _cycleCtrl.text = '$days';
      _lastRenewedDate = cleanBase;
      _expiryDate = DateTime(cleanBase.year, cleanBase.month, cleanBase.day + days);
    });
  }

  void _selectCurrency(String code) {
    final preset = CurrencyPreset.of(code);
    setState(() {
      _currency = preset.code;
      _rateCtrl.text = _fmtRate(preset.defaultRateToCny);
    });
  }

  double? get _previewCny {
    final p = double.tryParse(_priceCtrl.text.trim());
    if (p == null || !p.isFinite || p <= 0) return null;
    final rawRate = _currency == 'CNY'
        ? 1.0
        : double.tryParse(_rateCtrl.text.trim());
    final r = (rawRate != null && rawRate.isFinite && rawRate > 0)
        ? rawRate
        : CurrencyPreset.of(_currency).defaultRateToCny;
    final cny = p * r;
    return cny.isFinite ? cny : null;
  }

  DateTime? get _previewEffectiveExpiry {
    final rawPao = int.tryParse(_paoCtrl.text.trim());
    if (_category == ItemCategory.medicine &&
        _openedDate != null &&
        rawPao != null &&
        rawPao > 0) {
      final pao = rawPao.clamp(1, 3650);
      final paoExp = DateTime(
        _openedDate!.year,
        _openedDate!.month,
        _openedDate!.day + pao,
      );
      final base =
          DateTime(_expiryDate.year, _expiryDate.month, _expiryDate.day);
      return paoExp.isBefore(base) ? paoExp : base;
    }
    return null;
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final bytes = await File(picked.path).readAsBytes();
      final digest = sha256.convert(bytes).toString();
      final root = await appDataDir();
      final itemsDir = Directory('${root.path}/items');
      if (!itemsDir.existsSync()) itemsDir.createSync(recursive: true);
      final dot = picked.path.lastIndexOf('.');
      final rawExt = dot > 0 ? picked.path.substring(dot + 1).toLowerCase() : '';
      const allowedExts = {'jpg', 'jpeg', 'png', 'webp'};
      final ext = allowedExts.contains(rawExt) ? '.$rawExt' : '.jpg';
      final dest = '${itemsDir.path}/item_${digest.substring(0, 16)}$ext';
      final target = File(dest);
      if (!target.existsSync()) {
        await target.writeAsBytes(bytes, flush: true);
      }
      if (!mounted) return;
      setState(() {
        _photoPath = dest;
        _photoHash = digest;
      });
    } catch (_) {
      if (mounted) AppSnackbar.warning(context, '未能选择图片');
    }
  }

  Future<void> _pickIcon() async {
    final picked = await showItemIconPicker(
      context,
      currentKey: _iconKey,
      category: _category,
    );
    if (picked == null || !mounted) return;
    setState(() => _iconKey = picked);
  }

  Future<void> _save() async {
    String? nameErr;
    String? cycleErr;
    String? intervalErr;
    String? paoErr;
    String? remindErr;

    if (_nameCtrl.text.trim().isEmpty) {
      nameErr = '请输入名称';
    }
    final rawPaoText = _paoCtrl.text.trim();
    final rawPao = rawPaoText.isEmpty ? null : int.tryParse(rawPaoText);
    if (_category == ItemCategory.medicine &&
        rawPaoText.isNotEmpty &&
        (rawPao == null || rawPao <= 0 || rawPao > 3650)) {
      paoErr = '请输入 1~3650 天';
    }
    final rawCycle = int.tryParse(_cycleCtrl.text.trim());
    if (_category == ItemCategory.consumable &&
        (rawCycle == null || rawCycle <= 0 || rawCycle > 3650)) {
      cycleErr = '请输入 1~3650 天';
    }
    final rawInterval = int.tryParse(_intervalCtrl.text.trim());
    if (_category == ItemCategory.subscription &&
        _billingMode == SubscriptionBillingMode.monthly &&
        (rawInterval == null || rawInterval <= 0 || rawInterval > 120)) {
      intervalErr = '请输入 1~120 月';
    }
    final rawRemind = int.tryParse(_remindCtrl.text.trim());
    if (rawRemind == null || rawRemind < 0 || rawRemind > 3650) {
      remindErr = '请输入 0~3650 天';
    }

    if (nameErr != null ||
        cycleErr != null ||
        intervalErr != null ||
        paoErr != null ||
        remindErr != null) {
      setState(() {
        _nameError = nameErr;
        _cycleError = cycleErr;
        _intervalError = intervalErr;
        _paoError = paoErr;
        _remindError = remindErr;
      });
      return;
    }

    final pao = rawPao?.clamp(1, 3650);
    final cycle = rawCycle?.clamp(1, 3650);
    final remindDays = rawRemind!.clamp(0, 3650);
    final intervalMonths = (rawInterval ?? _billingIntervalMonths).clamp(1, 120);
    final rawPrice = double.tryParse(_priceCtrl.text.trim());
    final price =
        rawPrice != null && rawPrice.isFinite && rawPrice > 0 ? rawPrice : null;
    final rawRate = _currency == 'CNY'
        ? 1.0
        : double.tryParse(_rateCtrl.text.trim());
    final rate = (rawRate != null && rawRate.isFinite && rawRate > 0)
        ? rawRate
        : CurrencyPreset.of(_currency).defaultRateToCny;

    final controller = context.read<ItemsController>();
    final cleanTag = _tagCtrl.text.trim();
    if (cleanTag.isNotEmpty) {
      await controller.ensureGroupCategory(_category, cleanTag);
    }
    final editing = widget.editing;
    final keepLocation = _category == ItemCategory.medicine ||
        _category == ItemCategory.document;
    final keepPrice = _category == ItemCategory.subscription ||
        _category == ItemCategory.consumable;

    if (editing == null) {
      await controller.addItem(
        category: _category,
        name: _nameCtrl.text,
        expiryDate: _expiryDate,
        remindDaysBefore: remindDays,
        note: _noteCtrl.text,
        tag: _tagCtrl.text,
        storageLocation: keepLocation ? _locationCtrl.text : '',
        openedDate: _category == ItemCategory.medicine ? _openedDate : null,
        paoDays: _category == ItemCategory.medicine && pao != null && pao > 0
            ? pao
            : null,
        purchaseDate:
            _category == ItemCategory.electronics ? _purchaseDate : null,
        channel: _category == ItemCategory.electronics ? _channelCtrl.text : '',
        cycleDays:
            _category == ItemCategory.consumable && cycle != null && cycle > 0
                ? cycle
                : null,
        lastRenewedDate:
            _category == ItemCategory.consumable ? _lastRenewedDate : null,
        billingMode: _category == ItemCategory.subscription
            ? _billingMode
            : SubscriptionBillingMode.monthly,
        billingIntervalMonths:
            _category == ItemCategory.subscription ? intervalMonths : 1,
        autoRenew:
            _category == ItemCategory.subscription ? _autoRenew : false,
        price: keepPrice && price != null && price > 0 ? price : null,
        currency: _category == ItemCategory.subscription ? _currency : 'CNY',
        exchangeRate: _category == ItemCategory.subscription ? rate : 1.0,
        iconKey: _iconKey,
        colorValue: _colorValue,
        photoPath: _photoPath,
        photoHash: _photoPath.isEmpty ? '' : _photoHash,
        documentNumber:
            _category == ItemCategory.document ? _docNumberCtrl.text : '',
      );
    } else {
      await controller.updateItem(
        editing.copyWith(
          category: _category,
          name: _nameCtrl.text.trim(),
          expiryDate: _expiryDate,
          remindDaysBefore: remindDays,
          note: _noteCtrl.text.trim(),
          tag: _tagCtrl.text.trim(),
          storageLocation: keepLocation ? _locationCtrl.text.trim() : '',
          openedDate: _category == ItemCategory.medicine ? _openedDate : null,
          clearOpenedDate:
              _category != ItemCategory.medicine || _openedDate == null,
          paoDays: _category == ItemCategory.medicine && pao != null && pao > 0
              ? pao
              : null,
          clearPaoDays: _category != ItemCategory.medicine ||
              pao == null ||
              pao <= 0,
          purchaseDate:
              _category == ItemCategory.electronics ? _purchaseDate : null,
          clearPurchaseDate:
              _category != ItemCategory.electronics || _purchaseDate == null,
          channel: _category == ItemCategory.electronics
              ? _channelCtrl.text.trim()
              : '',
          cycleDays:
              _category == ItemCategory.consumable && cycle != null && cycle > 0
                  ? cycle
                  : null,
          clearCycleDays: _category != ItemCategory.consumable ||
              cycle == null ||
              cycle <= 0,
          lastRenewedDate:
              _category == ItemCategory.consumable ? _lastRenewedDate : null,
          clearLastRenewedDate: _category != ItemCategory.consumable ||
              _lastRenewedDate == null,
          billingMode: _category == ItemCategory.subscription
              ? _billingMode
              : SubscriptionBillingMode.monthly,
          billingIntervalMonths:
              _category == ItemCategory.subscription ? intervalMonths : 1,
          autoRenew:
              _category == ItemCategory.subscription ? _autoRenew : false,
          price: keepPrice && price != null && price > 0 ? price : null,
          clearPrice: !keepPrice || price == null || price <= 0,
          currency: _category == ItemCategory.subscription ? _currency : 'CNY',
          exchangeRate: _category == ItemCategory.subscription ? rate : 1.0,
          iconKey: _iconKey,
          colorValue: _colorValue,
          clearColorValue: _colorValue == null,
          photoPath: _photoPath,
          photoHash: _photoPath.isEmpty ? '' : _photoHash,
          documentNumber: _category == ItemCategory.document
              ? _docNumberCtrl.text.trim()
              : '',
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(
      context,
      editing == null ? '已添加${_category.label}并设置提醒' : '已更新${_category.label}',
    );
  }

  Future<void> _createCustomCategory() async {
    final created = await showItemGroupCategorySheet(
      context,
      scope: _category,
    );
    if (created == null || !mounted) return;
    final saved = await context.read<ItemsController>().upsertGroupCategory(created);
    if (!mounted) return;
    setState(() => _tagCtrl.text = saved.name);
  }

  Future<void> _editOrDeleteCategory(ItemGroupCategory cat) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.pencil, size: 19),
              title: Text('编辑分类「${cat.name}」'),
              onTap: () => Navigator.of(sheetCtx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                LucideIcons.trash2,
                size: 19,
                color: sheetCtx.colors.error,
              ),
              title: Text(
                '删除分类',
                style: TextStyle(color: sheetCtx.colors.error),
              ),
              onTap: () => Navigator.of(sheetCtx).pop('delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    final ctrl = context.read<ItemsController>();
    if (action == 'edit') {
      final edited = await showItemGroupCategorySheet(
        context,
        scope: _category,
        initial: cat,
      );
      if (edited == null || !mounted) return;
      final saved = await ctrl.upsertGroupCategory(edited);
      if (mounted && _tagCtrl.text.trim() == cat.name) {
        setState(() => _tagCtrl.text = saved.name);
      }
    } else if (action == 'delete') {
      final ok = await showAppConfirmDialog(
        context,
        title: '删除分类',
        message: '确定删除分类「${cat.name}」吗？该分类下物品将移至未分组。',
        confirmLabel: '删除',
        icon: LucideIcons.trash2,
      );
      if (ok == true && mounted) {
        await ctrl.deleteGroupCategory(cat.id);
        if (_tagCtrl.text.trim() == cat.name) {
          setState(() => _tagCtrl.text = '');
        }
      }
    }
  }

  String get _expiryLabel => switch (_category) {
        ItemCategory.medicine => '保质期 / 有效期至',
        ItemCategory.electronics => '保修截止日',
        ItemCategory.consumable => '下次更换日',
        ItemCategory.subscription =>
          _billingMode == SubscriptionBillingMode.oneTime ? '到期截止日' : '下次续费日',
        ItemCategory.document => '证件有效期至',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final previewExpiry = _previewEffectiveExpiry;
    final previewCny = _previewCny;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              widget.editing == null ? '新建物品与周期提醒' : '编辑${_category.label}',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cat in ItemCategory.values)
                  ChoiceChip(
                    label: Text(cat.label, style: const TextStyle(fontSize: 12.5)),
                    selected: _category == cat,
                    onSelected: (_) => _selectCategory(cat),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pickIcon,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: (_colorValue != null
                              ? Color(_colorValue!)
                              : scheme.primary)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (_colorValue != null
                                ? Color(_colorValue!)
                                : scheme.primary)
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: _iconKey.isNotEmpty
                        ? HabitGlyph(
                            glyph: _iconKey,
                            size: 22,
                            color: _colorValue != null
                                ? Color(_colorValue!)
                                : scheme.primary,
                          )
                        : Icon(
                            defaultItemCategoryIcon(_category),
                            size: 22,
                            color: _colorValue != null
                                ? Color(_colorValue!)
                                : scheme.primary,
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    autofocus: widget.editing == null,
                    decoration: InputDecoration(
                      labelText: '名称',
                      errorText: _nameError,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickIcon,
                  icon: const Icon(LucideIcons.sparkles, size: 15),
                  label: Text(_iconKey.isEmpty ? '自选图标' : '更换图标'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _showColorPicker = !_showColorPicker),
                  icon: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: _colorValue != null
                          ? Color(_colorValue!)
                          : scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  label: Text(_colorValue == null ? '图标颜色' : '更改颜色'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(LucideIcons.image, size: 15),
                  label: Text(_photoPath.isEmpty ? '封面图片' : '更换封面'),
                ),
                IconButton(
                  tooltip: '拍照',
                  icon: const Icon(LucideIcons.camera, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _pickPhoto(ImageSource.camera),
                ),
              ],
            ),
            if (_showColorPicker) ...[
              const SizedBox(height: 10),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text('图标颜色', style: sheetLabelStyle(context)),
                          const Spacer(),
                          if (_colorValue != null)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _colorValue = null),
                              child: const Text('恢复默认'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ColorPicker(
                        selected: _colorValue != null
                            ? Color(_colorValue!)
                            : scheme.primary,
                        onSelected: (c) =>
                            setState(() => _colorValue = c.toARGB32()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_photoPath.isNotEmpty && File(_photoPath).existsSync()) ...[
              const SizedBox(height: 8),
              Stack(
                children: [
                  GestureDetector(
                    onTap: () => showPhotoViewer(
                      context,
                      [PhotoShot(path: _photoPath, text: _nameCtrl.text.trim())],
                      0,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        File(_photoPath),
                        height: 128,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() {
                          _photoPath = '';
                          _photoHash = '';
                        }),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(LucideIcons.x, size: 15, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Text('分类', style: sheetLabelStyle(context)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _createCustomCategory,
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text('自定义分类'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Builder(
              builder: (context) {
                final itemsCtrl = context.watch<ItemsController>();
                final savedCats = itemsCtrl.groupCategoriesFor(_category);
                final savedNames = {for (final c in savedCats) c.name};
                final suggestions = ItemGroupCategory.suggestionsFor(_category)
                    .where((s) => !savedNames.contains(s.name))
                    .toList();
                final selectedName = _tagCtrl.text.trim();
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cat in savedCats)
                      GestureDetector(
                        onLongPress: () => _editOrDeleteCategory(cat),
                        child: ChoiceChip(
                          avatar: Icon(
                            CategoryIcons.resolve(cat.icon),
                            size: 14,
                            color: cat.color,
                          ),
                          label: Text(
                            cat.name,
                            style: const TextStyle(fontSize: 12),
                          ),
                          selected: selectedName == cat.name,
                          onSelected: (sel) => setState(() {
                            _tagCtrl.text = sel ? cat.name : '';
                          }),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    for (final sug in suggestions)
                      ChoiceChip(
                        avatar: Icon(
                          CategoryIcons.resolve(sug.icon),
                          size: 14,
                          color: Color(sug.color),
                        ),
                        label: Text(
                          sug.name,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: selectedName == sug.name,
                        onSelected: (sel) => setState(() {
                          _tagCtrl.text = sel ? sug.name : '';
                        }),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),

            if (_category == ItemCategory.consumable) ...[
              Text('更换周期（天）', style: sheetLabelStyle(context)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in _cyclePresets)
                    ChoiceChip(
                      label: Text('$d 天', style: const TextStyle(fontSize: 12)),
                      selected: int.tryParse(_cycleCtrl.text.trim()) == d,
                      onSelected: (_) => _applyConsumableCycle(d),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cycleCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: '自定义周期（天）',
                        errorText: _cycleError,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onChanged: (v) {
                        final days = int.tryParse(v.trim());
                        setState(() {
                          _cycleError = null;
                          if (days != null && days > 0) {
                            final clamped = days.clamp(1, 3650);
                            final base = _lastRenewedDate ?? DateTime.now();
                            _expiryDate = DateTime(
                              base.year,
                              base.month,
                              base.day + clamped,
                            );
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: '参考单价（¥，可选）',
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
              _DateTile(
                icon: LucideIcons.rotateCw,
                label: '上次更换日',
                value: _lastRenewedDate == null
                    ? '未设置'
                    : DateFormat('yyyy-MM-dd').format(_lastRenewedDate!),
                onTap: () async {
                  final picked =
                      await _pickDate(_lastRenewedDate ?? DateTime.now());
                  if (picked != null && mounted) {
                    final days = (int.tryParse(_cycleCtrl.text.trim()) ?? 90)
                        .clamp(1, 3650);
                    setState(() {
                      _lastRenewedDate = picked;
                      _expiryDate = DateTime(
                        picked.year,
                        picked.month,
                        picked.day + days,
                      );
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
            ],

            if (_category == ItemCategory.subscription) ...[
              Text('计费 / 到期模式', style: sheetLabelStyle(context)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final mode in SubscriptionBillingMode.values)
                    ChoiceChip(
                      label: Text(mode.label, style: const TextStyle(fontSize: 12.5)),
                      selected: _billingMode == mode,
                      onSelected: (_) {
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        setState(() {
                          _billingMode = mode;
                          if (widget.editing == null) {
                            _expiryDate = switch (mode) {
                              SubscriptionBillingMode.monthly =>
                                TrackedItem.addMonthsClamped(
                                  today,
                                  _billingIntervalMonths,
                                ),
                              SubscriptionBillingMode.yearly =>
                                TrackedItem.addMonthsClamped(today, 12),
                              SubscriptionBillingMode.oneTime =>
                                TrackedItem.addMonthsClamped(today, 3),
                            };
                          }
                        });
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              if (_billingMode == SubscriptionBillingMode.monthly) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (months, label) in _intervalPresets)
                      ChoiceChip(
                        label: Text(label, style: const TextStyle(fontSize: 12)),
                        selected: int.tryParse(_intervalCtrl.text.trim()) == months,
                        onSelected: (_) => setState(() {
                          _billingIntervalMonths = months;
                          _intervalCtrl.text = '$months';
                          _intervalError = null;
                          if (widget.editing == null) {
                            final now = DateTime.now();
                            _expiryDate = TrackedItem.addMonthsClamped(
                              DateTime(now.year, now.month, now.day),
                              months,
                            );
                          }
                        }),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _intervalCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: '自定义循环月数',
                    errorText: _intervalError,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (v) {
                    final m = int.tryParse(v.trim());
                    setState(() {
                      _intervalError = null;
                      if (m != null && m > 0) {
                        final clamped = m.clamp(1, 120);
                        _billingIntervalMonths = clamped;
                        if (widget.editing == null) {
                          final now = DateTime.now();
                          _expiryDate = TrackedItem.addMonthsClamped(
                            DateTime(now.year, now.month, now.day),
                            clamped,
                          );
                        }
                      }
                    });
                  },
                ),
              ],
              const SizedBox(height: 10),
              Text('币种与费用（统一折算人民币汇总）', style: sheetLabelStyle(context)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in CurrencyPreset.all)
                    ChoiceChip(
                      label: Text('${c.code} (${c.symbol})',
                          style: const TextStyle(fontSize: 12)),
                      selected: _currency == c.code,
                      onSelected: (_) => _selectCurrency(c.code),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: '金额 (${CurrencyPreset.of(_currency).symbol})',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  if (_currency != 'CNY') ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: '折算汇率 (→¥)',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (previewCny != null && _currency != 'CNY') ...[
                const SizedBox(height: 6),
                Text(
                  '结算折合：约 ¥${previewCny.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ],
              if (_billingMode != SubscriptionBillingMode.oneTime) ...[
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    '已开启自动续费（高亮提醒防扣费）',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '到期后由你手动点击「已续费」顺延下期',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  value: _autoRenew,
                  onChanged: (v) => setState(() => _autoRenew = v),
                ),
              ],
              const SizedBox(height: 6),
            ],

            if (_category == ItemCategory.electronics) ...[
              _DateTile(
                icon: LucideIcons.shoppingBag,
                label: '购买日期',
                value: _purchaseDate == null
                    ? '未设置'
                    : DateFormat('yyyy-MM-dd').format(_purchaseDate!),
                onTap: () async {
                  final picked =
                      await _pickDate(_purchaseDate ?? DateTime.now());
                  if (picked != null && mounted) {
                    setState(() => _purchaseDate = picked);
                  }
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final y in const [1, 2, 3])
                    ActionChip(
                      label: Text('保修 $y 年', style: const TextStyle(fontSize: 12)),
                      onPressed: () => _applyWarrantyYears(y),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _channelCtrl,
                decoration: InputDecoration(
                  labelText: '购买渠道（可选）',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (_category == ItemCategory.medicine) ...[
              TextField(
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: '存放位置（可选）',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _DateTile(
                icon: LucideIcons.packageOpen,
                label: '开封日期',
                value: _openedDate == null
                    ? '未开封'
                    : DateFormat('yyyy-MM-dd').format(_openedDate!),
                onTap: () async {
                  final picked = await _pickDate(_openedDate ?? DateTime.now());
                  if (picked != null && mounted) {
                    setState(() => _openedDate = picked);
                  }
                },
                trailing: _openedDate != null
                    ? IconButton(
                        icon: Icon(LucideIcons.x, size: 15, color: muted),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => setState(() => _openedDate = null),
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in _paoPresets)
                    ChoiceChip(
                      label: Text('开封 $d 天', style: const TextStyle(fontSize: 12)),
                      selected: int.tryParse(_paoCtrl.text.trim()) == d,
                      onSelected: (_) => setState(() => _paoCtrl.text = '$d'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _paoCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() => _paoError = null),
                decoration: InputDecoration(
                  labelText: '自定义开封可用天数（可选）',
                  errorText: _paoError,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (_category == ItemCategory.document) ...[
              TextField(
                controller: _docNumberCtrl,
                obscureText: !_showDocNumber,
                decoration: InputDecoration(
                  labelText: '证件号码 / 卡号（默认隐藏，指纹查看/复制）',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    tooltip: _showDocNumber ? '隐藏号码' : '显示号码',
                    icon: Icon(
                      _showDocNumber ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _showDocNumber = !_showDocNumber),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: '存放位置（可选）',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            _DateTile(
              icon: LucideIcons.calendarClock,
              label: _expiryLabel,
              value: DateFormat('yyyy-MM-dd').format(_expiryDate),
              onTap: () async {
                final picked = await _pickDate(_expiryDate);
                if (picked != null && mounted) {
                  setState(() => _expiryDate = picked);
                }
              },
            ),
            if (previewExpiry != null) ...[
              const SizedBox(height: 6),
              Text(
                '按开封后有效天数折算，实际失效日：${DateFormat('yyyy-MM-dd').format(previewExpiry)}',
                style: TextStyle(fontSize: 12, color: scheme.primary),
              ),
            ],
            const SizedBox(height: 12),
            Text('提前提醒天数', style: sheetLabelStyle(context)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in _leadPresets)
                  ChoiceChip(
                    label: Text('提前 $d 天', style: const TextStyle(fontSize: 12)),
                    selected: int.tryParse(_remindCtrl.text.trim()) == d,
                    onSelected: (_) => setState(() {
                      _remindDays = d;
                      _remindCtrl.text = '$d';
                      _remindError = null;
                    }),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _remindCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: '自定义提前提醒天数',
                errorText: _remindError,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                setState(() {
                  _remindError = null;
                  if (parsed != null && parsed >= 0) {
                    _remindDays = parsed.clamp(0, 3650);
                  }
                });
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: '备注 / 型号（可选）',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(widget.editing == null ? '保存并设置提醒' : '保存修改'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 16, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, color: context.tokens.muted),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 6),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
