# DigiForge V1.0

DigiForge 是一个面向 Digimon OC 创作的本地数码兽图鉴与进化链编辑器。采用 Flutter，一套代码构建 Android 与 Windows。

## 功能
- 数码兽档案：名称、阶段、属性、类型、简介、技能、性格、背景设定与图片。
- 进化链：多分支进化、进化条件、关系连线。
- 自定义阶段：可添加、重命名、删除自定义阶段。
- PNG 导出：将当前进化图导出为 PNG。
- JSON 备份与恢复：包含档案、进化边、关系边和图片数据（图片以 Base64 嵌入）。
- 本地存储：数据保存在应用文档目录的 `digiforge_data.json`，不需要账号或云服务。

## GitHub Actions
上传整个项目到 GitHub 仓库后，进入 **Actions**：
- `Build DigiForge Android APK`：生成 `DigiForge-Android-APK` Artifact。
- `Build DigiForge Windows`：生成 `DigiForge-Windows-ZIP` Artifact。

也可以在 Actions 页面手动运行 workflow。构建完成后进入对应运行记录的 Artifacts 下载。

## 本地运行
安装 Flutter stable（3.24 或更新版本），然后：
```bash
flutter create --platforms=android,windows --org com.digiforge.app .
flutter pub get
flutter run
```

## 数据说明
V1.0 默认仅在当前设备本地保存。请定期使用“备份/恢复”导出 JSON 文件。卸载应用可能清除应用私有目录中的数据。
