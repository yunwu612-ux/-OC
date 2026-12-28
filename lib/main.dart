import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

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

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'stage': stage, 'attribute': attribute,
    'kind': kind, 'description': description, 'skills': skills,
    'personality': personality, 'lore': lore, 'imageBase64': imageBase64,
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

  Future<void> _backup() async {
    await _save();
    final f = await _dataFile;
    final bytes = await f.readAsBytes();
    final path = await FilePicker.platform.saveFile(
      dialogTitle: '保存 DigiForge 备份',
      fileName: 'DigiForge-Backup.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: bytes,
    );
    if (path != null) _message('备份已导出。');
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

  Future<void> _exportPng() async {
    final boundary = evolutionKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) { _message('进化图尚未准备好。'); return; }
    try {
      final uiImage = await boundary.toImage(pixelRatio: 3);
      final data = await uiImage.toByteData(format: ImageByteFormat.png);
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      final path = await FilePicker.platform.saveFile(
        dialogTitle: '导出进化链 PNG',
        fileName: 'DigiForge-Evolution.png',
        type: FileType.custom,
        allowedExtensions: ['png'],
        bytes: bytes,
      );
      if (path != null) _message('PNG 已导出。');
    } catch (e) { _message('导出失败：$e'); }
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
      const Expanded(child: Text('进化路线总览', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
      IconButton(tooltip: '添加进化连线', onPressed: () => _addLink(relation: false), icon: const Icon(Icons.add_link)),
      IconButton(tooltip: '导出 PNG', onPressed: _exportPng, icon: const Icon(Icons.image_outlined)),
    ])),
    Expanded(child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        child: RepaintBoundary(
          key: evolutionKey,
          child: Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.all(24),
            child: monsters.isEmpty ? const Padding(padding: EdgeInsets.all(50), child: Text('先在图鉴中创建数码兽。'))
              : Wrap(spacing: 18, runSpacing: 18, children: monsters.map((m) {
                final next = evolutions.where((e) => e.from == m.id).toList();
                return SizedBox(width: 190, child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (m.imageBase64.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(base64Decode(m.imageBase64), width: 48, height: 48, fit: BoxFit.cover))
                    else const CircleAvatar(child: Icon(Icons.catching_pokemon)),
                    const SizedBox(width: 9),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(m.stage, style: Theme.of(context).textTheme.bodySmall),
                    ])),
                  ]),
                  if (next.isNotEmpty) const Divider(),
                  ...next.map((e) {
                    final target = monsters.where((x) => x.id == e.to).firstOrNull;
                    return Padding(padding: const EdgeInsets.only(top: 4), child: Text('↳ ${target?.name ?? '未知'}${e.condition.isEmpty ? '' : '（${e.condition}）'}', style: Theme.of(context).textTheme.bodySmall));
                  }),
                ]))));
              }).toList()),
          ),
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
    const ListTile(leading: Icon(Icons.info_outline), title: Text('DigiForge V1.0'), subtitle: Text('本地数码兽 OC 图鉴与进化链工具')),
    const Padding(padding: EdgeInsets.all(16), child: Text('提示：PNG 导出当前进化路线总览；备份文件请妥善保存。')),
  ]);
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
