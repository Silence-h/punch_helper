import 'package:device_apps/device_apps.dart';
import 'package:flutter/material.dart';

import '../models/checkin_target.dart';
import '../services/app_launcher.dart';

class TargetEditorScreen extends StatefulWidget {
  final CheckinTarget? existing;

  const TargetEditorScreen({super.key, this.existing});

  @override
  State<TargetEditorScreen> createState() => _TargetEditorScreenState();
}

class _TargetEditorScreenState extends State<TargetEditorScreen> {
  late final TextEditingController _labelController;
  late final TextEditingController _valueController;
  late TargetType _type;
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _labelController = TextEditingController(text: t?.label ?? '');
    _valueController = TextEditingController(text: t?.value ?? '');
    _type = t?.type ?? TargetType.app;
    _enabled = t?.enabled ?? true;
  }

  @override
  void dispose() {
    _labelController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  Future<void> _pickApp() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    final apps = await AppLauncher.installedApps();
    if (mounted) Navigator.pop(context); // 关掉 loading

    if (!mounted) return;
    if (apps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('读取应用列表失败，请直接在下方手填包名。'),
        ),
      );
      return;
    }

    final picked = await showModalBottomSheet<Application>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('选择 App',
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: apps.length,
                itemBuilder: (_, i) {
                  final app = apps[i];
                  return ListTile(
                    title: Text(app.appName),
                    subtitle: Text(app.packageName,
                        style: const TextStyle(fontSize: 11)),
                    onTap: () => Navigator.pop(ctx, app),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (picked != null) {
      setState(() {
        _valueController.text = picked.packageName;
        if (_labelController.text.trim().isEmpty) {
          _labelController.text = '${picked.appName}打卡';
        }
      });
    }
  }

  void _save() {
    final label = _labelController.text.trim();
    final value = _valueController.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请填写名称')),
      );
      return;
    }
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请选择应用或填写网址/包名')),
      );
      return;
    }
    Navigator.pop(
      context,
      CheckinTarget(
        id: widget.existing?.id ??
            'target_${DateTime.now().millisecondsSinceEpoch}',
        label: label,
        type: _type,
        value: value,
        enabled: _enabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? '添加打卡目标' : '编辑打卡目标'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentButton(
            groupValue: _type,
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _labelController,
            decoration: const InputDecoration(
              labelText: '名称',
              hintText: '例如：企业微信打卡 / 日报系统',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _valueController,
            decoration: InputDecoration(
              labelText: _type == TargetType.app ? '应用包名' : '网址 URL',
              hintText: _type == TargetType.app
                  ? 'com.tencent.wework'
                  : 'https://example.com/checkin',
              border: const OutlineInputBorder(),
              suffixIcon: _type == TargetType.app
                  ? IconButton(
                      tooltip: '从已安装应用里选',
                      onPressed: _pickApp,
                      icon: const Icon(Icons.apps_outlined),
                    )
                  : null,
            ),
          ),
          if (_type == TargetType.app) ...[
            const SizedBox(height: 8),
            Text(
              '点右边的图标可从手机已装应用里选，避免手填包名出错。',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withOpacity(0.6),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('启用这一项'),
            subtitle: const Text('关闭后不参与打卡流程，也不计入完成判定'),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('保存'),
          ),
        ],
      ),
    );
  }
}

class SegmentButton extends StatelessWidget {
  final TargetType groupValue;
  final ValueChanged<TargetType> onChanged;

  const SegmentButton({
    super.key,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TargetType>(
      segments: const [
        ButtonSegment(value: TargetType.app, label: Text('打开 App'), icon: Icon(Icons.android)),
        ButtonSegment(value: TargetType.url, label: Text('打开网页'), icon: Icon(Icons.language)),
      ],
      selected: {groupValue},
      onSelectionChanged: (set) => onChanged(set.first),
    );
  }
}
