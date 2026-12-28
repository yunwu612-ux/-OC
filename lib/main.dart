import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show ImageByteFormat;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:cross_file/cross_file.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DigiForgeApp());
}

const defaultStages = [
  '幼年期Ⅰ', '幼年期Ⅱ', '成长期', '成熟期', '完全体', '究极体', '超究极体', '装甲体'
];

class Monster {
  Monster({
    required this.id,
    required this.name,
    required this.stage,
    this.attribute = '',
    this.kind = '',
    this.description = '',
    this.skills = '',
    this.personality = '',
    this.lore = '',
    this.imageBase64 = '',
    this.diagramDx = 0,
    this.diagramDy = 0,
  });

  final String id;
  String name;
  String stage;
  String attribute;
  String kind;
  String description;
  String skills;
  String personality;
  String lore;
  String imageBase64;
  double diagramDx;
  double diagramDy;

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'stage': stage, 'attribute': attribute,
    'kind': kind, 'description': description, 'skills': skills,
    'personality': personality, 'lore': lore, 'imageBase64': imageBase64,
    'diagramDx': diagramDx, 'diagramDy': diagramDy,
  };

  factory Monster.fromJson(Map<String, dynamic> j) => Monster(
    id: j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString(),
    name: j['name'] ?? '未命名数码兽',
    stage: j['stage'] ?? '成长期',
    attribute: j['attribute'] ?? '',
    kind: j['kind'] ?? '',
    description: j['description'] ?? '',
    skills: j['skills'] ?? '',
    personality: j['personality'] ?? '',
    lore: j['lore'] ?? '',
    imageBase64: j['imageBase64'] ?? '',
    diagramDx: (j['diagramDx'] as num?)?.toDouble() ?? 0,
    diagramDy: (j['diagramDy'] as num?)?.toDouble() ?? 0,
  );
}

class LinkData {
  LinkData(this.from, this.to, this.condition);
  String from;
  String to;
  String condition;
  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'condition': condition};
  factory LinkData.fromJson(Map<String, dynamic> j) =>
      LinkData(j['from'] ?? '', j['to'] ?? '', j['condition'] ?? '');
}

class RelationData {
  RelationData(this.from, this.to, this.label);
  String from;
  String to;
  String label;
  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'label': label};
  factory RelationData.fromJson(Map<String, dynamic> j) =>
      RelationData(j['from'] ?? '', j['to'] ?? '', j['label'] ?? '伙伴');
}

class DigiForgeApp extends StatelessWidget {
  const DigiForgeApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DigiForge',
    debugShowCheckedModeBanner: false,
    themeMode: ThemeMode.system,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff087fbd)), useMaterial3: true),
    darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff25b9ff), brightness: Brightness.dark), useMaterial3: true),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Monster> monsters = [];
  final List<LinkData> evolutions = [];
  final List<RelationData> relations = [];
  final List<String> stages = [...defaultStages];
  int tab = 0;
  bool loading = true;
  final GlobalKey evolutionKey = GlobalKey();

  @override
  void initState() { super.initState(); _load(); }

  Future<File> get _dataFile async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}${Platform.pathSeparator}digiforge_data.json');
  }

  Future<void> _load() async {
    try {
      final f = await _dataFile;
      if (await f.exists()) {
        final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        monsters.addAll((data['monsters'] as List? ?? []).map((e) => Monster.fromJson(Map<String,dynamic>.from(e))));
        evolutions.addAll((data['evolutions'] as List? ?? []).map((e) => LinkData.fromJson(Map<String,dynamic>.from(e))));
        relations.addAll((data['relations'] as List? ?? []).map((e) => RelationData.fromJson(Map<String,dynamic>.from(e))));
        stages
          ..clear()
          ..addAll((data['stages'] as List? ?? defaultStages).cast<String>());
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _save() async {
    final f = await _dataFile;
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'stages': stages,
      'monsters': monsters.map((e) => e.toJson()).toList(),
      'evolutions': evolutions.map((e) => e.toJson()).toList(),
      'relations': relations.map((e) => e.toJson()).toList(),
    }));
  }

  String _id() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _editMonster([Monster? monster]) async {
    final result = await showDialog<Object?>(
      context: context,
      builder: (_) => MonsterDialog(monster: monster, stages: stages, id: _id()),
    );
    if (result == null) return;
    if (result == 'delete' && monster != null) {
      setState(() {
        monsters.removeWhere((m) => m.id == monster.id);
        evolutions.removeWhere((e) => e.from == monster.id || e.to == monster.id);
        relations.removeWhere((e) => e.from == monster.id || e.to == monster.id);
      });
      await _save();
      return;
    }
    if (result is! Monster) return;
    setState(() {
      final i = monsters.indexWhere((m) => m.id == result.id);
      if (i < 0) { monsters.add(result); } else { monsters[i] = result; }
    });
    await _save();
  }

  Future<void> _addLink({required bool relation}) async {
    if (monsters.length < 2) {
      _message('至少需要创建两只数码兽才能建立连线。');
      return;
    }
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => LinkDialog(monsters: monsters, relation: relation),
    );
    if (result == null) return;
    setState(() {
      if (relation) {
        relations.add(RelationData(result[0], result[1], result[2]));
      } else {
        evolutions.add(LinkData(result[0], result[1], result[2]));
      }
    });
    await _save();
  }

  void _message(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _manageStages() async {
    final controller = TextEditingController();
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('自定义进化阶段'),
      content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: TextField(controller: controller, decoration: const InputDecoration(labelText: '新阶段名称'))),
          IconButton(onPressed: () {
            final v = controller.text.trim();
            if (v.isNotEmpty && !stages.contains(v)) { setState(() => stages.add(v)); controller.clear(); refresh(() {}); _save(); }
          }, icon: const Icon(Icons.add_circle)),
        ]),
        const SizedBox(height: 12),
        ...stages.map((s) => ListTile(dense: true, title: Text(s), trailing: defaultStages.contains(s) ? null : IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () {
            setState(() { stages.remove(s); });
            for (final m in monsters) { if (m.stage == s) m.stage = stages.contains('成长期') ? '成长期' : stages.first; }
            refresh(() {}); _save();
          },
        ))),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('完成'))],
    )));
    controller.dispose();
  }

  Future<void> _exportBytes(Uint8List bytes, String fileName, String mimeType, String title) async {
    try {
      final dir = await getTemporaryDirectory();
      final tempFile = File('${dir.path}${Platform.pathSeparator}$fileName');
      await tempFile.writeAsBytes(bytes, flush: true);
      if (Platform.isAndroid || Platform.isIOS) {
        try {
          await Share.shareXFiles([XFile(tempFile.path, mimeType: mimeType, name: fileName)], text: title);
          if (mounted) _message('已调用系统分享菜单，请选择“保存到文件”完成导出。');
          return;
        } catch (shareError) {
          if (mounted) _message('系统分享不可用，正在尝试系统文件保存：$shareError');
        }
      }
      final path = await FilePicker.platform.saveFile(
        dialogTitle: title, fileName: fileName, type: FileType.custom,
        allowedExtensions: [fileName.split('.').last], bytes: bytes,
      );
      if (!mounted) return;
      if (path != null && path.isNotEmpty) {
        _message('导出成功：$path');
      } else if (Platform.isAndroid || Platform.isIOS) {
        final docs = await getApplicationDocumentsDirectory();
        final saved = File('${docs.path}${Platform.pathSeparator}$fileName');
        await saved.writeAsBytes(bytes, flush: true);
        if (mounted) _message('系统保存窗口未返回路径，文件已保存到应用文档目录：${saved.path}');
      } else {
        _message('已取消导出。');
      }
    } catch (e) {
      if (mounted) _message('导出失败：$e');
    }
  }

  Future<void> _backup() async {
    try {
      await _save();
      final f = await _dataFile;
      final bytes = await f.readAsBytes();
      await _exportBytes(bytes, 'DigiForge-Backup.json', 'application/json', '导出 DigiForge 数据备份');
    } catch (e) {
      if (mounted) _message('备份导出失败：$e');
    }
  }

  Future<void> _restore() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
    if (picked == null || picked.files.single.bytes == null) return;
    try {
      final data = jsonDecode(utf8.decode(picked.files.single.bytes!)) as Map<String, dynamic>;
      final nextMonsters = (data['monsters'] as List).map((e) => Monster.fromJson(Map<String,dynamic>.from(e))).toList();
      final nextEvos = (data['evolutions'] as List? ?? []).map((e) => LinkData.fromJson(Map<String,dynamic>.from(e))).toList();
      final nextRels = (data['relations'] as List? ?? []).map((e) => RelationData.fromJson(Map<String,dynamic>.from(e))).toList();
      setState(() {
        monsters..clear()..addAll(nextMonsters);
        evolutions..clear()..addAll(nextEvos);
        relations..clear()..addAll(nextRels);
        stages..clear()..addAll((data['stages'] as List? ?? defaultStages).cast<String>());
      });
      await _save();
      _message('恢复成功。');
    } catch (e) { _message('备份文件无法读取：$e'); }
  }

  Future<void> _exportEvolutionImage({required bool jpeg}) async {
    try {
      if (monsters.isEmpty) { _message('当前没有数码兽，无法导出进化图。'); return; }
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final render = evolutionKey.currentContext?.findRenderObject();
      if (render is! RenderRepaintBoundary || !render.hasSize || render.size.isEmpty) {
        _message('进化图尚未完成绘制，请稍后再试。'); return;
      }
      final uiImage = await render.toImage(pixelRatio: 2.0);
      try {
        final data = await uiImage.toByteData(format: ImageByteFormat.png);
        if (data == null) throw Exception('截图数据为空');
        var bytes = data.buffer.asUint8List();
        var name = 'DigiForge-Evolution.png';
        var mime = 'image/png';
        if (jpeg) {
          final decoded = img.decodePng(bytes);
          if (decoded == null) throw Exception('PNG 解码失败，无法转换 JPG');
          bytes = Uint8List.fromList(img.encodeJpg(decoded, quality: 92));
          name = 'DigiForge-Evolution.jpg';
          mime = 'image/jpeg';
        }
        await _exportBytes(bytes, name, mime, '导出 DigiForge 进化链 ${jpeg ? 'JPG' : 'PNG'}');
      } finally { uiImage.dispose(); }
    } catch (e) { if (mounted) _message('图片导出失败：$e'); }
  }

  Future<void> _chooseImageExport() async {
    final format = await showModalBottomSheet<String>(context: context, builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.image), title: const Text('导出 PNG'), onTap: () => Navigator.pop(ctx, 'png')),
        ListTile(leading: const Icon(Icons.photo), title: const Text('导出 JPG'), onTap: () => Navigator.pop(ctx, 'jpg')),
      ]),
    ));
    if (format != null) await _exportEvolutionImage(jpeg: format == 'jpg');
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _library(),
      _evolution(),
      _relations(),
      _tools(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [Icon(Icons.hub_outlined), SizedBox(width: 9), Text('DigiForge')]),
        actions: [
          IconButton(tooltip: '备份', onPressed: _backup, icon: const Icon(Icons.backup_outlined)),
          IconButton(tooltip: '恢复', onPressed: _restore, icon: const Icon(Icons.restore)),
        ],
      ),
      body: loading ? const Center(child: CircularProgressIndicator()) : pages[tab],
      floatingActionButton: tab == 0 ? FloatingActionButton.extended(
        onPressed: () => _editMonster(), icon: const Icon(Icons.add), label: const Text('创建数码兽'),
      ) : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: '图鉴'),
          NavigationDestination(icon: Icon(Icons.account_tree_outlined), selectedIcon: Icon(Icons.account_tree), label: '进化链'),
          NavigationDestination(icon: Icon(Icons.hub_outlined), selectedIcon: Icon(Icons.hub), label: '关系图'),
          NavigationDestination(icon: Icon(Icons.tune), label: '设置'),
        ],
      ),
    );
  }

  Widget _library() {
    if (monsters.isEmpty) return _empty(Icons.auto_awesome, '还没有数码兽 OC', '点击右下角“创建数码兽”，开始建立你的数码世界。');
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 700;
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: wide ? 3 : 2, childAspectRatio: wide ? 1.2 : .78,
          crossAxisSpacing: 12, mainAxisSpacing: 12,
        ),
        itemCount: monsters.length,
        itemBuilder: (_, i) {
          final m = monsters[i];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _editMonster(m),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: m.imageBase64.isNotEmpty
                  ? Image.memory(base64Decode(m.imageBase64), fit: BoxFit.cover, errorBuilder: (_,__,___) => _placeholder())
                  : _placeholder()),
                Padding(padding: const EdgeInsets.fromLTRB(11, 8, 11, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 3),
                  Text('${m.stage}${m.attribute.isEmpty ? '' : ' · ${m.attribute}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                ])),
              ]),
            ),
          );
        },
      );
    });
  }

  Widget _placeholder() => Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Center(child: Icon(Icons.catching_pokemon, size: 48)));

  Widget _empty(IconData icon, String title, String desc) => Center(child: Padding(
    padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 64, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 16), Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8), Text(desc, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
    ]),
  ));

  Widget _evolution() => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Row(children: [
      const Expanded(child: Text('进化链 · 节点关系图', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
      IconButton(tooltip: '添加进化连线', onPressed: () => _addLink(relation: false), icon: const Icon(Icons.add_link)),
      IconButton(tooltip: '导出 PNG / JPG', onPressed: _chooseImageExport, icon: const Icon(Icons.file_download_outlined)),
    ])),
    Expanded(child: monsters.isEmpty
      ? _empty(Icons.account_tree_outlined, '还没有进化链', '先在图鉴中创建数码兽，再添加进化连线。')
      : InteractiveViewer(
          constrained: false, minScale: .35, maxScale: 2.8,
          boundaryMargin: const EdgeInsets.all(500),
          child: RepaintBoundary(
            key: evolutionKey,
            child: EvolutionTreeView(
              monsters: monsters, links: evolutions, stages: stages,
              onTapMonster: _editMonster,
              onDragMonster: (monster, delta) {
                setState(() {
                  monster.diagramDx = (monster.diagramDx + delta.dx).clamp(-300.0, 900.0).toDouble();
                  monster.diagramDy = (monster.diagramDy + delta.dy).clamp(-300.0, 1200.0).toDouble();
                });
                _save();
              },
            ),
          ),
        )),
  ]);

  Widget _relations() => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Row(children: [
      const Expanded(child: Text('数码兽关系图', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
      IconButton(tooltip: '添加关系', onPressed: () => _addLink(relation: true), icon: const Icon(Icons.add_link)),
    ])),
    Expanded(child: relations.isEmpty ? _empty(Icons.hub, '还没有关系连线', '添加伙伴、宿敌、搭档或其他自定义关系。') : ListView.builder(
      padding: const EdgeInsets.all(12), itemCount: relations.length,
      itemBuilder: (_, i) {
        final r = relations[i];
        final a = monsters.where((m) => m.id == r.from).firstOrNull?.name ?? '未知';
        final b = monsters.where((m) => m.id == r.to).firstOrNull?.name ?? '未知';
        return Card(child: ListTile(leading: const Icon(Icons.link), title: Text('$a  ⇄  $b'), subtitle: Text(r.label), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () { setState(() => relations.removeAt(i)); _save(); })));
      },
    )),
  ]);

  Widget _tools() => ListView(padding: const EdgeInsets.all(16), children: [
    Card(child: ListTile(leading: const Icon(Icons.layers_outlined), title: const Text('管理进化阶段'), subtitle: Text('${stages.length} 个阶段'), trailing: const Icon(Icons.chevron_right), onTap: _manageStages)),
    Card(child: ListTile(leading: const Icon(Icons.backup_outlined), title: const Text('导出 OC 数据备份'), subtitle: const Text('JSON 文件，包含图片与进化关系'), onTap: _backup)),
    Card(child: ListTile(leading: const Icon(Icons.restore), title: const Text('从备份恢复'), subtitle: const Text('恢复会覆盖当前设备上的数据'), onTap: _restore)),
    const SizedBox(height: 20),
    const ListTile(leading: Icon(Icons.info_outline), title: Text('DigiForge V1.3'), subtitle: Text('本地数码兽 OC 图鉴与进化链工具')),
    const Padding(padding: EdgeInsets.all(16), child: Text('提示：进化链可拖拽节点并缩放/平移；图片可导出 PNG 或 JPG。移动设备会打开系统分享菜单或回退保存到应用文档目录。备份文件请妥善保存。')),
  ]);
}

class EvolutionTreeView extends StatelessWidget {
  const EvolutionTreeView({super.key, required this.monsters, required this.links, required this.stages, required this.onTapMonster, required this.onDragMonster});
  final List<Monster> monsters;
  final List<LinkData> links;
  final List<String> stages;
  final ValueChanged<Monster> onTapMonster;
  final void Function(Monster, Offset) onDragMonster;

  static const double nodeWidth = 190;
  static const double nodeHeight = 92;
  static const double columnGap = 105;
  static const double rowGap = 48;

  @override
  Widget build(BuildContext context) {
    final stageNames = <String>[...stages];
    for (final m in monsters) {
      if (!stageNames.contains(m.stage)) stageNames.add(m.stage);
    }
    if (stageNames.isEmpty) stageNames.add('未分期');
    final grouped = <String, List<Monster>>{};
    for (final stage in stageNames) {
      grouped[stage] = monsters.where((m) => m.stage == stage).toList();
    }
    final maxRows = grouped.values.fold<int>(1, (v, list) => list.length > v ? list.length : v);
    final width = 48 + stageNames.length * (nodeWidth + columnGap) - columnGap + 48;
    final height = 92 + maxRows * (nodeHeight + rowGap) + 42;
    final centers = <String, Offset>{};
    final widgets = <Widget>[];
    for (var col = 0; col < stageNames.length; col++) {
      final stage = stageNames[col];
      final list = grouped[stage] ?? const <Monster>[];
      final x = 48.0 + col * (nodeWidth + columnGap);
      widgets.add(Positioned(left: x, top: 22, width: nodeWidth, child: Text(stage, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary, fontSize: 16))));
      for (var row = 0; row < list.length; row++) {
        final m = list[row];
        final y = 66.0 + row * (nodeHeight + rowGap);
        final nodeX = x + m.diagramDx;
        final nodeY = y + m.diagramDy;
        centers[m.id] = Offset(nodeX + nodeWidth / 2, nodeY + nodeHeight / 2);
        widgets.add(Positioned(left: nodeX, top: nodeY, width: nodeWidth, height: nodeHeight, child: _EvolutionNode(
          monster: m, onTap: () => onTapMonster(m), onDrag: (delta) => onDragMonster(m, delta),
        )));
      }
    }
    return Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surface,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: EvolutionLinesPainter(links: links, centers: centers, color: Theme.of(context).colorScheme.primary, labelColor: Theme.of(context).colorScheme.onSurfaceVariant))),
        ...widgets,
      ]),
    );
  }
}

class _EvolutionNode extends StatelessWidget {
  const _EvolutionNode({required this.monster, required this.onTap, required this.onDrag});
  final Monster monster;
  final VoidCallback onTap;
  final ValueChanged<Offset> onDrag;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 2,
    clipBehavior: Clip.antiAlias,
    child: GestureDetector(
      onTap: onTap,
      onPanUpdate: (details) => onDrag(details.delta),
      child: Padding(padding: const EdgeInsets.all(9), child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(9), child: SizedBox(width: 66, height: 66, child: monster.imageBase64.isNotEmpty
          ? Image.memory(base64Decode(monster.imageBase64), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const _EvolutionPlaceholder())
          : const _EvolutionPlaceholder())),
        const SizedBox(width: 9),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(monster.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(monster.attribute.isEmpty ? monster.stage : '${monster.stage} · ${monster.attribute}', maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        ])),
      ])),
    ),
  );
}

class _EvolutionPlaceholder extends StatelessWidget {
  const _EvolutionPlaceholder();
  @override
  Widget build(BuildContext context) => ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Center(child: Icon(Icons.catching_pokemon, size: 30)));
}

class EvolutionLinesPainter extends CustomPainter {
  EvolutionLinesPainter({required this.links, required this.centers, required this.color, required this.labelColor});
  final List<LinkData> links;
  final Map<String, Offset> centers;
  final Color color;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()..color = color.withValues(alpha: .78)..strokeWidth = 3..style = PaintingStyle.stroke;
    final arrowPaint = Paint()..color = color..style = PaintingStyle.fill;
    for (final link in links) {
      final a = centers[link.from];
      final b = centers[link.to];
      if (a == null || b == null) continue;
      final start = Offset(a.dx + 95, a.dy);
      final end = Offset(b.dx - 95, b.dy);
      final bend = (end.dx - start.dx).abs() * .48;
      final path = Path()..moveTo(start.dx, start.dy)..cubicTo(start.dx + bend, start.dy, end.dx - bend, end.dy, end.dx, end.dy);
      canvas.drawPath(path, linePaint);
      final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
      final arrowPath = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(end.dx - 12 * math.cos(angle - .48), end.dy - 12 * math.sin(angle - .48))
        ..lineTo(end.dx - 12 * math.cos(angle + .48), end.dy - 12 * math.sin(angle + .48))
        ..close();
      canvas.drawPath(arrowPath, arrowPaint);
      if (link.condition.trim().isNotEmpty) {
        final painter = TextPainter(text: TextSpan(text: link.condition, style: TextStyle(color: labelColor, fontSize: 11, backgroundColor: Colors.transparent)), textDirection: TextDirection.ltr, maxLines: 1);
        // Condition labels are rendered in the middle of each connector.
        painter.layout(maxWidth: 150);
        painter.paint(canvas, Offset((start.dx + end.dx - painter.width) / 2, (start.dy + end.dy - painter.height) / 2 - 9));
      }
    }
  }

  @override
  bool shouldRepaint(covariant EvolutionLinesPainter oldDelegate) => oldDelegate.links != links || oldDelegate.centers != centers || oldDelegate.color != color || oldDelegate.labelColor != labelColor;
}

class MonsterDialog extends StatefulWidget {
  const MonsterDialog({super.key, this.monster, required this.stages, required this.id});
  final Monster? monster;
  final List<String> stages;
  final String id;
  @override
  State<MonsterDialog> createState() => _MonsterDialogState();
}

class _MonsterDialogState extends State<MonsterDialog> {
  late final TextEditingController name, attribute, kind, description, skills, personality, lore;
  late String stage;
  String imageBase64 = '';
  @override
  void initState() {
    super.initState();
    final m = widget.monster;
    name = TextEditingController(text: m?.name ?? '');
    attribute = TextEditingController(text: m?.attribute ?? '');
    kind = TextEditingController(text: m?.kind ?? '');
    description = TextEditingController(text: m?.description ?? '');
    skills = TextEditingController(text: m?.skills ?? '');
    personality = TextEditingController(text: m?.personality ?? '');
    lore = TextEditingController(text: m?.lore ?? '');
    stage = m?.stage ?? (widget.stages.contains('成长期') ? '成长期' : widget.stages.first);
    imageBase64 = m?.imageBase64 ?? '';
  }

  @override
  void dispose() {
    for (final c in [name, attribute, kind, description, skills, personality, lore]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (result?.files.single.bytes != null) setState(() => imageBase64 = base64Encode(result!.files.single.bytes!));
  }

  Widget _field(TextEditingController c, String label, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(controller: c, maxLines: lines, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.monster == null ? '创建数码兽 OC' : '编辑数码兽档案'),
    content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      InkWell(onTap: _pickImage, child: Container(height: 150, width: double.infinity, decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)), child: imageBase64.isEmpty ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, size: 36), Text('点击添加立绘')]) : Image.memory(base64Decode(imageBase64), fit: BoxFit.contain))),
      const SizedBox(height: 14),
      _field(name, '数码兽名称 *'),
      DropdownButtonFormField<String>(value: stage, decoration: const InputDecoration(labelText: '进化阶段', border: OutlineInputBorder()), items: widget.stages.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), onChanged: (v) { if (v != null) setState(() => stage = v); }),
      const SizedBox(height: 10),
      _field(attribute, '属性（疫苗 / 病毒 / 数据等）'),
      _field(kind, '种族 / 类型'),
      _field(description, '简介', lines: 2),
      _field(skills, '必杀技 / 技能', lines: 2),
      _field(personality, '性格'),
      _field(lore, '背景设定', lines: 4),
    ]))),
    actions: [
      if (widget.monster != null) TextButton(onPressed: () => Navigator.pop(context, 'delete'), child: const Text('删除')),
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
      FilledButton(onPressed: () {
        if (name.text.trim().isEmpty) return;
        Navigator.pop(context, Monster(
          id: widget.monster?.id ?? widget.id, name: name.text.trim(), stage: stage,
          attribute: attribute.text.trim(), kind: kind.text.trim(), description: description.text.trim(),
          skills: skills.text.trim(), personality: personality.text.trim(), lore: lore.text.trim(), imageBase64: imageBase64,
          diagramDx: widget.monster?.diagramDx ?? 0, diagramDy: widget.monster?.diagramDy ?? 0,
        ));
      }, child: const Text('保存')),
    ],
  );
}

class LinkDialog extends StatefulWidget {
  const LinkDialog({super.key, required this.monsters, required this.relation});
  final List<Monster> monsters;
  final bool relation;
  @override
  State<LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<LinkDialog> {
  late String from, to;
  final detail = TextEditingController();
  @override
  void initState() { super.initState(); from = widget.monsters.first.id; to = widget.monsters.last.id; }
  @override
  void dispose() { detail.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.relation ? '建立数码兽关系' : '添加进化路线'),
    content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(value: from, decoration: const InputDecoration(labelText: '起点'), items: widget.monsters.map((m) => DropdownMenuItem(value: m.id, child: Text('${m.name} · ${m.stage}'))).toList(), onChanged: (v) { if (v != null) setState(() => from = v); }),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: to, decoration: const InputDecoration(labelText: '终点'), items: widget.monsters.map((m) => DropdownMenuItem(value: m.id, child: Text('${m.name} · ${m.stage}'))).toList(), onChanged: (v) { if (v != null) setState(() => to = v); }),
      const SizedBox(height: 12),
      TextField(controller: detail, decoration: InputDecoration(labelText: widget.relation ? '关系（伙伴 / 宿敌 / 搭档等）' : '进化条件（可留空）')),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
      FilledButton(onPressed: () {
        if (from == to) return;
        Navigator.pop(context, [from, to, detail.text.trim()]);
      }, child: const Text('建立')),
    ],
  );
}
