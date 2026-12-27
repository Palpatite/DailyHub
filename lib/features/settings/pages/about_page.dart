import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/entrance.dart';
import 'package:url_launcher/url_launcher.dart';

const _kDailyHubRepoUrl = 'https://github.com/Palpatite/DailyHub';
const _base = Duration(milliseconds: 220);

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = 'v${info.version}');
      }
    });
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) AppSnackbar.error(context, url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;

    return Scaffold(
      appBar: AppBar(
        title: const Text('关于 DailyHub'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: context.pagePadding(24, 16, 24, 40),
        children: [
          Entrance(
            delay: _base,
            child: Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.25),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'assets/icon.png',
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Entrance(
            index: 1,
            delay: _base,
            child: Text(
              'DailyHub',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.classicFont,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (_version.isNotEmpty)
            Entrance(
              index: 2,
              delay: _base,
              child: Text(
                _version,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
            ),
          const SizedBox(height: 18),
          Entrance(
            index: 3,
            delay: _base,
            child: Text(
              '个人日常管理中心：习惯打卡、体重饮食记录、物品周期与证件到期提醒、出行打包清单、个人常用档案与 S3 私有云同步。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.65,
                color: scheme.onSurface.withValues(alpha: 0.82),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Entrance(
            index: 4,
            delay: _base,
            child: FilledButton.tonalIcon(
              onPressed: () => _open(_kDailyHubRepoUrl),
              icon: const Icon(LucideIcons.code, size: 17),
              label: const Text('GitHub 仓库'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
