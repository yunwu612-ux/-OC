# DigiForge V1.6 — Windows Edition

DigiForge 是一个本地数码兽 OC 图鉴与进化链管理工具。本版本开发重心转为 Windows 桌面端，Android 由于一些问题构建暂时暂停。

## V1.6 重点：彻底重做图片导出链路

此前图片导出依赖 `RenderRepaintBoundary.toImage()` 截取 `InteractiveViewer` 内部画面，并通过 `file_saver` 保存。该流程容易受到视口裁切、缩放变换、绘制时序以及 Windows 保存插件行为影响。

V1.6 改为：
- 从当前进化链的数据直接绘制完整图片，不再截图窗口或可视区域。
- 自动计算完整画布范围，尽量包含拖动到画布边缘之外的节点。
- 导出 PNG；JPG 由 PNG 转换生成。
- 使用 Windows 原生文件保存对话框选择位置。
- 通过 `dart:io` 写入文件，并检查文件存在、字节数一致后才报告成功。
- 不再依赖 `file_saver`。

## 保留功能
- 本地数码兽 OC 图鉴和图片数据
- 多条独立进化链及链间切换
- 自定义进化阶段、进化条件和拖拽节点
- 数码兽关系图
- JSON 数据备份与恢复
- PNG / JPG 进化链图片导出

## 本地运行
需要 Flutter stable 和 Windows 桌面开发工具链：
```bash
flutter create --platforms=windows --org com.digiforge.app .
flutter pub get
flutter analyze
flutter build windows --release
```
