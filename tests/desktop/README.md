# Desktop tests

这些测试会真实地影响当前桌面，默认的快速回归不运行它们：

- 全屏截图 overlay（`screenshot-*.ahk`、`ocr-result-test.ahk`）会短暂盖住桌面；
- 原生模态对话框和置顶窗口（`ui-dialog-focus-test.ahk`、`ui-smoke-test.ahk`）会抢走焦点；
- `launcher-extras-test.ahk`、`protected-paste-test.ahk`、`ui-copy-feedback-test.ahk` 会临时写入系统剪贴板。

**只在完成一段工作、需要最终验证时运行：**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1 -IncludeDesktop
```

默认的 `tests\run-tests.ps1` 只运行 `tests/unit`、四个结构闸门和 `/validate`，不会显示这些窗口或改写剪贴板。日常迭代请用默认命令；再次运行完整套件前，先确认你不在拷贝、对话或放映屏幕。

新增测试若会显示桌面窗口、抢焦点、截图或替换剪贴板，请放进本目录并把它加入上面的说明；只有在可靠地隔离（隐藏窗口、注入假输入、临时剪贴板）后才保留在 `tests/unit`。
