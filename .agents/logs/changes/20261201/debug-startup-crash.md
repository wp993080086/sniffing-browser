# debug 启动崩溃（VM Service 连不上）

- 日期：2026-12-01
- 任务：排查 flutter run 启动即断（Error connecting to the service protocol）
- 内容：
  - 复现抓到完整栈：Activity onCreate 时 Resources$NotFoundException
  - 根因一：launch_background 只建了 drawable-v21/ 与 drawable-night/ 变体，缺无限定符 drawable/ 兜底 → 补 drawable/launch_background.xml
  - 根因二（主因）：`<bitmap android:src="@mipmap/ic_launcher"/>` 在 Android 8+ 解析到 mipmap-anydpi-v26 的 adaptive icon XML，`<bitmap>` 只接受真位图 → XmlPullParserException。修复：xxxhdpi 真位图复制为 drawable-nodpi/ic_splash_logo.png，三个 launch_background 的 src 改指它
  - 期间误判过「华为 SWAP 杀进程」（主缓冲区无 crash 栈时误导）；最终以 crash 缓冲区（adb logcat -b crash）定位真凶
- 结果：flutter run 验证 VM Service 连接成功、无 FATAL、启动 15 秒后进程仍存活；release 包同样受益（同样的 bitmap 引用迟早也会崩）
