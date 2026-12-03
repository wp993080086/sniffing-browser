> 记录路径：.agents/logs/plans/20261203/resolver-auto-retry.md

# 视频解析页：失败自动重试一次

- 日期：2026-12-03
- 任务：解析失败（超时/没拿到数据）后自动重试一次，仍失败才落到失败页；手动「重新解析」保留
- 内容：
  - 新增重试计数与最大重试次数（1）；`_start()` 清零，进入 `_beginAttempt()` 统一启动一次尝试
  - `_fail()` 里先判断：还能重试则不切 failed，重建 WebView（key 随 attempt 变化）重新加载原链接，重新挂 timers
  - 重试期间沿用解析动画，副文案下加淡入的「重试中 1/1」小字
  - 输入类错误（没找到抖音链接）不走重试
- 结果：已按计划落地；`flutter analyze` 零 issue，全量测试仅 `app_version_test.dart` 一项既有失败。详见 `.agents/logs/changes/20261203/resolver-auto-retry.md`
