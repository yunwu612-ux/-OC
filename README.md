# DigiForge V1.4

DigiForge 是本地数码兽 OC 图鉴与进化链编辑器，支持 Android 与 Windows。

## V1.4 更新
- 进化图节点可拖拽，自由调整位置并自动保存。
- 进化图支持缩放与画布平移，适合大型多分支进化树。
- 图片导出支持 PNG 与 JPG。
- 导出流程先生成实际文件，再调用系统分享/保存；移动端分享不可用时回退系统文件保存，仍无路径时保存到应用文档目录并显示路径。
- 保留 JSON 备份/恢复、本地存储、自定义阶段和多分支进化。

## GitHub 构建
上传整个项目到仓库根目录，通过 `.github/workflows/build-android.yml` 和 `build-windows.yml` 构建。Android 工作流使用 Android API 36。

```bash
flutter pub get
flutter run
```


## V1.4 更新
- 图片 PNG/JPG 与 JSON 备份统一使用系统文件保存 API；只有保存 API 返回成功路径时才显示保存成功。
- 进化节点拖动期间只刷新进化画布，不再每个指针事件重建整个主页面或写入磁盘；拖动结束后统一保存位置。
